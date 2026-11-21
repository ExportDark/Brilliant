import 'package:flutter_test/flutter_test.dart';

import '../ayudantes.dart';

void main() {
  test('Un número recién anotado suma sus vecinas a donde se puede jugar', () {
    // Con el 4 de C1 y un 4 nuevo en C2, y el 4 como dado ancla: junto a C1, B1 y D1;
    // junto a C2, B2 y C3. D2 toca a C2, pero la zona azul ya tiene dos 4 y no acepta
    // el 3.
    final tablero = tableroPartida1(ademas: {'C2': 4});

    expect(posiblesEn(tablero, ancla: 4, valor: 3), {'B1', 'D1', 'B2', 'C3'});
    expect(bloqueadasEn(tablero, ancla: 4, valor: 3), {'D2'});
  });
}
