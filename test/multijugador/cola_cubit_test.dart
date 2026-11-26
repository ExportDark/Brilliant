import 'dart:async';

import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/multijugador/cola.dart';
import 'package:brilliant/multijugador/cola_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_cola.dart';

void main() {
  test('Al empezar no busca; buscar lo pone en la cola', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);

    expect(cubit.state.estado, isA<ColaFuera>());
    await cubit.buscar();

    expect(cola.llamadas, ['buscar']);
    expect(cubit.state.buscando, isTrue);
    expect(cubit.state.enLaCola, isTrue);
    expect(cubit.state.ocupado, isFalse);
    await cubit.close();
  });

  test('Preguntar sigue lo que dice el servidor: la espera, la partida encontrada y la sala lista', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.buscar();

    cola.actual = const ColaBuscando(segundos: 9, buscando: 3);
    await cubit.revisar();
    expect((cubit.state.estado as ColaBuscando).segundos, 9);

    cola.actual = propuestaDePrueba(jugadores: 3);
    await cubit.revisar();
    expect(cubit.state.hayPropuesta, isTrue);
    expect(cubit.state.enLaCola, isTrue);

    cola.actual = const ColaLista(codigo: 'K7M4QX');
    await cubit.revisar();
    expect((cubit.state.estado as ColaLista).codigo, 'K7M4QX');
    expect(cubit.state.enLaCola, isFalse);
    await cubit.close();
  });

  test('Aceptar y rechazar se mandan, y rechazar deja fuera de la cola', () async {
    final cola = ColaFalsa()..actual = propuestaDePrueba();
    final cubit = ColaCubit(cola, intervalo: null);

    await cubit.aceptar();
    expect(cola.llamadas, ['aceptar']);
    expect((cubit.state.estado as ColaPropuesta).acepte, isTrue);

    await cubit.rechazar();
    expect(cola.llamadas, ['aceptar', 'rechazar']);
    expect((cubit.state.estado as ColaFuera).motivo, MotivoDeSalida.rechazaste);
    await cubit.close();
  });

  test('Mientras un pedido está en camino, otro igual no sale', () async {
    final cola = ColaFalsa();
    final espera = Completer<void>();
    cola.esperaAntesDeContestar = espera.future;
    final cubit = ColaCubit(cola, intervalo: null);

    final primero = cubit.buscar();
    final segundo = cubit.buscar();
    expect(cubit.state.ocupado, isTrue);
    espera.complete();
    await Future.wait([primero, segundo]);

    expect(cola.llamadas, ['buscar']);
    await cubit.close();
  });

  test('Cancelar deja de buscar enseguida y avisa al servidor, aunque no conteste', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.buscar();
    cola.error = const SinConexion();

    await cubit.cancelar();

    expect(cubit.state.enLaCola, isFalse);
    expect(cola.llamadas.last, 'salir');
    await cubit.close();
  });

  test('Sin conexión se avisa pero la búsqueda sigue donde estaba', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.buscar();

    cola.error = const SinConexion();
    await cubit.revisar();
    expect(cubit.state.error, ColaCubit.errorSinConexion);
    expect(cubit.state.buscando, isTrue);

    cola.error = null;
    await cubit.revisar();
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test('Un rechazo del servidor muestra su mensaje; una respuesta rara, el de actualizar', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);

    cola.errorEnElProximo = const ErrorDeCola(
      codigo: 'ya_estas_en_una_sala',
      mensaje: 'Todavía estás en una sala.',
      estadoHttp: 409,
    );
    await cubit.buscar();
    expect(cubit.state.error, 'Todavía estás en una sala.');
    expect(cubit.state.ocupado, isFalse);

    cola.errorEnElProximo = const RespuestaRara(200);
    await cubit.buscar();
    expect(cubit.state.error, ColaCubit.errorIncompatible);
    await cubit.close();
  });

  test('Aceptar tarde (la partida ya se deshizo) no es un error: se mira cómo quedó', () async {
    final cola = ColaFalsa()..actual = propuestaDePrueba();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.revisar();
    cola.actual = const ColaFuera(motivo: MotivoDeSalida.noAceptaste);
    cola.errorEnElProximo = const ErrorDeCola(
      codigo: 'sin_partida_encontrada',
      mensaje: 'No hay ninguna partida para aceptar.',
      estadoHttp: 409,
    );

    await cubit.aceptar();

    expect(cubit.state.error, isNull);
    expect((cubit.state.estado as ColaFuera).motivo, MotivoDeSalida.noAceptaste);
    expect(cola.llamadas, ['estado', 'aceptar', 'estado']);
    await cubit.close();
  });

  test('Cancelar con una pregunta en camino: su respuesta vieja no vuelve a poner "Buscando"', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.buscar();
    final espera = Completer<void>();
    cola.esperaAntesDeContestar = espera.future;
    final pregunta = cubit.revisar();

    final cancelada = cubit.cancelar();
    cola.esperaAntesDeContestar = null;
    espera.complete();
    await Future.wait([pregunta, cancelada]);

    expect(cubit.state.enLaCola, isFalse);
    expect(cubit.state.estado, isA<ColaFuera>());
    await cubit.close();
  });

  test('Cancelar con "Buscar" en camino tampoco lo deja buscando', () async {
    final cola = ColaFalsa();
    final espera = Completer<void>();
    cola.esperaAntesDeContestar = espera.future;
    final cubit = ColaCubit(cola, intervalo: null);

    final busqueda = cubit.buscar();
    final cancelada = cubit.cancelar();
    espera.complete();
    await Future.wait([busqueda, cancelada]);

    expect(cubit.state.enLaCola, isFalse);
    await cubit.close();
  });

  test('Si se sale de la pantalla buscando, se sale de la cola', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);
    await cubit.buscar();

    await cubit.close();
    await Future<void>.delayed(Duration.zero);

    expect(cola.llamadas, ['buscar', 'salir']);
  });

  test('Si no estaba buscando, cerrar no le pide nada al servidor', () async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola, intervalo: null);

    await cubit.close();

    expect(cola.llamadas, isEmpty);
  });

  testWidgets('Mientras busca, pregunta cada segundo, y al encontrar la sala deja de preguntar', (tester) async {
    final cola = ColaFalsa();
    final cubit = ColaCubit(cola);
    await cubit.buscar();
    cola.llamadas.clear();

    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(cola.llamadas, ['estado', 'estado', 'estado']);

    cola.actual = const ColaLista(codigo: 'K7M4QX');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 3));

    expect(cola.llamadas.length, 4, reason: 'después de la sala lista no pregunta más');
    await cubit.close();
  });
}
