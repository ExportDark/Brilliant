import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../../multijugador/ayudantes_cola.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

const _codigo = 'K7M4QX';

final _terminada = vistaDePrueba(
  codigo: _codigo,
  estado: 'terminada',
  resultado: {
    'motivo': 'tablero_lleno',
    'ganadores': ['ana'],
    'ranking': [
      {'usuario': 'ana', 'estado': 'activo', 'puntos': 17, 'primeros': 2},
      {'usuario': 'beto', 'estado': 'activo', 'puntos': 12, 'primeros': 1},
    ],
  },
);

PartidaDeJugador _partida({int? cambio, Map<String, dynamic>? antes, Map<String, dynamic>? despues}) =>
    PartidaDeJugador.desdeJson(partidaJson(codigo: _codigo, cambio: cambio, antes: antes, despues: despues));

/// Termina una partida en línea y deja que el resultado pida cómo le fue a "ana".
Future<ClasificacionFalsa> _terminar(WidgetTester tester, ClasificacionFalsa falsa) async {
  final salas = SalasFalsas();
  final cola = ColaFalsa();
  await abrirApp(tester, salas: salas, clasificacion: falsa, cola: cola);
  await jugarUnaPartidaDeLaCola(tester, cola: cola, salas: salas, vista: _terminada);
  return falsa;
}

String _texto(WidgetTester tester, String clave) =>
    tester.widget<Text>(find.byKey(ValueKey(clave))).data!;

/// Una clasificación que contesta la partida pero no "mi rango" (sin conexión justo ahí).
class _ClasificacionSinYo extends ClasificacionFalsa {
  @override
  Future<MiClasificacion> yo() async {
    llamadas.add('yo');
    throw ClasificacionFalsa.sinConexion;
  }
}

void main() {
  final tarjeta = find.byKey(const ValueKey('tarjeta-clasificatoria'));

  testWidgets('Con LP ganados, dice cuántos y en qué rango quedó', (tester) async {
    final falsa = ClasificacionFalsa()
      ..partidas[_codigo] = _partida(cambio: 18, antes: rangoJson('plata', 3, 27), despues: rangoJson('plata', 3, 45));

    await _terminar(tester, falsa);

    expect(falsa.llamadas, contains('partida $_codigo'));
    expect(tarjeta, findsOneWidget);
    expect(_texto(tester, 'cambio-de-lp'), '+18 LP');
    expect(_texto(tester, 'detalle-clasificatoria'), 'Plata III · 45 LP');
  });

  testWidgets('Si subió de división, lo celebra', (tester) async {
    final falsa = ClasificacionFalsa()
      ..partidas[_codigo] = _partida(cambio: 20, antes: rangoJson('plata', 1, 90), despues: rangoJson('oro', 5, 10));

    await _terminar(tester, falsa);

    expect(_texto(tester, 'detalle-clasificatoria'), '¡Subiste a Oro V!');
  });

  testWidgets('Si bajó de división, lo dice', (tester) async {
    final falsa = ClasificacionFalsa()
      ..partidas[_codigo] = _partida(cambio: -14, antes: rangoJson('oro', 5, 5), despues: rangoJson('plata', 1, 75));

    await _terminar(tester, falsa);

    expect(_texto(tester, 'cambio-de-lp'), '−14 LP');
    expect(_texto(tester, 'detalle-clasificatoria'), 'Bajaste a Plata I.');
  });

  testWidgets('En las partidas de clasificación dice cuántas lleva (lo dice mi rango, no el perfil entero)', (
    tester,
  ) async {
    // Sin perfil en la falsa: si la escena lo pidiera, no sabría cuántas lleva.
    final falsa = ClasificacionFalsa()
      ..partidas[_codigo] = _partida()
      ..miClasificacion = MiClasificacion.desdeJson(yoJson('ana', rangoEnClasificacionJson(3)));

    await _terminar(tester, falsa);

    expect(_texto(tester, 'cambio-de-lp'), 'Clasificación');
    expect(_texto(tester, 'detalle-clasificatoria'), 'Partida de clasificación 3 de 5.');
  });

  testWidgets('Si no se puede saber cuántas lleva, la tarjeta sale igual (antes desaparecía)', (tester) async {
    final falsa = _ClasificacionSinYo()..partidas[_codigo] = _partida();

    await _terminar(tester, falsa);

    expect(_texto(tester, 'cambio-de-lp'), 'Clasificación');
    expect(_texto(tester, 'detalle-clasificatoria'), 'Esta partida cuenta para tu clasificación.');
  });

  testWidgets('Con la quinta entra a su primera liga y se le dice cuál', (tester) async {
    final falsa = ClasificacionFalsa()..partidas[_codigo] = _partida(despues: rangoJson('plata', 4, 0));

    await _terminar(tester, falsa);

    expect(_texto(tester, 'cambio-de-lp'), '¡Clasificado!');
    expect(_texto(tester, 'detalle-clasificatoria'), contains('quedaste en Plata IV'));
  });

  testWidgets('Si la partida todavía no está guardada, se vuelve a pedir y aparece', (tester) async {
    final falsa = ClasificacionFalsa()
      ..noEncontradasAntes = 2
      ..partidas[_codigo] = _partida(cambio: 8, antes: rangoJson('oro', 2, 30), despues: rangoJson('oro', 2, 38));

    await _terminar(tester, falsa);
    await pasarSegundos(tester, 3);

    expect(falsa.llamadas.where((l) => l == 'partida $_codigo'), hasLength(3));
    expect(_texto(tester, 'cambio-de-lp'), '+8 LP');
    expect(find.text('Calculando tu rango…'), findsNothing);
  });

  testWidgets('Si nunca aparece, se deja de pedir y la tarjeta no estorba', (tester) async {
    final falsa = ClasificacionFalsa();

    await _terminar(tester, falsa);
    await pasarSegundos(tester, 6);

    expect(falsa.llamadas.where((l) => l == 'partida $_codigo'), hasLength(4), reason: 'y no más');
    expect(find.text('Calculando tu rango…'), findsNothing);
    expect(tarjeta, findsNothing);
    expect(find.text('¡Ganaste!'), findsOneWidget, reason: 'el resultado se ve igual');
  });

  for (final (nombre, error) in [
    ('sin conexión', const SinConexion()),
    ('una respuesta rara', const RespuestaRara(200)),
  ]) {
    testWidgets('Con $nombre, la tarjeta no aparece y el resultado se ve igual', (tester) async {
      final falsa = ClasificacionFalsa()..error = error;

      await _terminar(tester, falsa);
      await tester.pumpAndSettle();

      expect(tarjeta, findsNothing);
      expect(find.text('Calculando tu rango…'), findsNothing);
      expect(find.text('¡Ganaste!'), findsOneWidget);
    });
  }

  group('La tarjeta se ve sin desbordarse, cargando y con el resultado', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final falsa = ClasificacionFalsa()
          ..noEncontradasAntes = 1
          ..partidas[_codigo] = _partida(
            cambio: 20,
            antes: rangoJson('diamante', 1, 95),
            despues: rangoJson('maestro', null, 15),
          );
        final salas = SalasFalsas();
        final cola = ColaFalsa();
        await abrirApp(tester, salas: salas, clasificacion: falsa, tamano: tamano, cola: cola);
        await jugarUnaPartidaDeLaCola(tester, cola: cola, salas: salas, vista: _terminada);
        expect(tester.takeException(), isNull, reason: 'cargando');

        await pasarSegundos(tester, 2);

        expect(tarjeta, findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'con el resultado');
      });
    }
  });

  testWidgets('Contra bots y en la WiFi no hay tarjeta: fuera del inicio en línea ni siquiera '
      'hay con quién hablar (si la quisiera, fallaría)', (tester) async {
    final salas = SalasFalsas();
    await abrirSalaSola(tester, salas);
    await crearSala(tester, salas, _terminada);

    expect(tester.takeException(), isNull);
    expect(tarjeta, findsNothing);
    expect(find.text('Calculando tu rango…'), findsNothing);
    expect(find.text('¡Ganaste!'), findsOneWidget);
  });

  testWidgets('Una sala con código del servidor es amistosa: no cuenta, no pide nada y lo dice', (tester) async {
    final falsa = ClasificacionFalsa();
    final salas = SalasFalsas();
    await abrirApp(tester, salas: salas, clasificacion: falsa);
    await crearSala(tester, salas, _terminada);

    expect(falsa.llamadas, isNot(contains('partida $_codigo')), reason: 'no se pide cómo le fue');
    expect(tarjeta, findsNothing);
    expect(find.byKey(const ValueKey('tarjeta-amistosa')), findsOneWidget);
    expect(find.textContaining('Partida amistosa'), findsOneWidget);
    expect(find.text('¡Ganaste!'), findsOneWidget);
  });

  group('Una partida anulada (alguien se fue antes de la ronda 3)', () {
    PartidaDeJugador anulada({String estado = 'activo', int? cambio, Map<String, dynamic>? antes, Map<String, dynamic>? despues}) =>
        PartidaDeJugador.desdeJson({
          ...partidaJson(codigo: _codigo, estado: estado, cambio: cambio, antes: antes, despues: despues),
          'anulada': true,
        });

    testWidgets('a quien se quedó no le cambia nada, y se lo dice', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = anulada(cambio: 0, antes: rangoJson('oro', 2, 40), despues: rangoJson('oro', 2, 40));

      await _terminar(tester, falsa);

      expect(_texto(tester, 'cambio-de-lp'), 'Partida anulada');
      expect(_texto(tester, 'detalle-clasificatoria'), 'Alguien se fue al empezar: no ganas ni pierdes LP.');
    });

    testWidgets('en clasificación, dice que no cuenta', (tester) async {
      final falsa = ClasificacionFalsa()..partidas[_codigo] = anulada();

      await _terminar(tester, falsa);

      expect(_texto(tester, 'cambio-de-lp'), 'Partida anulada');
      expect(_texto(tester, 'detalle-clasificatoria'), contains('no cuenta para tu clasificación'));
    });

    testWidgets('a quien se fue le baja el LP igual, y se lo dice', (tester) async {
      final falsa = ClasificacionFalsa()
        ..partidas[_codigo] = anulada(
          estado: 'se_rindio',
          cambio: -20,
          antes: rangoJson('oro', 2, 40),
          despues: rangoJson('oro', 2, 20),
        );

      await _terminar(tester, falsa);

      expect(_texto(tester, 'cambio-de-lp'), '−20 LP');
      expect(_texto(tester, 'detalle-clasificatoria'), 'Te fuiste al empezar la partida.');
    });
  });
}
