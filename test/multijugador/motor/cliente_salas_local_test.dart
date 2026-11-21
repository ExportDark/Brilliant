import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/cliente_salas_local.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_motor.dart';

/// El cliente de salas que juega contra el motor dentro de la app: lo mismo que por HTTP,
/// con la vista leída por `VistaDeSala.desdeJson`.
void main() {
  late Banco banco;
  late ClienteSalasLocal ana;
  late ClienteSalasLocal beto;

  setUp(() {
    banco = Banco();
    ana = ClienteSalasLocal(banco.motor, 'ana');
    beto = ClienteSalasLocal(banco.motor, 'beto');
  });

  test('Una partida a través del cliente: crear, unirse, mapa, empezar, repartir y jugar',
      () async {
    final creada = await ana.crear();
    expect(creada.estado, EstadoDeSala.esperando);
    expect(creada.soyElAnfitrion, isTrue);

    final unida = await beto.unirse(creada.codigo.toLowerCase());
    expect(unida.jugadores.map((j) => j.usuario), ['ana', 'beto']);

    await ana.elegirMapa(creada.codigo, nivel);
    await ana.empezar(creada.codigo);
    banco.dados.poner([1, 3]);
    await ana.preparar(creada.codigo, reparto);
    final enJuego = await beto.preparar(creada.codigo, reparto);
    expect(enJuego.estado, EstadoDeSala.jugando);
    expect(enJuego.dados, [1, 3]);
    expect(enJuego.yo.puedeJugar, isTrue);

    final jugada = await ana.jugar(creada.codigo, ronda: 1, dadoAncla: 1, casilla: 'D1');
    expect(jugada.yo.tablero['D1'], 3);
    expect(jugada.yo.accion, 'coloco');
  });

  test('Los rechazos llegan como ErrorDeSala, con su código', () async {
    final sala = await ana.crear();
    await expectLater(
      ana.empezar(sala.codigo),
      throwsA(isA<ErrorDeSala>().having((e) => e.codigo, 'codigo', 'pocos_jugadores')),
    );
    await expectLater(
      beto.unirse('NOEXISTE'),
      throwsA(isA<ErrorDeSala>().having((e) => e.estadoHttp, 'estadoHttp', 404)),
    );
  });

  test('Preguntar con la misma versión devuelve null (como el 304); salir del lobby, también',
      () async {
    final sala = await ana.crear();
    await beto.unirse(sala.codigo);
    final vista = await ana.estado(sala.codigo);
    expect(await ana.estado(sala.codigo, version: vista!.version), isNull);

    expect(await beto.rendirse(sala.codigo), isNull);
    final sinBeto = await ana.estado(sala.codigo, version: vista.version);
    expect(sinBeto!.jugadores, hasLength(1));
  });

  test('Rendirse en la partida devuelve la sala, con el resultado si terminó', () async {
    final sala = await ana.crear();
    await beto.unirse(sala.codigo);
    await ana.empezar(sala.codigo);
    final fin = await beto.rendirse(sala.codigo);
    expect(fin!.estado, EstadoDeSala.terminada);
    expect(fin.resultado!.ganadores, ['ana']);
  });

  test('Un bot se lee como bot', () async {
    final sala = await ana.crear();
    banco.motor.unirse(sala.codigo, 'Tito', bot: true);
    final vista = (await ana.estado(sala.codigo))!;
    expect(vista.jugadores.map((j) => j.esBot), [false, true]);
  });
}
