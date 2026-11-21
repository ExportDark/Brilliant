import 'package:brilliant/ui/pantallas/multijugador/tablero_chico.dart';
import 'package:brilliant/ui/widgets/explicacion_de_jugada.dart';
import 'package:brilliant/ui/widgets/tablero_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../../animacion/ayudantes_animacion.dart';
import '../../ayudantes_pantallas.dart';

const _iniciales = {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2};

final _aviso = find.byKey(const ValueKey('aviso-de-zona'));

String? _textoDelAviso(WidgetTester tester) => tester.any(_aviso)
    ? tester.widget<Text>(find.descendant(of: _aviso, matching: find.byType(Text))).data
    : null;

/// Una ronda de la partida, con los puestos que se le pasen a la zona azul (4) y a la gris
/// (10).
dynamic _ronda(
  int ronda, {
  List<Map<String, dynamic>> azul = const [],
  List<Map<String, dynamic>> gris = const [],
  String estado = 'jugando',
  Map<String, dynamic>? resultado,
}) =>
    vistaDePrueba(
      version: ronda,
      estado: estado,
      ronda: ronda,
      dados: const [1, 3],
      segundosRestantes: 60,
      tablero: _iniciales,
      jugadores: [jugadorJson('ana', anfitrion: true), jugadorJson('beto')],
      zonas: [
        zonaJson(id: 4, tipo: 'azul', color: 'azul', casillas: ['C1', 'C2'], puestos: azul, puntosPorPuesto: [7, 5, 3]),
        zonaJson(id: 10, tipo: 'gris', color: 'gris', casillas: ['D1', 'D7'], puestos: gris, puntosPorPuesto: [5, 3, 2]),
      ],
      resultado: resultado,
    );

Future<SalasFalsas> _enLaRonda(WidgetTester tester, dynamic vista) async {
  final salas = SalasFalsas();
  await abrirMultijugador(tester, salas);
  await crearSala(tester, salas, vista);
  return salas;
}

/// Que la sala conteste [vista] y la app la vea, sin dejar pasar más tiempo.
Future<void> _llega(WidgetTester tester, SalasFalsas salas, dynamic vista) async {
  salas.vista = vista;
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('Cuando otro llena una zona, se avisa arriba con su puesto y sus puntos, y el '
      'aviso se va solo', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(tester, salas, _ronda(3, gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}]));

    expect(_textoDelAviso(tester), 'beto llenó una zona gris: 1.º, +5');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(_aviso, findsNothing);
  });

  testWidgets('Lo mío dice "Llenaste"; y si ya no daba puntos, "sin puntos"', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(tester, salas, _ronda(3, azul: [{'usuario': 'ana', 'puesto': 2, 'ronda': 2}]));
    expect(_textoDelAviso(tester), 'Llenaste una zona azul: 2.º, +5');
    await tester.pump(const Duration(seconds: 3));

    await _llega(
      tester,
      salas,
      _ronda(4, azul: [
        {'usuario': 'ana', 'puesto': 2, 'ronda': 2},
        {'usuario': 'beto', 'puesto': 4, 'ronda': 3},
      ]),
    );
    expect(_textoDelAviso(tester), 'beto llenó una zona azul: 4.º, sin puntos');
  });

  testWidgets('Si se llenan varias en la misma ronda, salen de a una', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(
      tester,
      salas,
      _ronda(
        3,
        azul: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}],
        gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}],
      ),
    );
    final primero = _textoDelAviso(tester);
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 400));
    final segundo = _textoDelAviso(tester);

    expect({primero, segundo}, {
      'beto llenó una zona azul: 1.º, +7',
      'beto llenó una zona gris: 1.º, +5',
    });
  });

  testWidgets('Al entrar a una partida ya empezada no se avisa lo que ya pasó', (tester) async {
    await _enLaRonda(tester, _ronda(5, gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}]));
    await tester.pump(const Duration(milliseconds: 400));

    expect(_aviso, findsNothing);
  });

  testWidgets('En el resultado no se avisa: el final ya lo dice', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(
      tester,
      salas,
      _ronda(
        3,
        estado: 'terminada',
        gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}],
        resultado: {
          'motivo': 'meta_alcanzada',
          'ganadores': ['beto'],
          'ranking': [
            {'usuario': 'beto', 'estado': 'activo', 'puntos': 26, 'primeros': 3},
            {'usuario': 'ana', 'estado': 'activo', 'puntos': 10, 'primeros': 1},
          ],
        },
      ),
    );

    expect(_aviso, findsNothing);
  });

  testWidgets('Mientras se avisa, la zona parpadea en el tablero chico de quien la llenó; '
      'después, nada', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(tester, salas, _ronda(3, gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}]));
    final beto = tester.widget<TableroChico>(find.byKey(const ValueKey('tablero-chico-beto')));
    expect(beto.resaltadas, {'D1', 'D7'});

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TableroChico>(find.byKey(const ValueKey('tablero-chico-beto'))).resaltadas,
      isEmpty,
    );
  });

  testWidgets('El aviso es una píldora encima de la indicación: no tapa la ronda, el reloj, '
      'mis puntos, los tableros de los demás ni mi tablero; y se va a los 2 s', (tester) async {
    final salas = await _enLaRonda(tester, _ronda(2));

    await _llega(tester, salas, _ronda(3, gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}]));
    await tester.pump(const Duration(milliseconds: 300));

    final aviso = tester.getRect(_aviso);
    final indicacion = tester.getRect(find.byType(LineaDeIndicacion));
    expect(indicacion.overlaps(aviso), isTrue, reason: 'va sobre la indicación');
    for (final (nombre, finder) in [
      ('la ronda y el reloj', find.byKey(const ValueKey('ronda-y-tiempo'))),
      ('mis puntos', find.byKey(const ValueKey('mis-puntos'))),
      ('el tablero de beto', find.byKey(const ValueKey('tablero-de-beto'))),
      ('mi tablero', find.byType(TableroWidget)),
    ]) {
      expect(tester.getRect(finder).overlaps(aviso), isFalse, reason: 'tapa $nombre');
    }

    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(_aviso, findsNothing);
  });

  testWidgets('Con "Quitar animaciones", el aviso aparece entero, sin el pop', (tester) async {
    conMovimientoReducido(tester);
    final salas = await _enLaRonda(tester, _ronda(2));

    salas.vista = _ronda(3, gris: [{'usuario': 'beto', 'puesto': 1, 'ronda': 2}]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();

    expect(_aviso, findsOneWidget);
    for (final escala in tester.widgetList<ScaleTransition>(
      find.ancestor(of: _aviso, matching: find.byType(ScaleTransition)),
    )) {
      expect(escala.scale.value, 1);
    }
  });
}
