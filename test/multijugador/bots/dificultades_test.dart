import 'dart:math';

import 'package:brilliant/multijugador/bots/bot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_bots.dart';

/// Los bots juegan partidas enteras sin mandar nada inválido, y la dificultad se nota.
/// Todo con semillas fijas: siempre da lo mismo.
void main() {
  test('En partidas de 2 a 6 bots de todas las dificultades, en los 4 mapas, ningún bot '
      'manda nada inválido y todas terminan', () {
    final azar = Random(42);
    for (var i = 0; i < 40; i++) {
      final cuantos = 2 + i % 5;
      final jugadores = {
        for (var j = 0; j < cuantos; j++)
          'bot$j': Bot(Dificultad.values[azar.nextInt(3)], azar: Random(i * 10 + j)),
      };
      final fin = jugarPartida(jugadores, nivel: i % 4 + 1, semilla: i);
      expect(fin.rechazos, 0, reason: 'partida $i');
      expect(fin.ganadores, isNotEmpty, reason: 'partida $i');
      expect(['meta_alcanzada', 'tablero_lleno', 'sin_jugadas'], contains(fin.motivo));
    }
  });

  test('Normal le gana a Fácil en más del 60 % de 200 partidas', () {
    expect(fraccionDeVictorias(Dificultad.normal, Dificultad.facil, partidas: 200), greaterThan(0.6));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('Difícil le gana a Normal en más del 60 % de 200 partidas', () {
    expect(
      fraccionDeVictorias(Dificultad.dificil, Dificultad.normal, partidas: 200, semilla: 5000),
      greaterThan(0.6),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('Los nombres de los bots nunca son el del jugador, ni se repiten', () {
    expect(nombresDeBots('ana', 5), hasLength(5));
    expect(nombresDeBots('Tito', 5), isNot(contains('Tito')));
    expect(nombresDeBots('tito', 5), isNot(contains('Tito')));
    expect(nombresDeBots('ana', 5).toSet(), hasLength(5));
  });
}
