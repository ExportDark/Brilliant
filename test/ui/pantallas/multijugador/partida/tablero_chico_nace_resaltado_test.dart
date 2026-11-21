import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/pantallas/multijugador/tablero_chico.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../animacion/ayudantes_animacion.dart';

/// Un tablero chico que aparece con un aviso en curso (su zona resaltada) arranca su
/// parpadeo sin romperse: saber si hay que quitar animaciones no se puede leer en
/// `initState`.
void main() {
  for (final reducido in [false, true]) {
    testWidgets('Nace con la zona resaltada${reducido ? ', con "Quitar animaciones"' : ''}', (
      tester,
    ) async {
      if (reducido) conMovimientoReducido(tester);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: TableroChico(
                mapa: nivel2,
                usuario: 'beto',
                ocupadas: {'D1', 'D7'},
                resaltadas: {'D1', 'D7'},
                parpadeo: 1,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tester.widget<TableroChico>(find.byType(TableroChico)).resaltadas, {'D1', 'D7'});
    });
  }
}
