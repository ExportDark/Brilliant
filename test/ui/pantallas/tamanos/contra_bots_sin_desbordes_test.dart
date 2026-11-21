import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ayudantes_pantallas.dart';

/// Si [objetivo] se ve entero en la pantalla, sin desplazar nada.
bool seVeEntero(WidgetTester tester, Finder objetivo) {
  final rect = tester.getRect(objetivo);
  final pantalla = tester.view.physicalSize / tester.view.devicePixelRatio;
  return rect.left >= 0 &&
      rect.top >= 0 &&
      rect.right <= pantalla.width &&
      rect.bottom <= pantalla.height;
}

void main() {
  group('"Contra bots" cabe en una pantalla, sin bajar para empezar, y no se desborda', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      final medidas = '${tamano.width.toInt()}×${tamano.height.toInt()}';

      testWidgets('en $nombre ($medidas)', (tester) async {
        await abrirApp(tester, sinConexion: true, tamano: tamano);
        expect(tester.takeException(), isNull, reason: 'el inicio sin conexión');

        await tocar(tester, find.byKey(const ValueKey('opcion-contra-bots')));
        expect(tester.takeException(), isNull, reason: '"Contra bots"');
        expect(find.textContaining('Sin reloj'), findsNothing);

        // Sin desplazar nada: "Empezar" siempre a la vista y, desde 360×640, todo.
        expect(seVeEntero(tester, find.byKey(const ValueKey('boton-empezar-contra-bots'))), isTrue);
        if (tamano.width >= 360 && tamano.height >= 640) {
          for (final clave in ['mapa-1', 'mapa-4', 'cuantos-bots', 'dificultad']) {
            expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
          }
        }

        await tocar(tester, find.byKey(const ValueKey('boton-empezar-contra-bots')));
        expect(tester.takeException(), isNull, reason: 'el reparto contra bots');
      });
    }
  });
}
