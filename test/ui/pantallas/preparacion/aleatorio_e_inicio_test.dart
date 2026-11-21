import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ayudantes_pantallas.dart';

void main() {
  testWidgets('PantallaPreparacion: Aleatorio y luego Inicio manda a la sala los 6 números, '
      'uno en cada casilla inicial', (tester) async {
    Map<Posicion, int>? mandado;
    await abrirPreparacion(tester, alConfirmar: (valores) => mandado = valores);

    await tocar(tester, find.widgetWithText(TextButton, 'Aleatorio'));
    await tocar(tester, find.widgetWithText(FilledButton, 'Inicio'));

    expect(mandado?.keys.map((p) => p.notacion).toSet(), nivel1.casillasIniciales.toSet());
    expect(mandado?.values.toSet(), {1, 2, 3, 4, 5, 6});
  });
}
