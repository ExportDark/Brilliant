import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// Rendirse, desconectarse y lo que cada uno ve del otro: `salas/tests/test_desconexion.py`
/// y `test_privacidad.py`, y que sin límites nadie queda fuera.
void main() {
  late Banco banco;
  setUp(() => banco = Banco());

  Map<String, Object?> resultado(String codigo, String usuario) =>
      banco.vista(codigo, usuario)['resultado']! as Map<String, Object?>;

  test('Con 9 segundos sin preguntar todavía está conectado; con más de 10, queda fuera', () {
    final codigo = banco.empezarPartida(['ana', 'beto', 'carla']);
    banco.pasarTiempo(codigo, ['ana', 'beto'], 9);
    expect(banco.jugador(codigo, 'ana', 'carla')['estado'], 'activo');

    banco.pasarTiempo(codigo, ['ana', 'beto'], 2);
    expect(banco.jugador(codigo, 'ana', 'carla')['estado'], 'desconectado');
    expect(banco.vista(codigo, 'ana')['estado'], 'jugando', reason: 'con tres, sigue');
  });

  test('Con dos jugadores, si uno se desconecta gana el otro', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.pasarTiempo(codigo, ['ana'], 12);
    final fin = resultado(codigo, 'ana');
    expect(fin['motivo'], 'ultimo_jugador');
    expect(fin['ganadores'], ['ana']);
  });

  test('Si el anfitrión se rinde a media partida, ganan los demás', () {
    final codigo = banco.empezarPartida(['ana', 'beto', 'carla']);
    expect(banco.motor.rendirse(codigo, 'ana'), isTrue, reason: 've el resultado');
    final fin = resultado(codigo, 'beto');
    expect(fin['motivo'], 'anfitrion_se_fue');
    expect(fin['ganadores'], ['beto', 'carla']);
    final ranking = (fin['ranking']! as List).cast<Map>();
    expect(ranking.last['usuario'], 'ana', reason: 'quien se fue, al final');
    expect(ranking.last['estado'], 'se_rindio');
  });

  test('Con tres, si se rinde uno que no es el anfitrión, la partida sigue y la ronda ya no '
      'lo espera', () {
    final codigo = banco.empezarPartida(['ana', 'beto', 'carla']);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    banco.motor.jugar(codigo, 'beto', 1, 1, 'D1');
    banco.motor.rendirse(codigo, 'carla');

    final vista = banco.vista(codigo, 'ana');
    expect(vista['estado'], 'jugando');
    expect(vista['ronda'], 2);
    expect(banco.jugador(codigo, 'ana', 'carla')['estado'], 'se_rindio');
    expectError(() => banco.motor.jugar(codigo, 'carla', 2, 1, 'D1'), 'no_activo');
  });

  test('En el lobby, quien deja de preguntar sale; si es el anfitrión, la sala se cierra', () {
    final codigo = banco.armarSala(['ana', 'beto', 'carla']);
    banco.pasarTiempo(codigo, ['ana', 'beto'], 12);
    expect(banco.vista(codigo, 'ana')['jugadores'], hasLength(2));

    banco.pasarTiempo(codigo, ['beto'], 12);
    expect(resultado(codigo, 'beto')['motivo'], 'sala_cerrada');
  });

  test('Sin límites, nadie queda fuera por no preguntar, ni en el lobby ni en la partida', () {
    final sinLimites = Banco(tiempos: const TiemposDeSala.sinLimites());
    final lobby = sinLimites.armarSala(['ana', 'beto']);
    sinLimites.reloj.avanzar(3600);
    expect(sinLimites.vista(lobby, 'ana')['jugadores'], hasLength(2));

    sinLimites.motor.empezar(lobby, 'ana');
    sinLimites.motor.preparar(lobby, 'ana', reparto);
    sinLimites.motor.preparar(lobby, 'beto', reparto);
    sinLimites.reloj.avanzar(3600);
    expect(sinLimites.jugador(lobby, 'ana', 'beto')['estado'], 'activo');
  });

  test('La vista solo trae el tablero entero de quien pregunta; de los demás, las casillas '
      'ocupadas con sus números, y la de la ronda en curso (ni su número) no hasta que '
      'termina', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');

    final deAna = banco.jugador(codigo, 'beto', 'ana');
    expect(deAna.containsKey('tablero'), isFalse);
    expect(deAna['ocupadas'], ['A3', 'B6', 'C4', 'E1', 'E7', 'F5'], reason: 'sin D1 todavía');
    expect((deAna['numeros']! as Map).keys.toList()..sort(), deAna['ocupadas']);
    expect((deAna['numeros']! as Map).containsKey('D1'), isFalse);
    expect(deAna['ultima'], isNull);
    expect((banco.yo(codigo, 'beto')['tablero']! as Map).containsKey('D1'), isFalse);

    banco.motor.jugar(codigo, 'beto', 1, 1, 'F1');
    final despues = banco.jugador(codigo, 'beto', 'ana');
    expect(despues['ocupadas'], contains('D1'));
    expect((despues['numeros']! as Map)['D1'], 3);
    expect(despues['ultima'], 'D1');
    // Las jugadas legales son solo de quien pregunta, y el panel de zonas no tiene números.
    final zonas = (banco.vista(codigo, 'beto')['zonas']! as List).cast<Map>();
    expect(zonas.every((z) => !z.containsKey('valores')), isTrue);
  });

  test('En la preparación no se ve nada del reparto de los demás', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    banco.motor.preparar(codigo, 'ana', reparto);
    expect(banco.jugador(codigo, 'beto', 'ana')['ocupadas'], isEmpty);
    expect(banco.jugador(codigo, 'beto', 'ana')['numeros'], isEmpty);
  });
}
