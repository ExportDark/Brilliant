@Timeout(Duration(minutes: 15))
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/amigos/cliente_amigos.dart';
import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/clasificacion/cliente_clasificacion.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/cuenta/cliente_http_io.dart';
import 'package:brilliant/multijugador/cliente_cola.dart';
import 'package:brilliant/multijugador/cliente_salas.dart';
import 'package:brilliant/multijugador/cola.dart';
import 'package:brilliant/multijugador/modelos.dart';

import '../cuenta/ayudantes_cuenta.dart';

/// Estas pruebas juegan partidas de verdad contra el servidor, por HTTPS, con varios
/// jugadores que son clientes distintos. No corren con el `flutter test` de siempre: hay que
/// levantar el servidor (`Brilliant-servidor\iniciar.bat`) y pedirlas con
/// `flutter test --dart-define=CON_SERVIDOR=true test/multijugador/contra_el_servidor_test.dart`.
const _conServidor = bool.fromEnvironment('CON_SERVIDOR');
const _sinServidor = 'Necesita el servidor corriendo y --dart-define=CON_SERVIDOR=true';

final _servidor = Uri.parse('https://localhost:8443/');

/// Un jugador: su sesión y su cliente de salas.
class Jugador {
  final String usuario;
  final ClienteCuentas cuentas;
  String? _token;
  String get token => _token!;
  set token(String valor) => _token = valor;
  late final ClienteSalas salas;
  late final ClienteClasificacion clasificacion;
  late final ClienteCola cola;
  late final ClienteAmigos amigos;

  Jugador(this.usuario, this.cuentas);

  /// El servidor limita los inicios de sesión (5 por minuto): si regula, se espera.
  Future<String> _entrarSinPrisa() async {
    for (var intento = 0; intento < 3; intento++) {
      try {
        return await cuentas.entrar(usuario: usuario, contrasena: contrasenaDePrueba);
      } on ErrorDeCuenta catch (error) {
        if (!error.toString().contains('Demasiados intentos') || intento == 2) rethrow;
        await Future<void>.delayed(const Duration(seconds: 61));
      }
    }
    throw StateError('inalcanzable');
  }

  Future<void> entrar() async {
    try {
      token = await _entrarSinPrisa();
    } on ErrorDeCuenta {
      await cuentas.crearCuenta(
        usuario: usuario,
        contrasena: contrasenaDePrueba,
        repetida: contrasenaDePrueba,
      );
      token = await _entrarSinPrisa();
    }
    salas = ClienteSalasHttp(cuentas, <T>(pedido) => pedido(token));
    clasificacion = ClienteClasificacionHttp(cuentas, <T>(pedido) => pedido(token));
    cola = ClienteColaHttp(cuentas, <T>(pedido) => pedido(token));
    amigos = ClienteAmigosHttp(cuentas, <T>(pedido) => pedido(token));
  }

  Future<void> salir() async {
    if (_token != null) await cuentas.salir(token);
  }

  /// Reparte mis números iniciales: se prueban repartos al azar hasta que el servidor
  /// acepta uno (cada mapa tiene sus reglas).
  Future<VistaDeSala> repartir(VistaDeSala sala, Random azar) async {
    for (var intento = 0; intento < 500; intento++) {
      final numeros = [1, 2, 3, 4, 5, 6]..shuffle(azar);
      final valores = {
        for (final (i, casilla) in sala.yo.iniciales.indexed) casilla: numeros[i],
      };
      try {
        return await salas.preparar(sala.codigo, valores);
      } on ErrorDeSala catch (error) {
        if (error.codigo != 'preparacion_invalida') rethrow;
      }
    }
    fail('El servidor no aceptó ningún reparto para $usuario');
  }

  /// Hace lo que me toca en la ronda: anotar en la primera casilla legal, o pasar.
  Future<VistaDeSala> jugarLaRonda(VistaDeSala sala) async {
    if (!sala.yo.activo || sala.yo.accion != 'pendiente') return sala;
    try {
      if (sala.yo.puedeJugar) {
        final jugada = sala.yo.jugadas.firstWhere((j) => j.casillas.isNotEmpty);
        return await salas.jugar(
          sala.codigo,
          ronda: sala.ronda,
          dadoAncla: jugada.ancla,
          casilla: jugada.casillas.first,
        );
      }
      return await salas.pasar(sala.codigo, ronda: sala.ronda);
    } on ErrorDeSala catch (error) {
      // La ronda cambió justo en medio: no pasa nada, se vuelve a preguntar.
      if (error.codigo == 'ronda_incorrecta' || error.codigo == 'ya_jugaste') return sala;
      rethrow;
    }
  }
}

late Jugador ana, beto, carla, dario, elena, fabio;

/// Juega hasta que la partida termina, con cada jugador de [activos] haciendo lo suyo.
///
/// [silencios] dice quién se queda sin hablar con el servidor, como si se le fuera la
/// señal: de qué segundo a qué segundo (contados desde que empieza esta función); sin
/// segundo final, para siempre.
Future<VistaDeSala> jugarHastaElFinal(
  String codigo,
  List<Jugador> activos, {
  Future<void> Function(int ronda)? alEmpezarRonda,
  Map<Jugador, (int desde, int? hasta)> silencios = const {},
}) async {
  var ronda = 0;
  final reloj = Stopwatch()..start();
  final limite = DateTime.now().add(const Duration(minutes: 3));
  while (DateTime.now().isBefore(limite)) {
    VistaDeSala? ultima;
    for (final jugador in List.of(activos)) {
      final silencio = silencios[jugador];
      final segundos = reloj.elapsed.inSeconds;
      final callado = silencio != null &&
          segundos >= silencio.$1 &&
          (silencio.$2 == null || segundos < silencio.$2!);
      if (callado) continue;
      var sala = (await jugador.salas.estado(codigo))!;
      if (sala.estado == EstadoDeSala.terminada) return sala;
      if (sala.ronda != ronda) {
        ronda = sala.ronda;
        await alEmpezarRonda?.call(ronda);
      }
      sala = await jugador.jugarLaRonda(sala);
      ultima = sala;
    }
    if (ultima?.estado == EstadoDeSala.terminada) return ultima!;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  fail('La partida $codigo no terminó en 3 minutos');
}

/// Una sala con [jugadores] ya en la partida, con todos repartidos.
Future<String> empezarPartida(List<Jugador> jugadores, int nivel, Random azar) async {
  final anfitrion = jugadores.first;
  final codigo = (await anfitrion.salas.crear()).codigo;
  for (final otro in jugadores.skip(1)) {
    await otro.salas.unirse(codigo);
  }
  await anfitrion.salas.elegirMapa(codigo, nivel);
  var sala = await anfitrion.salas.empezar(codigo);
  expect(sala.estado, EstadoDeSala.preparando);
  for (final jugador in jugadores) {
    sala = (await jugador.salas.estado(codigo))!;
    await jugador.repartir(sala, azar);
  }
  sala = (await anfitrion.salas.estado(codigo))!;
  expect(sala.estado, EstadoDeSala.jugando);
  return codigo;
}

/// Una partida que arma la cola con [jugadores] (4: la cola los junta de una vez si su MMR
/// es parecido; si no, espera a que la ventana crezca), todos repartidos y en juego.
Future<String> partidaDeLaCola(List<Jugador> jugadores, Random azar) async {
  for (final jugador in jugadores) {
    await jugador.cola.buscar();
  }
  final limite = DateTime.now().add(const Duration(minutes: 3));
  while (true) {
    final estados = [for (final j in jugadores) await j.cola.estado()];
    if (estados.every((e) => e is ColaPropuesta)) break;
    if (DateTime.now().isAfter(limite)) fail('La cola no armó la partida: $estados');
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  for (final jugador in jugadores) {
    await jugador.cola.aceptar();
  }
  final lista = await jugadores.first.cola.estado();
  expect(lista, isA<ColaLista>(), reason: 'todos aceptaron: la sala está lista');
  final codigo = (lista as ColaLista).codigo;
  for (final jugador in jugadores) {
    expect((await jugador.cola.estado()), isA<ColaLista>());
    final sala = (await jugador.salas.estado(codigo))!;
    expect(sala.estado, EstadoDeSala.preparando, reason: 'la sala de la cola ya está en el reparto');
    await jugador.repartir(sala, azar);
  }
  expect((await jugadores.first.salas.estado(codigo))!.estado, EstadoDeSala.jugando);
  return codigo;
}

Future<ErrorDeSala> errorDe(Future<Object?> pedido) async {
  try {
    await pedido;
  } on ErrorDeSala catch (error) {
    return error;
  }
  fail('El servidor no rechazó el pedido');
}

Future<ErrorDeClasificacion> errorDeClasificacion(Future<Object?> pedido) async {
  try {
    await pedido;
  } on ErrorDeClasificacion catch (error) {
    return error;
  }
  fail('El servidor no rechazó el pedido');
}

void main() {
  setUpAll(() async {
    if (!_conServidor) return;
    final ca = File('assets/certificados/brilliant_ca.pem').readAsBytesSync();
    Jugador nuevo(String usuario) => Jugador(usuario, ClienteCuentas(clienteQueSoloConfiaEn(ca), _servidor));
    ana = nuevo('prueba_sala_ana');
    beto = nuevo('prueba_sala_beto');
    carla = nuevo('prueba_sala_carla');
    dario = nuevo('prueba_sala_dario');
    elena = nuevo('prueba_sala_elena');
    fabio = nuevo('prueba_sala_fabio');
    for (final jugador in [ana, beto, carla, dario, elena, fabio]) {
      await jugador.entrar();
    }
  });

  tearDownAll(() async {
    if (!_conServidor) return;
    for (final jugador in [ana, beto, carla, dario, elena, fabio]) {
      await jugador.salir();
    }
  });

  for (final nivel in [1, 2, 3, 4]) {
    test(
      'Una partida entera de 2 jugadores en el mapa $nivel termina bien, y se puede jugar otra '
      'enseguida con las mismas sesiones',
      () async {
        final azar = Random(nivel);
        for (var partida = 1; partida <= 2; partida++) {
          final codigo = await empezarPartida([ana, beto], nivel, azar);

          final fin = await jugarHastaElFinal(codigo, [ana, beto]);

          expect(fin.resultado, isNotNull, reason: 'partida $partida');
          expect(fin.resultado!.ranking.map((f) => f.usuario), unorderedEquals([ana.usuario, beto.usuario]));
          expect(fin.resultado!.ganadores, isNotEmpty);
          // Con 2 jugadores se gana llegando a 26 puntos.
          expect(fin.meta, 26);
          expect(fin.resultado!.motivo, isIn(['meta_alcanzada', 'tablero_lleno', 'sin_jugadas']));
          if (fin.resultado!.motivo == 'meta_alcanzada') {
            for (final fila in fin.resultado!.ranking) {
              if (fin.resultado!.ganadores.contains(fila.usuario)) {
                expect(fila.puntos, greaterThanOrEqualTo(26));
              }
            }
          }
          for (final fila in fin.resultado!.ranking) {
            expect(fila.puntos, greaterThanOrEqualTo(0));
          }
          // Al terminar, en la vista de ana se ven todas las casillas de beto (las mismas
          // de su tablero), con sus números (desde el 2026-11-21).
          final deAna = (await ana.salas.estado(codigo))!;
          final deBeto = (await beto.salas.estado(codigo))!;
          final betoParaAna = deAna.jugadores.firstWhere((j) => j.usuario == beto.usuario);
          expect(betoParaAna.ocupadas.toSet(), deBeto.yo.tablero.keys.toSet());
          expect(betoParaAna.numeros, deBeto.yo.tablero);
          // Al terminar ya se puede crear otra sala sin salir de la anterior.
          final otra = await ana.salas.crear();
          await ana.salas.rendirse(otra.codigo);
        }
      },
      timeout: const Timeout(Duration(minutes: 8)),
      skip: _conServidor ? false : _sinServidor,
    );
  }

  test(
    'Una partida que arma la cola se guarda: cada uno ve cómo le fue, los perfiles tienen la '
    'partida y siguen en sus partidas de clasificación',
    () async {
      final cuatro = [ana, beto, carla, dario];
      final codigo = await partidaDeLaCola(cuatro, Random(77));
      final final_ = await jugarHastaElFinal(codigo, cuatro);
      expect(final_.estado, EstadoDeSala.terminada);

      final deAna = await ana.clasificacion.partida(codigo);
      final deBeto = await beto.clasificacion.partida(codigo);
      expect(deAna.codigo, codigo);
      expect(deAna.jugadores, 4);
      expect(deAna.anulada, isFalse);
      expect([deAna.puesto, deBeto.puesto], everyElement(inInclusiveRange(1, 4)));
      // Las primeras 5 partidas de una cuenta no tienen cambio de LP (y si ya estaba clasificada, sí).
      final perfil = await ana.clasificacion.perfil(ana.usuario);
      expect(perfil.usuario, ana.usuario);
      expect(perfil.partidasRecientes.map((p) => p.codigo), contains(codigo));
      expect(perfil.estadisticas.partidas, greaterThanOrEqualTo(1));
      expect(perfil.temporada, isNotNull, reason: 'el servidor tiene temporadas');
      // Cualquiera puede ver el perfil de otro.
      final deBetoVistoPorAna = await ana.clasificacion.perfil(beto.usuario);
      expect(deBetoVistoPorAna.usuario, beto.usuario);
      final tabla = await ana.clasificacion.tabla();
      expect(tabla.enClasificacion + tabla.jugadores.length, greaterThanOrEqualTo(4));
      expect(tabla.clasificandose.map((c) => c.usuario).followedBy(tabla.jugadores.map((f) => f.usuario)), contains(ana.usuario));
      await expectLater(
        ana.clasificacion.perfil('nadie_con_este_nombre'),
        throwsA(isA<ErrorDeClasificacion>().having((e) => e.codigo, 'codigo', 'jugador_no_encontrado')),
      );
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Una sala con código es amistosa: se juega igual, pero no queda registrada para el rango',
    () async {
      final codigo = await empezarPartida([ana, beto], 2, Random(5));
      await jugarHastaElFinal(codigo, [ana, beto]);

      await expectLater(
        ana.clasificacion.partida(codigo),
        throwsA(isA<ErrorDeClasificacion>().having((e) => e.codigo, 'codigo', 'partida_no_encontrada')),
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Dos cuentas se hacen amigas, una invita a su sala y la otra la ve y entra',
    () async {
      // Por si quedaron amigas de una corrida anterior.
      for (final (a, b) in [(ana, beto), (beto, ana)]) {
        try {
          await a.amigos.quitar(b.usuario);
        } on ErrorDeAmigos {
          // No eran amigas.
        }
      }

      final pedida = await ana.amigos.solicitar(beto.usuario);
      expect(pedida.enviadas, contains(beto.usuario));
      expect((await beto.amigos.avisos()).solicitudes, 1);
      final aceptada = await beto.amigos.aceptar(ana.usuario);
      expect(aceptada.amigos.map((a) => a.usuario), contains(ana.usuario));
      expect((await beto.amigos.avisos()).solicitudes, 0);

      // Ya son amigas: pedir de nuevo y agregarse a una misma se rechazan.
      await expectLater(
        ana.amigos.solicitar(beto.usuario),
        throwsA(isA<ErrorDeAmigos>().having((e) => e.codigo, 'codigo', 'ya_son_amigos')),
      );
      await expectLater(
        ana.amigos.solicitar(ana.usuario),
        throwsA(isA<ErrorDeAmigos>().having((e) => e.codigo, 'codigo', 'a_ti_mismo')),
      );

      // Ana crea una sala con código y lo invita.
      final sala = await ana.salas.crear();
      await ana.amigos.invitar(beto.usuario, sala.codigo);
      final avisos = await beto.amigos.avisos();
      expect(avisos.invitaciones.map((i) => (i.de, i.codigo)), [(ana.usuario, sala.codigo)]);

      // Una invitación a una sala en la que no se está se rechaza.
      await expectLater(
        ana.amigos.invitar(beto.usuario, 'ZZZZZZ'),
        throwsA(isA<ErrorDeAmigos>().having((e) => e.codigo, 'codigo', 'no_estas_en_esa_sala')),
      );

      // Beto entra con el código de la invitación y la invitación se borra al rechazarla.
      final dentro = await beto.salas.unirse(avisos.invitaciones.single.codigo);
      expect(dentro.jugadores.map((j) => j.usuario), containsAll([ana.usuario, beto.usuario]));
      await beto.amigos.rechazarInvitacion(ana.usuario);
      expect((await beto.amigos.avisos()).invitaciones, isEmpty);

      // Ana ve a Beto en una sala.
      final lista = await ana.amigos.lista();
      expect(lista.amigos.singleWhere((a) => a.usuario == beto.usuario).estado, EstadoDeAmigo.enSala);

      await beto.salas.rendirse(sala.codigo);
      await ana.salas.rendirse(sala.codigo);
      await ana.amigos.quitar(beto.usuario);
      expect((await beto.amigos.lista()).amigos, isEmpty);
    },
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'La clasificación nueva: la tabla por páginas, mi puesto, las temporadas y buscar (sin cerrar ninguna temporada)',
    () async {
      // Nunca se cierra una temporada contra este servidor: es el que se usa de verdad.
      final yo = await ana.clasificacion.yo();
      expect(yo.usuario, ana.usuario);
      expect(yo.temporada, isNotNull);
      expect(yo.puesto, isNull, reason: 'una cuenta de prueba sin las 5 partidas de clasificación no tiene puesto');

      final tabla = await ana.clasificacion.tabla(desde: 0, cuantos: 5, conClasificandose: true);
      expect(tabla.jugadores.length, lessThanOrEqualTo(5));
      expect(tabla.total, greaterThanOrEqualTo(tabla.jugadores.length));
      expect(tabla.ligas, isNotEmpty, reason: 'el servidor dice cuántos hay en cada liga');
      expect(tabla.yo, isNotNull);
      expect(tabla.temporada?.numero, yo.temporada?.numero);

      final buscada = await ana.clasificacion.tabla(cuantos: 20, buscar: ana.usuario.substring(0, 6));
      expect(buscada.jugadores.length + buscada.clasificandose.length, lessThanOrEqualTo(40));

      final temporadas = await ana.clasificacion.temporadas();
      expect(temporadas.actual?.numero, yo.temporada?.numero);
      final perfil = await ana.clasificacion.perfil(ana.usuario);
      final pagina = await ana.clasificacion.partidasDe(ana.usuario, desde: 0, cuantos: 5);
      expect(pagina.total, greaterThanOrEqualTo(perfil.partidasRecientes.length > 5 ? 5 : perfil.partidasRecientes.length));
      final error = await errorDeClasificacion(ana.clasificacion.tablaDeTemporada(yo.temporada!.numero));
      expect(error.codigo, 'temporada_en_curso');
    },
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Buscar partida y cancelar: se entra a la cola y se sale, y no se puede crear una sala buscando',
    () async {
      expect(await ana.cola.buscar(), isA<ColaBuscando>());
      expect(await ana.cola.estado(), isA<ColaBuscando>());
      final error = await errorDe(ana.salas.crear());
      expect(error.codigo, 'ya_estas_en_la_cola');

      expect(await ana.cola.salir(), isA<ColaFuera>());
      final sala = await ana.salas.crear();
      await ana.salas.rendirse(sala.codigo);
    },
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Con 3 jugadores, uno se rinde a mitad de la partida: la partida sigue y él no gana',
    () async {
      final codigo = await empezarPartida([ana, beto, carla], 2, Random(5));

      final activos = [ana, beto, carla];
      final fin = await jugarHastaElFinal(
        codigo,
        activos,
        alEmpezarRonda: (ronda) async {
          if (ronda == 3 && activos.remove(carla)) await carla.salas.rendirse(codigo);
        },
      );

      final carlaFila = fin.resultado!.ranking.firstWhere((f) => f.usuario == carla.usuario);
      expect(carlaFila.estado, 'se_rindio');
      expect(fin.resultado!.ganadores, isNot(contains(carla.usuario)));
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Si un jugador deja de preguntar 10 segundos queda fuera, y con 2 jugadores gana el otro',
    () async {
      final codigo = await empezarPartida([ana, beto], 2, Random(6));

      // Beto desaparece (se le fue la señal). Ana sigue preguntando cada segundo.
      final limite = DateTime.now().add(const Duration(seconds: 40));
      VistaDeSala sala = (await ana.salas.estado(codigo))!;
      while (sala.estado != EstadoDeSala.terminada && DateTime.now().isBefore(limite)) {
        sala = await ana.jugarLaRonda(sala);
        await Future<void>.delayed(const Duration(seconds: 1));
        sala = (await ana.salas.estado(codigo)) ?? sala;
      }

      expect(sala.estado, EstadoDeSala.terminada);
      expect(sala.resultado!.ganadores, [ana.usuario]);
      expect(
        sala.resultado!.ranking.firstWhere((f) => f.usuario == beto.usuario).estado,
        'desconectado',
      );
      // Beto vuelve a preguntar y se entera, sin errores.
      final vistaDeBeto = await beto.salas.estado(codigo);
      expect(vistaDeBeto?.estado ?? EstadoDeSala.terminada, EstadoDeSala.terminada);
    },
    timeout: const Timeout(Duration(minutes: 2)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Si el anfitrión se va del lobby, la sala se cierra para todos; y los errores de salas',
    () async {
      final codigo = (await ana.salas.crear()).codigo;
      await beto.salas.unirse(codigo);

      // Una persona no puede estar en dos salas, ni unirse dos veces.
      expect((await errorDe(ana.salas.crear())).estadoHttp, 409);
      expect((await errorDe(beto.salas.unirse(codigo))).estadoHttp, 409);
      // Un código que no existe, o mal escrito.
      expect((await errorDe(carla.salas.unirse('ZZZZZZ'))).estadoHttp, 404);
      expect((await errorDe(carla.salas.unirse('  '))).estadoHttp, anyOf(404, 400));
      // Quien no es el anfitrión no empieza, y con uno solo tampoco.
      expect((await errorDe(beto.salas.empezar(codigo))).estadoHttp, 403);
      // Quien no está en la sala no la ve.
      expect((await errorDe(carla.salas.estado(codigo))).estadoHttp, 403);

      // El anfitrión que cierra el lobby no recibe sala (el servidor contesta 204): no hubo
      // partida. Los demás ven la sala cerrada, sin un "ganan los demás" de mentira.
      final cerrada = await ana.salas.rendirse(codigo);
      expect(cerrada, isNull);
      final vistaDeBeto = await beto.salas.estado(codigo);
      if (vistaDeBeto != null) {
        expect(vistaDeBeto.estado, EstadoDeSala.terminada);
        expect(vistaDeBeto.resultado?.motivo, 'sala_cerrada');
        expect(vistaDeBeto.resultado?.ganadores, isEmpty);
      }
    },
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Una sala que ya empezó no deja entrar a nadie más, y jugar fuera de turno o con una casilla '
    'inventada se rechaza sin romper la partida',
    () async {
      final codigo = await empezarPartida([ana, beto], 2, Random(8));

      expect((await errorDe(carla.salas.unirse(codigo))).estadoHttp, 409);

      final sala = (await ana.salas.estado(codigo))!;
      // Una casilla que no existe, otra ronda y un dado que no es.
      await errorDe(ana.salas.jugar(codigo, ronda: sala.ronda, dadoAncla: 1, casilla: 'Z9'));
      expect(
        (await errorDe(ana.salas.jugar(codigo, ronda: sala.ronda + 5, dadoAncla: 1, casilla: 'A1'))).codigo,
        'ronda_incorrecta',
      );
      await errorDe(ana.salas.jugar(codigo, ronda: sala.ronda, dadoAncla: 99, casilla: 'A1'));

      // La partida sigue sana: se juega hasta el final.
      final fin = await jugarHastaElFinal(codigo, [ana, beto]);
      expect(fin.estado, EstadoDeSala.terminada);
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Una partida de 6 jugadores, la sala llena, se juega entera y el ranking sale ordenado',
    () async {
      final todos = [ana, beto, carla, dario, elena, fabio];
      final codigo = await empezarPartida(todos, 3, Random(11));

      final fin = await jugarHastaElFinal(codigo, todos);

      expect(fin.resultado!.ranking, hasLength(6));
      expect(fin.resultado!.ganadores, isNotEmpty);
      expect(fin.meta, 20); // con 6 jugadores
      // Los puntos salen en orden de mayor a menor.
      final puntos = [for (final f in fin.resultado!.ranking) f.puntos];
      expect(puntos, orderedEquals([...puntos]..sort((a, b) => b.compareTo(a))));
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Dos partidas a la vez, de jugadores distintos, no se mezclan',
    () async {
      final codigoA = await empezarPartida([ana, beto], 1, Random(21));
      final codigoB = await empezarPartida([carla, dario, elena], 4, Random(22));
      expect(codigoA, isNot(codigoB));

      final fines = await Future.wait([
        jugarHastaElFinal(codigoA, [ana, beto]),
        jugarHastaElFinal(codigoB, [carla, dario, elena]),
      ]);

      expect(
        fines[0].resultado!.ranking.map((f) => f.usuario),
        unorderedEquals([ana.usuario, beto.usuario]),
      );
      expect(
        fines[1].resultado!.ranking.map((f) => f.usuario),
        unorderedEquals([carla.usuario, dario.usuario, elena.usuario]),
      );
      // Una persona de la partida A no ve la sala B.
      expect((await errorDe(ana.salas.estado(codigoB))).estadoHttp, 403);
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Si el anfitrión se desconecta a media partida de 3, la partida termina y ganan los demás',
    () async {
      final codigo = await empezarPartida([ana, beto, carla], 2, Random(31));

      final fin = await jugarHastaElFinal(
        codigo,
        [ana, beto, carla],
        silencios: {ana: (1, null)},
      );

      expect(fin.resultado!.ganadores, unorderedEquals([beto.usuario, carla.usuario]));
      final filaAna = fin.resultado!.ranking.firstWhere((f) => f.usuario == ana.usuario);
      expect(filaAna.estado, 'desconectado');
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Si dos de cuatro se desconectan a la vez, los otros dos terminan la partida y los que se '
    'fueron no ganan',
    () async {
      final codigo = await empezarPartida([ana, beto, carla, dario], 2, Random(41));

      final fin = await jugarHastaElFinal(
        codigo,
        [ana, beto, carla, dario],
        silencios: {carla: (1, null), dario: (1, null)},
      );

      expect(fin.resultado!.ganadores, isNot(contains(carla.usuario)));
      expect(fin.resultado!.ganadores, isNot(contains(dario.usuario)));
      for (final usuario in [carla.usuario, dario.usuario]) {
        expect(
          fin.resultado!.ranking.firstWhere((f) => f.usuario == usuario).estado,
          'desconectado',
        );
      }
      for (final usuario in [ana.usuario, beto.usuario]) {
        expect(fin.resultado!.ranking.firstWhere((f) => f.usuario == usuario).estado, 'activo');
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Un corte breve (6 segundos sin preguntar) no saca a nadie de la partida',
    () async {
      final codigo = await empezarPartida([ana, beto], 2, Random(51));

      final fin = await jugarHastaElFinal(
        codigo,
        [ana, beto],
        silencios: {beto: (1, 7)},
      );

      for (final fila in fin.resultado!.ranking) {
        expect(fila.estado, 'activo', reason: '${fila.usuario} no debía quedar fuera');
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: _conServidor ? false : _sinServidor,
  );

  test(
    'Quien se desconectó vuelve a preguntar: ve que quedó fuera, y después puede crear otra sala',
    () async {
      final codigo = await empezarPartida([ana, beto], 2, Random(61));
      await jugarHastaElFinal(codigo, [ana, beto], silencios: {beto: (1, null)});

      final vista = await beto.salas.estado(codigo);

      expect(vista?.estado ?? EstadoDeSala.terminada, EstadoDeSala.terminada);
      final nueva = await beto.salas.crear();
      expect(nueva.estado, EstadoDeSala.esperando);
      await beto.salas.rendirse(nueva.codigo);
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: _conServidor ? false : _sinServidor,
  );
}
