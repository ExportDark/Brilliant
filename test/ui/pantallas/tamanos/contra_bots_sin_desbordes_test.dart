import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ayudantes_pantallas.dart';

void main() {
  group('"Jugar con otros" y "Contra bots" se abren sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      final medidas = '${tamano.width.toInt()}×${tamano.height.toInt()}';

      testWidgets('en $nombre ($medidas)', (tester) async {
        await abrirApp(tester, sinConexion: true, tamano: tamano);
        await tocar(tester, find.byKey(const ValueKey('boton-multijugador')));
        expect(tester.takeException(), isNull, reason: '"Jugar con otros"');

        await tocar(tester, find.byKey(const ValueKey('opcion-contra-bots')));
        expect(tester.takeException(), isNull, reason: '"Contra bots"');
        expect(cabeALoAncho(tester, find.byKey(const ValueKey('cuantos-bots'))), isTrue);
        expect(cabeALoAncho(tester, find.byKey(const ValueKey('dificultad'))), isTrue);

        await tocar(tester, find.byKey(const ValueKey('boton-empezar-contra-bots')));
        expect(tester.takeException(), isNull, reason: 'el reparto contra bots');
      });
    }
  });
}
