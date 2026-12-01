import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../../multijugador/ayudantes_cola.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../../animacion/ayudantes_animacion.dart';
import '../../ayudantes_pantallas.dart';

const _codigo = 'K7M4QX';

VistaDeSalaTerminada _terminada({int jugadores = 2}) => vistaDePrueba(
  codigo: _codigo,
  estado: 'terminada',
  jugadores: [
    for (var i = 0; i < jugadores; i++) jugadorJson(i == 0 ? 'ana' : 'rival$i', anfitrion: i == 0, puntos: 20 - i),
  ],
  resultado: {
    'motivo': 'tablero_lleno',
    'ganadores': ['ana'],
    'ranking': [
      for (var i = 0; i < jugadores; i++)
        {'usuario': i == 0 ? 'ana' : 'rival$i', 'estado': 'activo', 'puntos': 20 - i, 'primeros': i == 0 ? 2 : 0},
    ],
  },
);

typedef VistaDeSalaTerminada = dynamic;

PartidaDeJugador _partida({
  int? cambio,
  Map<String, dynamic>? antes,
  Map<String, dynamic>? despues,
  String? proteccion,
  String? movimiento,
}) => PartidaDeJugador.desdeJson(
  partidaJson(codigo: _codigo, cambio: cambio, antes: antes, despues: despues, proteccion: proteccion, movimiento: movimiento),
);

/// Termina una partida de la cola y se detiene apenas aparece el resultado (la escena todavía no empezó).
Future<ClasificacionFalsa> _hastaElResultado(
  WidgetTester tester,
  ClasificacionFalsa falsa, {
  int jugadores = 2,
  Size tamano = const Size(1000, 1400),
  bool conZonaSegura = false,
}) async {
  final salas = SalasFalsas();
  final cola = ColaFalsa();
  await abrirApp(tester, salas: salas, clasificacion: falsa, cola: cola, tamano: tamano, conZonaSegura: conZonaSegura);
  salas.vista = _terminada(jugadores: jugadores);
  cola.codigoDeLaSala = _codigo;
  await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));
  cola.actual = propuestaDePrueba();
  await pasarSegundos(tester, 1);
  // Sin dejar que todo se asiente (como hace `tocar`): así se ve la escena desde el principio.
  await tester.tap(find.byKey(const ValueKey('boton-aceptar-partida')));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(milliseconds: 100));
  return falsa;
}

String _texto(WidgetTester tester, String clave) => tester.widget<Text>(find.byKey(ValueKey(clave))).data!;

void main() {
  group('La escena de LP', () {
    testWidgets('empieza después de que se cierra el iris, y termina donde quedó: el número, la barra y el puesto', (
      tester,
    ) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45))
        ..miClasificacion = MiClasificacion.desdeJson(yoJson('ana', rangoJson('plata', 3, 45), puesto: 154, clasificados: 400));

      await _hastaElResultado(tester, falsa);

      // Ya hay resultado, pero la escena espera el iris: la barra todavía está donde estaba.
      expect(find.byKey(const ValueKey('tarjeta-clasificatoria')), findsOneWidget);
      expect(_texto(tester, 'lp-de-la-escena'), '27 / 100');
      expect(_texto(tester, 'cambio-de-lp'), '+18 LP');

      await tester.pumpAndSettle();

      expect(_texto(tester, 'lp-de-la-escena'), '45 / 100');
      expect(_texto(tester, 'detalle-clasificatoria'), 'Plata III · 45 LP');
      expect(_texto(tester, 'puesto-en-la-tabla'), '154.º del servidor');
      expect(falsa.llamadas, contains('yo'));
      expectQuieto(tester);
    });

    testWidgets('si los datos llegan tarde (el iris ya cerró), la escena empieza enseguida, sin volver a esperar', (
      tester,
    ) async {
      // La partida todavía no está guardada: se vuelve a pedir dos veces, de a 1 s (más que el iris).
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45))
        ..noEncontradasAntes = 2;

      await _hastaElResultado(tester, falsa);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(_texto(tester, 'lp-de-la-escena'), '27 / 100', reason: 'acaban de llegar');

      // El tiempo se mide con el reloj de los cuadros (antes, con uno de verdad: aquí casi no pasaba nada y
      // la escena esperaba otra vez el iris entero, 1,1 s).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_texto(tester, 'lp-de-la-escena'), isNot('27 / 100'), reason: 'ya arrancó');

      await tester.pumpAndSettle();
      expect(_texto(tester, 'lp-de-la-escena'), '45 / 100');
    });

    testWidgets('al subir de división, la barra llega a 100 y el emblema nuevo entra con su ¡ding!', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(
          cambio: 20,
          antes: rangoJson('plata', 1, 90),
          despues: rangoJson('oro', 5, 10),
          movimiento: 'sube',
        );

      await _hastaElResultado(tester, falsa);
      expect(find.byKey(const ValueKey('emblema-nuevo-Oro V')), findsNothing, reason: 'todavía el de antes');

      // A mitad de la escena: la barra llegó arriba y se da vuelta el emblema.
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_texto(tester, 'lp-de-la-escena'), isNot('90 / 100'), reason: 'ya se movió');

      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('emblema-nuevo-Oro V')), findsOneWidget);
      expect(_texto(tester, 'lp-de-la-escena'), '10 / 100');
      expect(_texto(tester, 'detalle-clasificatoria'), '¡Subiste a Oro V!');
      expectQuieto(tester);
    });

    testWidgets('al bajar de división, la barra se vacía y cae hasta donde quedó, sin ¡ding!', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(
          cambio: -14,
          antes: rangoJson('oro', 5, 5),
          despues: rangoJson('plata', 1, 75),
          movimiento: 'baja',
        );

      await _hastaElResultado(tester, falsa);
      expect(_texto(tester, 'lp-de-la-escena'), '5 / 100');
      await tester.pumpAndSettle();

      expect(_texto(tester, 'lp-de-la-escena'), '75 / 100');
      expect(_texto(tester, 'detalle-clasificatoria'), 'Bajaste a Plata I.');
      expect(find.byKey(const ValueKey('emblema-nuevo-Plata I')), findsNothing, reason: 'bajar no festeja');
      expectQuieto(tester);
    });

    testWidgets('con el colchón dice cuánto perdió de verdad y por qué no bajó, no los LP que tocaban', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(
          cambio: -5,
          antes: rangoJson('oro', 5, 5),
          despues: rangoJson('oro', 5, 0),
          proteccion: 'colchon',
        );

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(_texto(tester, 'cambio-de-lp'), '−5 LP');
      expect(_texto(tester, 'lp-de-la-escena'), '0 / 100');
      expect(find.byKey(const ValueKey('proteccion-de-lp')), findsOneWidget);
      expect(find.text('Colchón: no bajas de división'), findsOneWidget);
    });

    testWidgets('en Bronce V dice que no se baja más', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(
          cambio: -4,
          antes: rangoJson('bronce', 5, 4),
          despues: rangoJson('bronce', 5, 0),
          proteccion: 'suelo',
        );

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(find.text('No se baja de Bronce V'), findsOneWidget);
    });

    testWidgets('en Maestro no hay barra: los LP no tienen tope', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(cambio: 12, antes: rangoJson('maestro', null, 340), despues: rangoJson('maestro', null, 352));

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('barra-de-lp-de-la-escena')), findsNothing);
      expect(_texto(tester, 'lp-de-la-escena'), '352 LP');
    });

    testWidgets('en las partidas de clasificación no hay barra, solo cuántas lleva', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida()
        ..miClasificacion = MiClasificacion.desdeJson(yoJson('ana', rangoEnClasificacionJson(3)));

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('barra-de-lp-de-la-escena')), findsNothing);
      expect(_texto(tester, 'detalle-clasificatoria'), 'Partida de clasificación 3 de 5.');
    });

    testWidgets('una partida anulada no tiene escena ni barra', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = PartidaDeJugador.desdeJson({
          ...partidaJson(codigo: _codigo, cambio: 0, antes: rangoJson('oro', 2, 40), despues: rangoJson('oro', 2, 40)),
          'anulada': true,
        });

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('barra-de-lp-de-la-escena')), findsNothing);
      expect(find.byKey(const ValueKey('detalle-clasificatoria')), findsOneWidget);
    });

    testWidgets('con "Quitar animaciones" se ve de una vez cómo quedó', (tester) async {
      conMovimientoReducido(tester);
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45));

      await _hastaElResultado(tester, falsa);

      expect(_texto(tester, 'lp-de-la-escena'), '45 / 100');
    });

    testWidgets('si no hay mi puesto (el servidor no lo dice), la escena sale igual', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45))
        ..error = null;

      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('puesto-en-la-tabla')), findsNothing);
      expect(_texto(tester, 'lp-de-la-escena'), '45 / 100');
    });
  });

  group('El resultado en una hoja sin desplazar', () {
    setUpAll(cargarLasFuentes);

    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      testWidgets('con 6 jugadores y la escena, en $nombre: los botones a la vista', (tester) async {
        final falsa = ClasificacionFalsa()
          ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45));

        await _hastaElResultado(tester, falsa, jugadores: 6, tamano: tamano, conZonaSegura: true);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        if (tamano.height >= 800) expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['cartel-del-resultado', 'tarjeta-clasificatoria', 'boton-volver', 'fila-ana']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });
    }

    testWidgets('el ranking va por páginas y se llega a todos los jugadores', (tester) async {
      final falsa = ClasificacionFalsa()..partidas[_codigo] = _partida(cambio: 5, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 32));

      await _hastaElResultado(tester, falsa, jugadores: 6, tamano: const Size(360, 800), conZonaSegura: true);
      await tester.pumpAndSettle();
      await irALaPaginaCon(tester, find.byKey(const ValueKey('fila-rival5')), 'ranking');

      expect(find.byKey(const ValueKey('fila-rival5')), findsOneWidget);
    });

    testWidgets('tocar a un jugador abre su tablero en grande', (tester) async {
      final falsa = ClasificacionFalsa()..partidas[_codigo] = _partida(cambio: 5, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 32));
      await _hastaElResultado(tester, falsa);
      await tester.pumpAndSettle();

      await tocar(tester, find.byKey(const ValueKey('ver-tablero-rival1')));

      expect(find.byKey(const ValueKey('detalle-del-tablero')), findsWidgets);
    });
  });
}
