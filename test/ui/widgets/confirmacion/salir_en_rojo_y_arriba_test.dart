import 'package:brilliant/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../multijugador/ayudantes_salas.dart';
import '../../pantallas/ayudantes_pantallas.dart';

void main() {
  testWidgets('Rendirse va en rojo con letra clara, y en un celular chico, donde los botones '
      'no caben en fila, va arriba de "Seguir jugando" y centrado', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas, tamano: tamanosDePantalla['celular chico']!);
    await crearSala(tester, salas, partidaEnJuego());
    await tocar(tester, find.byKey(const ValueKey('boton-rendirse')));

    final rendirme = find.widgetWithText(FilledButton, 'Rendirme');
    final estilo = tester.widget<FilledButton>(rendirme).style!;
    expect(estilo.backgroundColor!.resolve({}), Paleta.peligro);
    expect(estilo.foregroundColor!.resolve({}), Paleta.cartonClaro);

    final seguir = find.widgetWithText(TextButton, 'Seguir jugando');
    expect(tester.getCenter(rendirme).dy, lessThan(tester.getCenter(seguir).dy));
    expect(
      tester.getCenter(rendirme).dx,
      moreOrLessEquals(tester.getCenter(seguir).dx, epsilon: 1),
    );
  });
}
