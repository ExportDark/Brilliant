import 'cliente_cuentas.dart';
import 'modo_de_juego.dart';

/// En qué está la sesión.
enum EtapaDeSesion {
  /// Al abrir la app, mientras se revisa la sesión guardada.
  revisando,

  /// No hay sesión: hay que entrar, con la cuenta o sin conexión.
  sinSesion,

  /// Hay sesión con una cuenta: se juega en línea, en las salas del servidor.
  conSesion,

  /// Se entró sin conexión, solo con un nombre: se juega en el celular y nada queda
  /// registrado.
  sinConexion,
}

/// El estado de la sesión, que las pantallas de cuenta dibujan.
class SesionState {
  final EtapaDeSesion etapa;

  /// El usuario de la sesión (la cuenta, o el nombre sin conexión), si hay una.
  final String? usuario;

  /// Hay un pedido al servidor en curso: los botones esperan.
  final bool ocupado;

  /// Lo que el servidor rechazó en el último pedido, si algo.
  final ErrorDeCuenta? error;

  /// Un aviso para el jugador, como "Tu cuenta se borró."
  final String? aviso;

  const SesionState({
    required this.etapa,
    this.usuario,
    this.ocupado = false,
    this.error,
    this.aviso,
  });

  const SesionState.revisando() : this(etapa: EtapaDeSesion.revisando);

  const SesionState.sinSesion({ErrorDeCuenta? error, String? aviso})
      : this(etapa: EtapaDeSesion.sinSesion, error: error, aviso: aviso);

  const SesionState.conSesion(String usuario, {ErrorDeCuenta? error})
      : this(etapa: EtapaDeSesion.conSesion, usuario: usuario, error: error);

  const SesionState.sinConexion(String nombre, {ErrorDeCuenta? error})
      : this(etapa: EtapaDeSesion.sinConexion, usuario: nombre, error: error);

  /// El modo en que se está jugando, o `null` si todavía no se entró.
  ModoDeJuego? get modo => switch (etapa) {
        EtapaDeSesion.conSesion => ModoDeJuego.enLinea,
        EtapaDeSesion.sinConexion => ModoDeJuego.sinConexion,
        EtapaDeSesion.revisando || EtapaDeSesion.sinSesion => null,
      };

  /// El mismo estado, esperando la respuesta de un pedido: sin el error ni el
  /// aviso anteriores.
  SesionState esperando() => SesionState(etapa: etapa, usuario: usuario, ocupado: true);

  /// El mismo estado, sin error ni aviso.
  SesionState sinAvisos() => SesionState(etapa: etapa, usuario: usuario, ocupado: ocupado);
}
