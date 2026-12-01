import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/modo_de_juego.dart';
import '../../cuenta/servidor_cubit.dart';
import '../../cuenta/servidor_state.dart';
import '../../cuenta/sesion_bloc.dart';
import '../../cuenta/sesion_event.dart';
import '../../cuenta/sesion_state.dart';
import '../animacion/entradas.dart';
import '../tema.dart';
import '../widgets/campo_de_contrasena.dart';
import '../widgets/indicador_del_servidor.dart';
import '../widgets/logo_brilliant.dart';
import '../widgets/recuadro_de_aviso.dart';
import '../widgets/servidor_para_entrar.dart';
import 'dialogo_del_servidor.dart';
import 'pantalla_crear_cuenta.dart';
import '../widgets/piezas.dart';
import '../widgets/dialogo_de_carton.dart';

/// "Entrar": la pantalla con la que arranca la app si no hay sesión. Tiene dos caras, una
/// por [ModoDeJuego]:
///
/// - **En línea**, con un servidor disponible: usuario y contraseña, y crear la cuenta.
/// - **Sin conexión**, sin servidor: solo el nombre.
///
/// La cara la decide el servidor, sin saltos: el campo "Usuario" es el mismo en las dos
/// (no se mueve ni pierde lo escrito), "Buscando…" nunca la cambia, a mitad de algo (con
/// la contraseña escrita, o un pedido en camino) tampoco, y si el jugador eligió una con su
/// enlace, se respeta. Lo que cambia (la contraseña, crear la cuenta, el botón) entra y sale
/// con un fundido. Abajo se ve si el servidor está disponible, y tocándolo se elige otro.
class PantallaEntrar extends StatefulWidget {
  const PantallaEntrar({super.key});

  @override
  State<PantallaEntrar> createState() => _PantallaEntrarState();
}

class _PantallaEntrarState extends State<PantallaEntrar> {
  final _formulario = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  final _enUsuario = FocusNode();
  final _enContrasena = FocusNode();

  /// La cara que se muestra.
  late ModoDeJuego _cara;

  /// Si el jugador la eligió con un enlace: entonces el servidor ya no la cambia.
  var _elegidaAMano = false;

  SesionBloc get _sesion => context.read<SesionBloc>();

  @override
  void initState() {
    super.initState();
    // Si ya se sabe si hay servidor, esa; si todavía se busca, la del último modo con que
    // se entró (sin él, la que no necesita servidor).
    _cara =
        _caraSegun(context.read<ServidorCubit>().state.disponibilidad) ??
        _sesion.ultimoModo ??
        ModoDeJuego.sinConexion;
    _recordarUsuario();
  }

  /// La cara que pide el servidor, o `null` mientras se lo busca: "Buscando…" no la cambia.
  static ModoDeJuego? _caraSegun(Disponibilidad disponibilidad) =>
      switch (disponibilidad) {
        Disponibilidad.disponible ||
        Disponibilidad.variosEncontrados => ModoDeJuego.enLinea,
        Disponibilidad.noDisponible => ModoDeJuego.sinConexion,
        Disponibilidad.revisando => null,
      };

  /// Pone el último usuario que entró, y en línea deja listo para escribir la contraseña.
  /// Si el jugador ya escribió algo mientras tanto, no se pisa.
  Future<void> _recordarUsuario() async {
    final ultimo = await _sesion.ultimoUsuario();
    if (!mounted || ultimo == null || _usuario.text.isNotEmpty) return;
    _usuario.text = ultimo;
    if (_cara == ModoDeJuego.enLinea) _enContrasena.requestFocus();
  }

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    _enUsuario.dispose();
    _enContrasena.dispose();
    super.dispose();
  }

  /// El servidor cambió: si hay un resultado firme y el jugador no está a mitad de algo,
  /// la cara lo sigue.
  void _alCambiarElServidor(BuildContext context, ServidorState servidor) {
    final pedida = _caraSegun(servidor.disponibilidad);
    if (pedida == null || pedida == _cara || _elegidaAMano) return;
    if (_sesion.state.ocupado) return;
    // Con la contraseña escrita no se la quita de la vista: el botón se apaga y el enlace
    // "Jugar sin conexión" ya está.
    if (pedida == ModoDeJuego.sinConexion && _contrasena.text.isNotEmpty) {
      return;
    }
    _cambiarA(pedida);
  }

  void _cambiarA(ModoDeJuego cara) {
    _sesion.add(const AvisosDescartados());
    if (cara == ModoDeJuego.sinConexion) {
      // La contraseña no queda escrita donde no se ve; el foco pasa al nombre.
      _contrasena.clear();
      if (_enContrasena.hasFocus) _enUsuario.requestFocus();
    }
    setState(() => _cara = cara);
  }

  void _elegir(ModoDeJuego cara) {
    _elegidaAMano = true;
    _cambiarA(cara);
  }

  void _entrar() {
    // Enter en el teclado respeta lo mismo que el botón: sin servidor, o con un pedido
    // en camino, no se manda nada.
    if (_cara != ModoDeJuego.enLinea) return;
    if (_sesion.state.ocupado || !servidorDisponibleAhora(context)) return;
    if (!_formulario.currentState!.validate()) return;
    _sesion.add(
      EntradaPedida(
        usuario: _usuario.text.trim(),
        contrasena: _contrasena.text,
      ),
    );
  }

  void _jugarSinConexion() {
    if (_cara != ModoDeJuego.sinConexion || _sesion.state.ocupado) return;
    if (!_formulario.currentState!.validate()) return;
    _sesion.add(EntradaSinConexion(_usuario.text));
  }

  /// Al escribir de nuevo, el error del intento anterior ya no aplica.
  void _alCambiar(String _) {
    if (_sesion.state.error != null || _sesion.state.aviso != null) {
      _sesion.add(const AvisosDescartados());
    }
  }

  void _cambiarServidor() {
    _sesion.add(const AvisosDescartados());
    mostrarDialogoDeCarton<void>(
      context: context,
      builder: (_) => const DialogoDelServidor(),
    );
  }

  Future<void> _irACrearCuenta() async {
    _sesion.add(const AvisosDescartados());
    // Si la cuenta se creó pero no se pudo entrar, vuelve con el usuario: queda escrito,
    // listo para poner la contraseña.
    final creada = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PantallaCrearCuenta()),
    );
    if (creada == null || !mounted) return;
    _usuario.text = creada;
    _enContrasena.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final enLinea = _cara == ModoDeJuego.enLinea;
    final hayServidor = servidorListo(context);
    final duracion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return BlocListener<ServidorCubit, ServidorState>(
      listener: _alCambiarElServidor,
      child: BlocBuilder<SesionBloc, SesionState>(
        builder: (context, state) {
          final error = state.error;
          final aviso = state.aviso;

          return Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                child: Center(
                  child: Bandeja(
                    anchoMaximo: 420,
                    child: Form(
                      key: _formulario,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const LogoBrilliant(),
                            const SizedBox(height: 6),
                            EntradaEscalonada(
                              orden: 2,
                              child: _Fundido(
                                duracion: duracion,
                                child: Text(
                                  enLinea
                                      ? 'Inicia sesión para jugar.'
                                      : 'Escribe tu nombre para jugar.',
                                  key: ValueKey(_cara),
                                  textAlign: TextAlign.center,
                                  style: textos.bodyLarge?.copyWith(
                                    color: Paleta.tintaSuave,
                                  ),
                                ),
                              ),
                            ),
                            if (aviso != null) ...[
                              const SizedBox(height: 18),
                              RecuadroDeAviso(
                                aviso,
                                key: const ValueKey('aviso-de-sesion'),
                                icono: Icons.info_outline_rounded,
                              ),
                            ],
                            const SizedBox(height: 28),
                            // El mismo campo en las dos caras: no se mueve ni pierde lo
                            // escrito al cambiar.
                            EntradaEscalonada(
                              orden: 3,
                              desliz: 10,
                              child: TextFormField(
                                key: const ValueKey('campo-usuario'),
                                controller: _usuario,
                                focusNode: _enUsuario,
                                enabled: !state.ocupado,
                                autocorrect: false,
                                textInputAction: enLinea
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                autofillHints: const [AutofillHints.username],
                                onChanged: _alCambiar,
                                onFieldSubmitted: (_) {
                                  if (!enLinea) _jugarSinConexion();
                                },
                                validator: (texto) =>
                                    (texto ?? '').trim().isEmpty
                                    ? 'Escribe tu usuario'
                                    : null,
                                decoration: InputDecoration(
                                  labelText: 'Usuario',
                                  prefixIcon: const Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                  errorText: error?.de('username'),
                                ),
                              ),
                            ),
                            _Plegable(
                              duracion: duracion,
                              child: enLinea
                                  ? Padding(
                                      key: const ValueKey('cara-en-linea'),
                                      padding: const EdgeInsets.only(top: 14),
                                      child: CampoDeContrasena(
                                        key: const ValueKey('campo-contrasena'),
                                        controlador: _contrasena,
                                        focusNode: _enContrasena,
                                        etiqueta: 'Contraseña',
                                        error: error?.de('password'),
                                        habilitado: !state.ocupado,
                                        alCambiar: _alCambiar,
                                        alTerminar: _entrar,
                                        validar: (texto) =>
                                            (texto ?? '').isEmpty
                                            ? 'Escribe tu contraseña'
                                            : null,
                                      ),
                                    )
                                  : const SizedBox(
                                      key: ValueKey('cara-sin-conexion'),
                                      width: double.infinity,
                                    ),
                            ),
                            if (error != null &&
                                error.generales.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              RecuadroDeAviso(
                                error.generales.join('\n'),
                                key: const ValueKey('error-de-cuenta'),
                                icono: Icons.error_outline_rounded,
                              ),
                            ],
                            const SizedBox(height: 24),
                            EntradaEscalonada(
                              orden: 4,
                              desliz: 10,
                              child: PiezaPresionable(
                                child: FilledButton(
                                  key: const ValueKey('boton-entrar'),
                                  onPressed:
                                      state.ocupado || (enLinea && !hayServidor)
                                      ? null
                                      : enLinea
                                      ? _entrar
                                      : _jugarSinConexion,
                                  child: state.ocupado
                                      ? const _Esperando()
                                      : _Fundido(
                                          duracion: duracion,
                                          child: Text(
                                            enLinea
                                                ? 'Entrar'
                                                : 'Jugar sin conexión',
                                            key: ValueKey(_cara),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            _Plegable(
                              duracion: duracion,
                              child: enLinea
                                  ? Column(
                                      key: const ValueKey('enlaces-en-linea'),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        TextButton(
                                          onPressed: state.ocupado
                                              ? null
                                              : _irACrearCuenta,
                                          child: const Text(
                                            '¿No tienes cuenta? Crea una',
                                          ),
                                        ),
                                        TextButton(
                                          key: const ValueKey(
                                            'enlace-sin-conexion',
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Paleta.tintaSuave,
                                            textStyle: textos.bodyMedium,
                                          ),
                                          onPressed: state.ocupado
                                              ? null
                                              : () => _elegir(
                                                  ModoDeJuego.sinConexion,
                                                ),
                                          child: const Text(
                                            'Jugar sin conexión',
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        const ServidorParaEntrar(),
                                      ],
                                    )
                                  : hayServidor
                                  ? TextButton(
                                      key: const ValueKey(
                                        'enlace-iniciar-sesion',
                                      ),
                                      onPressed: state.ocupado
                                          ? null
                                          : () => _elegir(ModoDeJuego.enLinea),
                                      child: const Text('Iniciar sesión'),
                                    )
                                  : const SizedBox(
                                      key: ValueKey('sin-enlaces'),
                                      width: double.infinity,
                                    ),
                            ),
                            const SizedBox(height: 12),
                            IndicadorDelServidor(
                              alTocar: state.ocupado ? null : _cambiarServidor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cambia su hijo (de otra clave) con un fundido corto.
class _Fundido extends StatelessWidget {
  final Duration duracion;
  final Widget child;

  const _Fundido({required this.duracion, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(duration: duracion, child: child);
  }
}

/// Cambia su hijo (de otra clave) plegándolo y desplegándolo de arriba hacia abajo, con un
/// fundido: lo de abajo se corre suave, sin saltar.
class _Plegable extends StatelessWidget {
  final Duration duracion;
  final Widget child;

  const _Plegable({required this.duracion, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duracion,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (hijo, animacion) => FadeTransition(
        opacity: animacion,
        child: SizeTransition(
          sizeFactor: animacion,
          alignment: Alignment.topCenter,
          child: hijo,
        ),
      ),
      layoutBuilder: (actual, anteriores) => Stack(
        alignment: Alignment.topCenter,
        children: [...anteriores, ?actual],
      ),
      child: child,
    );
  }
}

/// La ruedita del botón mientras el servidor contesta.
class _Esperando extends StatelessWidget {
  const _Esperando();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 22,
      child: CircularProgressIndicator(strokeWidth: 2.5),
    );
  }
}
