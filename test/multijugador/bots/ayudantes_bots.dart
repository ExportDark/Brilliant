// Ayudantes de las pruebas de los bots: partidas enteras entre bots, contra el motor de
// salas, sin pantalla ni relojes. No termina en `_test.dart`.

import 'dart:convert';
import 'dart:math';

import 'package:brilliant/multijugador/bots/bot.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';

/// Cómo terminó una partida entre bots.
class FinDePartida {
  final List<String> ganadores;
  final String motivo;
  final int rondas;

  /// Cuántas veces el motor rechazó algo que mandó un bot (tiene que ser 0).
  final int rechazos;

  const FinDePartida(this.ganadores, this.motivo, this.rondas, this.rechazos);
}

/// La sala como la ve [usuario], como la vería en la pantalla.
VistaDeSala vistaDe(MotorDeSalas motor, String codigo, String usuario) => VistaDeSala.desdeJson(
      jsonDecode(jsonEncode(motor.estado(codigo, usuario))) as Map<String, dynamic>,
    );

/// Juega una partida entera en el mapa [nivel] entre [jugadores] (nombre -> bot), sin
/// límites de tiempo, con dados al azar de [semilla]. El primero es el anfitrión.
FinDePartida jugarPartida(Map<String, Bot> jugadores, {required int nivel, required int semilla}) {
  final azar = Random(semilla);
  final motor = MotorDeSalas(
    tiempos: const TiemposDeSala.sinLimites(),
    azar: azar,
    tirarDado: () => azar.nextInt(6) + 1,
    codigoNuevo: () => 'BOTS01',
  );
  final nombres = jugadores.keys.toList();
  final codigo = motor.crear(nombres.first);
  for (final nombre in nombres.skip(1)) {
    motor.unirse(codigo, nombre, bot: true);
  }
  motor
    ..elegirMapa(codigo, nombres.first, nivel)
    ..empezar(codigo, nombres.first);

  var rechazos = 0;
  void intentar(void Function() hacer) {
    try {
      hacer();
    } on ErrorDeSala {
      rechazos++;
    }
  }

  for (final MapEntry(key: nombre, value: bot) in jugadores.entries) {
    intentar(() => motor.preparar(codigo, nombre, bot.repartir(vistaDe(motor, codigo, nombre))));
  }
  for (var vuelta = 0; vuelta < 2000; vuelta++) {
    var alguienJugo = false;
    for (final MapEntry(key: nombre, value: bot) in jugadores.entries) {
      final vista = vistaDe(motor, codigo, nombre);
      if (vista.estado == EstadoDeSala.terminada) {
        final resultado = vista.resultado!;
        return FinDePartida(resultado.ganadores, resultado.motivo, vista.ronda, rechazos);
      }
      if (vista.estado != EstadoDeSala.jugando || !vista.yo.activo) continue;
      if (vista.yo.accion != 'pendiente') continue;
      alguienJugo = true;
      switch (bot.jugar(vista)) {
        case Anotar(:final ancla, :final casilla):
          intentar(() => motor.jugar(codigo, nombre, vista.ronda, ancla, casilla));
        case Pasar():
          intentar(() => motor.pasar(codigo, nombre, vista.ronda));
      }
    }
    if (!alguienJugo) throw StateError('Nadie puede jugar y la partida no terminó');
  }
  throw StateError('La partida no terminó');
}

/// Cuántas veces gana [a] contra [b] en [partidas] partidas de 2 (los empates valen medio),
/// alternando quién es el anfitrión y el mapa.
double fraccionDeVictorias(Dificultad a, Dificultad b, {required int partidas, int semilla = 0}) {
  var ganadas = 0.0;
  for (var i = 0; i < partidas; i++) {
    final nivel = i % 4 + 1;
    final botA = Bot(a, azar: Random(semilla + i * 2));
    final botB = Bot(b, azar: Random(semilla + i * 2 + 1));
    final jugadores = i.isEven ? {'a': botA, 'b': botB} : {'b': botB, 'a': botA};
    final fin = jugarPartida(jugadores, nivel: nivel, semilla: semilla + i);
    if (fin.rechazos > 0) throw StateError('Un bot mandó algo que no se podía');
    if (fin.ganadores.contains('a')) ganadas += fin.ganadores.length == 1 ? 1 : 0.5;
  }
  return ganadas / partidas;
}
