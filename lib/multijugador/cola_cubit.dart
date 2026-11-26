import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../clasificacion/modelos.dart' show RespuestaRara;
import '../cuenta/cliente_cuentas.dart';
import 'cliente_cola.dart';
import 'cola.dart';

/// Cómo va la búsqueda de partida, lo que se ve y si algo falló.
class ColaState {
  final EstadoDeCola estado;

  /// Si hay un pedido en camino (buscar, aceptar, rechazar o salir).
  final bool ocupado;

  /// Lo que se le dice al jugador si el último pedido falló; `null` si todo va bien.
  final String? error;

  const ColaState({this.estado = const ColaFuera(), this.ocupado = false, this.error});

  bool get buscando => estado is ColaBuscando;
  bool get hayPropuesta => estado is ColaPropuesta;

  /// Si está en la cola, buscando o con una partida por aceptar.
  bool get enLaCola => buscando || hayPropuesta;

  ColaState copiar({EstadoDeCola? estado, bool? ocupado, String? error, bool sinError = false}) => ColaState(
    estado: estado ?? this.estado,
    ocupado: ocupado ?? this.ocupado,
    error: sinError ? null : (error ?? this.error),
  );
}

/// Busca partida en la cola del servidor y sigue cómo va: pregunta cada segundo mientras se
/// busca o hay una partida por aceptar (preguntar cuenta como estar conectado: quien deja de
/// preguntar 10 s sale de la cola). Cuando todos aceptan, el estado es [ColaLista] con el
/// código de la sala.
class ColaCubit extends Cubit<ColaState> {
  static const errorSinConexion = 'Sin conexión con el servidor.';
  static const errorIncompatible = 'La app no es compatible con este servidor. Actualízala.';

  final ClienteCola _cliente;

  /// Cada cuánto se pregunta; `null` no pregunta solo (los tests lo usan).
  final Duration? intervalo;
  Timer? _reloj;
  var _preguntando = false;

  /// Cambia al cancelar: una respuesta que salió antes ya no cuenta (si no, "Buscando" volvería
  /// a aparecer un segundo después de cancelar).
  var _generacion = 0;

  ColaCubit(this._cliente, {this.intervalo = const Duration(seconds: 1)}) : super(const ColaState());

  /// Se pone a buscar partida.
  Future<void> buscar() => _pedir(_cliente.buscar);

  Future<void> aceptar() => _pedir(_cliente.aceptar);

  Future<void> rechazar() => _pedir(_cliente.rechazar);

  /// Deja de buscar. Aunque el servidor no conteste, la app deja de preguntar: sin preguntas,
  /// el servidor la saca de la cola solo.
  Future<void> cancelar() async {
    _generacion++;
    _reloj?.cancel();
    _reloj = null;
    emit(const ColaState());
    try {
      await _cliente.salir();
    } on Object {
      // Ya no está buscando para la app; el servidor lo nota solo.
    }
  }

  /// Vuelve a preguntar cómo va la cola (al abrir el inicio, por si ya estaba buscando).
  Future<void> revisar() => _preguntar();

  Future<void> _pedir(Future<EstadoDeCola> Function() pedido) async {
    if (state.ocupado) return;
    emit(state.copiar(ocupado: true, sinError: true));
    final generacion = _generacion;
    try {
      final estado = await pedido();
      if (generacion == _generacion && !isClosed) _aplicar(estado);
    } on Object catch (error) {
      if (generacion == _generacion && !isClosed) await _alFallar(error);
    }
  }

  Future<void> _preguntar() async {
    if (_preguntando || isClosed) return;
    _preguntando = true;
    final generacion = _generacion;
    try {
      final estado = await _cliente.estado();
      if (!isClosed && generacion == _generacion) _aplicar(estado);
    } on Object catch (error) {
      if (!isClosed && generacion == _generacion) await _alFallar(error);
    } finally {
      _preguntando = false;
    }
  }

  void _aplicar(EstadoDeCola nuevo) {
    final habiaPropuesta = state.hayPropuesta;
    emit(ColaState(estado: nuevo));
    if (nuevo is ColaPropuesta && !habiaPropuesta) HapticFeedback.heavyImpact();
    if (nuevo is ColaBuscando || nuevo is ColaPropuesta) {
      _arrancarReloj();
    } else {
      _reloj?.cancel();
      _reloj = null;
    }
  }

  void _arrancarReloj() {
    final cada = intervalo;
    if (cada == null || _reloj != null) return;
    _reloj = Timer.periodic(cada, (_) => _preguntar());
  }

  Future<void> _alFallar(Object error) async {
    switch (error) {
      case SinConexion():
        // Sigue preguntando: si vuelve, la búsqueda sigue donde estaba.
        emit(state.copiar(ocupado: false, error: errorSinConexion));
      case SesionVencida():
        // La sesión ya se cerró (ver `SesionBloc.conToken`): esta pantalla se va sola.
        emit(state.copiar(ocupado: false));
      case ErrorDeCola(codigo: 'sin_partida_encontrada'):
        // Aceptó o rechazó tarde: la partida ya se deshizo. Se mira cómo quedó.
        emit(state.copiar(ocupado: false, sinError: true));
        await _preguntar();
      case ErrorDeCola(:final mensaje):
        emit(state.copiar(ocupado: false, error: mensaje));
      case RespuestaRara():
        emit(state.copiar(ocupado: false, error: errorIncompatible));
      default:
        emit(state.copiar(ocupado: false, error: errorSinConexion));
    }
  }

  @override
  Future<void> close() {
    _reloj?.cancel();
    // Si se sale de la pantalla buscando o con una partida por aceptar, no se deja a la cola
    // esperando a alguien que ya no está.
    if (state.enLaCola) unawaited(_cliente.salir().then((_) {}, onError: (Object _) {}));
    return super.close();
  }
}
