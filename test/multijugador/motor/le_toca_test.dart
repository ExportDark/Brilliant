import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// `leToca` es lo que pregunta el conductor de los bots cada vez, sin armar la vista: tiene
/// que decir lo mismo que ella.
void main() {
  late Banco banco;

  setUp(() => banco = Banco());

  bool leToca(String codigo, String usuario) => banco.motor.leToca(codigo, usuario);

  /// Lo que dice la vista de [usuario]: le toca si sigue activo y le falta repartir o jugar.
  bool segunLaVista(String codigo, String usuario) {
    final vista = banco.vista(codigo, usuario);
    final yo = vista['yo']! as Map<String, Object?>;
    if (yo['estado'] != 'activo') return false;
    return switch (vista['estado']) {
      'preparando' => yo['preparado'] == false,
      'jugando' => yo['accion'] == 'pendiente',
      _ => false,
    };
  }

  test('En el lobby no le toca a nadie', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    expect(leToca(codigo, 'ana'), isFalse);
    expect(leToca(codigo, 'beto'), isFalse);
  });

  test('En el reparto le toca hasta que reparte; en la ronda, hasta que juega; a quien se '
      'fue, nunca; y siempre igual que la vista', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto', 'carla']);
    expect(leToca(codigo, 'beto'), isTrue);
    banco.motor.preparar(codigo, 'beto', reparto);
    expect(leToca(codigo, 'beto'), isFalse);

    banco.dados.poner(const [1, 3]);
    banco.motor
      ..preparar(codigo, 'ana', reparto)
      ..preparar(codigo, 'carla', reparto);
    expect(leToca(codigo, 'ana'), isTrue, reason: 'la ronda 1 empezó');
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    expect(leToca(codigo, 'ana'), isFalse);
    expect(leToca(codigo, 'beto'), isTrue);

    banco.motor.rendirse(codigo, 'carla');
    expect(leToca(codigo, 'carla'), isFalse);

    for (final usuario in ['ana', 'beto', 'carla']) {
      expect(leToca(codigo, usuario), segunLaVista(codigo, usuario), reason: usuario);
    }
  });

  test('Con la partida terminada no le toca a nadie', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.motor.rendirse(codigo, 'beto');
    expect(leToca(codigo, 'ana'), isFalse);
  });
}
