import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ayudantes_pantallas.dart';

/// Las casillas cuya estrella está encendida.
Set<String> _encendidas(WidgetTester tester) => {
      for (final celda in tester.widgetList<CeldaWidget>(find.byType(CeldaWidget)))
        if (tester
            .widgetList<EstrellaDeInicial>(
              find.descendant(of: find.byWidget(celda), matching: find.byType(EstrellaDeInicial)),
            )
            .any((estrella) => estrella.encendida))
          celda.celda.posicion.notacion,
    };

String? _regla(WidgetTester tester) {
  final regla = find.byKey(const ValueKey('regla-de-la-casilla'));
  return tester.any(regla) ? tester.widget<Text>(regla).data : null;
}

void main() {
  testWidgets('En el reparto, la estrella de la casilla que se toca se enciende, y queda en '
      'las que ya tienen número', (tester) async {
    await abrirPreparacion(tester);
    expect(find.text('Toca una casilla con estrella y elige su número.'), findsOneWidget);

    // Arranca con la primera inicial elegida.
    expect(_encendidas(tester), {nivel1.casillasIniciales.first});

    await tocar(tester, casillaTocable('E7'));
    expect(_encendidas(tester), {'E7'});

    await tocar(tester, find.byKey(const ValueKey('numero-6')));
    final e7 = tester.widget<EstrellaDeInicial>(
      find.descendant(of: dibujoDe('E7'), matching: find.byType(EstrellaDeInicial)),
    );
    expect(e7.llena, isTrue);
    expect(e7.encendida, isFalse, reason: 'la selección saltó a la siguiente vacía');
  });

  testWidgets('En el Nivel 4, al elegir una inicial naranja se dice qué números acepta; en las '
      'demás, nada', (tester) async {
    await abrirPreparacion(tester, mapa: nivel4);

    // Arranca con E1 elegida: la fila "4-6".
    expect(_regla(tester), 'Esta zona naranja solo acepta del 4 al 6.');

    await tocar(tester, casillaTocable('B7'));
    expect(_regla(tester), 'Esta zona naranja solo acepta del 1 al 3.');

    await tocar(tester, casillaTocable('C3'));
    expect(_regla(tester), isNull);
  });

  testWidgets('En el Nivel 1 ninguna inicial limita los números', (tester) async {
    await abrirPreparacion(tester);
    for (final casilla in nivel1.casillasIniciales) {
      await tocar(tester, casillaTocable(casilla));
      expect(_regla(tester), isNull, reason: casilla);
    }
  });
}
