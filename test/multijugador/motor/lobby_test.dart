import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// El lobby del motor de salas: las mismas reglas que `salas/tests/test_lobby.py`.
void main() {
  late Banco banco;
  setUp(() => banco = Banco());

  test('Crear una sala da un código de 6 caracteres sin los que se confunden', () {
    final motor = MotorDeSalas();
    for (var i = 0; i < 50; i++) {
      final codigo = motor.crear('jugador$i');
      expect(codigo, hasLength(6));
      expect(codigo.split('').every(MotorDeSalas.alfabetoDelCodigo.contains), isTrue);
      expect(codigo, isNot(matches(RegExp('[01OIL]'))));
    }
  });

  test('Quien crea la sala es el anfitrión y está esperando', () {
    final codigo = banco.motor.crear('ana');
    final vista = banco.vista(codigo, 'ana');
    expect(vista['estado'], 'esperando');
    expect(vista['anfitrion'], 'ana');
    expect((vista['jugadores']! as List).single, containsPair('anfitrion', true));
    expect(vista['meta'], 26);
    expect(vista['segundos_restantes'], isNull);
  });

  test('Unirse con el código en minúsculas y con espacios también funciona', () {
    final codigo = banco.motor.crear('ana');
    banco.motor.unirse('  ${codigo.toLowerCase()} ', 'beto');
    expect(banco.vista(codigo, 'beto')['jugadores'], hasLength(2));
  });

  test('Un código que no existe, o que no es texto, es una sala inexistente (404)', () {
    for (final codigo in ['NOEXISTE', '', null, 123, ['SALA01']]) {
      expectError(() => banco.motor.unirse(codigo, 'beto'), 'sala_no_existe', estadoHttp: 404);
    }
  });

  test('La sala admite 6 jugadores y el séptimo no entra', () {
    final codigo = banco.armarSala(['a1', 'a2', 'a3', 'a4', 'a5', 'a6']);
    expectError(() => banco.motor.unirse(codigo, 'a7'), 'sala_llena', estadoHttp: 409);
  });

  test('No se puede unir dos veces a la misma sala, ni estar en dos a la vez', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    expectError(() => banco.motor.unirse(codigo, 'beto'), 'ya_estas_en_la_sala', estadoHttp: 409);
    expectError(() => banco.motor.crear('beto'), 'ya_estas_en_una_sala', estadoHttp: 409);
  });

  test('Después de salirse se puede entrar a otra sala', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    expect(banco.motor.rendirse(codigo, 'beto'), isFalse, reason: 'ya no tiene qué ver');
    final otra = banco.motor.crear('beto');
    expect(banco.vista(otra, 'beto')['anfitrion'], 'beto');
  });

  test('No se puede unir a una partida que ya empezó', () {
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    expectError(() => banco.motor.unirse(codigo, 'carla'), 'ya_empezo', estadoHttp: 409);
  });

  test('Empezar con un solo jugador no se puede; con dos, sí', () {
    final codigo = banco.armarSala(['ana']);
    expectError(() => banco.motor.empezar(codigo, 'ana'), 'pocos_jugadores', estadoHttp: 409);
    banco.motor.unirse(codigo, 'beto');
    banco.motor.empezar(codigo, 'ana');
    expect(banco.vista(codigo, 'ana')['estado'], 'preparando');
  });

  test('Solo el anfitrión empieza y elige el mapa; quien no está no puede nada', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    expectError(() => banco.motor.empezar(codigo, 'beto'), 'no_eres_anfitrion', estadoHttp: 403);
    expectError(
      () => banco.motor.elegirMapa(codigo, 'beto', 3),
      'no_eres_anfitrion',
      estadoHttp: 403,
    );
    expectError(() => banco.motor.estado(codigo, 'zoe'), 'no_eres_parte', estadoHttp: 403);
  });

  test('Un mapa que no existe se rechaza, y no se cambia después de empezar', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    for (final nivel in [0, 5, '2', true, null, 2.0]) {
      expectError(() => banco.motor.elegirMapa(codigo, 'ana', nivel), 'mapa_invalido');
    }
    banco.motor.empezar(codigo, 'ana');
    expectError(
      () => banco.motor.elegirMapa(codigo, 'ana', 3),
      'estado_incorrecto',
      estadoHttp: 409,
    );
  });

  test('Si el anfitrión sale del lobby, la sala se cierra sin partida', () {
    final codigo = banco.armarSala(['ana', 'beto']);
    expect(banco.motor.rendirse(codigo, 'ana'), isFalse);
    final vista = banco.vista(codigo, 'beto');
    expect(vista['estado'], 'terminada');
    expect((vista['resultado']! as Map)['motivo'], 'sala_cerrada');
    expect((vista['resultado']! as Map)['ganadores'], isEmpty);
    expectError(() => banco.motor.unirse(codigo, 'carla'), 'ya_empezo');
  });

  test('En el lobby, la meta cambia con los que entran', () {
    final codigo = banco.armarSala(['ana', 'beto', 'carla']);
    expect(banco.vista(codigo, 'ana')['meta'], 24);
    banco.motor.unirse(codigo, 'dani');
    expect(banco.vista(codigo, 'ana')['meta'], 22);
  });

  test('Un bot entra marcado como bot; los demás jugadores, no', () {
    final codigo = banco.motor.crear('ana');
    banco.motor.unirse(codigo, 'Tito', bot: true);
    final jugadores = (banco.vista(codigo, 'ana')['jugadores']! as List).cast<Map>();
    expect(jugadores.first.containsKey('bot'), isFalse);
    expect(jugadores.last['bot'], isTrue);
    expect(banco.motor.botsDe(codigo), ['Tito']);
  });
}
