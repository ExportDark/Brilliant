import 'dart:convert';

import 'package:brilliant/clasificacion/cliente_clasificacion.dart';
import 'package:brilliant/clasificacion/ligas.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../multijugador/ayudantes_salas.dart';
import 'ayudantes_clasificacion.dart';

/// Un cliente que contesta [estado] y [cuerpo] a todo, y anota los pedidos.
(ClienteClasificacionHttp, List<http.Request>) _con(int estado, Object? cuerpo, {String? crudo}) {
  final pedidos = <http.Request>[];
  final cliente = MockClient((pedido) async {
    pedidos.add(pedido);
    return http.Response(crudo ?? jsonEncode(cuerpo), estado, headers: {'content-type': 'application/json; charset=utf-8'});
  });
  final cuentas = ClienteCuentas(cliente, Uri.parse('https://servidor.test:8443/'));
  return (ClienteClasificacionHttp(cuentas, conTokenDePrueba), pedidos);
}

void main() {
  test('La tabla se lee, con el rango de cada uno y cuántos siguen en clasificación', () async {
    final (cliente, pedidos) = _con(
      200,
      tablaJson([
        filaJson(1, 'ana', rangoJson('retador', null, 340), partidas: 20, victorias: 15),
        filaJson(2, 'beto', rangoJson('oro', 2, 45)),
      ], enClasificacion: 3),
    );

    final tabla = await cliente.tabla();

    expect(pedidos.single.url.path, '/clasificacion/');
    expect(pedidos.single.headers['Authorization'], 'Token token-de-prueba');
    expect(tabla.enClasificacion, 3);
    expect(tabla.jugadores.map((f) => f.usuario), ['ana', 'beto']);
    expect(tabla.jugadores[0].rango.liga, Liga.retador);
    expect(tabla.jugadores[0].rango.nombre, 'Retador');
    expect(tabla.jugadores[0].estadisticas.porcentajeDeVictorias, 75);
    expect(tabla.jugadores[1].rango.nombre, 'Oro II');
    expect(tabla.jugadores[1].rango.detalle, 'Oro II · 45 LP');
  });

  test('El perfil trae el rango, la mejor liga y las últimas partidas, con el nombre en la '
      'ruta bien escrito', () async {
    final (cliente, pedidos) = _con(
      200,
      perfilJson(
        'ana lía',
        rangoJson('plata', 3, 10),
        mejorLiga: 'Oro V',
        recientes: [
          partidaJson(
            codigo: 'AAAAAA',
            cambio: 18,
            antes: rangoJson('plata', 3, 82),
            despues: rangoJson('plata', 2, 0),
          ),
          partidaJson(codigo: 'BBBBBB', puesto: 3),
        ],
      ),
    );

    final perfil = await cliente.perfil('ana lía');

    expect(pedidos.single.url.path, contains('/clasificacion/jugadores/'));
    expect(Uri.decodeComponent(pedidos.single.url.path), '/clasificacion/jugadores/ana lía/');
    expect(perfil.mejorLiga, 'Oro V');
    expect(perfil.partidasRecientes, hasLength(2));
    final primera = perfil.partidasRecientes.first;
    expect(primera.cambio, 18);
    expect(primera.subio, isTrue);
    expect(primera.bajo, isFalse);
    expect(perfil.partidasRecientes[1].cambio, isNull);
  });

  test('Una partida de clasificación no tiene rango ni cambio, y la quinta dice que '
      'terminó la clasificación', () async {
    final primera = PartidaDeJugador.desdeJson(partidaJson());
    final quinta = PartidaDeJugador.desdeJson(partidaJson(despues: rangoJson('plata', 5, 0)));

    expect((primera.cambio, primera.rangoAntes, primera.rangoDespues), (null, null, null));
    expect(primera.terminoLaClasificacion, isFalse);
    expect(quinta.terminoLaClasificacion, isTrue);
    expect(quinta.subio, isFalse);
  });

  test('Bajar de división se nota, y subir de liga también', () {
    final baja = PartidaDeJugador.desdeJson(
      partidaJson(cambio: -15, antes: rangoJson('oro', 5, 5), despues: rangoJson('plata', 1, 75)),
    );
    final subeDeLiga = PartidaDeJugador.desdeJson(
      partidaJson(cambio: 20, antes: rangoJson('diamante', 1, 95), despues: rangoJson('maestro', null, 15)),
    );

    expect(baja.bajo, isTrue);
    expect(baja.subio, isFalse);
    expect(subeDeLiga.subio, isTrue);
  });

  test('Quien todavía se clasifica no tiene liga: dice cuántas partidas lleva', () {
    final rango = RangoDeJugador.desdeJson(rangoEnClasificacionJson(3));

    expect(rango.clasificado, isFalse);
    expect(rango.liga, isNull);
    expect(rango.nombre, 'En clasificación');
    expect(rango.detalle, '3 de 5 partidas de clasificación');
  });

  test('La partida por código se pide con el código escrito en la ruta', () async {
    final (cliente, pedidos) = _con(200, partidaJson(codigo: 'K7M4QX', cambio: -9));

    final partida = await cliente.partida('K7M4QX');

    expect(pedidos.single.url.path, '/clasificacion/partidas/K7M4QX/');
    expect(partida.cambio, -9);
    expect(partida.terminada, DateTime.utc(2026, 11, 21, 15, 30));
  });

  test('Un rechazo del servidor sale con su código; uno que no trae código no muestra el '
      'mensaje de otra parte', () async {
    final (rechaza, _) = _con(404, {'codigo': 'jugador_no_encontrado', 'detail': 'No hay ningún jugador con ese nombre.'});
    final (ajeno, _) = _con(404, {'detail': 'Not found.'});

    await expectLater(
      rechaza.perfil('nadie'),
      throwsA(isA<ErrorDeClasificacion>()
          .having((e) => e.codigo, 'codigo', 'jugador_no_encontrado')
          .having((e) => e.mensaje, 'mensaje', 'No hay ningún jugador con ese nombre.')),
    );
    await expectLater(
      ajeno.perfil('nadie'),
      throwsA(isA<ErrorDeClasificacion>()
          .having((e) => e.codigo, 'codigo', 'desconocido')
          .having((e) => e.mensaje, 'mensaje', isNot(contains('Not found')))),
    );
  });

  test('Un error del servidor (500) se avisa como tal, y una sesión vencida (401) lo dice', () async {
    final (roto, _) = _con(500, {'detail': 'boom'});
    final (vencida, _) = _con(401, {'detail': 'Token inválido.'});

    await expectLater(
      roto.tabla(),
      throwsA(isA<ErrorDeClasificacion>().having((e) => e.codigo, 'codigo', 'error_del_servidor')),
    );
    await expectLater(vencida.tabla(), throwsA(isA<SesionVencida>()));
  });

  test('Una respuesta con otra forma es una respuesta rara, y no rompe', () async {
    final (otraForma, _) = _con(200, {'jugadores': 'no es una lista', 'en_clasificacion': 0});
    final (html, _) = _con(200, null, crudo: '<html>Mantenimiento</html>');
    final (ligaNueva, _) = _con(
      200,
      tablaJson([filaJson(1, 'ana', rangoJson('gran_maestro', null, 10))]),
    );

    for (final cliente in [otraForma, html, ligaNueva]) {
      await expectLater(cliente.tabla(), throwsA(isA<RespuestaRara>()));
    }
  });

  test('Sin conexión, el pedido falla con SinConexion', () async {
    final cuentas = ClienteCuentas(
      MockClient((_) async => throw http.ClientException('sin red')),
      Uri.parse('https://servidor.test:8443/'),
    );
    final cliente = ClienteClasificacionHttp(cuentas, conTokenDePrueba);

    await expectLater(cliente.tabla(), throwsA(isA<SinConexion>()));
  });
}
