import 'dart:async';

import 'package:bloc/bloc.dart';

import 'almacen_de_sesion.dart';
import 'buscador_de_servidores.dart';
import 'cliente_cuentas.dart';
import 'servidor_state.dart';

/// Sabe dónde está el servidor de cuentas y si contesta, para que la app lo
/// muestre ("Servidor disponible", "Sin servidor") y para que la sesión sepa a
/// quién hablarle.
///
/// La IP de la PC cambia con la red, y el celular también puede cambiar de
/// red. Por eso, cuando el servidor no contesta, lo busca en la red con el
/// [BuscadorDeServidores], y si contesta uno solo, se cambia a él. La app le
/// pide [revisar] al abrirse, al volver a primer plano y cuando cambia la red
/// del aparato.
///
/// Es un cubit y no un bloc con eventos porque la sesión necesita la respuesta
/// de [buscarOtro] para saber si puede repetir el pedido.
class ServidorCubit extends Cubit<ServidorState> {
  /// Cuánto se espera a que conteste al revisarlo: para saber si está no hace
  /// falta tanto como para un pedido de verdad.
  static const espera = Duration(seconds: 4);

  /// Cómo se llama un servidor que no dice su nombre (uno de antes de `GET /servidor/`).
  static const sinNombre = 'Servidor Brilliant';

  final ClienteCuentas _cuentas;
  final AlmacenDeSesion _almacen;
  final BuscadorDeServidores _buscador;

  /// Cada cuánto se vuelve a revisar mientras no hay servidor, para notar
  /// cuando se enciende. Sin él, solo se revisa cuando se pide.
  final Duration? _reintentarCada;

  /// La dirección con la que se creó el cliente: a la que se vuelve al
  /// restablecer.
  final Uri porDefecto;

  Timer? _reintento;

  /// Lo último que se pidió hacer: revisar, buscar y elegir van de a uno.
  Future<void> _cola = Future.value();

  /// Una revisión pedida que todavía no empezó: si se pide otra, es la misma.
  Future<void>? _revisionEnEspera;

  late final Future<void> _cargada = _cargarLaElegida();

  ServidorCubit(
    this._cuentas,
    this._almacen, {
    this._buscador = const SinBuscar(),
    this._reintentarCada,
  })  : porDefecto = _cuentas.servidor,
        super(ServidorState(direccion: _cuentas.servidor));

  /// Si en esta plataforma se pueden buscar servidores en la red.
  bool get puedeBuscar => _buscador.puedeBuscar;

  /// Espera a que se cargue la dirección que eligió el jugador la última vez.
  /// Se carga una sola vez, así que se puede esperar cuantas veces se quiera.
  Future<void> cargar() => _cargada;

  /// Revisa si el servidor contesta. Si no, lo busca en la red, y si contesta
  /// uno solo, se cambia a él y lo recuerda.
  Future<void> revisar() => _revisionEnEspera ??= _enOrden(() {
        // Ya empezó: una revisión que se pida desde ahora va aparte, porque
        // puede ser por algo que pasó mientras tanto, como un cambio de red.
        _revisionEnEspera = null;
        return _revisarAhora();
      });

  /// Si se vuelve a revisar solo cada tanto mientras no hay servidor. Sin conexión no hace
  /// falta: la app la apaga para no buscar en la red por nada.
  bool _reintentosAutomaticos = true;

  set reintentosAutomaticos(bool encendidos) {
    if (_reintentosAutomaticos == encendidos) return;
    _reintentosAutomaticos = encendidos;
    _programarReintento();
  }

  /// La revisión que se hace sola cada tanto: si ya estaba "Sin servidor", no pasa por
  /// "Buscando…" (eso hacía parpadear el indicador cada 10 segundos). Solo se ve si cambia.
  Future<void> _revisarEnSilencio() => _revisionEnEspera ??= _enOrden(() async {
        _revisionEnEspera = null;
        await _revisarAhora(enSilencio: true);
        _programarReintento();
      });

  /// Para cuando un pedido de la sesión a [intentada] no llegó: busca el
  /// servidor en la red. Si contesta uno solo, se cambia a él. Devuelve los
  /// que contestaron, para que la sesión sepa si puede repetir el pedido.
  Future<List<ServidorEncontrado>> buscarOtro(Uri intentada) => _enOrden(() async {
        // Mientras tanto ya se cambió a otro que contesta: con ese basta.
        if (state.direccion != intentada && state.disponibilidad == Disponibilidad.disponible) {
          return [ServidorEncontrado(nombre: state.nombre ?? '', direccion: state.direccion)];
        }
        _emitir(state.con(disponibilidad: Disponibilidad.revisando));
        return _buscarYCambiar();
      });

  /// Usa la [direccion] que eligió el jugador (con `null`, la de partida), la
  /// recuerda y revisa si contesta. [nombre] es cómo se anuncia, si la eligió
  /// de los encontrados en la red.
  Future<void> elegir(Uri? direccion, {String? nombre}) => _enOrden(() async {
        await cargar();
        _cambiarA(direccion ?? porDefecto, nombre: nombre);
        await _almacen.guardarServidor(direccion);
        _emitir(state.con(
          disponibilidad: await _contesta(state.direccion)
              ? Disponibilidad.disponible
              : Disponibilidad.noDisponible,
        ));
      });

  /// Busca de nuevo en la red, sin revisar antes el servidor de ahora: para el botón
  /// "Buscar de nuevo" de la lista de servidores.
  Future<void> buscarEnLaRed() => _enOrden(() async {
        await cargar();
        _emitir(state.con(disponibilidad: Disponibilidad.revisando));
        await _buscarYCambiar();
      });

  /// La sesión avisa que el servidor contestó un pedido: está disponible.
  void contesto() {
    if (state.disponibilidad != Disponibilidad.disponible) {
      _emitir(state.con(disponibilidad: Disponibilidad.disponible));
    }
  }

  /// Los servidores de la red que contestan. Si uno se anuncia con varias
  /// IPs, aparece una vez, con la primera que contesta. Si se lo encontró en
  /// las dos búsquedas (mDNS y probando direcciones), también.
  ///
  /// Los que se encontraron sin nombre (probando direcciones) se lo preguntan al
  /// servidor; si no lo dice (uno de antes), se llama [sinNombre]: nunca por su IP, que
  /// es un dato de adentro.
  Future<List<ServidorEncontrado>> buscarServidores() async {
    // Uno por dirección, quedándose con el que trae nombre.
    final porDireccion = <Uri, ServidorEncontrado>{};
    for (final encontrado in await _buscador.buscar()) {
      porDireccion.update(
        encontrado.direccion,
        (antes) => antes.nombre.isEmpty ? encontrado : antes,
        ifAbsent: () => encontrado,
      );
    }
    final candidatos = [...porDireccion.values];
    final contestan = await Future.wait([
      for (final candidato in candidatos) _contesta(candidato.direccion),
    ]);

    // Los que dicen su nombre se juntan por nombre (uno con varias IPs aparece una vez);
    // los que no, uno por dirección, aunque se muestren todos como "Servidor Brilliant".
    final unoPorServidor = <String, ServidorEncontrado>{};
    for (final (i, candidato) in candidatos.indexed) {
      if (!contestan[i]) continue;
      final nombre = candidato.nombre.isNotEmpty
          ? candidato.nombre
          : await _cuentas.nombreDelServidor(candidato.direccion);
      unoPorServidor.putIfAbsent(
        nombre ?? '${candidato.direccion}',
        () => ServidorEncontrado(
          nombre: nombre ?? sinNombre,
          direccion: candidato.direccion,
        ),
      );
    }
    return [...unoPorServidor.values];
  }

  @override
  Future<void> close() {
    _reintento?.cancel();
    return super.close();
  }

  Future<void> _cargarLaElegida() async {
    final elegida = await _almacen.leerServidor();
    if (elegida == null) return;
    _cambiarA(elegida);
  }

  Future<void> _revisarAhora({bool enSilencio = false}) async {
    await cargar();
    if (!enSilencio || state.disponibilidad != Disponibilidad.noDisponible) {
      _emitir(state.con(disponibilidad: Disponibilidad.revisando));
    }
    if (await _contesta(state.direccion)) {
      return _emitir(state.con(disponibilidad: Disponibilidad.disponible));
    }
    await _buscarYCambiar();
  }

  /// Busca en la red. Si contesta uno solo, se cambia a él y lo recuerda; si
  /// no, no hay servidor (con varios no se elige: cada uno tiene sus cuentas).
  Future<List<ServidorEncontrado>> _buscarYCambiar() async {
    final encontrados = await buscarServidores();
    if (encontrados.length == 1) {
      final encontrado = encontrados.single;
      _cambiarA(encontrado.direccion, nombre: encontrado.nombre);
      await _almacen.guardarServidor(encontrado.direccion);
      _emitir(state.con(disponibilidad: Disponibilidad.disponible));
    } else if (encontrados.length > 1) {
      _emitir(state.con(
        disponibilidad: Disponibilidad.variosEncontrados,
        encontrados: encontrados,
      ));
    } else {
      _emitir(state.con(disponibilidad: Disponibilidad.noDisponible, encontrados: const []));
    }
    return encontrados;
  }

  void _cambiarA(Uri direccion, {String? nombre}) {
    _cuentas.servidor = direccion;
    _emitir(ServidorState(direccion: direccion, nombre: nombre));
  }

  Future<bool> _contesta(Uri direccion) async {
    try {
      await _cuentas.probarConexion(en: direccion, espera: espera);
      return true;
    } on Exception {
      return false;
    }
  }

  /// Emite [nuevo], si el cubit sigue abierto y algo cambió. Mientras no hay
  /// servidor, deja programada otra revisión.
  void _emitir(ServidorState nuevo) {
    if (isClosed || nuevo == state) return;
    emit(nuevo);
    _programarReintento();
  }

  /// Mientras no hay servidor (y los reintentos están encendidos), deja programada la
  /// próxima revisión, en silencio. Si no, cancela la que hubiera.
  void _programarReintento() {
    _reintento?.cancel();
    _reintento = null;
    final cada = _reintentarCada;
    if (isClosed || cada == null || !_reintentosAutomaticos) return;
    if (state.disponibilidad == Disponibilidad.noDisponible) {
      _reintento = Timer(cada, _revisarEnSilencio);
    }
  }

  /// Hace [trabajo] después de lo que ya estaba en curso.
  Future<T> _enOrden<T>(Future<T> Function() trabajo) {
    final hecho = _cola.then((_) => trabajo());
    _cola = hecho.then<void>((_) {}, onError: (Object _) {});
    return hecho;
  }
}
