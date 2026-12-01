import 'dart:convert';

import 'package:brilliant/clasificacion/cliente_clasificacion.dart';
import 'package:brilliant/clasificacion/ligas.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/ui/pantallas/clasificacion/textos_clasificacion.dart';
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

  group('La tabla por páginas', () {
    test('sin parámetros se pide como siempre; con parámetros, van en la dirección', () async {
      final (sin, pedidosSin) = _con(200, tablaJson([]));
      final (con, pedidosCon) = _con(200, tablaJson([]));

      await sin.tabla();
      await con.tabla(desde: 20, cuantos: 10, liga: 'oro', buscar: 'ana lía', conClasificandose: true);

      expect(pedidosSin.single.url.toString(), endsWith('/clasificacion/'));
      expect(pedidosSin.single.url.query, isEmpty);
      final consulta = pedidosCon.single.url.queryParameters;
      expect(consulta, {
        'desde': '20',
        'cuantos': '10',
        'liga': 'oro',
        'buscar': 'ana lía',
        'con_clasificandose': '1',
      });
    });

    test('trae el total, cuántos hay por liga, mi puesto y el marco de cada uno', () async {
      final (cliente, _) = _con(
        200,
        tablaJson(
          [
            filaJson(1, 'ana', rangoJson('retador', null, 340), marco: 'platino'),
            filaJson(null, 'beto', rangoEnClasificacionJson(3)),
          ],
          enClasificacion: 1,
          temporada: 3,
          termina: '2027-01-31T23:59:59Z',
          total: 140,
          desde: 20,
          clasificados: 137,
          ligas: {'retador': 3, 'maestro': 1, 'oro': 20, 'liga_rara': 9},
          yo: yoDeLaTablaJson(154, 'carla', rangoJson('oro', 2, 45)),
          clasificandose: [clasificandoseJson('beto', 3, marco: 'oro')],
        ),
      );

      final tabla = await cliente.tabla(desde: 20, cuantos: 2);

      expect((tabla.total, tabla.desde, tabla.clasificados), (140, 20, 137));
      expect(tabla.ligas, {Liga.retador: 3, Liga.maestro: 1, Liga.oro: 20}, reason: 'una liga que no conoce se salta');
      expect(tabla.jugadores[0].marco, Liga.platino);
      expect(tabla.jugadores[1].puesto, isNull, reason: 'quien se clasifica no tiene puesto');
      expect(tabla.jugadores[1].rango.jugadasDeClasificacion, 3);
      expect(tabla.yo?.puesto, 154);
      expect(tabla.yo?.fila?.usuario, 'carla');
      expect(tabla.yo?.rango.nombre, 'Oro II');
      expect(tabla.clasificandose.single.marco, Liga.oro);
      expect(tabla.temporada?.termina, DateTime.utc(2027, 1, 31, 23, 59, 59));
    });

    test('un servidor de antes no manda nada de eso y la tabla se lee igual', () async {
      final (cliente, _) = _con(200, tablaJson([filaJson(1, 'ana', rangoJson('oro', 2, 45))], enClasificacion: 2));

      final tabla = await cliente.tabla();

      expect((tabla.total, tabla.clasificados, tabla.desde), (1, 1, 0));
      expect(tabla.ligas, isEmpty);
      expect(tabla.yo, isNull);
      expect(tabla.jugadores.single.marco, isNull);
      expect(tabla.temporada, isNull);
    });
  });

  group('Mi clasificación', () {
    test('trae mi puesto, el marco, las insignias y el resumen de fin de temporada', () async {
      final (cliente, pedidos) = _con(
        200,
        yoJson(
          'ana',
          rangoJson('oro', 3, 40),
          puesto: 17,
          clasificados: 140,
          marco: 'platino',
          insignias: [
            {'temporada': 1, 'liga': 'platino'},
            {'temporada': 0, 'liga': 'liga_rara'},
          ],
          resumen: resumenJson(2, rangoJson('oro', 2, 45)),
        ),
      );

      final yo = await cliente.yo();

      expect(pedidos.single.url.path, '/clasificacion/yo/');
      expect((yo.puesto, yo.clasificados, yo.marco), (17, 140, Liga.platino));
      expect(yo.insignias, [const InsigniaDeTemporada(temporada: 1, liga: Liga.platino)]);
      final resumen = yo.resumenPendiente!;
      expect((resumen.temporada, resumen.puesto, resumen.de), (2, 17, 140));
      expect(resumen.rango.nombre, 'Oro II');
      expect(resumen.insignia, const InsigniaDeTemporada(temporada: 2, liga: Liga.oro));
      expect((resumen.partidas, resumen.victorias), (30, 12));
    });

    test('sin clasificar no tengo puesto, ni marco, ni resumen', () async {
      final (cliente, _) = _con(200, yoJson('ana', rangoEnClasificacionJson(2)));

      final yo = await cliente.yo();

      expect((yo.puesto, yo.marco, yo.resumenPendiente), (null, null, null));
      expect(yo.insignias, isEmpty);
      expect(yo.rango.jugadasDeClasificacion, 2);
    });

    test('un resumen de quien no se clasificó viene sin puesto ni insignia', () async {
      final (cliente, _) = _con(
        200,
        yoJson('ana', rangoEnClasificacionJson(0), resumen: resumenJson(1, rangoEnClasificacionJson(3), puesto: null, insignia: null)),
      );

      final resumen = (await cliente.yo()).resumenPendiente!;

      expect((resumen.puesto, resumen.insignia), (null, null));
    });

    test('avisar que vi el resumen es un POST a la temporada, y no espera nada de vuelta', () async {
      final (cliente, pedidos) = _con(204, null, crudo: '');

      await cliente.marcarResumenVisto(2);

      expect(pedidos.single.method, 'POST');
      expect(pedidos.single.url.path, '/clasificacion/temporadas/2/visto/');
    });
  });

  group('El historial y el detalle de una partida', () {
    test('el historial se pide por páginas y trae el total', () async {
      final (cliente, pedidos) = _con(
        200,
        {
          'total': 57,
          'desde': 20,
          'partidas': [partidaJson(codigo: 'AAAAAA', id: 9, cambio: -5, proteccion: 'colchon')],
        },
      );

      final pagina = await cliente.partidasDe('ana lía', desde: 20, cuantos: 10);

      expect(Uri.decodeComponent(pedidos.single.url.path), '/clasificacion/jugadores/ana lía/partidas/');
      expect(pedidos.single.url.queryParameters, {'desde': '20', 'cuantos': '10'});
      expect((pagina.total, pagina.desde), (57, 20));
      expect(pagina.partidas.single.id, 9);
      expect(pagina.partidas.single.cambio, -5);
      expect(pagina.partidas.single.proteccion, 'colchon', reason: 'el cambio es el que se aplicó');
    });

    test('el detalle trae a todos los que jugaron, y una cuenta borrada sale sin nombre', () async {
      final (cliente, pedidos) = _con(
        200,
        detalleJson(7, [
          participanteJson('ana', 1, cambio: 18, antes: rangoJson('oro', 3, 40), despues: rangoJson('oro', 3, 58)),
          participanteJson('beto', 2, cambio: -5, proteccion: 'colchon', antes: rangoJson('oro', 3, 5), despues: rangoJson('oro', 3, 0)),
          participanteJson(null, 3, estado: 'rendido', cambio: -12, movimiento: 'baja'),
        ]),
      );

      final detalle = await cliente.detalle(7);

      expect(pedidos.single.url.path, '/clasificacion/detalle/7/');
      expect((detalle.id, detalle.nivel, detalle.jugadores, detalle.temporada), (7, 2, 3, 1));
      expect(detalle.participantes.map((p) => p.usuario), ['ana', 'beto', null]);
      expect(detalle.participantes[0].rangoDespues?.lp, 58);
      expect(detalle.participantes[1].proteccion, 'colchon');
      expect(detalle.participantes[2].seFue, isTrue);
      expect(detalle.participantes[2].movimiento, 'baja');
    });

    test('mi partida por código trae a los demás, y sin ellos queda la lista vacía', () async {
      final (con, _) = _con(
        200,
        partidaJson(id: 5, participantes: [participanteJson('ana', 1), participanteJson('beto', 2)]),
      );
      final (sin, _) = _con(200, partidaJson());

      expect((await con.partida('K7M4QX')).participantes, hasLength(2));
      expect((await con.partida('K7M4QX')).id, 5);
      expect((await sin.partida('K7M4QX')).participantes, isEmpty);
      expect((await sin.partida('K7M4QX')).id, isNull);
    });
  });

  group('Las temporadas', () {
    test('la lista trae las cerradas y cuál es la actual', () async {
      final (cliente, pedidos) = _con(200, {
        'actual': temporadaJson(3, termina: '2027-03-31T23:59:59Z'),
        'temporadas': [
          {'numero': 2, 'empezo': '2026-12-01T00:00:00Z', 'termino': '2027-01-01T00:00:00Z', 'clasificados': 40},
          {'numero': 1, 'empezo': '2026-11-01T00:00:00Z', 'termino': '2026-12-01T00:00:00Z', 'clasificados': 12},
        ],
      });

      final lista = await cliente.temporadas();

      expect(pedidos.single.url.path, '/clasificacion/temporadas/');
      expect(lista.actual?.numero, 3);
      expect(lista.temporadas.map((t) => (t.numero, t.clasificados)), [(2, 40), (1, 12)]);
    });

    test('la tabla final de una temporada va por páginas y trae mi fila', () async {
      final fila = {
        ...filaJson(3, 'ana', rangoJson('oro', 3, 40)),
        'insignia': 'platino',
      };
      final (cliente, pedidos) = _con(200, {
        'temporada': {'numero': 1, 'empezo': '2026-11-01T00:00:00Z', 'termino': '2026-12-01T00:00:00Z'},
        'total': 12,
        'desde': 0,
        'jugadores': [fila],
        'yo': {'puesto': 3, 'fila': fila},
      });

      final tabla = await cliente.tablaDeTemporada(1, desde: 0, cuantos: 10);

      expect(pedidos.single.url.path, '/clasificacion/temporadas/1/');
      expect(pedidos.single.url.queryParameters, {'desde': '0', 'cuantos': '10'});
      expect((tabla.numero, tabla.total), (1, 12));
      expect(tabla.jugadores.single.insignia, Liga.platino);
      expect(tabla.yo?.puesto, 3);
    });

    test('el perfil trae el puesto, el marco, las insignias y, de cada temporada pasada, su puesto', () async {
      final (cliente, _) = _con(
        200,
        perfilJson(
          'ana',
          rangoJson('oro', 3, 40),
          puesto: 17,
          marco: 'platino',
          insignias: [{'temporada': 1, 'liga': 'platino'}],
          pasadas: [pasadaJson(1, rangoJson('oro', 3, 40), puesto: 2, de: 3, insignia: 'platino')],
        ),
      );

      final perfil = await cliente.perfil('ana');

      expect((perfil.puesto, perfil.marco), (17, Liga.platino));
      expect(perfil.insignias.single.liga, Liga.platino);
      expect(perfil.temporadasPasadas.single.puesto, 2);
      expect(perfil.temporadasPasadas.single.de, 3);
      expect(perfil.temporadasPasadas.single.insignia, Liga.platino);
    });

    test('cuántos días faltan son días de calendario en la hora del aparato, y nunca negativos', () {
      // Termina al final del 31 de enero (como la pone `fin_de_temporada 2027-01-31`), en hora local.
      final termina = DateTime(2027, 1, 31, 23, 59, 59);
      final temporada = TemporadaActual(numero: 1, empezo: DateTime.utc(2026, 11), termina: termina.toUtc());

      // El último día, a cualquier hora, termina hoy (antes decía "mañana").
      expect(temporada.diasQueFaltan(DateTime(2027, 1, 31, 0, 1)), 0);
      expect(temporada.diasQueFaltan(DateTime(2027, 1, 31, 11)), 0);
      expect(temporada.diasQueFaltan(DateTime(2027, 1, 30, 10)), 1);
      expect(temporada.diasQueFaltan(DateTime(2027, 1, 30, 23, 59)), 1);
      expect(temporada.diasQueFaltan(DateTime(2027, 1, 1, 12)), 30);
      expect(temporada.diasQueFaltan(DateTime(2027, 2, 5)), 0, reason: 'si ya pasó, 0');
      expect(textoDeTemporada(temporada, DateTime(2027, 1, 31, 11)), 'Temporada 1 · termina hoy');
      expect(textoDeTemporada(temporada, DateTime(2027, 1, 30, 10)), 'Temporada 1 · termina mañana');
      expect(TemporadaActual(numero: 1, empezo: DateTime.utc(2026, 11)).diasQueFaltan(DateTime.utc(2027)), isNull);
    });
  });
}
