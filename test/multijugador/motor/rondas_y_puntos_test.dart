import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// Las rondas y los puntos del motor: `salas/tests/test_rondas.py` y `test_puntos.py`.
void main() {
  late Banco banco;
  setUp(() => banco = Banco());

  Map<String, Object?> zonaGris(String codigo, String usuario) =>
      (banco.vista(codigo, usuario)['zonas']! as List)
          .cast<Map<String, Object?>>()
          .firstWhere((z) => z['id'] == gris);

  int puntos(String codigo, String quien, String usuario) =>
      banco.jugador(codigo, quien, usuario)['puntos']! as int;

  /// Anota donde sea menos en D1 y D7: para no llenar la zona gris todavía.
  void jugarOtraCosa(String codigo, String usuario, int ronda) {
    final jugadas = (banco.yo(codigo, usuario)['jugadas']! as List).cast<Map>();
    for (final jugada in jugadas) {
      for (final casilla in jugada['casillas'] as List) {
        if (casilla != 'D1' && casilla != 'D7') {
          banco.motor.jugar(codigo, usuario, ronda, jugada['ancla'], casilla);
          return;
        }
      }
    }
    fail('$usuario no tiene dónde jugar fuera de la zona gris');
  }

  test('Una jugada válida anota el otro dado junto al ancla, y el otro no la ve', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');

    final yo = banco.yo(codigo, 'ana');
    expect((yo['tablero']! as Map)['D1'], 3);
    expect(yo['accion'], 'coloco');
    expect(banco.jugador(codigo, 'ana', 'ana')['listo'], isTrue);
    expect(banco.jugador(codigo, 'ana', 'beto')['listo'], isFalse);
    expect((banco.yo(codigo, 'beto')['tablero']! as Map).containsKey('D1'), isFalse);
  });

  test('La ronda avanza cuando todos jugaron, con dados nuevos y 60 s', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.dados.poner([2, 3]);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    expect(banco.ronda(codigo, 'ana'), 1);
    banco.motor.jugar(codigo, 'beto', 1, 1, 'D1');

    final vista = banco.vista(codigo, 'ana');
    expect(vista['ronda'], 2);
    expect(vista['dados'], [2, 3]);
    expect((vista['yo']! as Map)['accion'], 'pendiente');
    expect(vista['segundos_restantes'], 60.0);
  });

  for (final (casilla, ancla, motivo) in [
    ('E1', 1, 'ocupada'),
    ('G7', 1, 'sin_vecino'),
    ('D2', 1, 'sin_vecino'),
    ('D1', 3, 'sin_vecino'),
  ]) {
    test('Una jugada que no se puede ($casilla con ancla $ancla) se rechaza por $motivo y no '
        'gasta el turno', () {
      final codigo = banco.empezarPartida(['ana', 'beto']);
      expectError(
        () => banco.motor.jugar(codigo, 'ana', 1, ancla, casilla),
        'jugada_invalida',
        estadoHttp: 400,
        motivo: motivo,
      );
      expect(banco.yo(codigo, 'ana')['accion'], 'pendiente');
      expect(banco.yo(codigo, 'ana')['tablero'], reparto);
    });
  }

  test('Un dado que no salió, o una casilla que no existe, se rechazan', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    for (final dado in [5, 0, 7, -1, '1', null, 1.5, true, [1]]) {
      expectError(() => banco.motor.jugar(codigo, 'ana', 1, dado, 'D1'), 'dado_invalido');
    }
    for (final casilla in ['Z9', 'D10', 'H1', 'D0', '', null, 4, 'd1']) {
      expectError(() => banco.motor.jugar(codigo, 'ana', 1, 1, casilla), 'casilla_invalida');
    }
  });

  test('Jugar dos veces en la misma ronda, o con una ronda que no es la actual, se rechaza',
      () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    expectError(
      () => banco.motor.jugar(codigo, 'ana', 2, 1, 'D1'),
      'ronda_incorrecta',
      estadoHttp: 409,
    );
    expectError(
      () => banco.motor.jugar(codigo, 'ana', '1', 1, 'D1'),
      'ronda_incorrecta',
    );
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    expectError(() => banco.motor.jugar(codigo, 'ana', 1, 1, 'F1'), 'ya_jugaste', estadoHttp: 409);
  });

  test('Con jugada posible no se puede pasar', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    expect(banco.yo(codigo, 'ana')['puede_pasar'], isFalse);
    expectError(() => banco.motor.pasar(codigo, 'ana', 1), 'tienes_jugada', estadoHttp: 409);
  });

  test('Las jugadas legales vienen por ancla, en el orden del tablero', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    final jugadas = (banco.yo(codigo, 'ana')['jugadas']! as List).cast<Map>();
    expect([for (final j in jugadas) j['ancla']], [1, 3]);
    expect([for (final j in jugadas) j['valor']], [3, 1]);
    expect(jugadas.first['casillas'], contains('D1'));
  });

  test('A los 60 segundos pasa quien no jugó, y la ronda sigue', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    banco.pasarTiempo(codigo, ['ana', 'beto'], 59);
    expect(banco.ronda(codigo, 'ana'), 1);

    banco.pasarTiempo(codigo, ['ana', 'beto'], 1);
    expect(banco.ronda(codigo, 'ana'), 2);
    expect((banco.yo(codigo, 'beto')['tablero']! as Map).containsKey('D1'), isFalse);
  });

  test('Sin límites, la ronda espera al que no jugó aunque pase una hora', () {
    final sinLimites = Banco(tiempos: const TiemposDeSala.sinLimites());
    final codigo = sinLimites.empezarPartida(['ana', 'beto']);
    sinLimites.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    sinLimites.reloj.avanzar(3600);

    final vista = sinLimites.vista(codigo, 'ana');
    expect(vista['ronda'], 1);
    expect(vista['segundos_restantes'], isNull);
    expect(sinLimites.yo(codigo, 'beto')['accion'], 'pendiente');
  });

  test('El primero en llenar la zona gris se lleva 3 puntos, al cerrar la ronda', () {
    final codigo = banco.empezarPartida(['ana', 'beto']);
    banco.dados.poner([2, 3]);
    banco.motor.jugar(codigo, 'ana', 1, 1, 'D1');
    banco.motor.jugar(codigo, 'beto', 1, 1, 'D1');
    banco.dados.poner([1, 1]);

    banco.motor.jugar(codigo, 'ana', 2, 2, 'D7');
    expect(puntos(codigo, 'beto', 'ana'), 0, reason: 'no hasta que se cierra la ronda');
    jugarOtraCosa(codigo, 'beto', 2);

    final zona = zonaGris(codigo, 'beto');
    expect(puntos(codigo, 'beto', 'ana'), 3);
    expect(puntos(codigo, 'beto', 'beto'), 0);
    expect(zona['puestos'], [
      {'usuario': 'ana', 'puesto': 1, 'ronda': 2},
    ]);
    expect(zona['agotada'], isFalse);
    expect(zona['puntos_siguiente'], 2);
    expect(zona['puntos_por_puesto'], [3, 2, 1]);
    expect(banco.jugador(codigo, 'beto', 'ana')['zonas'], [gris]);
  });

  test('Si dos la llenan en la misma ronda, los dos son primeros y el siguiente es tercero', () {
    final jugadores = ['ana', 'beto', 'carla'];
    final codigo = banco.empezarPartida(jugadores);
    banco.dados.poner([2, 3]);
    for (final usuario in jugadores) {
      banco.motor.jugar(codigo, usuario, 1, 1, 'D1');
    }
    banco.dados.poner([2, 3]);
    banco.motor.jugar(codigo, 'ana', 2, 2, 'D7');
    banco.motor.jugar(codigo, 'beto', 2, 2, 'D7');
    jugarOtraCosa(codigo, 'carla', 2);

    final zona = zonaGris(codigo, 'carla');
    expect([for (final p in (zona['puestos']! as List).cast<Map>()) (p['usuario'], p['puesto'])], [
      ('ana', 1),
      ('beto', 1),
    ]);
    expect(puntos(codigo, 'carla', 'ana'), 3);
    expect(puntos(codigo, 'carla', 'beto'), 3);
    expect(zona['puntos_siguiente'], 1);
    expect(
      [for (final j in (banco.vista(codigo, 'carla')['jugadores']! as List).cast<Map>()) j['primeros']],
      [1, 1, 0],
    );
  });
}
