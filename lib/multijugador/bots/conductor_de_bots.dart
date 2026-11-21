import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../modelos.dart';
import '../motor/motor_de_salas.dart';
import 'bot.dart';

/// Lo que se le pide a un bot para que decida: con qué dificultad juega, la semilla de su
/// azar y la vista que ve (la de un jugador). Se puede mandar a otro isolate: son datos.
class PedidoAlBot {
  final Dificultad dificultad;
  final int semilla;
  final VistaDeSala vista;

  const PedidoAlBot(this.dificultad, this.semilla, this.vista);
}

/// Lo que decide un bot con [pedido]: en el reparto, sus números (`Map<String, int>`); en
/// la partida, una [DecisionDelBot]. Es lo que corre en segundo plano.
Object decidirDelBot(PedidoAlBot pedido) {
  final bot = Bot(pedido.dificultad, azar: Random(pedido.semilla));
  return pedido.vista.estado == EstadoDeSala.preparando
      ? bot.repartir(pedido.vista)
      : bot.jugar(pedido.vista);
}

/// Cómo piensa un bot: directo ([pensarAhora]) o en otro isolate (la app le pasa uno con
/// `compute`, así la pantalla no se traba mientras el difícil mira las 21 tiradas).
typedef PensarDelBot = Future<Object> Function(PedidoAlBot pedido);

/// Piensa ahí mismo. Lo usan las pruebas (con un reloj falso un isolate no contesta) y
/// la web, que no tiene isolates.
Future<Object> pensarAhora(PedidoAlBot pedido) async => decidirDelBot(pedido);

/// Cómo piensan los bots de esta app: lo da `BrilliantApp` a las pantallas.
class PensamientoDeLosBots {
  final PensarDelBot pensar;

  const PensamientoDeLosBots(this.pensar);
}

/// Hace jugar a los bots de una sala del [MotorDeSalas]: cuando a uno le toca (repartir, o
/// jugar la ronda), juega tras una pausa corta al azar, para que los "listo" aparezcan de a
/// uno, como con personas. Cada bot decide con su propia vista, la que vería un jugador.
///
/// No tiene reloj propio: [revisar] mira a quién le toca, y lo llama el cliente de la sala
/// cada vez que la pantalla pregunta (cada segundo) o manda algo, y cada bot después de
/// jugar. Para saber si a un bot le toca le pregunta al motor ([MotorDeSalas.leToca]), sin
/// armar su vista: la vista se arma solo cuando juega.
class ConductorDeBots {
  final MotorDeSalas motor;
  final String codigo;
  final Map<String, Bot> bots;

  /// Cuánto espera un bot antes de jugar. Las pruebas la ponen en cero.
  final Duration Function() pausa;

  /// Cómo decide un bot: directo, o en otro isolate.
  final PensarDelBot pensar;

  /// Los bots con una jugada programada o pensándola.
  final _ocupados = <String>{};
  final _esperas = <Timer>{};
  var _cerrado = false;

  ConductorDeBots({
    required this.motor,
    required this.codigo,
    required this.bots,
    Duration Function()? pausa,
    this.pensar = pensarAhora,
  }) : pausa = pausa ?? _pausaAlAzar(Random());

  /// Entre 0,6 y 2 segundos.
  static Duration Function() _pausaAlAzar(Random azar) =>
      () => Duration(milliseconds: 600 + azar.nextInt(1400));

  /// A los bots a los que les toca, les programa su jugada (si no la tienen ya).
  void revisar() {
    if (_cerrado) return;
    for (final nombre in bots.keys) {
      if (_ocupados.contains(nombre)) continue;
      if (!_leToca(nombre)) continue;
      _ocupados.add(nombre);
      late final Timer espera;
      espera = Timer(pausa(), () async {
        _esperas.remove(espera);
        await _jugar(nombre);
        _ocupados.remove(nombre);
        revisar();
      });
      _esperas.add(espera);
    }
  }

  /// Deja de hacer jugar a los bots (al salir de la pantalla). Si uno estaba pensando, lo
  /// que decida ya no se juega.
  void cerrar() {
    _cerrado = true;
    for (final espera in _esperas) {
      espera.cancel();
    }
    _esperas.clear();
    _ocupados.clear();
  }

  bool _leToca(String nombre) {
    try {
      return motor.leToca(codigo, nombre);
    } on ErrorDeSala {
      return false;
    }
  }

  Future<void> _jugar(String nombre) async {
    if (_cerrado) return;
    final vista = _vistaDe(nombre);
    if (vista == null || !_leToca(nombre)) return;
    final bot = bots[nombre]!;
    final Object decision;
    try {
      decision = await pensar(PedidoAlBot(bot.dificultad, bot.semillaNueva(), vista));
    } on Object {
      // Si pensar falló (no debería), el bot lo vuelve a intentar en la próxima revisión.
      return;
    }
    if (_cerrado) return;
    try {
      switch (decision) {
        case Map<String, int> reparto:
          motor.preparar(codigo, nombre, reparto);
        case Anotar(:final ancla, :final casilla):
          motor.jugar(codigo, nombre, vista.ronda, ancla, casilla);
        case Pasar():
          motor.pasar(codigo, nombre, vista.ronda);
      }
    } on ErrorDeSala {
      // La sala cambió mientras pensaba (terminó, por ejemplo): no hay nada que hacer.
    }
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
