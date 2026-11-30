import 'dart:async';

import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/ui/pantallas/clasificacion/textos_clasificacion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../../multijugador/ayudantes_cola.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

PerfilDeJugador _perfil(Map<String, dynamic> json) => PerfilDeJugador.desdeJson(json);

TablaDeClasificacion _tabla(List<Map<String, dynamic>> filas) =>
    TablaDeClasificacion.desdeJson(tablaJson(filas, enClasificacion: 2));

String _hace(Duration pasado) => DateTime.now().subtract(pasado).toUtc().toIso8601String();

Future<(ClasificacionFalsa, SalasFalsas)> _abrir(
  WidgetTester tester, {
  Map<String, dynamic>? perfil,
  List<Map<String, dynamic>> podio = const [],
  Size tamano = const Size(1000, 1400),
}) async {
  final falsa = ClasificacionFalsa()..tablaDeLaClasificacion = _tabla(podio);
  if (perfil != null) falsa.perfiles['ana'] = _perfil(perfil);
  final salas = SalasFalsas();
  await abrirApp(tester, salas: salas, clasificacion: falsa, cola: ColaFalsa(), tamano: tamano);
  return (falsa, salas);
}

/// Una clasificación cuyo perfil tarda hasta que el test lo suelta.
class _Lenta extends ClasificacionFalsa {
  final perfilListo = Completer<PerfilDeJugador>();

  @override
  Future<PerfilDeJugador> perfil(String usuario) => perfilListo.future;
}

String _texto(WidgetTester tester, String clave) => tester.widget<Text>(find.byKey(ValueKey(clave))).data!;

void main() {
  group('Tu rango, arriba', () {
    testWidgets('con rango: la liga, la barra de LP y la temporada', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45), temporada: 2));

      expect(_texto(tester, 'nombre-de-mi-rango'), 'Oro II');
      expect(find.text('45 / 100 LP'), findsOneWidget);
      expect(find.byKey(const ValueKey('barra-de-lp-inicio')), findsOneWidget);
      expect(_texto(tester, 'temporada-del-inicio'), 'Temporada 2');
    });

    testWidgets('en clasificación: cinco marcas y cuántas lleva', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoEnClasificacionJson(2), partidas: 2, temporada: 1));

      expect(_texto(tester, 'nombre-de-mi-rango'), 'En clasificación');
      expect(find.byKey(const ValueKey('marcas-de-clasificacion')), findsOneWidget);
      expect(find.text('2 de 5 partidas'), findsOneWidget);
      expect(find.byKey(const ValueKey('barra-de-lp-inicio')), findsNothing);
    });

    testWidgets('en Maestro o Retador no hay barra: los LP no tienen tope', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoJson('retador', null, 340)));

      expect(_texto(tester, 'nombre-de-mi-rango'), 'Retador');
      expect(find.text('340 LP'), findsOneWidget);
      expect(find.byKey(const ValueKey('barra-de-lp-inicio')), findsNothing);
    });

    testWidgets('recién empezada la temporada, dice dónde quedaste en la anterior', (tester) async {
      await _abrir(
        tester,
        perfil: perfilJson(
          'ana',
          rangoEnClasificacionJson(0),
          partidas: 0,
          temporada: 2,
          pasadas: [pasadaJson(1, rangoJson('oro', 2, 45))],
        ),
      );

      expect(
        _texto(tester, 'temporada-del-inicio'),
        'Temporada 2: juega tus 5 de clasificación. En la 1 quedaste Oro II.',
      );
    });

    testWidgets('tocarlo abre mi perfil', (tester) async {
      final (falsa, _) = await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45)));
      falsa.llamadas.clear();

      await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));

      expect(find.text('Tu perfil'), findsOneWidget);
      expect(falsa.llamadas, contains('perfil ana'));
    });

    testWidgets('si no carga, lo dice y se puede intentar de nuevo', (tester) async {
      final (falsa, _) = await _abrir(tester);
      expect(find.byKey(const ValueKey('tu-rango-fallo')), findsOneWidget);
      expect(find.text('No se pudo cargar tu rango.'), findsOneWidget);
      falsa.perfiles['ana'] = _perfil(perfilJson('ana', rangoJson('plata', 1, 10)));

      await tocar(tester, find.descendant(of: find.byKey(const ValueKey('tu-rango-fallo')), matching: find.byType(TextButton)));

      expect(find.byKey(const ValueKey('tu-rango-fallo')), findsNothing);
      expect(_texto(tester, 'nombre-de-mi-rango'), 'Plata I');
    });

    testWidgets('mientras carga se ve "Cargando tu rango…", sin trabar lo demás', (tester) async {
      final lenta = _Lenta();
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: lenta, cola: ColaFalsa());

      expect(find.byKey(const ValueKey('tu-rango-cargando')), findsOneWidget);
      expect(find.text('Cargando tu rango…'), findsOneWidget);
      expect(find.byKey(const ValueKey('boton-buscar-partida')), findsOneWidget);
      expect(pestana('sala'), findsOneWidget);

      lenta.perfilListo.complete(_perfil(perfilJson('ana', rangoJson('oro', 2, 45))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tu-rango-cargando')), findsNothing);
      expect(_texto(tester, 'nombre-de-mi-rango'), 'Oro II');
    });
  });

  group('Tu última partida y la racha', () {
    testWidgets('el puesto, el mapa, los LP y hace cuánto', (tester) async {
      await _abrir(
        tester,
        perfil: perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [
            partidaJson(
              codigo: 'AAAAAA',
              puesto: 1,
              jugadores: 4,
              nivel: 3,
              cambio: 18,
              antes: rangoJson('oro', 2, 27),
              despues: rangoJson('oro', 2, 45),
              terminada: _hace(const Duration(hours: 2, minutes: 5)),
            ),
          ],
        ),
      );

      expect(find.text('1.º de 4 · Nivel 3'), findsOneWidget);
      expect(_texto(tester, 'ultima-partida-detalle'), '+18 LP · hace 2 h');
      expect(find.byKey(const ValueKey('racha')), findsNothing, reason: 'una sola victoria no es racha');
    });

    testWidgets('con dos o más victorias seguidas, la racha', (tester) async {
      await _abrir(
        tester,
        perfil: perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [
            partidaJson(codigo: 'A', puesto: 1, cambio: 10, antes: rangoJson('oro', 2, 35), despues: rangoJson('oro', 2, 45)),
            partidaJson(codigo: 'B', puesto: 1, cambio: 10, antes: rangoJson('oro', 2, 25), despues: rangoJson('oro', 2, 35)),
            partidaJson(codigo: 'C', puesto: 1, cambio: 10, antes: rangoJson('oro', 2, 15), despues: rangoJson('oro', 2, 25)),
            partidaJson(codigo: 'D', puesto: 3, cambio: -10, antes: rangoJson('oro', 2, 25), despues: rangoJson('oro', 2, 15)),
          ],
        ),
      );

      expect(_texto(tester, 'racha'), 'Llevas 3 victorias seguidas');
    });

    testWidgets('una partida anulada se ve como anulada', (tester) async {
      await _abrir(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 2, 45), recientes: [partidaJson(codigo: 'A', puesto: 1, cambio: 0, anulada: true)]),
      );

      expect(find.textContaining('Anulada'), findsOneWidget);
    });

    testWidgets('quien se fue de una anulada ve lo que perdió, no "Anulada"', (tester) async {
      await _abrir(
        tester,
        perfil: perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [
            partidaJson(
              codigo: 'A',
              puesto: 2,
              estado: 'se_rindio',
              cambio: -20,
              antes: rangoJson('oro', 2, 65),
              despues: rangoJson('oro', 2, 45),
              anulada: true,
            ),
          ],
        ),
      );

      expect(_texto(tester, 'ultima-partida-detalle'), startsWith('−20 LP'));
    });

    testWidgets('sin partidas todavía no hay tarjeta', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoEnClasificacionJson(0), partidas: 0));

      expect(find.byKey(const ValueKey('ultima-partida')), findsNothing);
    });
  });

  group('El podio', () {
    testWidgets('los cinco primeros, y al tocar uno se abre su perfil', (tester) async {
      final (falsa, _) = await _abrir(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 2, 45)),
        podio: [
          filaJson(1, 'carla', rangoJson('retador', null, 340)),
          filaJson(2, 'dani', rangoJson('diamante', 1, 80)),
          filaJson(3, 'eli', rangoJson('diamante', 4, 10)),
          filaJson(4, 'fer', rangoJson('platino', 2, 10)),
          filaJson(5, 'gus', rangoJson('platino', 3, 10)),
          filaJson(6, 'hal', rangoJson('platino', 4, 10)),
        ],
      );
      falsa.perfiles['carla'] = _perfil(perfilJson('carla', rangoJson('retador', null, 340)));

      expect(find.byKey(const ValueKey('podio')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-carla')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-eli')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-gus')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-hal')), findsNothing, reason: 'solo los cinco primeros');
      await tocar(tester, find.byKey(const ValueKey('podio-carla')));
      expect(find.text('Perfil'), findsOneWidget);
    });

    testWidgets('sin nadie clasificado lo dice', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45)));

      expect(find.text('Aún nadie se clasificó.'), findsOneWidget);
    });

    testWidgets('si no carga, lo dice y se puede intentar de nuevo', (tester) async {
      final falsa = ClasificacionFalsa()..error = const SinConexion();
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
      expect(find.byKey(const ValueKey('podio-fallo')), findsOneWidget);
      falsa.error = null;
      falsa.tablaDeLaClasificacion = _tabla([filaJson(1, 'carla', rangoJson('oro', 1, 10))]);

      await tocar(tester, find.descendant(of: find.byKey(const ValueKey('podio-fallo')), matching: find.byType(TextButton)));

      expect(find.byKey(const ValueKey('podio-carla')), findsOneWidget);
    });
  });

  group('El código en casillas', () {
    final fichas = find.byKey(const ValueKey('fichas-del-codigo'));

    testWidgets('lo que se escribe se ve en las fichas, en mayúsculas y solo letras y números', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45)));
      await irALaSala(tester);

      await tester.enterText(campoCodigo, 'k7-m4 q');
      await tester.pump();

      for (final letra in ['K', '7', 'M', '4', 'Q']) {
        expect(find.descendant(of: fichas, matching: find.text(letra)), findsOneWidget);
      }
    });

    testWidgets('Unirme sin código lo pide, y con código se une', (tester) async {
      final (_, salas) = await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45)));
      await irALaSala(tester);
      await irALaSala(tester);

      await tocar(tester, find.byKey(const ValueKey('boton-unirse')));
      expect(find.text('Escribe el código'), findsOneWidget);
      expect(salas.llamadas, isEmpty);

      salas.vista = vistaDePrueba(codigo: 'K7M4QX');
      await tester.enterText(campoCodigo, 'k7m4qx');
      await tocar(tester, find.byKey(const ValueKey('boton-unirse')));
      expect(salas.llamadas.first, 'unirse K7M4QX');
    });

    testWidgets('no se escriben más de 6', (tester) async {
      await _abrir(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45)));
      await irALaSala(tester);

      await tester.enterText(campoCodigo, 'ABCDEFGHIJ');

      expect(tester.widget<TextField>(campoCodigo).controller!.text, 'ABCDEF');
    });
  });

  group('Se ve sin desbordarse, con todo cargado', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        await _abrir(
          tester,
          tamano: tamano,
          perfil: perfilJson(
            'ana',
            rangoJson('diamante', 1, 95),
            temporada: 12,
            recientes: [
              partidaJson(codigo: 'A', puesto: 1, jugadores: 6, nivel: 4, cambio: 20, antes: rangoJson('diamante', 1, 75), despues: rangoJson('diamante', 1, 95)),
              partidaJson(codigo: 'B', puesto: 1, cambio: 10),
            ],
          ),
          podio: [
            filaJson(1, 'un_nombre_de_usuario_muy_largo', rangoJson('retador', null, 340)),
            filaJson(2, 'dani', rangoJson('maestro', null, 80)),
            filaJson(3, 'eli', rangoJson('diamante', 4, 10)),
          ],
        );

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Los textos de la clasificación', () {
    test('haceCuanto: un momento, minutos, horas y días', () {
      final ahora = DateTime(2026, 11, 25, 12);
      expect(haceCuanto(ahora.subtract(const Duration(seconds: 20)), ahora), 'hace un momento');
      expect(haceCuanto(ahora.subtract(const Duration(minutes: 7)), ahora), 'hace 7 min');
      expect(haceCuanto(ahora.subtract(const Duration(hours: 5)), ahora), 'hace 5 h');
      expect(haceCuanto(ahora.subtract(const Duration(hours: 30)), ahora), 'hace 1 día');
      expect(haceCuanto(ahora.subtract(const Duration(days: 4)), ahora), 'hace 4 días');
    });

    test('victoriasSeguidas cuenta desde la más nueva, y las anuladas ni suman ni cortan', () {
      PartidaDeJugador partida(int puesto, {bool anulada = false}) =>
          PartidaDeJugador.desdeJson(partidaJson(puesto: puesto, anulada: anulada));

      expect(victoriasSeguidas([]), 0);
      expect(victoriasSeguidas([partida(2), partida(1)]), 0);
      expect(victoriasSeguidas([partida(1), partida(1), partida(3), partida(1)]), 2);
      expect(victoriasSeguidas([partida(1), partida(2, anulada: true), partida(1), partida(2)]), 2);
    });

    test('victoriasSeguidas: irse de la partida corta la racha, aunque el puesto sea el primero', () {
      PartidaDeJugador partida(String estado) =>
          PartidaDeJugador.desdeJson(partidaJson(puesto: 1, estado: estado));

      expect(victoriasSeguidas([partida('activo'), partida('se_rindio'), partida('activo')]), 1);
      expect(victoriasSeguidas([partida('desconectado'), partida('activo')]), 0);
    });
  });
}
