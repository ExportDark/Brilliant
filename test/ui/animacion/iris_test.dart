import 'package:brilliant/ui/animacion/iris.dart';
import 'package:brilliant/ui/widgets/piezas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_animacion.dart';

/// El iris encima de una columna con la insignia del trofeo abajo a la derecha.
Widget conTrofeo({Object? disparador}) => MaterialApp(
  home: Scaffold(
    body: Iris.cierre(
      disparador: disparador,
      child: const Align(
        alignment: Alignment(0.6, 0.5),
        child: Insignia(icono: Icons.emoji_events_rounded),
      ),
    ),
  ),
);

RenderObject iris(WidgetTester tester) =>
    tester.renderObject(find.byKey(const ValueKey('iris')));

void main() {
  testWidgets(
    'Al terminar, el iris se cierra sobre el trofeo, se queda un instante y se '
    'vuelve a abrir',
    (tester) async {
      await tester.pumpWidget(conTrofeo());
      await tester.pumpWidget(conTrofeo(disparador: 'fin'));

      // En el medio, se queda alrededor del trofeo.
      await tester.pump(const Duration(milliseconds: 550));
      final pintor =
          tester
                  .widget<CustomPaint>(find.byKey(const ValueKey('iris')))
                  .painter!
              as TintaConHueco;
      final trofeo = tester.getCenter(find.byType(Insignia));
      final area = tester.getTopLeft(find.byType(Iris));
      expect((pintor.centro - (trofeo - area)).distance, lessThan(1));
      expect(pintor.radio, 52);

      await tester.pumpAndSettle();
      expect(
        tester.widget(find.byKey(const ValueKey('iris'))),
        isA<SizedBox>(),
      );
      expectQuieto(tester);
    },
  );

  testWidgets('La apertura se juega al aparecer si se pide (la partida en línea puede llegar '
      'de golpe)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Iris.apertura(
          disparador: 'sala',
          alAparecer: true,
          child: Text('Ronda 1'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(iris(tester), paints..path());

    await tester.pumpAndSettle();
    expect(tester.widget(find.byKey(const ValueKey('iris'))), isA<SizedBox>());
  });

  testWidgets('Sin disparador, o con movimiento reducido, no hay iris', (
    tester,
  ) async {
    await tester.pumpWidget(conTrofeo());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget(find.byKey(const ValueKey('iris'))), isA<SizedBox>());
    await tester.pumpAndSettle(); // la entrada de la insignia

    conMovimientoReducido(tester);
    await tester.pumpWidget(conTrofeo(disparador: 'fin'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget(find.byKey(const ValueKey('iris'))), isA<SizedBox>());
    expectQuieto(tester);
  });
}
