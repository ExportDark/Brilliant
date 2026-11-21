import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// El reparto de los números iniciales en el motor: `salas/tests/test_preparacion.py`, y
/// que sin límites no vence.
void main() {
  late Banco banco;
  setUp(() => banco = Banco());

  test('Al empezar, cada jugador tiene un tablero vacío y las casillas iniciales del mapa, '
      'con 60 s para repartir', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    final vista = banco.vista(codigo, 'ana');
    final yo = vista['yo']! as Map;
    expect(vista['estado'], 'preparando');
    expect(yo['tablero'], isEmpty);
    expect(yo['iniciales'], ['E1', 'A3', 'C4', 'F5', 'B6', 'E7']);
    expect(vista['segundos_restantes'], 60.0);
    expect(vista['meta'], 26);
  });

  test('La partida arranca cuando todos terminaron de repartir', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    banco.dados.poner([1, 3]);
    banco.motor.preparar(codigo, 'ana', reparto);
    expect(banco.vista(codigo, 'ana')['estado'], 'preparando');
    expect(banco.jugador(codigo, 'beto', 'ana')['listo'], isTrue);

    banco.motor.preparar(codigo, 'beto', reparto);
    final vista = banco.vista(codigo, 'ana');
    expect(vista['estado'], 'jugando');
    expect(vista['ronda'], 1);
    expect(vista['dados'], [1, 3]);
  });

  test('Un reparto que no es válido se rechaza con su motivo y no cambia nada', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    expectError(
      () => banco.motor.preparar(codigo, 'ana', {'E1': 1}),
      'preparacion_invalida',
      motivo: 'casillas',
    );
    expectError(
      () => banco.motor.preparar(codigo, 'ana', 'no es un objeto'),
      'preparacion_invalida',
      motivo: 'casillas',
    );
    expectError(
      () => banco.motor.preparar(codigo, 'ana', {...reparto, 'E1': 6}),
      'preparacion_invalida',
      motivo: 'numeros',
    );
    expectError(
      () => banco.motor.preparar(codigo, 'ana', {...reparto, 'E1': '1'}),
      'preparacion_invalida',
      motivo: 'numeros',
    );
    expect(banco.yo(codigo, 'ana')['tablero'], isEmpty);
    expect(banco.yo(codigo, 'ana')['preparado'], isFalse);
  });

  test('En el mapa 4 las naranjas solo aceptan su rango', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto'], elNivel: 4);
    // E1 es de la zona "4-6" y B7 de la "1-3".
    expectError(
      () => banco.motor.preparar(codigo, 'ana', {'E1': 3, 'C3': 1, 'F3': 2, 'A4': 4, 'E6': 5, 'B7': 6}),
      'preparacion_invalida',
      motivo: 'zona',
    );
    banco.motor.preparar(codigo, 'ana', {'E1': 4, 'C3': 6, 'F3': 2, 'A4': 3, 'E6': 5, 'B7': 1});
    expect(banco.yo(codigo, 'ana')['preparado'], isTrue);
  });

  test('No se puede repartir dos veces, ni en el lobby', () {
    final enLobby = banco.armarSala(['ana', 'beto']);
    expectError(
      () => banco.motor.preparar(enLobby, 'ana', reparto),
      'estado_incorrecto',
      estadoHttp: 409,
    );
    banco.motor.empezar(enLobby, 'ana');
    banco.motor.preparar(enLobby, 'ana', reparto);
    expectError(
      () => banco.motor.preparar(enLobby, 'ana', reparto),
      'ya_preparaste',
      estadoHttp: 409,
    );
  });

  test('A los 60 segundos se reparte al azar a quien no terminó; el de los demás no cambia', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    banco.dados.poner([1, 3]);
    banco.motor.preparar(codigo, 'ana', reparto);

    banco.pasarTiempo(codigo, ['ana', 'beto'], 59);
    expect(banco.vista(codigo, 'ana')['estado'], 'preparando');

    banco.pasarTiempo(codigo, ['ana', 'beto'], 1);
    final vista = banco.vista(codigo, 'beto');
    expect(vista['estado'], 'jugando');
    final repartido = (vista['yo']! as Map)['tablero'] as Map;
    expect(repartido.values.toList()..sort(), [1, 2, 3, 4, 5, 6]);
    expect(repartido.keys.toSet(), ((vista['yo']! as Map)['iniciales'] as List).toSet());
    expect(banco.yo(codigo, 'ana')['tablero'], reparto);
  });

  test('El reparto al azar respeta las zonas naranjas', () {
    for (var n = 0; n < 30; n++) {
      final codigo = banco.empezarPreparacion(['a$n', 'b$n'], elNivel: 4);
      banco.pasarTiempo(codigo, ['a$n', 'b$n'], 60);
      final tablero = banco.yo(codigo, 'a$n')['tablero']! as Map;
      expect(tablero['E1'], inInclusiveRange(4, 6));
      expect(tablero['B7'], inInclusiveRange(1, 3));
      expect(tablero.values.toList()..sort(), [1, 2, 3, 4, 5, 6]);
      banco.motor.rendirse(codigo, 'a$n');
      banco.motor.rendirse(codigo, 'b$n');
    }
  });

  test('Sin límites, el reparto no vence ni nadie queda fuera, aunque pase una hora sin '
      'preguntar', () {
    final sinLimites = Banco(tiempos: const TiemposDeSala.sinLimites());
    final codigo = sinLimites.empezarPreparacion(['ana', 'beto']);
    sinLimites.motor.preparar(codigo, 'ana', reparto);

    sinLimites.reloj.avanzar(3600);
    final vista = sinLimites.vista(codigo, 'ana');
    expect(vista['estado'], 'preparando');
    expect(vista['segundos_restantes'], isNull);
    expect(sinLimites.jugador(codigo, 'ana', 'beto')['estado'], 'activo');
    expect(sinLimites.yo(codigo, 'beto')['preparado'], isFalse);
  });
}
