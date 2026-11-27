import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'clasificacion/cliente_clasificacion.dart';
import 'cuenta/almacen_de_sesion.dart';
import 'cuenta/buscador_de_servidores.dart';
import 'cuenta/cliente_cuentas.dart';
import 'cuenta/cliente_http.dart';
import 'cuenta/direccion_del_servidor.dart';
import 'cuenta/servidor_cubit.dart';
import 'cuenta/sesion_bloc.dart';
import 'cuenta/sesion_event.dart';
import 'cuenta/sesion_state.dart';
import 'multijugador/bots/conductor_de_bots.dart';
import 'amigos/cliente_amigos.dart';
import 'ui/animacion/ambiente.dart';
import 'multijugador/cliente_cola.dart';
import 'multijugador/cliente_salas.dart';
import 'ui/pantallas/puerta_de_sesion.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final http = await crearClienteHttp();

  runApp(BrilliantApp(
    cuentas: ClienteCuentas(http, direccionPorDefecto()),
    almacen: const AlmacenSeguro(),
    buscador: crearBuscador(),
    cambiosDeRed: Connectivity().onConnectivityChanged,
    revisarCada: const Duration(seconds: 10),
    latidoCada: const Duration(minutes: 2),
    // Los bots piensan en otro isolate: así la pantalla no se traba mientras el difícil
    // mira las 21 tiradas (en la web, compute piensa ahí mismo).
    pensarDeLosBots: (pedido) => compute(decidirDelBot, pedido),
  ));
}

/// La app: la sesión del jugador y el servidor de cuentas arriba de todo, y
/// debajo, "Iniciar sesión" o el juego según haya sesión o no.
class BrilliantApp extends StatefulWidget {
  /// Con quién se habla para las cuentas. Los tests pasan uno con un
  /// servidor falso.
  final ClienteCuentas cuentas;

  /// Dónde se guarda la sesión. Los tests pasan uno en memoria.
  final AlmacenDeSesion almacen;

  /// Con qué se buscan servidores en la red. Sin él no se buscan; los tests
  /// pasan uno falso.
  final BuscadorDeServidores buscador;

  /// Avisa cuando cambia la red del aparato (otra WiFi, o sin red): entonces
  /// se vuelve a revisar el servidor. Sin él, solo al abrir y al volver a la
  /// app.
  final Stream<Object?>? cambiosDeRed;

  /// Cada cuánto se vuelve a revisar mientras no hay servidor. Sin él, no se
  /// vuelve a revisar solo.
  final Duration? revisarCada;

  /// Cada cuánto, con la app en primer plano, se le avisa al servidor que la
  /// sesión sigue en uso: una cuenta tiene una sola sesión activa. Sin él, no
  /// se avisa solo.
  final Duration? latidoCada;

  /// Con qué se habla para las salas del multijugador. Sin él, con el servidor de
  /// cuentas; los tests pasan una sala falsa.
  final ClienteSalas? salas;

  /// Cómo piensan los bots. Sin él, ahí mismo ([pensarAhora]): así en las pruebas, con un
  /// reloj falso, no se espera a otro isolate.
  final PensarDelBot? pensarDeLosBots;

  /// Con qué se habla para la clasificación en línea. Sin él, con el servidor de cuentas; los
  /// tests pasan una falsa.
  final ClienteClasificacion? clasificacion;

  /// Con qué se habla para buscar partida (la cola). Sin él, con el servidor de cuentas; los
  /// tests pasan una falsa.
  final ClienteCola? cola;

  /// Con qué se habla para los amigos. Sin él, con el servidor de cuentas; los tests pasan una falsa.
  final ClienteAmigos? amigos;

  /// Si las cosas se mueven solas de vez en cuando (el brinco del botón de jugar, el brillo del
  /// emblema). Los tests lo apagan: en reposo no se mueve nada.
  final bool animacionesAmbientales;

  const BrilliantApp({
    super.key,
    required this.cuentas,
    required this.almacen,
    this.buscador = const SinBuscar(),
    this.cambiosDeRed,
    this.revisarCada,
    this.latidoCada,
    this.salas,
    this.pensarDeLosBots,
    this.clasificacion,
    this.cola,
    this.amigos,
    this.animacionesAmbientales = true,
  });

  @override
  State<BrilliantApp> createState() => _BrilliantAppState();
}

class _BrilliantAppState extends State<BrilliantApp> {
  final _navegador = GlobalKey<NavigatorState>();

  late final ServidorCubit _servidor;
  late final SesionBloc _sesion;
  late final ClienteSalas _salas;
  late final ClienteClasificacion _clasificacion;
  late final ClienteCola _cola;
  late final ClienteAmigos _amigos;
  late final _pensamiento = PensamientoDeLosBots(widget.pensarDeLosBots ?? pensarAhora);
  late final AppLifecycleListener _ciclo;
  StreamSubscription<Object?>? _red;
  late final StreamSubscription<SesionState> _modo;
  Timer? _latidos;

  bool get _sinConexion => _sesion.state.etapa == EtapaDeSesion.sinConexion;

  @override
  void initState() {
    super.initState();
    _servidor = ServidorCubit(
      widget.cuentas,
      widget.almacen,
      buscador: widget.buscador,
      reintentarCada: widget.revisarCada,
    )..revisar();
    _sesion = SesionBloc(widget.cuentas, widget.almacen, _servidor)..add(const SesionRevisada());
    // Las salas piden el token prestado a la sesión: no sale de ahí.
    _salas = widget.salas ?? ClienteSalasHttp(widget.cuentas, _sesion.conToken);
    _clasificacion =
        widget.clasificacion ?? ClienteClasificacionHttp(widget.cuentas, _sesion.conToken);
    _cola = widget.cola ?? ClienteColaHttp(widget.cuentas, _sesion.conToken);
    _amigos = widget.amigos ?? ClienteAmigosHttp(widget.cuentas, _sesion.conToken);

    // Al volver a la app (por ejemplo, después de cambiar de WiFi en los
    // ajustes) y al cambiar la red, el servidor puede estar en otra parte.
    // Al volver, además, la sesión vuelve a estar en uso. Sin conexión no hace falta
    // buscarlo: ahí no se usa.
    _ciclo = AppLifecycleListener(
      onResume: () {
        if (!_sinConexion) _servidor.revisar();
        _sesion.add(const SesionLatido());
      },
    );
    _red = widget.cambiosDeRed?.listen((_) {
      if (!_sinConexion) _servidor.revisar();
    });
    // Sin conexión tampoco se lo busca solo cada tanto.
    _modo = _sesion.stream.listen(
      (sesion) => _servidor.reintentosAutomaticos = sesion.etapa != EtapaDeSesion.sinConexion,
    );

    // En segundo plano no se avisa: la sesión de un celular guardado en el
    // bolsillo deja de contar como activa, y se puede entrar en otro.
    final cada = widget.latidoCada;
    if (cada != null) {
      _latidos = Timer.periodic(cada, (_) {
        final estado = WidgetsBinding.instance.lifecycleState;
        if (estado == null || estado == AppLifecycleState.resumed) {
          _sesion.add(const SesionLatido());
        }
      });
    }
  }

  @override
  void dispose() {
    _latidos?.cancel();
    _modo.cancel();
    _red?.cancel();
    _ciclo.dispose();
    _sesion.close();
    _servidor.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ClienteSalas>.value(value: _salas),
        RepositoryProvider<ClienteClasificacion>.value(value: _clasificacion),
        RepositoryProvider<ClienteCola>.value(value: _cola),
        RepositoryProvider<ClienteAmigos>.value(value: _amigos),
        RepositoryProvider<PensamientoDeLosBots>.value(value: _pensamiento),
      ],
      child: AjustesDeAnimacion(
        ambiente: widget.animacionesAmbientales,
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _servidor),
            BlocProvider.value(value: _sesion),
          ],
          child: _conLaSesion(),
        ),
      ),
    );
  }

  Widget _conLaSesion() {
    return BlocListener<SesionBloc, SesionState>(
      // Al entrar o salir, se cierra todo lo que haya encima (crear cuenta,
      // mi cuenta, el diálogo de borrar) y la raíz muestra lo que toca.
      listenWhen: (antes, ahora) => antes.etapa != ahora.etapa,
      listener: (context, state) => _navegador.currentState?.popUntil((ruta) => ruta.isFirst),
      child: MaterialApp(
        title: 'Brilliant',
        navigatorKey: _navegador,
        debugShowCheckedModeBanner: false,
        theme: temaBrilliant(),
        home: const PuertaDeSesion(),
      ),
    );
  }
}
