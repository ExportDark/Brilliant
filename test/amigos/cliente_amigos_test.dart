import 'dart:convert';

import 'package:brilliant/amigos/cliente_amigos.dart';
import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../multijugador/ayudantes_salas.dart';
import 'ayudantes_amigos.dart';

/// Un cliente que contesta [estado] y [cuerpo] a todo, y anota los pedidos.
(ClienteAmigosHttp, List<http.Request>) _con(int estado, Object? cuerpo, {String? crudo}) {
  final pedidos = <http.Request>[];
  final cliente = MockClient((pedido) async {
    pedidos.add(pedido);
    return http.Response(
      crudo ?? (cuerpo == null ? '' : jsonEncode(cuerpo)),
      estado,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  final cuentas = ClienteCuentas(cliente, Uri.parse('https://servidor.test:8443/'));
  return (ClienteAmigosHttp(cuentas, conTokenDePrueba), pedidos);
}

void main() {
  test('La lista se lee: cada amigo con su estado y su rango, y las solicitudes', () async {
    final (cliente, pedidos) = _con(
      200,
      listaAmigosJson(
        amigos: [amigoJson('beto', estado: 'jugando'), amigoJson('carla', estado: 'desconectado')],
        recibidas: ['dani'],
        enviadas: ['eli'],
      ),
    );

    final lista = await cliente.lista();

    expect('${pedidos.single.method} ${pedidos.single.url.path}', 'GET /amigos/');
    expect(pedidos.single.headers['Authorization'], 'Token token-de-prueba');
    expect(lista.amigos.map((a) => (a.usuario, a.estado)), [
      ('beto', EstadoDeAmigo.jugando),
      ('carla', EstadoDeAmigo.desconectado),
    ]);
    expect(lista.amigos.first.rango.nombre, 'Oro II');
    expect(lista.recibidas, ['dani']);
    expect(lista.enviadas, ['eli']);
  });

  test('Cada acción pide su ruta, con el nombre bien escrito y su cuerpo', () async {
    final (cliente, pedidos) = _con(200, listaAmigosJson());

    await cliente.solicitar('beto');
    await cliente.aceptar('ana lía');
    await cliente.rechazar('carla');
    await cliente.quitar('dani');

    expect(pedidos.map((p) => '${p.method} ${p.url.path}'), [
      'POST /amigos/solicitudes/',
      'POST /amigos/solicitudes/ana%20l%C3%ADa/aceptar/',
      'POST /amigos/solicitudes/carla/rechazar/',
      'DELETE /amigos/quitar/dani/',
    ]);
    expect(jsonDecode(pedidos.first.body), {'usuario': 'beto'});
  });

  test('Invitar y rechazar una invitación: 204 sin cuerpo', () async {
    final (cliente, pedidos) = _con(204, null);

    await cliente.invitar('beto', 'K7M4QX');
    await cliente.rechazarInvitacion('carla');

    expect(pedidos.map((p) => '${p.method} ${p.url.path}'), [
      'POST /amigos/beto/invitar/',
      'DELETE /amigos/invitaciones/carla/',
    ]);
    expect(jsonDecode(pedidos.first.body), {'codigo': 'K7M4QX'});
  });

  test('Los avisos traen las invitaciones y cuántas solicitudes hay', () async {
    final (cliente, pedidos) = _con(
      200,
      avisosJson(invitaciones: [
        {'de': 'beto', 'codigo': 'K7M4QX'},
      ], solicitudes: 2),
    );

    final avisos = await cliente.avisos();

    expect(pedidos.single.url.path, '/amigos/avisos/');
    expect(avisos.invitaciones, [const InvitacionRecibida(de: 'beto', codigo: 'K7M4QX')]);
    expect(avisos.solicitudes, 2);
  });

  test('Un rechazo del servidor trae su código, su mensaje y su estado', () async {
    final (cliente, _) = _con(404, {'codigo': 'jugador_no_encontrado', 'detail': 'No hay nadie con ese nombre.'});

    await expectLater(
      cliente.solicitar('nadie'),
      throwsA(
        isA<ErrorDeAmigos>()
            .having((e) => e.codigo, 'codigo', 'jugador_no_encontrado')
            .having((e) => e.mensaje, 'mensaje', 'No hay nadie con ese nombre.')
            .having((e) => e.estadoHttp, 'estado', 404),
      ),
    );
  });

  test('Un 429 del límite por hora sin código es un error del servidor, no un texto en inglés', () async {
    final (cliente, _) = _con(429, {'detail': 'Request was throttled.'});

    await expectLater(
      cliente.solicitar('beto'),
      throwsA(isA<ErrorDeAmigos>().having((e) => e.mensaje, 'mensaje', 'El servidor tuvo un problema. Intenta de nuevo.')),
    );
  });

  test('Un 500 es error del servidor, un 401 sesión vencida y algo raro es "respuesta rara"', () async {
    await expectLater(
      _con(500, {'detail': 'x'}).$1.lista(),
      throwsA(isA<ErrorDeAmigos>().having((e) => e.codigo, 'codigo', 'error_del_servidor')),
    );
    await expectLater(_con(401, {'detail': 'x'}).$1.lista(), throwsA(isA<SesionVencida>()));
    await expectLater(_con(200, {'amigos': 3}).$1.lista(), throwsA(isA<RespuestaRara>()));
    await expectLater(
      _con(200, listaAmigosJson(amigos: [amigoJson('beto', estado: 'volando')])).$1.lista(),
      throwsA(isA<RespuestaRara>()),
    );
    await expectLater(_con(200, null, crudo: '<html>').$1.lista(), throwsA(isA<RespuestaRara>()));
  });

  test('Sin conexión es SinConexion', () async {
    final cuentas = ClienteCuentas(
      MockClient((_) async => throw http.ClientException('sin red')),
      Uri.parse('https://servidor.test:8443/'),
    );

    await expectLater(ClienteAmigosHttp(cuentas, conTokenDePrueba).lista(), throwsA(isA<SinConexion>()));
  });
}
