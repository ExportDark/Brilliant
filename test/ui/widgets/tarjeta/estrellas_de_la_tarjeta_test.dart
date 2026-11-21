import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/tarjeta_de_mapa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Cada tarjeta de mapa lleva su miniatura con las estrellas en sus 6 casillas '
      'iniciales, como la tarjeta de verdad, dibujada de una vez', (tester) async {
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
      final enLaTarjeta = find.descendant(
        of: find.byKey(ValueKey('mapa-${mapa.nivel}')),
        matching: find.byType(MiniaturaDeMapa),
      );
      final miniatura = tester.widget<MiniaturaDeMapa>(enLaTarjeta);
      expect(miniatura.mapa, same(mapa));
      expect(miniatura.conEstrella, mapa.casillasIniciales.toSet(), reason: mapa.nombre);

      // Lo que dibuja: 49 casillas (y la base), y una estrella por inicial.
      var estrellas = 0;
      var casillas = 0;
      expect(
        tester.renderObject(find.descendant(of: enLaTarjeta, matching: find.byType(CustomPaint))),
        paints
          ..everything((metodo, argumentos) {
            if (metodo == #drawPath) estrellas++;
            if (metodo == #drawRRect && (argumentos[1] as Paint).style == PaintingStyle.fill) {
              casillas++;
            }
            return true;
          }),
      );
      expect(estrellas, 6, reason: mapa.nombre);
      expect(casillas, 1 + 49, reason: '${mapa.nombre}: la base y las 49 casillas');
    }
    expect(find.byType(CeldaWidget), findsNothing, reason: 'sin casillas animadas');
  });
}
