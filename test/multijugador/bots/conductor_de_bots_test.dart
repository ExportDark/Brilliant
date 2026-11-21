import 'dart:async';

import 'package:brilliant/multijugador/bots/bot.dart';
import 'package:brilliant/multijugador/bots/conductor_de_bots.dart';
import 'package:brilliant/multijugador/motor/cliente_salas_local.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../motor/ayudantes_motor.dart';

/// El conductor hace jugar a los bots cuando les toca, tras su pausa, y nada más.
void main() {
  late Banco banco;
  late String codigo;
  late ConductorDeBots conductor;
  late ClienteSalasLocal ana;

  void armar(FakeAsync tiempo, {PensarDelBot pensar = pensarAhora}) {
    banco = Banco(tiempos: const TiemposDeSala.sinLimites());
    codigo = banco.motor.crear('ana');
    for (final nombre in ['Tito', 'Lola']) {
      banco.motor.unirse(codigo, nombre, bot: true);
    }
    banco.motor
      ..elegirMapa(codigo, 'ana', nivel)
      ..empezar(codigo, 'ana');
    conductor = ConductorDeBots(
      motor: banco.motor,
      codigo: codigo,
      bots: {'Tito': Bot(Dificultad.normal), 'Lola': Bot(Dificultad.dificil)},
      pausa: () => const Duration(seconds: 1),
      pensar: pensar,
    );
    ana = ClienteSalasLocal(banco.motor, 'ana', bots: conductor);
  }

  test('Los bots reparten tras su pausa, no antes', () {
    fakeAsync((tiempo) {
      armar(tiempo);
      ana.estado(codigo);
      tiempo.elapse(const Duration(milliseconds: 900));
      expect(banco.yo(codigo, 'Tito')['preparado'], isFalse);

      tiempo.elapse(const Duration(milliseconds: 200));
      expect(banco.yo(codigo, 'Tito')['preparado'], isTrue);
      expect(banco.yo(codigo, 'Lola')['preparado'], isTrue);
      expect(banco.vista(codigo, 'ana')['estado'], 'preparando', reason: 'espera al jugador');
    });
  });

  test('Cuando el jugador reparte, empieza la partida y los bots juegan cada ronda; la '
      'ronda espera al jugador', () {
    fakeAsync((tiempo) {
      armar(tiempo);
      ana.estado(codigo);
      tiempo.elapse(const Duration(seconds: 2));
      ana.preparar(codigo, reparto);
      tiempo.elapse(const Duration(seconds: 2));

      final vista = banco.vista(codigo, 'ana');
      expect(vista['estado'], 'jugando');
      expect(banco.jugador(codigo, 'ana', 'Tito')['listo'], isTrue);
      expect(banco.jugador(codigo, 'ana', 'Lola')['listo'], isTrue);

      tiempo.elapse(const Duration(minutes: 10));
      expect(banco.ronda(codigo, 'ana'), vista['ronda'], reason: 'sin reloj, espera');
    });
  });

  test('Al cerrar, los bots dejan de jugar', () {
    fakeAsync((tiempo) {
      armar(tiempo);
      ana.estado(codigo);
      conductor.cerrar();
      tiempo.elapse(const Duration(seconds: 5));
      ana.estado(codigo);
      tiempo.elapse(const Duration(seconds: 5));
      expect(banco.yo(codigo, 'Tito')['preparado'], isFalse);
    });
  });

  test('Cada bot piensa con su dificultad y su propia vista, y si se cierra mientras piensa, '
      'lo que decida ya no se juega', () {
    fakeAsync((tiempo) {
      final pedidos = <PedidoAlBot>[];
      final pensando = <Completer<Object>>[];
      armar(
        tiempo,
        pensar: (pedido) {
          pedidos.add(pedido);
          final decision = Completer<Object>();
          pensando.add(decision);
          return decision.future;
        },
      );
      ana.estado(codigo);
      tiempo.elapse(const Duration(seconds: 2));

      expect({for (final p in pedidos) p.vista.yo.usuario: p.dificultad}, {
        'Tito': Dificultad.normal,
        'Lola': Dificultad.dificil,
      });
      expect(pedidos.map((p) => p.vista.estado).toSet(), {EstadoDeSala.preparando});

      conductor.cerrar();
      for (final decision in pensando) {
        decision.complete(reparto);
      }
      tiempo.flushMicrotasks();

      expect(banco.yo(codigo, 'Tito')['preparado'], isFalse);
      expect(banco.yo(codigo, 'Lola')['preparado'], isFalse);
    });
  });

  test('Mientras un bot piensa, no se le pide que piense otra vez', () {
    fakeAsync((tiempo) {
      var pedidos = 0;
      final pensando = Completer<Object>();
      armar(tiempo, pensar: (_) {
        pedidos++;
        return pensando.future;
      });
      for (var i = 0; i < 5; i++) {
        ana.estado(codigo);
        tiempo.elapse(const Duration(seconds: 1));
      }
      expect(pedidos, 2, reason: 'uno por bot, aunque la pantalla siguió preguntando');
    });
  });
}
