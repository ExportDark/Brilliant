import 'dart:convert';

import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/multijugador/cliente_cola.dart';
import 'package:brilliant/multijugador/cola.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'ayudantes_cola.dart';
import 'ayudantes_salas.dart';

/// Un cliente que contesta [estado] y [cuerpo] a todo, y anota los pedidos.
(ClienteColaHttp, List<http.Request>) _con(int estado, Object? cuerpo, {String? crudo}) {
  final pedidos = <http.Request>[];
  final cliente = MockClient((pedido) async {
    pedidos.add(pedido);
    return http.Response(
      crudo ?? jsonEncode(cuerpo),
      estado,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  final cuentas = ClienteCuentas(cliente, Uri.parse('https://servidor.test:8443/'));
  return (ClienteColaHttp(cuentas, conTokenDePrueba), pedidos);
}

void main() {
  test('Cada acción pide su ruta con el token y devuelve cómo va la búsqueda', () async {
    final (cliente, pedidos) = _con(200, colaJson('buscando', segundos: 7, buscando: 3));

    final estado = await cliente.buscar();
    await cliente.estado();
    await cliente.aceptar();
    await cliente.rechazar();
    await cliente.salir();

    expect(pedidos.map((p) => '${p.method} ${p.url.path}'), [
      'POST /cola/',
      'GET /cola/',
      'POST /cola/aceptar/',
      'POST /cola/rechazar/',
      'POST /cola/salir/',
    ]);
    expect(pedidos.first.headers['Authorization'], 'Token token-de-prueba');
    expect(estado, isA<ColaBuscando>());
    expect((estado as ColaBuscando).segundos, 7);
    expect(estado.buscando, 3);
  });

  test('Se leen los cuatro estados: fuera con su motivo, buscando con su aviso, propuesta y lista', () async {
    final casos = <Map<String, dynamic>, void Function(EstadoDeCola)>{
      colaJson('fuera', motivo: 'no_aceptaste'): (e) =>
          expect((e as ColaFuera).motivo, MotivoDeSalida.noAceptaste),
      colaJson('fuera', motivo: 'rechazaste'): (e) =>
          expect((e as ColaFuera).motivo, MotivoDeSalida.rechazaste),
      colaJson('fuera'): (e) => expect((e as ColaFuera).motivo, isNull),
      colaJson('buscando', segundos: 3, aviso: 'alguien_no_acepto'): (e) =>
          expect((e as ColaBuscando).alguienNoAcepto, isTrue),
      colaJson('propuesta', jugadores: 4, aceptaron: 2, acepte: true, segundos: 9): (e) {
        final p = e as ColaPropuesta;
        expect((p.jugadores, p.aceptaron, p.acepte, p.segundos), (4, 2, true, 9));
      },
      colaJson('lista', codigo: 'K7M4QX'): (e) => expect((e as ColaLista).codigo, 'K7M4QX'),
    };
    for (final MapEntry(key: json, value: comprobar) in casos.entries) {
      final (cliente, _) = _con(200, json);
      comprobar(await cliente.estado());
    }
  });

  test('Un rechazo del servidor trae su código y su mensaje', () async {
    final (cliente, _) = _con(409, {
      'codigo': 'ya_estas_en_una_sala',
      'detail': 'Todavía estás en una sala. Sal de ella para buscar partida.',
    });

    await expectLater(
      cliente.buscar(),
      throwsA(
        isA<ErrorDeCola>()
            .having((e) => e.codigo, 'codigo', 'ya_estas_en_una_sala')
            .having((e) => e.estadoHttp, 'estado', 409),
      ),
    );
  });

  test('Un 500 es un error del servidor, un 401 es sesión vencida y algo raro es "respuesta rara"', () async {
    await expectLater(
      _con(500, {'detail': 'x'}).$1.estado(),
      throwsA(isA<ErrorDeCola>().having((e) => e.codigo, 'codigo', 'error_del_servidor')),
    );
    await expectLater(_con(401, {'detail': 'x'}).$1.estado(), throwsA(isA<SesionVencida>()));
    await expectLater(_con(200, {'estado': 'otra cosa'}).$1.estado(), throwsA(isA<RespuestaRara>()));
    await expectLater(_con(200, {'estado': 'buscando'}).$1.estado(), throwsA(isA<RespuestaRara>()));
    await expectLater(_con(200, null, crudo: '<html>').$1.estado(), throwsA(isA<RespuestaRara>()));
  });

  test('Sin conexión es SinConexion', () async {
    final cuentas = ClienteCuentas(
      MockClient((_) async => throw http.ClientException('sin red')),
      Uri.parse('https://servidor.test:8443/'),
    );

    await expectLater(ClienteColaHttp(cuentas, conTokenDePrueba).buscar(), throwsA(isA<SinConexion>()));
  });
}
