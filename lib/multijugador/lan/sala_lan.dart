import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../../cuenta/reglas_de_cuenta.dart';
import '../modelos.dart';
import '../motor/motor_de_salas.dart';

/// El puerto en que un celular anfitrión atiende su sala de la WiFi.
const puertoDeLaSalaLan = 8444;

/// El tipo de servicio con que se anuncia una sala de la WiFi (mDNS).
const tipoDeLaSalaLan = '_brilliant-sala._tcp';

/// La versión de lo que se hablan los celulares de una sala de la WiFi. Si cambia, una app
/// de otra versión no se une: lo dice en la lista. La 2 (2026-11-21) manda los números del
/// tablero de los demás: con la 1 mezclada, unos los verían y otros no.
const versionDeLaSalaLan = 2;

/// Lo que dice de sí misma una sala de la WiFi, sin token (`GET /lan/`): para la lista de
/// "Salas en esta WiFi".
class InfoDeSalaLan {
  final String nombre;
  final String anfitrion;
  final int jugadores;
  final String estado;
  final int version;

  const InfoDeSalaLan({
    required this.nombre,
    required this.anfitrion,
    required this.jugadores,
    required this.estado,
    required this.version,
  });

  /// Si se puede entrar: espera jugadores, tiene lugar y es de esta versión de la app.
  bool get abierta =>
      estado == 'esperando' && jugadores < MotorDeSalas.maximoDeJugadores && deEstaVersion;

  bool get deEstaVersion => version == versionDeLaSalaLan;

  Map<String, Object?> json() => {
        'nombre': nombre,
        'anfitrion': anfitrion,
        'jugadores': jugadores,
        'estado': estado,
        'version': version,
      };

  factory InfoDeSalaLan.desdeJson(Map<String, dynamic> json) => InfoDeSalaLan(
        nombre: json['nombre'] as String,
        anfitrion: json['anfitrion'] as String,
        jugadores: json['jugadores'] as int,
        estado: json['estado'] as String,
        version: json['version'] as int,
      );
}

/// Una sala de la WiFi, en el celular que hace de anfitrión: el [MotorDeSalas] con los
/// tiempos de siempre (60 s por ronda y para repartir, fuera a los 10 s sin preguntar) y
/// las rutas HTTP para los demás celulares ([manejador]).
///
/// Son **las mismas rutas y el mismo JSON que el servidor de la PC** (`/salas/<código>/`,
/// `mapa/`, `empezar/`, `preparacion/`, `jugada/`, `rendirse/`, y el 304 con `?version=`),
/// así los invitados juegan con el `ClienteSalasHttp` de siempre. Las propias de la WiFi:
///
/// - `GET /lan/`: qué sala es ([InfoDeSalaLan]), sin token;
/// - `POST /lan/unirse/` con `{"nombre"}`: entra y devuelve `{"token", "codigo"}`.
///
/// El token es propio de esta sala (128 bits al azar): nunca uno de una cuenta. Por la
/// WiFi solo viajan nombres, jugadas y ese token.
class SalaLan {
  /// El cuerpo más grande que se acepta: lo que se manda nunca pasa de unos cientos de
  /// bytes.
  static const cuerpoMaximo = 4096;

  final MotorDeSalas motor;
  final String anfitrion;
  late final String codigo;

  /// Token -> nombre.
  final _tokens = <String, String>{};
  final Random _azar;

  SalaLan(this.anfitrion, {MotorDeSalas? motor, Random? azar})
      : motor = motor ?? MotorDeSalas(),
        _azar = azar ?? Random.secure() {
    codigo = this.motor.crear(anfitrion);
  }

  String get nombre => 'Sala de $anfitrion';

  InfoDeSalaLan get info {
    final vista = motor.estado(codigo, anfitrion)!;
    final jugadores = (vista['jugadores']! as List).cast<Map<String, Object?>>();
    return InfoDeSalaLan(
      nombre: nombre,
      anfitrion: anfitrion,
      jugadores: jugadores.where((j) => j['estado'] == 'activo').length,
      estado: vista['estado']! as String,
      version: versionDeLaSalaLan,
    );
  }

  /// Entra [nombre] (con las reglas del usuario de una cuenta, y sin repetir uno de la
  /// sala). Devuelve su token.
  String unirse(Object? nombre) {
    final elNombre = nombre is String ? nombre.trim() : '';
    final problema = problemaConElUsuario(elNombre);
    if (problema != null) {
      throw ErrorDeSala(codigo: 'nombre_invalido', mensaje: problema, estadoHttp: 400);
    }
    final vista = motor.estado(codigo, anfitrion)!;
    final usados = [
      for (final j in (vista['jugadores']! as List).cast<Map<String, Object?>>())
        (j['usuario']! as String).toLowerCase(),
    ];
    if (usados.contains(elNombre.toLowerCase())) {
      throw const ErrorDeSala(
        codigo: 'nombre_repetido',
        mensaje: 'Ese nombre ya está en la sala.',
        estadoHttp: 409,
      );
    }
    motor.unirse(codigo, elNombre);
    final token = _tokenNuevo();
    _tokens[token] = elNombre;
    return token;
  }

  String _tokenNuevo() {
    final bytes = List.generate(16, (_) => _azar.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Las rutas, para servirlas con `shelf_io` (ver `abrirAnfitrionLan`) o probarlas sin red.
  Handler get manejador {
    final rutas = Router()
      ..get('/lan/', (Request _) => _json(200, info.json()))
      ..post('/lan/unirse/', (Request pedido) async {
        final datos = await _cuerpo(pedido);
        final token = unirse(datos['nombre']);
        return _json(200, {'token': token, 'codigo': codigo});
      })
      ..get('/salas/<codigo>/', (Request pedido, String elCodigo) {
        final usuario = _quien(pedido);
        final version = int.tryParse(pedido.url.queryParameters['version'] ?? '');
        final vista = motor.estado(elCodigo, usuario, version: version);
        return vista == null ? Response(304) : _json(200, vista);
      })
      ..post('/salas/<codigo>/mapa/', (Request pedido, String elCodigo) async {
        final usuario = _quien(pedido);
        motor.elegirMapa(elCodigo, usuario, (await _cuerpo(pedido))['nivel']);
        return _vista(elCodigo, usuario);
      })
      ..post('/salas/<codigo>/empezar/', (Request pedido, String elCodigo) {
        final usuario = _quien(pedido);
        motor.empezar(elCodigo, usuario);
        return _vista(elCodigo, usuario);
      })
      ..post('/salas/<codigo>/preparacion/', (Request pedido, String elCodigo) async {
        final usuario = _quien(pedido);
        motor.preparar(elCodigo, usuario, (await _cuerpo(pedido))['valores']);
        return _vista(elCodigo, usuario);
      })
      ..post('/salas/<codigo>/jugada/', (Request pedido, String elCodigo) async {
        final usuario = _quien(pedido);
        final datos = await _cuerpo(pedido);
        if (datos['pasar'] == true) {
          motor.pasar(elCodigo, usuario, datos['ronda']);
        } else {
          motor.jugar(elCodigo, usuario, datos['ronda'], datos['dado_ancla'], datos['casilla']);
        }
        return _vista(elCodigo, usuario);
      })
      ..post('/salas/<codigo>/rendirse/', (Request pedido, String elCodigo) {
        final usuario = _quien(pedido);
        if (!motor.rendirse(elCodigo, usuario)) return Response(204);
        return _vista(elCodigo, usuario);
      });

    return (Request pedido) async {
      final largo = pedido.contentLength;
      if (largo != null && largo > cuerpoMaximo) {
        return _json(413, {'codigo': 'cuerpo_grande', 'detail': 'El pedido es demasiado grande.'});
      }
      try {
        return await rutas.call(pedido);
      } on ErrorDeSala catch (error) {
        return _json(error.estadoHttp, {
          'codigo': error.codigo,
          'detail': error.mensaje,
          'motivo': ?error.motivo,
        });
      } on _SinToken {
        return _json(401, {'detail': 'Token inválido.'});
      } on FormatException {
        return _json(400, {'codigo': 'pedido_raro', 'detail': 'No se entendió el pedido.'});
      }
    };
  }

  /// Quién pide, por su token (`Authorization: Token <t>`).
  String _quien(Request pedido) {
    final cabecera = pedido.headers['authorization'] ?? '';
    final token = cabecera.startsWith('Token ') ? cabecera.substring(6).trim() : '';
    return _tokens[token] ?? (throw const _SinToken());
  }

  Response _vista(String elCodigo, String usuario) => _json(200, motor.estado(elCodigo, usuario));

  /// El cuerpo como objeto JSON, sin pasar de [cuerpoMaximo] (aunque no diga su largo).
  static Future<Map<String, Object?>> _cuerpo(Request pedido) async {
    final bytes = <int>[];
    await for (final parte in pedido.read()) {
      bytes.addAll(parte);
      if (bytes.length > cuerpoMaximo) throw const FormatException('Cuerpo demasiado grande');
    }
    if (bytes.isEmpty) return const {};
    final datos = jsonDecode(utf8.decode(bytes));
    return datos is Map<String, Object?> ? datos : const {};
  }

  static Response _json(int estado, Object? datos) => Response(
        estado,
        body: jsonEncode(datos),
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
}

class _SinToken implements Exception {
  const _SinToken();
}
