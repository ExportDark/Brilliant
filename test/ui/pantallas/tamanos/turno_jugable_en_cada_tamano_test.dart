import 'package:brilliant/modelo/mapa.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

void main() {
  group('En la partida, se puede jugar una ronda entera', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre (${tamano.width.toInt()}×${tamano.height.toInt()})', (tester) async {
        final salas = SalasFalsas();
        await abrirMultijugador(tester, salas, tamano: tamano);
        // Con el 4 de ancla (en C1) y el 3, B1 está junto al 4.
        await crearSala(
          tester,
          salas,
          rondaConLasReglas(nivel: 1, tablero: inicialesDePrueba(nivel1)),
        );

        // En pantallas bajas, los dados o la casilla pueden quedar abajo: `tocar` hace
        // scroll como una persona.
        await tocar(tester, dadoEn(0));
        await tocar(tester, casillaTocable('B1'));

        expect(salas.llamadas, contains('jugar 1 4 B1'));
      });
    }
  });
}
