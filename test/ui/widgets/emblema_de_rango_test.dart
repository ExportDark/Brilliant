import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/ui/widgets/emblema_de_rango.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../clasificacion/ayudantes_clasificacion.dart';

Future<void> _mostrar(WidgetTester tester, RangoDeJugador? rango, {double tamano = 44}) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: EmblemaDeRango(rango: rango, tamano: tamano)))));

void main() {
  testWidgets('Cada liga tiene su emblema: el número de su división, la estrella de Maestro y '
      'el trofeo de Retador', (tester) async {
    for (final (liga, division, texto) in [
      ('bronce', 5, 'V'),
      ('plata', 4, 'IV'),
      ('oro', 3, 'III'),
      ('platino', 2, 'II'),
      ('diamante', 1, 'I'),
    ]) {
      await _mostrar(tester, RangoDeJugador.desdeJson(rangoJson(liga, division, 10)));
      expect(find.text(texto), findsOneWidget, reason: '$liga $division');
    }
    await _mostrar(tester, RangoDeJugador.desdeJson(rangoJson('maestro', null, 10)));
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    await _mostrar(tester, RangoDeJugador.desdeJson(rangoJson('retador', null, 400)));
    expect(find.byIcon(Icons.emoji_events_rounded), findsOneWidget);
  });

  testWidgets('Sin rango todavía es un escudo gris con "?", y el lector de pantalla dice el '
      'rango', (tester) async {
    await _mostrar(tester, RangoDeJugador.desdeJson(rangoEnClasificacionJson(2)));
    expect(find.text('?'), findsOneWidget);
    expect(find.bySemanticsLabel('En clasificación'), findsOneWidget);

    await _mostrar(tester, RangoDeJugador.desdeJson(rangoJson('oro', 2, 45)));
    expect(find.bySemanticsLabel('Oro II'), findsOneWidget);
  });

  testWidgets('Se dibuja en cualquier tamaño sin desbordar', (tester) async {
    for (final tamano in [16.0, 38.0, 96.0, 200.0]) {
      await _mostrar(tester, RangoDeJugador.desdeJson(rangoJson('platino', 3, 50)), tamano: tamano);
      expect(tester.takeException(), isNull, reason: '$tamano');
    }
  });
}
