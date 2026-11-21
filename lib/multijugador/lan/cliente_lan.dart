import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../cuenta/buscador_de_servidores.dart';
import '../../cuenta/cliente_cuentas.dart';
import '../cliente_salas.dart';
import '../modelos.dart';
import 'buscador_de_salas_lan_web.dart' if (dart.library.io) 'buscador_de_salas_lan_io.dart'
    as plataforma;
import 'sala_lan.dart';

/// Una sala de la WiFi que se encontró: dónde está y lo que dice de sí misma.
class SalaEncontrada {
  final Uri direccion;
  final InfoDeSalaLan info;

  const SalaEncontrada(this.direccion, this.info);
}

/// Lo que devuelve unirse a una sala de la WiFi: el token de la sala y su código.
class UnionLan {
  final String token;
  final String codigo;

  const UnionLan(this.token, this.codigo);
}

/// El buscador de salas de la WiFi de esta plataforma: en Android, el anuncio mDNS y,
/// a la vez, probar el puerto de las salas en la red; en la web, ninguno.
BuscadorDeServidores crearBuscadorDeSalasLan() => plataforma.crearBuscadorDeSalasLan();

/// Lo que un invitado le pide a una sala de la WiFi, por HTTP. Sin TLS: por la WiFi solo
/// viajan nombres, jugadas y el token de esa sala, nunca contraseñas ni tokens de cuenta.
class ClienteLan {
  /// Cuánto se espera a que una sala diga qué es: si no contesta rápido, no se lista.
  static const esperaDeLaInfo = Duration(seconds: 2);

  final http.Client _http;

  ClienteLan([http.Client? cliente]) : _http = cliente ?? http.Client();

  /// Qué sala hay en [direccion], o `null` si no contesta o no es una sala de Brilliant.
  Future<InfoDeSalaLan?> info(Uri direccion) async {
    try {
      final respuesta = await _http
          .get(direccion.resolve('lan/'), headers: {'Accept': 'application/json'})
          .timeout(esperaDeLaInfo);
      if (respuesta.statusCode != 200) return null;
      return InfoDeSalaLan.desdeJson(
        jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }

  /// Las salas que encuentra [buscador], cada una con lo que dice de sí misma, por nombre.
  /// Lo que no contesta como una sala de Brilliant no aparece.
  Future<List<SalaEncontrada>> buscar(BuscadorDeServidores buscador) async {
    final direcciones = {for (final encontrado in await buscador.buscar()) encontrado.direccion};
    final infos = await Future.wait([for (final direccion in direcciones) info(direccion)]);
    return [
      for (final (i, direccion) in direcciones.indexed)
        if (infos[i] case final info?) SalaEncontrada(direccion, info),
    ]..sort((a, b) => a.info.nombre.compareTo(b.info.nombre));
  }

  /// Entra a la sala de [direccion] como [nombre]. Lanza [ErrorDeSala] si la sala lo
  /// rechaza (el nombre, sala llena, ya empezó) y [SinConexion] si no contesta.
  Future<UnionLan> unirse(Uri direccion, String nombre) async {
    final http.Response respuesta;
    try {
      respuesta = await _http
          .post(
            direccion.resolve('lan/unirse/'),
            headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({'nombre': nombre}),
          )
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const SinConexion(agotada: true);
    } on Exception {
      throw const SinConexion();
    }
    final Map<String, dynamic> datos;
    try {
      datos = jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
      if (respuesta.statusCode == 200) {
        return UnionLan(datos['token'] as String, datos['codigo'] as String);
      }
    } on Object {
      throw _respuestaRara(respuesta.statusCode);
    }
    final codigo = datos['codigo'];
    if (codigo is! String || datos['detail'] is! String) throw _respuestaRara(respuesta.statusCode);
    throw ErrorDeSala(
      codigo: codigo,
      mensaje: datos['detail'] as String,
      estadoHttp: respuesta.statusCode,
    );
  }

  /// El cliente de salas para jugar en la sala de [direccion] con [token]: el de siempre
  /// (las rutas y el JSON son los del servidor de la PC), sobre HTTP.
  ClienteSalas salas(Uri direccion, String token) {
    Future<T> conElToken<T>(Future<T> Function(String token) pedido) => pedido(token);
    return ClienteSalasHttp(ClienteCuentas(_http, direccion), conElToken);
  }

  static ErrorDeSala _respuestaRara(int estado) => ErrorDeSala(
        codigo: 'respuesta_rara',
        mensaje: 'Esa sala es de otra versión de la app.',
        estadoHttp: estado,
      );
}
