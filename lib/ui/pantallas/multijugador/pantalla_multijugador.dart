import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../animacion/iris.dart';
import '../../../cuenta/servidor_cubit.dart';
import '../../../cuenta/servidor_state.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../cuenta/sesion_event.dart';
import '../../../amigos/avisos_cubit.dart';
import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../amigos/cliente_amigos.dart';
import '../../../multijugador/cliente_cola.dart';
import '../../../multijugador/cliente_salas.dart';
import '../../../multijugador/cola.dart';
import '../../../multijugador/cola_cubit.dart';
import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../../modelo/mapa.dart';
import '../inicio/barra_del_inicio.dart';
import '../inicio/pestana_amigos.dart';
import '../inicio/sondeo_de_avisos.dart';
import '../inicio/pestana_sala.dart';
import '../inicio/pestanas.dart';
import '../inicio/pestanas_del_inicio.dart';
import '../clasificacion/pantalla_clasificacion.dart';
import '../clasificacion/pantalla_ligas.dart';
import '../clasificacion/resumen_de_temporada.dart';
import 'avisos_de_zona.dart';
import 'rendirse.dart';
import 'hoja_como_va.dart';
import 'confirmar_salida.dart';
import 'salida_del_multijugador.dart';
import '../pantalla_mi_cuenta.dart';
import '../../widgets/hoja_de_reglas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import 'dialogo_de_invitacion.dart';
import 'dialogo_partida_encontrada.dart';
import 'vista_lobby.dart';
import 'vista_partida_en_linea.dart';
import 'vista_preparacion_en_linea.dart';
import 'vista_resultado.dart';
import 'vista_inicio_en_linea.dart';
import 'vista_sin_sala.dart';
import '../../widgets/piezas.dart';

/// El multijugador: crear o unirse a una sala, el lobby, la preparación, la partida y el
/// resultado, todo en esta pantalla según en qué va la sala (lo decide el servidor).
///
/// En línea es el inicio de la app (ver [PantallaInicioEnLinea]); salirse a mitad de una
/// partida pide confirmación, y equivale a rendirse.
class PantallaMultijugador extends StatelessWidget {
  /// Cada cuánto se le pregunta al servidor cómo va la sala. Los tests lo cambian o
  /// lo apagan.
  final Duration? intervalo;

  /// La hora, para contar cuánto lleva el servidor sin contestar. Los tests la cambian.
  final DateTime Function()? ahora;

  /// Si es el inicio en línea: salir de la sala vuelve aquí, a "sin sala", con esto. Sin
  /// él, salir cierra la pantalla.
  final VoidCallback? alVolverAlInicio;

  /// Con quién se habla para las salas. Sin él, el de la app (el servidor); sin conexión,
  /// uno que juega contra la sala dentro del celular.
  final ClienteSalas? salas;

  /// La sala en la que se empieza, si ya existe (contra bots, o la del celular que hace
  /// de anfitrión). Sin él, se empieza sin sala.
  final String? codigoInicial;

  /// Contra bots: el resultado ofrece otra partida igual con esto.
  final VoidCallback? alJugarOtraVez;

  /// Si es una sala de la WiFi (ver [SalidaDelMultijugador.enLaWifi]).
  final bool enLaWifi;

  /// El código de la sala que armó la cola de "Buscar partida" (ver
  /// [SalidaDelMultijugador.codigoDeCola]).
  final String? codigoDeCola;

  /// La pestaña del inicio en línea que se ve (la barra de abajo la cambia). Solo en el inicio.
  final ValueNotifier<PestanaDelInicio>? pestana;

  /// El código de una sala a la que unirse al empezar (una invitación de un amigo).
  final String? codigoParaUnirse;

  /// Se pone en `true` mientras se ve una sala (no el inicio): quien está arriba espera a volver para
  /// mostrar algo que no debe tapar una partida (el resumen de fin de temporada). Solo en el inicio.
  final ValueNotifier<bool>? enSala;

  const PantallaMultijugador({
    super.key,
    this.intervalo = const Duration(seconds: 1),
    this.ahora,
    this.alVolverAlInicio,
    this.salas,
    this.codigoInicial,
    this.alJugarOtraVez,
    this.enLaWifi = false,
    this.codigoDeCola,
    this.pestana,
    this.codigoParaUnirse,
    this.enSala,
  });

  @override
  Widget build(BuildContext context) {
    final codigo = codigoInicial;
    return SalidaDelMultijugador(
      volverAlInicio: alVolverAlInicio,
      jugarOtraVez: alJugarOtraVez,
      enLaWifi: enLaWifi,
      codigoDeCola: codigoDeCola,
      pestana: pestana,
      child: BlocProvider(
        create: (_) {
          final bloc = SalaBloc(
            salas ?? context.read<ClienteSalas>(),
            intervalo: intervalo,
            ahora: ahora,
          );
          if (codigo != null) bloc.add(SalaRetomada(codigo));
          if (codigoParaUnirse case final paraUnirse?) bloc.add(UnirseConCodigo(paraUnirse));
          return bloc;
        },
        child: switch (enSala) {
          null => const _Cuerpo(),
          final aviso => BlocListener<SalaBloc, SalaState>(
            listenWhen: (antes, ahora) => _Cuerpo._enUnaSala(antes) != _Cuerpo._enUnaSala(ahora),
            listener: (_, estado) => aviso.value = _Cuerpo._enUnaSala(estado),
            child: const _Cuerpo(),
          ),
        },
      ),
    );
  }
}

/// El inicio en línea: el multijugador del servidor, sin flecha atrás y con "Mi cuenta".
/// Cada vez que se sale de una sala, empieza de nuevo sin sala.
class PantallaInicioEnLinea extends StatefulWidget {
  const PantallaInicioEnLinea({super.key});

  @override
  State<PantallaInicioEnLinea> createState() => _PantallaInicioEnLineaState();
}

class _PantallaInicioEnLineaState extends State<PantallaInicioEnLinea> {
  /// Cuántas veces se volvió al inicio: con otra clave, la sala empieza de cero.
  var _vueltas = 0;

  /// La sala que armó la cola, mientras se juega: se entra a ella al empezar, y es la única
  /// partida del servidor que cuenta para la clasificación.
  String? _codigoDeCola;

  late final ColaCubit _cola = ColaCubit(context.read<ClienteCola>());

  /// Las invitaciones de amigos y cuántas solicitudes esperan.
  late final AvisosCubit _avisos = AvisosCubit(context.read<ClienteAmigos>());

  /// La sala a la que unirse al volver a armar la pantalla (una invitación que se aceptó).
  String? _codigoParaUnirse;

  /// La pestaña que se ve en el inicio: se conserva al entrar a una sala y volver.
  final _pestana = ValueNotifier(PestanaDelInicio.jugar);

  /// Si se está viendo una sala (lo avisa `PantallaMultijugador`): el resumen de fin de temporada no la tapa.
  final _enSala = ValueNotifier(false);

  /// El resumen de fin de temporada que llegó mientras se estaba en una sala: se muestra al volver al inicio.
  ResumenDeTemporada? _resumenGuardado;

  @override
  void initState() {
    super.initState();
    _enSala.addListener(_alCambiarLaSala);
    // Al abrir: si cerró una temporada en la que se jugó, el resumen se muestra una vez.
    WidgetsBinding.instance.addPostFrameCallback((_) => _revisarElResumen());
  }

  void _alCambiarLaSala() {
    // Al volver al inicio, después de armar la pantalla nueva.
    if (!_enSala.value) WidgetsBinding.instance.addPostFrameCallback((_) => _mostrarElResumen());
  }

  /// Pide mi clasificación y, si tengo un resumen de fin de temporada pendiente, lo muestra (ahora, o al
  /// volver al inicio si ya se entró a una sala). No molesta si algo falla.
  Future<void> _revisarElResumen() async {
    if (!mounted) return;
    final cliente = context.read<ClienteClasificacion>();
    try {
      final resumen = (await cliente.yo()).resumenPendiente;
      if (resumen == null || !mounted) return;
      _resumenGuardado = resumen;
      await _mostrarElResumen();
    } on Object {
      // Es un adorno: si no se pudo, queda para la próxima.
    }
  }

  /// Muestra el resumen guardado si se está en el inicio (sin sala y sin una partida encontrada por aceptar),
  /// y avisa al servidor que ya lo vi (así no vuelve). Si no se puede ahora, queda guardado.
  Future<void> _mostrarElResumen() async {
    final resumen = _resumenGuardado;
    if (resumen == null || !mounted || _enSala.value || _cola.state.hayPropuesta) return;
    _resumenGuardado = null;
    final cliente = context.read<ClienteClasificacion>();
    try {
      await mostrarResumenDeTemporada(context, resumen);
      await cliente.marcarResumenVisto(resumen.temporada);
    } on Object {
      // Si no se pudo avisar, vuelve a salir la próxima vez que se abra la app.
    }
  }

  @override
  void dispose() {
    _enSala.dispose();
    _pestana.dispose();
    _avisos.close();
    _cola.close();
    super.dispose();
  }

  /// Aparece la partida encontrada: se pide aceptarla, encima de lo que se esté viendo. Si
  /// todos aceptan, se cierra todo lo de encima y se entra a la sala.
  void _alCambiarLaCola(BuildContext context, ColaState estado) {
    final actual = estado.estado;
    if (actual is ColaPropuesta) {
      mostrarPartidaEncontrada(context, _cola);
    } else if (actual is ColaLista) {
      Navigator.of(context).popUntil((ruta) => ruta.isFirst);
      setState(() {
        _vueltas++;
        _codigoDeCola = actual.codigo;
        _codigoParaUnirse = null;
      });
    }
  }

  /// Llega una invitación de un amigo: se muestra una vez. Si se acepta, se sale de la cola (si se
  /// estaba buscando) y se entra a su sala.
  Future<void> _alInvitar(BuildContext context, AvisosState estado) async {
    final invitacion = estado.porMostrar;
    if (invitacion == null) return;
    // Con una partida encontrada por aceptar, esa pregunta va primero: la invitación se
    // muestra en el próximo aviso, si sigue vigente.
    if (_cola.state.hayPropuesta) return;
    _avisos.marcarMostrada(invitacion);
    final unirse = await mostrarDialogoDeInvitacion(context, invitacion);
    if (!mounted) return;
    if (!unirse) {
      await _avisos.rechazar(invitacion);
      return;
    }
    if (_cola.state.enLaCola) await _cola.cancelar();
    if (!mounted) return;
    _avisos.aceptada(invitacion);
    setState(() {
      _vueltas++;
      _codigoDeCola = null;
      _codigoParaUnirse = invitacion.codigo;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ColaCubit>.value(value: _cola),
        BlocProvider<AvisosCubit>.value(value: _avisos),
      ],
      child: BlocListener<AvisosCubit, AvisosState>(
        listenWhen: (antes, ahora) => ahora.porMostrar != null,
        listener: _alInvitar,
        child: BlocListener<ColaCubit, ColaState>(
        listenWhen: (antes, ahora) =>
            (ahora.estado is ColaPropuesta && antes.estado is! ColaPropuesta) ||
            (ahora.estado is ColaLista && antes.estado is! ColaLista),
        listener: _alCambiarLaCola,
        child: PantallaMultijugador(
          key: ValueKey(_vueltas),
          codigoInicial: _codigoDeCola,
          codigoDeCola: _codigoDeCola,
          codigoParaUnirse: _codigoParaUnirse,
          pestana: _pestana,
          enSala: _enSala,
          alVolverAlInicio: () {
            if (mounted) {
              setState(() {
                _vueltas++;
                _codigoDeCola = null;
                _codigoParaUnirse = null;
              });
              // La sala de antes se va sin avisar que salió (la pantalla nueva empieza en el inicio).
              _enSala.value = false;
            }
          },
        ),
        ),
      ),
    );
  }
}

class _Cuerpo extends StatelessWidget {
  const _Cuerpo();

  /// Si salir de la pantalla tiene que pasar por el servidor: en una sala que no terminó,
  /// mientras el jugador sigue en ella. Quien ya quedó fuera (se rindió o se desconectó)
  /// sale sin más.
  static bool _salirPasaPorElServidor(SalaState state) {
    final vista = state.vista;
    return state.enSala &&
        vista != null &&
        vista.estado != EstadoDeSala.terminada &&
        vista.yo.activo;
  }

  /// Si la pantalla de la sala arma su propia hoja (`HojaDePantalla`): el lobby, la preparación una vez
  /// que ya repartí, la partida y el resultado. Los avisos de "sin sala" todavía van en una bandeja.
  static bool _conHojaPropia(SalaState state) {
    final vista = state.vista;
    return state.enSala &&
        vista != null &&
        (vista.estado == EstadoDeSala.esperando ||
            vista.estado == EstadoDeSala.preparando ||
            vista.estado == EstadoDeSala.jugando ||
            (vista.estado == EstadoDeSala.terminada && vista.resultado != null));
  }

  /// Sale de la sala desde la flecha de atrás: en el lobby, el invitado sale de una vez y
  /// el anfitrión confirma (cierra la sala para todos); en el reparto o la partida, se
  /// pregunta si rendirse. Cada pedido lleva el estado que se estaba viendo.
  static Future<void> _salir(BuildContext context, VistaDeSala sala) async {
    final bloc = context.read<SalaBloc>();
    if (sala.estado == EstadoDeSala.esperando) {
      if (sala.soyElAnfitrion && !await confirmarCerrarSala(context)) return;
      bloc.add(const Rendirse(desde: EstadoDeSala.esperando));
      return;
    }
    if (await confirmarRendirse(context, clasificatoria: SalidaDelMultijugador.deLaCola(context, sala.codigo))) {
      bloc.add(Rendirse(desde: sala.estado));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SalaBloc, SalaState>(
      // Con cada pregunta sin cambios solo avanza la hora: la cuenta regresiva la escucha
      // por su lado, y lo demás no se vuelve a dibujar.
      buildWhen: (antes, ahora) => !ahora.soloCambiaLaHora(antes),
      // Quien se va por su cuenta vuelve directo al inicio, aunque haya un
      // diálogo o la hoja de reglas abierta. Se espera a que se redibuje, para que la
      // pantalla ya deje salir.
      listenWhen: (antes, ahora) =>
          antes.fin != FinDeSala.teFuiste && ahora.fin == FinDeSala.teFuiste,
      listener: (context, _) =>
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) irseDelMultijugador(context);
          }),
      builder: (context, state) {
        final esInicio = SalidaDelMultijugador.de(context)?.esInicio ?? false;
        return PopScope(
          // En el inicio en línea, la flecha nunca cierra la app desde una sala: sale de
          // ella (preguntando si hace falta) y vuelve a "sin sala".
          canPop: esInicio ? !_enUnaSala(state) : !_salirPasaPorElServidor(state),
          onPopInvokedWithResult: (salio, _) {
            if (salio) return;
            // En el inicio, si la flecha no salió es porque una pestaña la tomó para volver a
            // "Jugar" (ver `_AtrasDePestanas`).
            if (_enElInicio(context, state)) return;
            if (_salirPasaPorElServidor(state)) {
              _salir(context, state.vista!);
            } else {
              irseDelMultijugador(context);
            }
          },
          child: _repartiendo(state)
              // El reparto de mis números: su pantalla ya lleva los avisos de la sala arriba.
              ? KeyedSubtree(
                  key: const ValueKey('preparacion-en-linea'),
                  child: PreparacionEnLinea(sala: state.vista!),
                )
              // Los momentos clave, con el iris, sobre toda la pantalla (también la
              // barra de arriba): se abre al empezar la partida (aunque llegue de golpe,
              // sin pasar por la espera) y se cierra sobre el trofeo al terminar.
              : Iris.cierre(
                  disparador: _conResultado(state) ? state.vista!.codigo : null,
                  child: Iris.apertura(
                    disparador: state.vista?.estado == EstadoDeSala.jugando
                        ? state.vista!.codigo
                        : null,
                    alAparecer: true,
                    child: Scaffold(
                      // En el inicio en línea la barra de abajo está sobre el cuerpo: así la hoja llega hasta ella.
                      extendBody: _enElInicio(context, state),
                      appBar: AppBar(
                        // En el inicio en línea no hay pantalla de abajo: dentro de una
                        // sala, la flecha se pone a mano.
                        leading: esInicio && _enUnaSala(state) ? const BackButton() : null,
                        title: _tituloVivo(context, state),
                        actions: [
                          // En el inicio en línea, sin sala: la cuenta. En una sala no,
                          // para no cerrar la sesión a mitad de una partida.
                          if (_enElInicio(context, state))
                            IconButton(
                              key: const ValueKey('boton-mi-cuenta'),
                              tooltip: 'Mi cuenta',
                              icon: const Icon(Icons.account_circle_outlined),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const PantallaMiCuenta()),
                              ),
                            ),
                          // En la partida y al terminar, cómo va (o cómo quedó): el
                          // marcador, lo que pasó y las zonas.
                          if (state.enSala &&
                              (state.vista!.estado == EstadoDeSala.jugando ||
                                  state.vista!.estado == EstadoDeSala.terminada))
                            BotonComoVa(
                              terminada: state.vista!.estado == EstadoDeSala.terminada,
                            ),
                          // En la partida, "Rendirme" (antes estaba abajo, siempre fuera de la vista).
                          if (state.enSala &&
                              state.vista!.estado == EstadoDeSala.jugando)
                            const BotonDeRendirse(),
                          // En la partida, las reglas del mapa que se está jugando.
                          if (state.enSala &&
                              state.vista!.estado == EstadoDeSala.jugando)
                            BotonDeReglas(
                              mapa: mapas.firstWhere(
                                (m) => m.nivel == state.vista!.nivel,
                              ),
                              meta: state.vista!.meta,
                            ),
                        ],
                      ),
                      // La barra de abajo del inicio en línea: fuera de las pestañas.
                      bottomNavigationBar: _enElInicio(context, state)
                          ? const _BarraConectada()
                          : null,
                      // Los avisos de zona van encima, sin mover nada.
                      body: _enElInicio(context, state)
                          ? _CuerpoDelInicio(state: state)
                          : _conHojaPropia(state)
                          // El lobby, el reparto que ya mandé y la partida arman su propia hoja,
                          // que no se desplaza (con los avisos de la sala arriba).
                          ? AvisosDeZona(child: _contenido(context, state))
                          : AvisosDeZona(
                        child: SafeArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          child: Center(
                            child: Bandeja(
                              anchoMaximo: 480,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (state.enSala &&
                                      state.conexion != Conexion.conectada)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: RecuadroDeAviso(
                                        state.conexion == Conexion.reconectando
                                            ? 'Reconectando con el servidor…'
                                            : 'Se perdió la conexión.',
                                        key: const ValueKey(
                                          'aviso-de-conexion',
                                        ),
                                        icono: Icons.wifi_off_rounded,
                                      ),
                                    ),
                                  if (state.error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: RecuadroDeAviso(
                                        state.error!,
                                        key: const ValueKey('error-de-sala'),
                                        icono: Icons.error_outline_rounded,
                                      ),
                                    ),
                                  _contenido(context, state),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  /// El título de la barra, que en el inicio en línea cambia con la pestaña.
  static Widget _tituloVivo(BuildContext context, SalaState state) {
    final pestana = SalidaDelMultijugador.de(context)?.pestana;
    if (_enElInicio(context, state) && pestana != null) {
      return ValueListenableBuilder<PestanaDelInicio>(
        valueListenable: pestana,
        builder: (context, actual, _) => Text(actual.titulo),
      );
    }
    return Text(_titulo(context, state));
  }

  /// El título de la barra: en el inicio en línea, "Brilliant"; en la partida y el
  /// resultado, el nombre del mapa ("Nivel 4"), contra bots, en la WiFi y en línea; si no,
  /// "Multijugador".
  static String _titulo(BuildContext context, SalaState state) {
    if (_enElInicio(context, state)) return 'Brilliant';
    final sala = state.vista;
    if (state.enSala &&
        sala != null &&
        (sala.estado == EstadoDeSala.jugando || sala.estado == EstadoDeSala.terminada)) {
      final mapa = mapas.where((m) => m.nivel == sala.nivel).firstOrNull;
      if (mapa != null) return mapa.nombre;
    }
    return 'Multijugador';
  }

  /// Si es el inicio en línea y no se está en ninguna sala.
  static bool _enElInicio(BuildContext context, SalaState state) =>
      (SalidaDelMultijugador.de(context)?.esInicio ?? false) && !_enUnaSala(state);

  /// Si se está en una sala, o viendo cómo terminó (se cerró, desapareció...).
  static bool _enUnaSala(SalaState state) =>
      state.vista != null || state.fin != FinDeSala.ninguno;

  /// Si la partida terminó con un resultado que mostrar (no si se cerró el lobby).
  static bool _conResultado(SalaState state) =>
      state.fin == FinDeSala.ninguno &&
      state.vista?.estado == EstadoDeSala.terminada &&
      state.vista?.resultado != null;

  /// Si me toca repartir mis números: esa pantalla ocupa todo, como en un jugador.
  static bool _repartiendo(SalaState state) {
    final sala = state.vista;
    return state.enSala &&
        sala != null &&
        sala.estado == EstadoDeSala.preparando &&
        sala.yo.activo &&
        !sala.yo.preparado;
  }

  Widget _contenido(BuildContext context, SalaState state) {
    if (state.fin != FinDeSala.ninguno) return _FinDeSala(fin: state.fin);
    final sala = state.vista;
    if (sala == null) {
      // (El inicio en línea, sin sala, no pasa por aquí: lo arma `_CuerpoDelInicio`.)
      return const VistaSinSala();
    }

    return switch (sala.estado) {
      EstadoDeSala.esperando => VistaLobby(sala: sala),
      EstadoDeSala.preparando => VistaPreparacionEnLinea(sala: sala),
      EstadoDeSala.jugando => VistaPartidaEnLinea(sala: sala),
      EstadoDeSala.terminada =>
        sala.resultado == null
            ? const _FinDeSala(fin: FinDeSala.saliste)
            : VistaResultado(
                sala: sala,
                // Solo la partida que armó la cola cuenta para la clasificación. Las salas
                // con código del servidor son amistosas; contra bots y en la WiFi, nada.
                clasificatoria: SalidaDelMultijugador.deLaCola(context, sala.codigo),
                amistosa: (SalidaDelMultijugador.de(context)?.esInicio ?? false) &&
                    !SalidaDelMultijugador.deLaCola(context, sala.codigo),
                // Los botones quedan fijos abajo, siempre a la vista.
                pie: Row(
                  children: [
                    if (SalidaDelMultijugador.de(context)?.jugarOtraVez case final otraVez?) ...[
                      Expanded(
                        child: PiezaPresionable(
                          child: FilledButton(
                            key: const ValueKey('boton-jugar-otra-vez'),
                            onPressed: otraVez,
                            child: const Text('Jugar otra vez'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: PiezaPresionable(
                        child: FilledButton(
                          key: const ValueKey('boton-volver'),
                          onPressed: () => irseDelMultijugador(context),
                          child: const Text('Salir'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    };
  }
}

/// Cuando ya no se está en la sala: salió, el servidor la cerró, o se reinició.
class _FinDeSala extends StatelessWidget {
  final FinDeSala fin;

  const _FinDeSala({required this.fin});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(
          switch (fin) {
            FinDeSala.desaparecio =>
              'La sala ya no existe.',
            FinDeSala.cerrada => 'El anfitrión cerró la sala.',
            FinDeSala.teFuiste => 'Saliste de la sala.',
            _ => 'Ya no estás en la sala.',
          },
          key: const ValueKey('fin-de-la-sala'),
          textAlign: TextAlign.center,
          style: textos.titleMedium,
        ),
        const SizedBox(height: 24),
        PiezaPresionable(
          child: FilledButton(
            key: const ValueKey('boton-volver'),
            onPressed: () => irseDelMultijugador(context),
            child: const Text('Volver'),
          ),
        ),
      ],
    );
  }
}

/// La pestaña "Jugar" y, si el servidor no contesta, un enlace al pie para pasar a jugar sin
/// conexión. Nunca se cambia solo: lo decide el jugador.
class _Jugar extends StatelessWidget {
  /// Si el último pedido de la sala no llegó al servidor.
  final bool sinRespuesta;

  const _Jugar({required this.sinRespuesta});

  @override
  Widget build(BuildContext context) {
    final sinServidor = context.select(
      (ServidorCubit cubit) => cubit.state.disponibilidad == Disponibilidad.noDisponible,
    );
    final ocupado = context.select((SesionBloc bloc) => bloc.state.ocupado);
    return VistaInicioEnLinea(
      pie: !sinServidor && !sinRespuesta
          ? null
          : TextButton(
              key: const ValueKey('boton-jugar-sin-conexion'),
              onPressed: ocupado ? null : () => context.read<SesionBloc>().add(const PasoASinConexion()),
              child: const Text('Jugar sin conexión'),
            ),
    );
  }
}

/// Lo de la pantalla en el inicio en línea: las pestañas (y el aviso de error, si lo hay). La
/// flecha de atrás vuelve a "Jugar" antes de salir de la app.
class _CuerpoDelInicio extends StatelessWidget {
  final SalaState state;

  const _CuerpoDelInicio({required this.state});

  @override
  Widget build(BuildContext context) {
    final pestana = SalidaDelMultijugador.de(context)!.pestana!;

    return SondeoDeAvisos(
      child: ValueListenableBuilder<PestanaDelInicio>(
      valueListenable: pestana,
      builder: (context, actual, _) => PopScope(
        canPop: actual == PestanaDelInicio.jugar,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) pestana.value = PestanaDelInicio.jugar;
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: RecuadroDeAviso(
                  state.error!,
                  key: const ValueKey('error-de-sala'),
                  icono: Icons.error_outline_rounded,
                ),
              ),
            Expanded(
              child: PestanasDelInicio(
                pestana: pestana,
                construir: (context, p) => switch (p) {
                  PestanaDelInicio.jugar => _Jugar(sinRespuesta: state.error == SalaBloc.errorSinConexion),
                  PestanaDelInicio.sala => const PestanaSala(),
                  PestanaDelInicio.clasificacion => const ContenidoDeClasificacion(),
                  PestanaDelInicio.ligas => const ContenidoDeLigas(),
                  PestanaDelInicio.amigos => const PestanaAmigos(),
                },
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

/// La barra de abajo, conectada a la pestaña elegida y a la cola.
class _BarraConectada extends StatelessWidget {
  const _BarraConectada();

  @override
  Widget build(BuildContext context) {
    final pestana = SalidaDelMultijugador.de(context)!.pestana!;
    final buscando = context.select((ColaCubit cola) => cola.state.enLaCola);
    final avisos = context.select((AvisosCubit cubit) => cubit.state.total);

    return ValueListenableBuilder<PestanaDelInicio>(
      valueListenable: pestana,
      builder: (context, actual, _) => BarraDelInicio(
        actual: actual,
        buscando: buscando,
        avisosDeAmigos: avisos,
        alElegir: (elegida) => pestana.value = elegida,
      ),
    );
  }
}
