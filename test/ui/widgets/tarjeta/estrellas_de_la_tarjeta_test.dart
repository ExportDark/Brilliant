import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/tarjeta_de_mapa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Cada tarjeta de mapa lleva las estrellas en sus 6 casillas iniciales, como la '
      'tarjeta de verdad', (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TarjetaDeMapa.rejilla(tarjeta: (mapa) => TarjetaDeMapa(mapa: mapa)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final mapa in mapas) {
      final tarjeta = find.byKey(ValueKey('mapa-${mapa.nivel}'));
      final conEstrella = {
        for (final celda in tester.widgetList<CeldaWidget>(
          find.descendant(of: tarjeta, matching: find.byType(CeldaWidget)),
        ))
          if (tester.any(
            find.descendant(of: find.byWidget(celda), matching: find.byType(EstrellaDeInicial)),
          ))
            celda.celda.posicion.notacion,
      };
      expect(conEstrella, mapa.casillasIniciales.toSet(), reason: mapa.nombre);
    }
  });
}
