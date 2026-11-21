import 'package:brilliant/ui/widgets/tablero_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

/// Con cada segundo solo cambia la cuenta regresiva: la partida (el tablero, los dados,
/// los tableros de los demás) no se vuelve a dibujar, así nada se traba.
void main() {
  testWidgets('Con cada segundo baja el reloj, pero el tablero no se vuelve a armar', (
    tester,
  ) async {
    final salas = SalasFalsas();
    var ahora = DateTime(2026, 11, 21, 12);
    await abrirSalaSola(tester, salas, ahora: () => ahora);
    await crearSala(tester, salas, partidaEnJuego());
    final tablero = tester.widget<TableroWidget>(find.byType(TableroWidget));
    final reloj = find.byKey(const ValueKey('tiempo-de-la-ronda'));
    expect(tester.widget<Text>(reloj).data, '60 s');

    // La sala contesta siempre lo mismo ("no cambió nada"): solo avanza la hora.
    for (var i = 0; i < 3; i++) {
      ahora = ahora.add(const Duration(seconds: 1));
      await pasarSegundos(tester, 1);
    }

    expect(tester.widget<Text>(reloj).data, '57 s');
    expect(
      identical(tester.widget<TableroWidget>(find.byType(TableroWidget)), tablero),
      isTrue,
      reason: 'el tablero es el mismo: no se volvió a dibujar',
    );
  });

  testWidgets('Cuando llega una sala nueva, sí', (tester) async {
    final salas = SalasFalsas();
    await abrirSalaSola(tester, salas);
    await crearSala(tester, salas, partidaEnJuego());
    final tablero = tester.widget<TableroWidget>(find.byType(TableroWidget));

    salas.vista = partidaEnJuego(
      version: 9,
      accion: 'coloco',
      tablero: const {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2, 'D1': 3},
    );
    await pasarSegundos(tester, 1);

    final nuevo = tester.widget<TableroWidget>(find.byType(TableroWidget));
    expect(identical(nuevo, tablero), isFalse);
    expect(celdaEn(tester, 'D1').celda.valor, 3);
  });
}
