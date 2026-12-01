import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../cuenta/ayudantes_cuenta.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

TablaDeClasificacion _tabla(
  List<Map<String, dynamic>> filas, {
  int enClasificacion = 0,
  int? temporada,
  List<Map<String, dynamic>> clasificandose = const [],
}) => TablaDeClasificacion.desdeJson(
  tablaJson(filas, enClasificacion: enClasificacion, temporada: temporada, clasificandose: clasificandose),
);

PerfilDeJugador _perfil(Map<String, dynamic> json) => PerfilDeJugador.desdeJson(json);

Finder _liga(String codigo) => find.byKey(ValueKey('liga-$codigo'));
Finder _abrir(String codigo) => find.byKey(ValueKey('abrir-liga-$codigo'));

Future<ClasificacionFalsa> _abrirLigas(
  WidgetTester tester, {
  TablaDeClasificacion? tabla,
  Size tamano = const Size(1000, 1400),
  bool conZonaSegura = false,
}) async {
  final falsa = ClasificacionFalsa()..tablaDeLaClasificacion = tabla ?? _tabla([]);
  await abrirApp(
    tester,
    salas: SalasFalsas(),
    clasificacion: falsa,
    cola: ColaFalsa(),
    tamano: tamano,
    conZonaSegura: conZonaSegura,
  );
  await tocar(tester, pestana('ligas'));
  return falsa;
}

final _jugadores = [
  filaJson(1, 'carla', rangoJson('retador', null, 340)),
  filaJson(2, 'dani', rangoJson('maestro', null, 120)),
  filaJson(3, 'eli', rangoJson('diamante', 1, 80)),
  filaJson(4, 'ana', rangoJson('oro', 2, 45)),
  filaJson(5, 'fer', rangoJson('oro', 5, 5)),
  filaJson(6, 'gus', rangoJson('bronce', 5, 0)),
];

void main() {
  testWidgets('El inicio en línea ofrece "Ligas"', (tester) async {
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: ClasificacionFalsa(), cola: ColaFalsa());

    expect(pestana('ligas'), findsOneWidget);
  });

  testWidgets('Sin conexión no hay ligas: nada de esto existe', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);

    expect(pestana('ligas'), findsNothing);
  });

  testWidgets('Las ligas van de Retador a Bronce, con cuántos hay en cada una', (tester) async {
    await _abrirLigas(tester, tabla: _tabla(_jugadores, enClasificacion: 2, temporada: 3));

    expect(find.text('Ligas · Temporada 3'), findsOneWidget);
    expect(find.text('6 jugadores clasificados'), findsOneWidget);
    final orden = ['retador', 'maestro', 'diamante', 'platino', 'oro', 'plata', 'bronce'];
    final alturas = [for (final l in orden) tester.getTopLeft(_liga(l)).dy];
    expect(alturas, [...alturas]..sort(), reason: 'de arriba abajo, de la más alta a la más baja');
    expect(tester.getTopLeft(find.byKey(const ValueKey('en-clasificacion'))).dy, greaterThan(alturas.last));
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-oro'))).data, '2 jugadores');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-retador'))).data, '1 jugador');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-platino'))).data, 'Nadie todavía');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-en_clasificacion'))).data, '2 jugadores');
  });

  testWidgets('Cuántos hay en cada liga es lo que dice el servidor, de toda la tabla (no de las 200 primeras)',
      (tester) async {
    await _abrirLigas(
      tester,
      tabla: TablaDeClasificacion.desdeJson(
        tablaJson(
          _jugadores,
          temporada: 3,
          total: 6,
          clasificados: 1534,
          ligas: {'retador': 3, 'maestro': 40, 'diamante': 100, 'platino': 300, 'oro': 500, 'plata': 400, 'bronce': 191},
        ),
      ),
    );

    expect(find.text('1534 jugadores clasificados'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-oro'))).data, '500 jugadores');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-retador'))).data, '3 jugadores');
  });

  testWidgets('Mi liga lleva la marca "tú"', (tester) async {
    await _abrirLigas(tester, tabla: _tabla(_jugadores));

    expect(find.byKey(const ValueKey('tu-liga-oro')), findsOneWidget);
    expect(find.byKey(const ValueKey('tu-liga-retador')), findsNothing);
  });

  testWidgets('La marca "tú" sale de lo que dice el servidor aunque no esté entre las filas', (tester) async {
    await _abrirLigas(
      tester,
      tabla: TablaDeClasificacion.desdeJson(
        tablaJson(
          [filaJson(1, 'carla', rangoJson('oro', 1, 10))],
          total: 1,
          clasificados: 400,
          ligas: {'oro': 400},
          yo: yoDeLaTablaJson(390, 'ana', rangoJson('plata', 2, 33), fila: filaJson(390, 'ana', rangoJson('plata', 2, 33))),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('tu-liga-plata')), findsOneWidget);
  });

  testWidgets('En clasificación también lleva la marca si ya jugué alguna', (tester) async {
    await _abrirLigas(
      tester,
      tabla: TablaDeClasificacion.desdeJson(
        tablaJson(
          _jugadores,
          enClasificacion: 1,
          clasificandose: [clasificandoseJson('ana', 2)],
          yo: yoDeLaTablaJson(null, 'ana', rangoEnClasificacionJson(2)),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('tu-liga-en_clasificacion')), findsOneWidget);
  });

  testWidgets('Nada se desplaza: la escalera entera cabe en la pantalla', (tester) async {
    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      await _abrirLigas(tester, tamano: tamano, conZonaSegura: true, tabla: _tabla(_jugadores, enClasificacion: 2, temporada: 3));

      expect(tester.takeException(), isNull, reason: nombre);
      expect(nadaSeDesplaza(tester), isTrue, reason: nombre);
      for (final clave in ['liga-retador', 'liga-bronce', 'en-clasificacion', 'boton-como-funcionan']) {
        expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: '$clave en $nombre');
      }
    }
  });

  group('Una liga se abre en una hoja con sus jugadores', () {
    testWidgets('con su división y sus LP, yo resaltado; las otras ligas no salen', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores));

      await tocar(tester, _abrir('oro'));

      expect(find.byKey(const ValueKey('hoja-de-liga')), findsOneWidget);
      expect(find.text('ana (tú)'), findsOneWidget);
      expect(find.text('Oro II · 45 LP'), findsOneWidget);
      expect(find.text('fer'), findsOneWidget);
      expect(find.text('Oro V · 5 LP'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('total-de-la-liga'))).data, '2 jugadores');
      expect(find.text('carla'), findsNothing, reason: 'es de otra liga');
    });

    testWidgets('una liga vacía no se abre', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores));

      await tocar(tester, _abrir('platino'));

      expect(find.byKey(const ValueKey('hoja-de-liga')), findsNothing);
    });

    testWidgets('tocar a un jugador abre su perfil', (tester) async {
      final falsa = await _abrirLigas(tester, tabla: _tabla(_jugadores));
      falsa.perfiles['fer'] = _perfil(perfilJson('fer', rangoJson('oro', 5, 5)));
      await tocar(tester, _abrir('oro'));

      await tocar(tester, find.byKey(const ValueKey('jugador-de-liga-fer')));

      expect(falsa.llamadas, contains('perfil fer'));
      expect(find.text('Perfil'), findsOneWidget);
    });

    testWidgets('con una liga grande va por páginas y pide al servidor solo lo que se ve', (tester) async {
      final oros = [for (var i = 0; i < 70; i++) filaJson(i + 1, 'oro${i.toString().padLeft(2, '0')}', rangoJson('oro', 3, i))];
      final falsa = await _abrirLigas(
        tester,
        tabla: TablaDeClasificacion.desdeJson(tablaJson(oros, total: 70, clasificados: 70, ligas: {'oro': 70})),
      );
      falsa.llamadas.clear();

      await tocar(tester, _abrir('oro'));

      expect(tester.widget<Text>(find.byKey(const ValueKey('total-de-la-liga'))).data, '70 jugadores');
      expect(find.byKey(const ValueKey('jugador-de-liga-oro00')), findsOneWidget);
      expect(falsa.llamadas, ['tabla desde=0 cuantos=50 liga=oro buscar=null conClasificandose=false']);
      expect(find.byKey(const ValueKey('liga-pagina')), findsOneWidget);

      await irALaPaginaCon(tester, find.byKey(const ValueKey('jugador-de-liga-oro60')), 'liga');

      expect(find.byKey(const ValueKey('jugador-de-liga-oro60')), findsOneWidget);
      expect(falsa.llamadas, contains('tabla desde=50 cuantos=50 liga=oro buscar=null conClasificandose=false'));
    });

    testWidgets('si una página de la liga no llega, lo dice y se puede intentar de nuevo', (tester) async {
      final oros = [for (var i = 0; i < 70; i++) filaJson(i + 1, 'oro${i.toString().padLeft(2, '0')}', rangoJson('oro', 3, i))];
      final falsa = await _abrirLigas(
        tester,
        tabla: TablaDeClasificacion.desdeJson(tablaJson(oros, total: 70, clasificados: 70, ligas: {'oro': 70})),
      );
      falsa.desdesQueFallan.add(50);
      await tocar(tester, _abrir('oro'));

      await irALaPaginaCon(tester, find.text('No se pudo cargar.'), 'liga');
      expect(find.text('No se pudo cargar.'), findsOneWidget);

      falsa.desdesQueFallan.clear();
      await tocar(tester, find.byKey(const ValueKey('liga-reintentar')));
      await irALaPaginaCon(tester, find.byKey(const ValueKey('jugador-de-liga-oro60')), 'liga');

      expect(find.byKey(const ValueKey('jugador-de-liga-oro60')), findsOneWidget);
      expect(find.text('No se pudo cargar.'), findsNothing);
    });

    testWidgets('mi fila queda fija abajo si estoy en esa liga', (tester) async {
      final oros = [
        for (var i = 0; i < 40; i++)
          filaJson(i + 1, i == 33 ? 'ana' : 'oro${i.toString().padLeft(2, '0')}', rangoJson('oro', 3, i)),
      ];
      await _abrirLigas(
        tester,
        tabla: TablaDeClasificacion.desdeJson(
          tablaJson(
            oros,
            total: 40,
            clasificados: 40,
            ligas: {'oro': 40},
            yo: yoDeLaTablaJson(34, 'ana', rangoJson('oro', 3, 33), fila: filaJson(34, 'ana', rangoJson('oro', 3, 33))),
          ),
        ),
      );

      await tocar(tester, _abrir('oro'));

      expect(find.byKey(const ValueKey('jugador-de-liga-mia')), findsOneWidget);
      expect(find.text('ana (tú)'), findsWidgets);
    });
  });

  group('En clasificación', () {
    testWidgets('quiénes son y cuántas de 5 llevan, y yo fijo abajo', (tester) async {
      await _abrirLigas(
        tester,
        tabla: TablaDeClasificacion.desdeJson(
          tablaJson(
            _jugadores,
            enClasificacion: 2,
            clasificandose: [clasificandoseJson('hugo', 4), clasificandoseJson('ana', 1)],
            yo: yoDeLaTablaJson(null, 'ana', rangoEnClasificacionJson(1)),
          ),
        ),
      );

      await tocar(tester, _abrir('en_clasificacion'));

      expect(find.text('hugo'), findsOneWidget);
      expect(find.text('4 de 5'), findsOneWidget);
      expect(find.text('ana (tú)'), findsWidgets);
      expect(find.text('1 de 5'), findsWidgets);
    });

    testWidgets('con un servidor de antes, quiénes son sale de la lista que mandó', (tester) async {
      await _abrirLigas(
        tester,
        tabla: _tabla(
          _jugadores,
          enClasificacion: 2,
          clasificandose: [clasificandoseJson('hugo', 4), clasificandoseJson('ana', 1)],
        ),
      );

      await tocar(tester, _abrir('en_clasificacion'));

      expect(find.byKey(const ValueKey('clasificandose-hugo')), findsOneWidget);
      expect(find.text('4 de 5'), findsOneWidget);
    });

    testWidgets('si no hay nadie, lo dice y no se abre', (tester) async {
      await _abrirLigas(tester, tabla: _tabla([]));

      expect(find.text('Todavía nadie terminó sus partidas de clasificación.'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-en_clasificacion'))).data, 'Nadie todavía');
      await tocar(tester, _abrir('en_clasificacion'));
      expect(find.byKey(const ValueKey('hoja-de-liga')), findsNothing);
    });
  });

  testWidgets('Si no se puede leer, lo dice y se puede intentar de nuevo', (tester) async {
    final falsa = ClasificacionFalsa()..error = const SinConexion();
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
    await tocar(tester, pestana('ligas'));
    expect(find.byKey(const ValueKey('error-de-las-ligas')), findsOneWidget);
    falsa.error = null;
    falsa.tablaDeLaClasificacion = _tabla(_jugadores);

    await tocar(tester, find.byKey(const ValueKey('boton-reintentar-ligas')));

    expect(find.byKey(const ValueKey('error-de-las-ligas')), findsNothing);
    expect(_liga('oro'), findsOneWidget);
  });

  group('"¿Cómo funcionan los rangos?"', () {
    testWidgets('el ícono de la pantalla abre la hoja con lo esencial', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores));

      await tocar(tester, find.byKey(const ValueKey('boton-como-funcionan')));

      expect(find.byKey(const ValueKey('hoja-de-rangos')), findsOneWidget);
      for (final titulo in ['Ligas y divisiones', 'Puntos de liga (LP)', 'Clasificación', 'Temporadas', 'Qué partidas cuentan']) {
        expect(find.descendant(of: find.byKey(const ValueKey('hoja-de-rangos')), matching: find.text(titulo)), findsOneWidget);
      }
    });
  });

  group('Se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre, con una liga abierta y la hoja', (tester) async {
        await _abrirLigas(
          tester,
          tamano: tamano,
          tabla: _tabla(
            [
              filaJson(1, 'un_nombre_de_usuario_muy_largo_de_verdad', rangoJson('retador', null, 340)),
              filaJson(2, 'ana', rangoJson('diamante', 1, 80)),
            ],
            temporada: 12,
            clasificandose: [clasificandoseJson('otro_nombre_bastante_largo', 3)],
          ),
        );
        expect(tester.takeException(), isNull);
        await tocar(tester, _abrir('retador'));
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.byKey(const ValueKey('hoja-de-liga')))).pop();
        await tester.pumpAndSettle();

        await tocar(tester, find.byKey(const ValueKey('boton-como-funcionan')));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('El perfil, con temporadas', () {
    Future<void> abrirPerfil(WidgetTester tester, Map<String, dynamic> json) async {
      final falsa = ClasificacionFalsa()..perfiles['ana'] = _perfil(json);
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
      await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));
    }

    testWidgets('dice la temporada y trae las pasadas, con su rango final', (tester) async {
      await abrirPerfil(
        tester,
        perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          temporada: 3,
          pasadas: [
            pasadaJson(2, rangoJson('plata', 1, 10), mejorLiga: 'Oro V'),
            pasadaJson(1, rangoEnClasificacionJson(3)),
          ],
        ),
      );

      expect(find.text('Temporada 3'), findsWidgets);
      await tocar(tester, find.byKey(const ValueKey('ver-temporadas')));
      expect(find.byKey(const ValueKey('temporadas-pasadas')), findsOneWidget);
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('Plata I · 10 LP'), findsOneWidget);
      expect(find.text('20 partidas · 9 victorias · mejor: Oro V'), findsOneWidget);
      expect(find.text('T1'), findsOneWidget);
      expect(find.text('Sin clasificar'), findsOneWidget);
    });

    testWidgets('sin temporadas pasadas no hay tarjeta', (tester) async {
      await abrirPerfil(tester, perfilJson('ana', rangoJson('oro', 2, 45), temporada: 1));

      expect(find.byKey(const ValueKey('temporadas-pasadas')), findsNothing);
    });

    testWidgets('una partida anulada se marca en el historial', (tester) async {
      await abrirPerfil(
        tester,
        perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [partidaJson(codigo: 'ANULAD', puesto: 1, cambio: 0, anulada: true)],
        ),
      );

      expect(find.textContaining('Anulada'), findsWidgets);
      expect(find.byKey(const ValueKey('partida-ANULAD')), findsOneWidget);
    });
  });
}
