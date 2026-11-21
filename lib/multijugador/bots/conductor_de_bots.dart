import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../modelos.dart';
import '../motor/motor_de_salas.dart';
import 'bot.dart';

/// Hace jugar a los bots de una sala del [MotorDeSalas]: cuando a uno le toca (repartir, o
/// jugar la ronda), juega tras una pausa corta al azar, para que los "listo" aparezcan de a
/// uno, como con personas. Cada bot decide con su propia vista, la que vería un jugador.
///
/// No tiene reloj propio: [revisar] mira a quién le toca, y lo llama el cliente de la sala
/// cada vez que la pantalla pregunta (cada segundo) o manda algo, y cada bot después de
/// jugar.
class ConductorDeBots {
  final MotorDeSalas motor;
  final String codigo;
  final Map<String, Bot> bots;

  /// Cuánto espera un bot antes de jugar. Las pruebas la ponen en cero.
  final Duration Function() pausa;

  final _esperando = <String, Timer>{};
  var _cerrado = false;

  ConductorDeBots({
    required this.motor,
    required this.codigo,
    required this.bots,
    Duration Function()? pausa,
  }) : pausa = pausa ?? _pausaAlAzar(Random());

  /// Entre 0,6 y 2 segundos.
  static Duration Function() _pausaAlAzar(Random azar) =>
      () => Duration(milliseconds: 600 + azar.nextInt(1400));

  /// A los bots a los que les toca, les programa su jugada (si no la tienen ya).
  void revisar() {
    if (_cerrado) return;
    for (final nombre in bots.keys) {
      if (_esperando.containsKey(nombre)) continue;
      final vista = _vistaDe(nombre);
      if (vista == null || !_leToca(vista)) continue;
      _esperando[nombre] = Timer(pausa(), () {
        _esperando.remove(nombre);
        _jugar(nombre);
        revisar();
      });
    }
  }

  /// Deja de hacer jugar a los bots (al salir de la pantalla).
  void cerrar() {
    _cerrado = true;
    for (final espera in _esperando.values) {
      espera.cancel();
    }
    _esperando.clear();
  }

  void _jugar(String nombre) {
    if (_cerrado) return;
    final vista = _vistaDe(nombre);
    if (vista == null || !_leToca(vista)) return;
    final bot = bots[nombre]!;
    try {
      if (vista.estado == EstadoDeSala.preparando) {
        motor.preparar(codigo, nombre, bot.repartir(vista));
        return;
      }
      switch (bot.jugar(vista)) {
        case Anotar(:final ancla, :final casilla):
          motor.jugar(codigo, nombre, vista.ronda, ancla, casilla);
        case Pasar():
          motor.pasar(codigo, nombre, vista.ronda);
      }
    } on ErrorDeSala {
      // La sala cambió entre que miró y jugó (terminó, por ejemplo): no hay nada que hacer.
    }
  }

  static bool _leToca(VistaDeSala vista) {
    final yo = vista.yo;
    if (!yo.activo) return false;
    return switch (vista.estado) {
      EstadoDeSala.preparando => !yo.preparado,
      EstadoDeSala.jugando => yo.accion == 'pendiente',
      EstadoDeSala.esperando || EstadoDeSala.terminada => false,
    };
  }

  VistaDeSala? _vistaDe(String nombre) {
    try {
      final datos = motor.estado(codigo, nombre);
      if (datos == null) return null;
      return VistaDeSala.desdeJson(jsonDecode(jsonEncode(datos)) as Map<String, dynamic>);
    } on ErrorDeSala {
      return null;
    }
  }
}
