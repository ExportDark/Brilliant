import 'dart:async';

import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/clasificacion/ligas.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/ui/widgets/emblema_de_rango.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../amigos/ayudantes_amigos.dart';
import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

const _tamano = Size(360, 800);

ListaDeTemporadas _lista() => ListaDeTemporadas.desdeJson({
  'actual': temporadaJson(3),
  'temporadas': [
    {'numero': 2, 'empezo': '2026-12-01T00:00:00Z', 'termino': '2027-01-01T00:00:00Z', 'clasificados': 3},
    {'numero': 1, 'empezo': '2026-11-01T00:00:00Z', 'termino': '2026-12-01T00:00:00Z', 'clasificados': 1},
  ],
});

TablaDeTemporada _final(int numero, {bool conmigo = true}) => TablaDeTemporada.desdeJson({
  'temporada': {'numero': numero, 'empezo': '2026-11-01T00:00:00Z', 'termino': '2026-12-01T00:00:00Z'},
  'total': 3,
  'desde': 0,
  'jugadores': [
    {...filaJson(1, 'carla', rangoJson('retador', null, 340)), 'insignia': 'retador'},
    {...filaJson(2, 'ana', rangoJson('oro', 3, 40)), 'insignia': 'platino'},
    {...filaJson(3, 'beto', rangoJson('plata', 1, 10)), 'insignia': 'plata'},
  ],
  'yo': {'puesto': conmigo ? 2 : null, 'fila': conmigo ? {...filaJson(2, 'ana', rangoJson('oro', 3, 40)), 'insignia': 'platino'} : null},
});

/// Una clasificación cuyo "mi rango" no contesta hasta que se complete [listo] (un servidor lento).
class _ConYoLento extends ClasificacionFalsa {
  final listo = Completer<void>();

  @override
  Future<MiClasificacion> yo() async {
    await listo.future;
    return super.yo();
  }
}

Future<ClasificacionFalsa> _abrir(WidgetTester tester, ClasificacionFalsa falsa, {AmigosFalsos? amigos}) async {
  await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, amigos: amigos, tamano: _tamano, conZonaSegura: true);
  return falsa;
}

ClasificacionFalsa _conTabla() => ClasificacionFalsa()
  ..tablaDeLaClasificacion = TablaDeClasificacion.desdeJson(
    tablaJson([
      filaJson(1, 'ana', rangoJson('oro', 3, 45), marco: 'platino'),
      filaJson(2, 'dani', rangoJson('plata', 1, 5)),
    ], temporada: 3),
  )
  ..perfiles['ana'] = PerfilDeJugador.desdeJson(perfilJson('ana', rangoJson('oro', 3, 45), temporada: 3, marco: 'platino'));

void main() {
  group('El marco del emblema', () {
    testWidgets('no cambia el tamaño del emblema y dice de qué liga es', (tester) async {
      const rango = RangoDeJugador(clasificado: true, jugadasDeClasificacion: 5, deClasificacion: 5, lp: 10);
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              EmblemaDeRango(key: const ValueKey('a'), rango: rango, tamano: 40),
              EmblemaDeRango(key: const ValueKey('b'), rango: rango, tamano: 40, marco: Liga.oro),
            ],
          ),
        ),
      );

      expect(tester.getSize(find.byKey(const ValueKey('a'))), tester.getSize(find.byKey(const ValueKey('b'))));
      expect(find.byKey(const ValueKey('marco-oro')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('marco de Oro')), findsOneWidget, reason: 'el lector de pantalla lo dice');
    });

    testWidgets('sale en la tabla, en tu fila fija y en Jugar', (tester) async {
      await _abrir(tester, _conTabla());

      expect(find.byKey(const ValueKey('marco-platino')), findsWidgets, reason: 'Jugar');
      await tocar(tester, pestana('clasificacion'));
      expect(find.descendant(of: find.byKey(const ValueKey('jugador-ana')), matching: find.byKey(const ValueKey('marco-platino'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('jugador-dani')), matching: find.byType(EmblemaDeRango)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('jugador-dani')), matching: find.byKey(const ValueKey('marco-plata'))), findsNothing);
    });

    testWidgets('sale en los amigos', (tester) async {
      final amigos = AmigosFalsos(
        lista: ListaDeAmigos.desdeJson(
          listaAmigosJson(amigos: [{...amigoJson('beto'), 'marco': 'diamante'}]),
        ),
      );
      await _abrir(tester, _conTabla(), amigos: amigos);
      await tocar(tester, pestana('amigos'));

      expect(find.descendant(of: find.byKey(const ValueKey('amigo-beto')), matching: find.byKey(const ValueKey('marco-diamante'))), findsOneWidget);
    });

    testWidgets('sale en el perfil, con las insignias de las temporadas', (tester) async {
      final falsa = _conTabla()
        ..perfiles['ana'] = PerfilDeJugador.desdeJson(
          perfilJson(
            'ana',
            rangoJson('oro', 3, 45),
            temporada: 3,
            marco: 'platino',
            insignias: [
              {'temporada': 2, 'liga': 'platino'},
              {'temporada': 1, 'liga': 'oro'},
            ],
          ),
        );
      await _abrir(tester, falsa);
      await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));

      expect(find.byKey(const ValueKey('marco-platino')), findsOneWidget);
      expect(find.byKey(const ValueKey('insignia-T2')), findsOneWidget);
      expect(find.text('T2 · Platino'), findsOneWidget);
      expect(find.text('T1 · Oro'), findsOneWidget);
    });

    testWidgets('con más de tres insignias, dice cuántas sobran', (tester) async {
      final falsa = _conTabla()
        ..perfiles['ana'] = PerfilDeJugador.desdeJson(
          perfilJson(
            'ana',
            rangoJson('oro', 3, 45),
            insignias: [for (var i = 5; i >= 1; i--) {'temporada': i, 'liga': 'oro'}],
          ),
        );
      await _abrir(tester, falsa);
      await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));

      expect(find.byKey(const ValueKey('insignia-T5')), findsOneWidget);
      expect(find.byKey(const ValueKey('insignia-T3')), findsOneWidget);
      expect(find.byKey(const ValueKey('insignia-T2')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('mas-insignias'))).data, '+2');
    });
  });

  group('Ver la tabla final de una temporada', () {
    testWidgets('se elige en la hoja de temporadas y vuelve a la actual', (tester) async {
      final falsa = _conTabla()
        ..listaDeTemporadas = _lista()
        ..tablasDeTemporada[1] = _final(1);
      await _abrir(tester, falsa);
      await tocar(tester, pestana('clasificacion'));

      await tocar(tester, find.byKey(const ValueKey('boton-temporadas')));
      expect(find.byKey(const ValueKey('hoja-de-temporadas')), findsOneWidget);
      expect(find.byKey(const ValueKey('temporada-actual')), findsOneWidget);
      expect(find.byKey(const ValueKey('temporada-2')), findsOneWidget);
      await tocar(tester, find.byKey(const ValueKey('temporada-1')));

      expect(tester.widget<Text>(find.byKey(const ValueKey('titulo-de-la-clasificacion'))).data, 'Temporada 1');
      expect(find.byKey(const ValueKey('final-carla')), findsOneWidget);
      expect(find.byKey(const ValueKey('final-ana')), findsOneWidget);
      expect(find.byKey(const ValueKey('final-mia')), findsOneWidget, reason: 'mi puesto final, fijo');
      expect(find.byKey(const ValueKey('marco-retador')), findsOneWidget, reason: 'la insignia de cada uno');
      expect(find.byKey(const ValueKey('boton-buscar-jugador')), findsNothing);
      expect(falsa.llamadas, contains('tabla-de-temporada 1 desde=0 cuantos=50'));

      await tocar(tester, find.byKey(const ValueKey('volver-a-la-actual')));

      expect(find.byKey(const ValueKey('jugador-dani')), findsOneWidget);
      expect(find.byKey(const ValueKey('final-carla')), findsNothing);
    });

    testWidgets('si no jugué esa temporada no hay fila mía, y tocar a alguien abre su perfil', (tester) async {
      final falsa = _conTabla()
        ..listaDeTemporadas = _lista()
        ..tablasDeTemporada[2] = _final(2, conmigo: false)
        ..perfiles['carla'] = PerfilDeJugador.desdeJson(perfilJson('carla', rangoJson('retador', null, 340)));
      await _abrir(tester, falsa);
      await tocar(tester, pestana('clasificacion'));
      await tocar(tester, find.byKey(const ValueKey('boton-temporadas')));
      await tocar(tester, find.byKey(const ValueKey('temporada-2')));

      expect(find.byKey(const ValueKey('final-mia')), findsNothing);
      await tocar(tester, find.byKey(const ValueKey('final-carla')));
      expect(falsa.llamadas, contains('perfil carla'));
    });

    testWidgets('sin temporadas terminadas lo dice, y si no carga se puede intentar de nuevo', (tester) async {
      final falsa = _conTabla()..listaDeTemporadas = const ListaDeTemporadas(actual: null, temporadas: []);
      await _abrir(tester, falsa);
      await tocar(tester, pestana('clasificacion'));

      await tocar(tester, find.byKey(const ValueKey('boton-temporadas')));

      expect(find.byKey(const ValueKey('sin-temporadas')), findsOneWidget);
    });

    testWidgets('el título de la clasificación cuenta cuánto falta si la temporada tiene fecha', (tester) async {
      final falsa = ClasificacionFalsa()
        ..tablaDeLaClasificacion = TablaDeClasificacion.desdeJson(
          tablaJson([filaJson(1, 'ana', rangoJson('oro', 3, 45))], temporada: 3, termina: finDeDiaDentroDe(4)),
        );
      await _abrir(tester, falsa);
      await tocar(tester, pestana('clasificacion'));

      expect(tester.widget<Text>(find.byKey(const ValueKey('termina-la-temporada'))).data, 'Termina en 4 días');
    });
  });

  group('El resumen de fin de temporada', () {
    MiClasificacion yoConResumen({String insignia = 'oro', int? puesto = 17}) => MiClasificacion.desdeJson(
      yoJson(
        'ana',
        rangoEnClasificacionJson(0),
        resumen: resumenJson(2, rangoJson('oro', 2, 45), puesto: puesto, insignia: insignia),
      ),
    );

    testWidgets('al abrir la app se muestra una vez, con la liga, el puesto, la insignia y el marco', (tester) async {
      final falsa = _conTabla()..miClasificacion = yoConResumen();

      await _abrir(tester, falsa);

      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('titulo-del-resumen'))).data, 'La temporada 2 terminó');
      expect(tester.widget<Text>(find.byKey(const ValueKey('resultado-del-resumen'))).data, 'Quedaste Oro II · 17.º de 140.');
      expect(find.text('T2 · Oro'), findsOneWidget);
      expect(find.textContaining('marco de Oro'), findsWidgets);
      expect(falsa.resumenesVistos, isEmpty, reason: 'todavía no lo cerró');

      await tocar(tester, find.byKey(const ValueKey('cerrar-resumen-de-temporada')));

      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsNothing);
      expect(falsa.resumenesVistos, [2]);
    });

    testWidgets('si se entra a una sala antes de que llegue, sale al volver al inicio y no tapa la sala', (
      tester,
    ) async {
      final falsa = _ConYoLento()..miClasificacion = yoConResumen();
      final salas = SalasFalsas();
      await abrirApp(tester, salas: salas, clasificacion: falsa, tamano: _tamano, conZonaSegura: true);
      await crearSala(tester, salas, vistaDePrueba());

      // Llega con la sala abierta: no se muestra encima del lobby (antes sí, y no se cerraba tocando afuera).
      falsa.listo.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsNothing);
      expect(falsa.resumenesVistos, isEmpty);

      salas.alRendirse = null; // el servidor contesta 204
      await tocar(tester, find.byKey(const ValueKey('boton-salir')));
      await tocar(tester, find.byKey(const ValueKey('confirmar-cerrar-sala')));

      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsOneWidget, reason: 'al volver al inicio');
      await tocar(tester, find.byKey(const ValueKey('cerrar-resumen-de-temporada')));
      expect(falsa.resumenesVistos, [2]);
    });

    testWidgets('quien no se clasificó ve que le faltaron partidas, sin insignia', (tester) async {
      final falsa = _conTabla()
        ..miClasificacion = MiClasificacion.desdeJson(
          yoJson('ana', rangoEnClasificacionJson(0), resumen: resumenJson(2, rangoEnClasificacionJson(3), puesto: null, insignia: null)),
        );

      await _abrir(tester, falsa);

      expect(find.textContaining('No llegaste a clasificarte'), findsOneWidget);
      expect(find.byKey(const ValueKey('nota-del-marco')), findsNothing);
    });

    testWidgets('sin resumen pendiente no sale nada', (tester) async {
      final falsa = _conTabla();

      await _abrir(tester, falsa);

      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsNothing);
      expect(falsa.resumenesVistos, isEmpty);
    });

    testWidgets('si el servidor no contesta, no molesta', (tester) async {
      final falsa = _conTabla()..miClasificacion = yoConResumen();
      falsa.error = ClasificacionFalsa.sinConexion;

      await _abrir(tester, falsa);

      expect(find.byKey(const ValueKey('resumen-de-temporada')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
