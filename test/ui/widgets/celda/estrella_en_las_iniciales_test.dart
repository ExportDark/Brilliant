import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:brilliant/modelo/tablero.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/tablero_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Las casillas que llevan estrella, en notación del manual.
Set<String> _conEstrella(WidgetTester tester) => {
      for (final celda in tester.widgetList<CeldaWidget>(find.byType(CeldaWidget)))
        if (tester.any(
          find.descendant(of: find.byWidget(celda), matching: find.byType(EstrellaDeInicial)),
        ))
          celda.celda.posicion.notacion,
    };

EstrellaDeInicial _estrellaDe(WidgetTester tester, String notacion) => tester.widget(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is CeldaWidget && w.celda.posicion.notacion == notacion,
        ),
        matching: find.byType(EstrellaDeInicial),
      ),
    );

Future<void> _mostrar(WidgetTester tester, Widget tablero) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: tablero))));
  await tester.pumpAndSettle();
}

void main() {
  for (final mapa in mapas) {
    testWidgets('${mapa.nombre}: solo las 6 iniciales llevan estrella, vacías en contorno y, '
        'con su número, llenas: así se ven toda la partida', (tester) async {
      final vacio = Tablero.desdeMapa(mapa);
      await _mostrar(tester, TableroWidget(tablero: vacio));
      expect(_conEstrella(tester), mapa.casillasIniciales.toSet());
      for (final casilla in mapa.casillasIniciales) {
        expect(_estrellaDe(tester, casilla).llena, isFalse, reason: casilla);
        expect(_estrellaDe(tester, casilla).encendida, isFalse, reason: casilla);
      }

      // Con los números ya puestos y otros anotados, siguen las mismas estrellas.
      final jugado = vacio.conValores({
        for (final (i, casilla) in mapa.casillasIniciales.indexed)
          Posicion.desdeNotacion(casilla): i + 1,
      });
      await _mostrar(tester, TableroWidget(tablero: jugado));
      expect(_conEstrella(tester), mapa.casillasIniciales.toSet());
      for (final casilla in mapa.casillasIniciales) {
        expect(_estrellaDe(tester, casilla).llena, isTrue, reason: casilla);
      }
    });
  }

  testWidgets('La casilla seleccionada enciende su estrella; las demás no', (tester) async {
    final tablero = Tablero.desdeMapa(nivel1);
    await _mostrar(tester, TableroWidget(tablero: tablero, seleccionada: Posicion.desdeNotacion('F2')));

    expect(_estrellaDe(tester, 'F2').encendida, isTrue);
    for (final casilla in nivel1.casillasIniciales.where((c) => c != 'F2')) {
      expect(_estrellaDe(tester, casilla).encendida, isFalse, reason: casilla);
    }
  });
}
