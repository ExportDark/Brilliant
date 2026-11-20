import 'package:bloc/bloc.dart';

import 'almacen_de_sesion.dart';
import 'cliente_cuentas.dart';
import 'modo_de_juego.dart';
import 'reglas_de_cuenta.dart';
import 'servidor_cubit.dart';
import 'sesion_event.dart';
import 'sesion_state.dart';

/// La sesión del jugador: crear la cuenta, iniciar y cerrar sesión, y borrar
/// la cuenta, hablando con el servidor de cuentas. También entrar sin conexión, solo con
/// un nombre, que no le habla al servidor (ver [ModoDeJuego]).
///
/// Vive arriba de toda la app: sin sesión no se puede jugar. Guarda la sesión
/// en el [AlmacenDeSesion], así que al volver a abrir la app no hay que
/// escribir otra vez la contraseña. El token no sale del bloc: las pantallas
/// solo ven el usuario.
///
/// Dónde está el servidor lo sabe el [ServidorCubit]. Si un pedido no llega,
/// el bloc le pide buscarlo en la red: si encuentra uno solo, se cambia a él
/// y el pedido se repite, sin que el jugador tenga que escribir la IP nueva.
class SesionBloc extends Bloc<SesionEvent, SesionState> {
  final ClienteCuentas _cuentas;
  final AlmacenDeSesion _almacen;
  final ServidorCubit _servidor;

  /// La sesión iniciada, con su token. Es `null` sin sesión.
  Sesion? _sesion;

  SesionBloc(this._cuentas, this._almacen, this._servidor)
      : super(const SesionState.revisando()) {
    // Un solo manejador, que atiende los pedidos de a uno y en el orden en
    // que llegan: así un segundo toque, o cerrar sesión mientras se revisa
    // la guardada, no se cruza con el pedido anterior.
    on<SesionEvent>(
      (event, emit) => switch (event) {
        SesionRevisada() => _alRevisar(emit),
        EntradaPedida() => _alEntrar(event, emit),
        CuentaPedida() => _alCrearCuenta(event, emit),
        SalidaPedida() => state.etapa == EtapaDeSesion.sinConexion
            ? _alSalirDeSinConexion(emit)
            : _alSalir(emit),
        EntradaSinConexion() => _alEntrarSinConexion(event, emit),
        PasoASinConexion() => _alPasarASinConexion(emit),
        NombreCambiado() => _alCambiarNombre(event, emit),
        BorradoPedido() => _alBorrar(event, emit),
        AvisosDescartados() => emit(state.sinAvisos()),
        SesionLatido() => _alLatir(emit),
        SesionTerminada() => _alTerminar(emit),
      },
      transformer: (eventos, atender) => eventos.asyncExpand(atender),
    );
  }

  /// El aviso cuando la sesión de este aparato dejó de valer mientras se usaba.
  static const sesionCerrada = 'Tu sesión se cerró. Vuelve a entrar.';

  /// La dirección del servidor con la que se está hablando.
  Uri get servidor => _cuentas.servidor;

  /// El último usuario que entró en este aparato (con la cuenta o sin conexión), para
  /// ponerlo solo en "Entrar". La contraseña nunca se guarda.
  Future<String?> ultimoUsuario() => _almacen.leerUltimoUsuario();

  /// El último modo con que se entró en este aparato, o `null` si nunca se entró: "Entrar"
  /// empieza con esa cara mientras busca el servidor. Se lee al revisar la sesión, así la
  /// pantalla lo tiene desde el primer cuadro.
  ModoDeJuego? get ultimoModo => _ultimoModo;
  ModoDeJuego? _ultimoModo;

  Future<void> _recordarModo(ModoDeJuego modo) async {
    _ultimoModo = modo;
    await _almacen.guardarUltimoModo(modo);
  }

  /// Le presta el token de la sesión a [pedido], para hablar con otras partes del
  /// servidor (las salas del multijugador) sin que el token salga de aquí. Si el
  /// servidor dice que ya no vale ([SesionVencida]), la sesión se cierra y la app
  /// vuelve a "Iniciar sesión". Mientras se usa, la sesión cuenta como activa.
  Future<T> conToken<T>(Future<T> Function(String token) pedido) async {
    final sesion = _sesion;
    if (sesion == null) throw const SesionVencida();
    try {
      final respuesta = await pedido(sesion.token);
      _servidor.contesto();
      return respuesta;
    } on SesionVencida {
      add(const SesionTerminada());
      rethrow;
    }
  }

  /// Cuando no se puede hablar con el servidor: qué hacer, sin la dirección (es un
  /// dato de adentro; si es la de otra red, "Servidor" busca el de esta).
  ///
  /// Si no hubo conexión, en "Iniciar sesión" y "Crear cuenta" no se dice nada: el
  /// indicador del servidor ya dice "Sin servidor" (o la lista, si hay varios). Donde no
  /// hay indicador ([conIndicador] falso, al borrar la cuenta), sí.
  ErrorDeCuenta? _sinConexion(SinConexion error, {bool conIndicador = true}) {
    if (error.agotada) {
      return const ErrorDeCuenta(
        generales: ['El servidor tardó en contestar. Intenta de nuevo.'],
      );
    }
    if (conIndicador) return null;
    return const ErrorDeCuenta(generales: ['Sin conexión con el servidor. Intenta de nuevo.']);
  }

  Future<void> _alRevisar(Emitter<SesionState> emit) async {
    // Primero, la dirección que eligió el jugador la última vez.
    await _servidor.cargar();

    final Sesion? leida;
    final String? nombreSinConexion;
    try {
      leida = await _almacen.leer();
      nombreSinConexion = leida == null ? await _almacen.leerNombreSinConexion() : null;
      _ultimoModo = await _almacen.leerUltimoModo();
    } catch (_) {
      // Si no se puede leer lo guardado, se empieza de nuevo: que no quede esperando.
      return emit(const SesionState.sinSesion());
    }
    // Sin conexión no se espera al servidor: se entra directo. Un cierre de sesión
    // pendiente se manda en el próximo latido.
    if (nombreSinConexion != null) return emit(SesionState.sinConexion(nombreSinConexion));

    // Un cierre de sesión que no llegó la última vez, se vuelve a mandar.
    await _cerrarPendiente();

    if (leida == null) return emit(const SesionState.sinSesion());
    final guardada = leida;

    try {
      await _conElServidor(() => _cuentas.quienSoy(guardada.token));
      _sesion = guardada;
      emit(SesionState.conSesion(guardada.usuario));
    } on SesionVencida {
      await _almacen.borrar();
      emit(const SesionState.sinSesion(aviso: sesionCerrada));
    } catch (_) {
      // El juego no necesita el servidor: sin red, sin saber a cuál de los de la red
      // hablarle, o con una respuesta de otra forma, se puede seguir jugando con la
      // sesión guardada, que se vuelve a revisar la próxima vez.
      _sesion = guardada;
      emit(SesionState.conSesion(guardada.usuario));
    }
  }

  /// Lo que se dice si algo inesperado falló (el almacén del aparato, una respuesta de
  /// otra forma): que no quede esperando.
  static const _algoFallo = ErrorDeCuenta(generales: ['Algo falló. Intenta de nuevo.']);

  Future<void> _alEntrar(EntradaPedida event, Emitter<SesionState> emit) async {
    // Un segundo "Entrar" que llega cuando el primero ya entró no se manda.
    if (state.modo != null) return;
    emit(state.esperando());
    try {
      await _iniciar(event.usuario, event.contrasena);
      emit(SesionState.conSesion(event.usuario));
    } on ErrorDeCuenta catch (error) {
      emit(SesionState.sinSesion(error: error));
    } on SinConexion catch (error) {
      emit(SesionState.sinSesion(error: _sinConexion(error)));
    } on SesionVencida {
      // Iniciar sesión no lleva token: el servidor no debería decir esto nunca. Si lo
      // dice, "Entrar" no se queda esperando.
      emit(const SesionState.sinSesion(error: _rechazoInesperado));
    } catch (_) {
      emit(const SesionState.sinSesion(error: _algoFallo));
    }
  }

  static const _rechazoInesperado = ErrorDeCuenta(
    generales: ['El servidor tuvo un problema. Intenta de nuevo.'],
  );

  Future<void> _alCrearCuenta(CuentaPedida event, Emitter<SesionState> emit) async {
    // Un segundo "Crear cuenta" que llega cuando la primera ya entró no se manda.
    if (state.modo != null) return;
    emit(state.esperando());
    try {
      await _conElServidor(() => _cuentas.crearCuenta(
            usuario: event.usuario,
            contrasena: event.contrasena,
            repetida: event.repetida,
          ));
    } on ErrorDeCuenta catch (error) {
      return emit(SesionState.sinSesion(error: error));
    } on SinConexion catch (error) {
      return emit(SesionState.sinSesion(error: _sinConexion(error)));
    } on SesionVencida {
      return emit(const SesionState.sinSesion(error: _rechazoInesperado));
    } catch (_) {
      return emit(const SesionState.sinSesion(error: _algoFallo));
    }

    try {
      await _iniciar(event.usuario, event.contrasena);
      emit(SesionState.conSesion(event.usuario));
    } catch (_) {
      // La cuenta sí se creó: solo falló iniciar la sesión. "Crear cuenta" vuelve a
      // "Iniciar sesión" con el aviso y el usuario escrito.
      try {
        await _almacen.guardarUltimoUsuario(event.usuario);
      } catch (_) {}
      emit(const SesionState.sinSesion(aviso: cuentaCreada));
    }
  }

  /// El aviso cuando la cuenta se creó pero no se pudo entrar: "Crear cuenta" lo usa
  /// para volver a "Iniciar sesión".
  static const cuentaCreada = 'Cuenta creada. Ya puedes entrar.';

  Future<void> _alTerminar(Emitter<SesionState> emit) async {
    if (_sesion == null) return;
    await _olvidarSesion();
    emit(const SesionState.sinSesion(aviso: sesionCerrada));
  }

  Future<void> _alLatir(Emitter<SesionState> emit) async {
    final sesion = _sesion;
    if (sesion == null) return _cerrarPendiente();

    try {
      await _conElServidor(() => _cuentas.quienSoy(sesion.token));
    } on SesionVencida {
      // Venció, o se entró con la cuenta en otro aparato mientras este no la
      // usaba: la sesión de aquí ya no vale.
      await _olvidarSesion();
      emit(const SesionState.sinSesion(aviso: sesionCerrada));
    } on Exception {
      // Sin red, o sin saber a cuál servidor hablarle: se sigue jugando, y se
      // vuelve a avisar en el próximo latido.
    }
  }

  Future<void> _alSalir(Emitter<SesionState> emit) async {
    emit(state.esperando());
    await _cerrarLaSesion();
    // Sin aviso: repetiría lo que el jugador acaba de hacer. Si el servidor no se enteró,
    // queda anotado y se le avisa al volver a conectar (o la sesión vence sola).
    emit(const SesionState.sinSesion());
  }

  /// Cierra la sesión de la cuenta: en el servidor si contesta, y en este aparato siempre
  /// (el token se olvida). Si el servidor no se enteró, queda anotado para volver a
  /// avisarle, y si no, la sesión vence sola.
  Future<void> _cerrarLaSesion() async {
    final sesion = _sesion;
    final llego = sesion == null || await _cerrarEnElServidor(sesion);
    await _olvidarSesion();
    if (!llego) {
      await _almacen.guardarPorCerrar([...await _almacen.leerPorCerrar(), sesion]);
    }
  }

  Future<void> _alEntrarSinConexion(
    EntradaSinConexion event,
    Emitter<SesionState> emit,
  ) async {
    // Un segundo toque, cuando ya se entró, no hace nada.
    if (state.modo != null) return;
    final nombre = event.nombre.trim();
    final problema = problemaConElUsuario(nombre);
    if (problema != null) {
      return emit(SesionState.sinSesion(error: ErrorDeCuenta(porCampo: {'username': [problema]})));
    }
    try {
      await _entrarSinConexion(nombre);
    } catch (_) {
      return emit(const SesionState.sinSesion(error: _algoFallo));
    }
    emit(SesionState.sinConexion(nombre));
  }

  /// Con la cuenta, pasar a jugar sin conexión con el mismo nombre. La sesión de la cuenta
  /// se cierra: una cuenta tiene una sola sesión activa, y un token guardado que nadie usa
  /// no sirve (vence a los 5 minutos). Sin servidor, el cierre queda anotado.
  Future<void> _alPasarASinConexion(Emitter<SesionState> emit) async {
    final usuario = state.usuario;
    if (state.etapa != EtapaDeSesion.conSesion || usuario == null) return;
    emit(state.esperando());
    try {
      await _cerrarLaSesion();
      await _entrarSinConexion(usuario);
    } catch (_) {
      return emit(SesionState.conSesion(usuario, error: _algoFallo));
    }
    emit(SesionState.sinConexion(usuario));
  }

  Future<void> _entrarSinConexion(String nombre) async {
    await _almacen.guardarNombreSinConexion(nombre);
    await _almacen.guardarUltimoUsuario(nombre);
    await _recordarModo(ModoDeJuego.sinConexion);
  }

  Future<void> _alCambiarNombre(NombreCambiado event, Emitter<SesionState> emit) async {
    final actual = state.usuario;
    if (state.etapa != EtapaDeSesion.sinConexion || actual == null) return;
    final nombre = event.nombre.trim();
    final problema = problemaConElUsuario(nombre);
    if (problema != null) {
      return emit(SesionState.sinConexion(
        actual,
        error: ErrorDeCuenta(porCampo: {'username': [problema]}),
      ));
    }
    try {
      await _entrarSinConexion(nombre);
    } catch (_) {
      return emit(SesionState.sinConexion(actual, error: _algoFallo));
    }
    emit(SesionState.sinConexion(nombre));
  }

  /// Sin conexión, "Iniciar sesión": se olvida el nombre y se vuelve a "Entrar", que
  /// empieza en la cara de la cuenta (fue lo que se eligió).
  Future<void> _alSalirDeSinConexion(Emitter<SesionState> emit) async {
    try {
      await _almacen.guardarNombreSinConexion(null);
      await _recordarModo(ModoDeJuego.enLinea);
    } catch (_) {
      // Lo guardado no se pudo cambiar: igual se vuelve a "Entrar".
    }
    emit(const SesionState.sinSesion());
  }

  /// Le avisa al servidor que [sesion] se cerró. Es verdadero si ya está
  /// cerrada allá: porque se cerró ahora, o porque ya no valía (venció).
  Future<bool> _cerrarEnElServidor(Sesion sesion) async {
    try {
      await _conElServidor(() => _cuentas.salir(sesion.token));
      return true;
    } on SesionVencida {
      return true;
    } on Exception {
      return false;
    }
  }

  /// Si quedaron sesiones que se cerraron aquí sin que el servidor se enterara,
  /// intenta cerrarlas ahora. Las que tampoco llegan siguen anotadas.
  Future<void> _cerrarPendiente() async {
    final pendientes = await _almacen.leerPorCerrar();
    if (pendientes.isEmpty) return;
    final siguen = [
      for (final sesion in pendientes)
        if (!await _cerrarEnElServidor(sesion)) sesion,
    ];
    await _almacen.guardarPorCerrar(siguen);
  }

  Future<void> _alBorrar(BorradoPedido event, Emitter<SesionState> emit) async {
    final sesion = _sesion;
    if (sesion == null) return;

    emit(state.esperando());
    try {
      await _conElServidor(
        () => _cuentas.borrarCuenta(token: sesion.token, contrasena: event.contrasena),
      );
      await _olvidarSesion();
      await _almacen.guardarUltimoUsuario(null);
      emit(const SesionState.sinSesion(aviso: 'Cuenta borrada.'));
    } on ErrorDeCuenta catch (error) {
      emit(SesionState.conSesion(sesion.usuario, error: error));
    } on SinConexion catch (error) {
      emit(SesionState.conSesion(sesion.usuario, error: _sinConexion(error, conIndicador: false)));
    } on SesionVencida {
      await _olvidarSesion();
      emit(const SesionState.sinSesion(aviso: sesionCerrada));
    } catch (_) {
      emit(SesionState.conSesion(sesion.usuario, error: _algoFallo));
    }
  }

  /// Hace [pedido]; si no hubo conexión, le pide al [ServidorCubit] buscarlo en la red,
  /// por si la PC o el aparato cambiaron de red. Si contesta uno solo, el cubit se cambia
  /// a él y el pedido se repite. Si contestan varios, no elige: el jugador elige en
  /// "Servidor".
  ///
  /// Si el tiempo se agotó, el pedido pudo haber llegado aunque la respuesta no: no se
  /// repite (crear la cuenta dos veces diría "ya existe ese usuario", y entrar dos veces,
  /// "sesión en otro aparato").
  Future<T> _conElServidor<T>(Future<T> Function() pedido) async {
    final intentada = servidor;
    try {
      final respuesta = await pedido();
      _servidor.contesto();
      return respuesta;
    } on SinConexion catch (error) {
      if (error.agotada) rethrow;
      final encontrados = await _servidor.buscarOtro(intentada);
      // Con varios, no se elige: la lista de "Iniciar sesión" los muestra para elegir.
      if (encontrados.length != 1) rethrow;
      return pedido();
    } on Exception {
      // Contestó, aunque fuera para rechazar el pedido: está ahí.
      _servidor.contesto();
      rethrow;
    }
  }

  Future<void> _iniciar(String usuario, String contrasena) async {
    // Antes de entrar, se cierra la sesión que quedó abierta en el servidor, si
    // la hay: si no, en este mismo celular el servidor diría que la cuenta ya
    // está en uso en otro aparato.
    await _cerrarPendiente();
    final token = await _conElServidor(
      () => _cuentas.entrar(usuario: usuario, contrasena: contrasena),
    );
    final sesion = Sesion(usuario: usuario, token: token);
    await _almacen.guardar(sesion);
    await _almacen.guardarUltimoUsuario(usuario);
    // Con la cuenta, ya no se está sin conexión.
    await _almacen.guardarNombreSinConexion(null);
    await _recordarModo(ModoDeJuego.enLinea);
    _sesion = sesion;
  }

  Future<void> _olvidarSesion() async {
    _sesion = null;
    await _almacen.borrar();
  }
}
