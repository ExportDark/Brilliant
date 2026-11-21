import 'dart:async';

import 'package:bloc/bloc.dart';

import '../cuenta/cliente_cuentas.dart';
import 'cliente_salas.dart';
import 'modelos.dart';
import 'reloj.dart';
import 'sala_event.dart';
import 'sala_state.dart';

/// Lleva al jugador por el multijugador: crear o unirse a una sala, el lobby, la
/// preparación, las rondas y el resultado.
///
/// El servidor manda: este bloc no valida jugadas ni calcula puntos, solo manda los
/// pedidos y guarda la sala tal cual la devuelve el servidor. Cada [intervalo]
/// (un segundo) le pregunta cómo va; eso es también lo que le dice al servidor que este
/// jugador sigue conectado, y quien pasa 10 segundos sin preguntar queda fuera.
///
/// Por eso, si no hay respuesta, avisa antes de que pase: a los [segundosParaReconectar]
/// dice "reconectando" y a los [segundosParaPerder], que la conexión se perdió.
class SalaBloc extends Bloc<SalaEvent, SalaState> {
  static const segundosParaReconectar = 3;
  static const segundosParaPerder = 10;

  /// Lo que se dice si un pedido no llegó al servidor.
  static const errorSinConexion = 'Sin conexión. Intenta de nuevo.';

  final ClienteSalas _cliente;
  final Duration? _intervalo;
  final DateTime Function() _ahora;

  Timer? _reloj;
  bool _preguntaEnCola = false;

  /// La última vez que el servidor contestó.
  late DateTime _ultimaRespuesta = _ahora();

  /// Con [intervalo] en `null` no se pregunta solo: los tests mandan [Preguntar].
  SalaBloc(
    this._cliente, {
    this._intervalo = const Duration(seconds: 1),
    DateTime Function()? ahora,
  })  : _ahora = ahora ?? relojMonotono(),
        super(const SalaState()) {
    // Un solo manejador, de a uno: un toque mientras llega la respuesta del anterior no
    // se cruza con él.
    on<SalaEvent>(
      (event, emit) => switch (event) {
        SalaCreada() => _alCrear(emit),
        SalaRetomada() => _alRetomar(event, emit),
        UnirseConCodigo() => _alUnirse(event, emit),
        MapaElegido() => _enSala(emit, (sala) => _cliente.elegirMapa(sala.codigo, event.nivel)),
        PartidaEmpezada() => _enSala(emit, (sala) => _cliente.empezar(sala.codigo)),
        PreparacionEnviada() =>
          _enSala(emit, (sala) => _cliente.preparar(sala.codigo, event.valores)),
        // La ronda que el jugador veía al tocar, no la que tenga la sala ahora: si
        // mientras tanto llegó la siguiente, el servidor la rechaza ("La ronda ya
        // cambió") en lugar de anotarla en la ronda nueva.
        JugadaEnviada() => _enSala(
            emit,
            (sala) => _cliente.jugar(
              sala.codigo,
              ronda: event.ronda,
              dadoAncla: event.dadoAncla,
              casilla: event.casilla,
            ),
          ),
        RondaPasada() => _enSala(emit, (sala) => _cliente.pasar(sala.codigo, ronda: event.ronda)),
        Rendirse() => _alRendirse(event, emit),
        Preguntar() => _alPreguntar(emit),
        ErrorDescartado() => emit(state.copiaCon(error: () => null)),
      },
      transformer: (eventos, atender) => eventos.asyncExpand(atender),
    );
  }


  @override
  Future<void> close() {
    _reloj?.cancel();
    return super.close();
  }

  // ------------------------------------------------------------------ pedidos

  /// Crear una sala estando ya en una (un doble toque) no hace nada.
  Future<void> _alCrear(Emitter<SalaState> emit) async {
    if (state.enSala) return;
    await _accion(emit, _cliente.crear);
  }

  Future<void> _alRetomar(SalaRetomada event, Emitter<SalaState> emit) async {
    if (state.enSala) return;
    await _accion(emit, () async {
      final vista = await _cliente.estado(event.codigo);
      if (vista == null) throw const SinConexion();
      return vista;
    });
  }

  Future<void> _alUnirse(UnirseConCodigo event, Emitter<SalaState> emit) async {
    if (state.enSala) return;
    final codigo = event.codigo.trim().toUpperCase();
    if (codigo.isEmpty) {
      // La pantalla lo pide bajo el campo antes de mandar: esto es por si acaso.
      return emit(state.copiaCon(error: () => 'Escribe el código.'));
    }
    await _accion(emit, () => _cliente.unirse(codigo));
  }

  /// Un pedido que solo tiene sentido dentro de una sala: sin sala, no se hace nada.
  Future<void> _enSala(
    Emitter<SalaState> emit,
    Future<VistaDeSala> Function(VistaDeSala sala) pedido,
  ) async {
    final sala = state.vista;
    if (sala == null) return;
    await _accion(emit, () => pedido(sala));
  }

  /// Hace [pedido] y guarda la sala que devuelve. Si falla, guarda qué decirle al jugador.
  Future<void> _accion(Emitter<SalaState> emit, Future<VistaDeSala> Function() pedido) async {
    if (state.fin != FinDeSala.ninguno) return;
    emit(state.copiaCon(ocupado: true, error: () => null));
    try {
      final vista = await pedido();
      _recibir(vista, emit);
    } on ErrorDeSala catch (error) {
      await _alRechazar(error, emit);
    } on SinConexion {
      // Si ya se ve "Reconectando…" o "Se perdió la conexión.", no se repite.
      emit(state.copiaCon(
        ocupado: false,
        error: () => state.conexion == Conexion.conectada ? errorSinConexion : null,
      ));
    } on SesionVencida {
      // La sesión se cierra sola (ver SesionBloc.conToken): aquí no queda nada que hacer.
      _pararDePreguntar();
      emit(state.copiaCon(ocupado: false, fin: FinDeSala.saliste));
    }
  }

  /// Rendirse (o salir del lobby) siempre saca de la pantalla: vuelve a "Elige un mapa",
  /// también si la partida de los demás sigue. Si la sala ya no está en el estado que el
  /// jugador veía al pedirlo, no se hace nada.
  Future<void> _alRendirse(Rendirse event, Emitter<SalaState> emit) async {
    final sala = state.vista;
    if (sala == null || state.fin != FinDeSala.ninguno) return;
    final desde = event.desde;
    if (desde != null && sala.estado != desde) return;
    emit(state.copiaCon(ocupado: true, error: () => null));
    try {
      await _cliente.rendirse(sala.codigo);
    } on SesionVencida {
      _pararDePreguntar();
      emit(state.copiaCon(ocupado: false, fin: FinDeSala.saliste));
      return;
    } on Exception {
      // Sin servidor, o lo rechazó: igual se va. Al dejar de preguntar, en unos segundos
      // el servidor lo da por desconectado, que es lo mismo que rendirse.
    }
    _pararDePreguntar();
    emit(state.copiaCon(ocupado: false, fin: FinDeSala.teFuiste));
  }

  /// Lo que el servidor rechazó. Algunos rechazos no son un error para el jugador.
  Future<void> _alRechazar(ErrorDeSala error, Emitter<SalaState> emit) async {
    switch (error.codigo) {
      case 'sala_no_existe' when state.vista != null:
        // La sala en la que se estaba ya no existe (el servidor se reinició).
        _pararDePreguntar();
        emit(state.copiaCon(ocupado: false, fin: FinDeSala.desaparecio, error: () => null));
      case 'no_eres_parte' when state.vista != null:
        _pararDePreguntar();
        emit(state.copiaCon(ocupado: false, fin: FinDeSala.saliste, error: () => null));
      case 'ya_jugaste' || 'ya_preparaste':
        // Un doble toque: la primera jugada (o el primer reparto) ya llegó. No hay nada
        // que decir.
        emit(state.copiaCon(ocupado: false));
      case 'estado_incorrecto' || 'pocos_jugadores' || 'no_activo':
        // La sala ya está en otro momento (la partida empezó o terminó, el reparto
        // venció, faltan jugadores, ya no juego): la pantalla ya lo muestra.
        emit(state.copiaCon(ocupado: false));
      default:
        emit(state.copiaCon(ocupado: false, error: () => _mensajeDe(error)));
    }
  }

  String _mensajeDe(ErrorDeSala error) {
    if (error.codigo == 'jugada_invalida') {
      return switch (error.motivo) {
        'ocupada' => 'Esa casilla ya tiene número.',
        'sin_vecino' => 'Esa casilla no está junto al número del dado ancla.',
        'regla_rota' => 'Esa zona no acepta ese número.',
        _ => 'Ahí no se puede anotar.',
      };
    }
    if (error.codigo == 'ronda_incorrecta') return 'La ronda ya cambió.';
    return error.mensaje;
  }

  // ----------------------------------------------------------------- preguntar

  Future<void> _alPreguntar(Emitter<SalaState> emit) async {
    _preguntaEnCola = false;
    final vista = state.vista;
    if (vista == null || state.fin != FinDeSala.ninguno) return;

    try {
      final nueva = await _cliente.estado(vista.codigo, version: vista.version);
      final ahora = _ahora();
      _ultimaRespuesta = ahora;
      // Con "no cambió nada" (null) se queda la sala de antes, pero la hora avanza: así
      // la cuenta regresiva sigue bajando aunque nadie juegue. Un error se va solo
      // cuando cambia la ronda o el estado de la sala: ya no corresponde a lo que se ve.
      final otroMomento =
          nueva != null && (nueva.ronda != vista.ronda || nueva.estado != vista.estado);
      emit(state.copiaCon(
        vista: nueva,
        conexion: Conexion.conectada,
        ocupado: state.ocupado,
        error: otroMomento ? () => null : null,
        recibida: nueva == null ? null : ahora,
        ahora: ahora,
      ));
      if (nueva != null && _cerrada(nueva)) {
        emit(state.copiaCon(fin: FinDeSala.cerrada));
      }
      if (nueva?.estado == EstadoDeSala.terminada) _pararDePreguntar();
    } on SinConexion {
      final ahora = _ahora();
      final sinRespuesta = ahora.difference(_ultimaRespuesta).inSeconds;
      final conexion = sinRespuesta >= segundosParaPerder
          ? Conexion.perdida
          : sinRespuesta >= segundosParaReconectar
              ? Conexion.reconectando
              : state.conexion;
      // Sin servidor, el tiempo de la ronda igual corre.
      emit(state.copiaCon(conexion: conexion, ahora: ahora));
    } on ErrorDeSala catch (error) {
      await _alRechazar(error, emit);
    } on SesionVencida {
      _pararDePreguntar();
      emit(state.copiaCon(fin: FinDeSala.saliste));
    }
  }

  /// Guarda la sala que devolvió el servidor y, si es la primera vez, empieza a
  /// preguntar.
  void _recibir(VistaDeSala vista, Emitter<SalaState> emit) {
    final primera = state.vista == null;
    final ahora = _ahora();
    _ultimaRespuesta = ahora;
    emit(state.copiaCon(
      vista: vista,
      ocupado: false,
      conexion: Conexion.conectada,
      error: () => null,
      recibida: ahora,
      ahora: ahora,
    ));
    if (_cerrada(vista)) emit(state.copiaCon(fin: FinDeSala.cerrada));
    if (vista.estado == EstadoDeSala.terminada) {
      _pararDePreguntar();
    } else if (primera) {
      _empezarAPreguntar();
    }
  }

  /// El anfitrión cerró la sala antes de empezar: no hubo partida ni resultado que ver.
  static bool _cerrada(VistaDeSala vista) =>
      vista.estado == EstadoDeSala.terminada && vista.resultado?.motivo == 'sala_cerrada';

  void _empezarAPreguntar() {
    final intervalo = _intervalo;
    if (intervalo == null) return;
    _reloj?.cancel();
    _reloj = Timer.periodic(intervalo, (_) {
      // Si todavía hay una pregunta esperando su turno, no se acumulan más.
      if (_preguntaEnCola || isClosed) return;
      _preguntaEnCola = true;
      add(const Preguntar());
    });
  }

  void _pararDePreguntar() {
    _reloj?.cancel();
    _reloj = null;
  }
}
