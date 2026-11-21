import 'package:brilliant/multijugador/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_salas.dart';

void main() {
  test('De cada jugador llegan sus casillas ocupadas, sus números y la de la última ronda', () {
    final jugador = JugadorEnSala.desdeJson(
      jugadorJson(
        'beto',
        ocupadas: ['A3', 'D1', 'E1'],
        numeros: {'A3': 3, 'D1': 3, 'E1': 1},
        ultima: 'D1',
      ),
    );

    expect(jugador.ocupadas, ['A3', 'D1', 'E1']);
    expect(jugador.numeros, {'A3': 3, 'D1': 3, 'E1': 1});
    expect(jugador.ultima, 'D1');
  });

  test('Con un servidor viejo, que no los manda, no hay casillas, números ni última', () {
    final json = jugadorJson('beto')
      ..remove('ocupadas')
      ..remove('numeros')
      ..remove('ultima');

    final jugador = JugadorEnSala.desdeJson(json);

    expect(jugador.ocupadas, isEmpty);
    expect(jugador.numeros, isEmpty);
    expect(jugador.ultima, isNull);
  });

  test('Con un servidor de antes de los números, que manda las casillas sin ellos, se ven '
      'las casillas igual', () {
    final json = jugadorJson('beto', ocupadas: ['A3'])..remove('numeros');

    final jugador = JugadorEnSala.desdeJson(json);

    expect(jugador.ocupadas, ['A3']);
    expect(jugador.numeros, isEmpty);
  });

  test('Un número en una casilla fuera del tablero es una respuesta rara', () {
    expect(
      () => VistaDeSala.desdeJson(
        vistaJson(
          estado: 'jugando',
          ronda: 1,
          dados: const [1, 3],
          jugadores: [
            jugadorJson('ana', anfitrion: true),
            jugadorJson('beto', ocupadas: ['A3'], numeros: {'Z9': 3}),
          ],
        ),
      ),
      throwsFormatException,
    );
  });
}
