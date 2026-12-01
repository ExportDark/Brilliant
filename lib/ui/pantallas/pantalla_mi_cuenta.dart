import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/sesion_bloc.dart';
import '../../cuenta/sesion_event.dart';
import '../../cuenta/sesion_state.dart';
import '../animacion/entradas.dart';
import '../tema.dart';
import '../widgets/confirmacion.dart';
import '../widgets/campo_de_contrasena.dart';
import '../widgets/recuadro_de_aviso.dart';
import '../widgets/inicial_del_usuario.dart';
import '../widgets/piezas.dart';
import 'clasificacion/pantalla_perfil_de_jugador.dart';
import '../widgets/dialogo_de_carton.dart';

/// "Mi cuenta": el usuario de la sesión, cerrar sesión, pasar a jugar sin conexión y
/// borrar la cuenta. Se abre desde el ícono de persona del inicio en línea.
///
/// Borrar la cuenta pide la contraseña en un diálogo, porque no se puede
/// deshacer. Al cerrar sesión o borrar la cuenta, la app vuelve sola a
/// "Iniciar sesión".
class PantallaMiCuenta extends StatelessWidget {
  const PantallaMiCuenta({super.key});

  Future<void> _preguntarSiBorrar(BuildContext context) {
    context.read<SesionBloc>().add(const AvisosDescartados());
    return mostrarDialogoDeCarton<void>(
      context: context,
      builder: (_) => const _DialogoBorrarCuenta(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return BlocBuilder<SesionBloc, SesionState>(
      builder: (context, state) {
        final usuario = state.usuario ?? '';

        return Scaffold(
          appBar: AppBar(title: const Text('Mi cuenta')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Center(
                child: Bandeja(
                  anchoMaximo: 420,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Cada pieza entra una tras otra, con el rebote de goma.
                      EntradaEscalonada(child: InicialDelUsuario(usuario)),
                      const SizedBox(height: 14),
                      EntradaEscalonada(
                        orden: 1,
                        child: Column(
                          children: [
                            Text(
                              usuario,
                              key: const ValueKey('usuario-de-la-sesion'),
                              textAlign: TextAlign.center,
                              style: textos.headlineSmall?.copyWith(
                                color: Paleta.tinta,
                              ),
                            ),
                            Text(
                              'Tienes la sesión iniciada en este aparato.',
                              textAlign: TextAlign.center,
                              style: textos.bodyMedium?.copyWith(
                                color: Paleta.tintaSuave,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Mi rango, mis estadísticas y mis últimas partidas.
                      EntradaEscalonada(
                        orden: 2,
                        child: PiezaPresionable(
                          child: FilledButton(
                            key: const ValueKey('boton-ver-mi-perfil'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    PantallaPerfilDeJugador(usuario: usuario),
                              ),
                            ),
                            child: const TextoConIcono(
                              Icons.military_tech_rounded,
                              'Ver mi perfil',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      EntradaEscalonada(
                        orden: 3,
                        child: PiezaPresionable(
                          child: FilledButton.tonal(
                            onPressed: state.ocupado
                                ? null
                                : () => context.read<SesionBloc>().add(
                                    const SalidaPedida(),
                                  ),
                            child: const TextoConIcono(
                              Icons.logout_rounded,
                              'Cerrar sesión',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Cierra la sesión de la cuenta y entra sin conexión con el mismo
                      // nombre: para jugar contra bots o en la WiFi.
                      TextButton(
                        key: const ValueKey('boton-jugar-sin-conexion'),
                        onPressed: state.ocupado
                            ? null
                            : () => context.read<SesionBloc>().add(
                                const PasoASinConexion(),
                              ),
                        child: const TextoConIcono(
                          Icons.wifi_off_rounded,
                          'Jugar sin conexión',
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Paleta.peligro,
                        ),
                        onPressed: state.ocupado
                            ? null
                            : () => _preguntarSiBorrar(context),
                        child: const TextoConIcono(
                          Icons.delete_forever_rounded,
                          'Borrar cuenta',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// El diálogo que confirma el borrado con la contraseña. Si el servidor la
/// rechaza, el error aparece en el campo y la cuenta sigue.
class _DialogoBorrarCuenta extends StatefulWidget {
  const _DialogoBorrarCuenta();

  @override
  State<_DialogoBorrarCuenta> createState() => _DialogoBorrarCuentaState();
}

class _DialogoBorrarCuentaState extends State<_DialogoBorrarCuenta> {
  final _formulario = GlobalKey<FormState>();
  final _contrasena = TextEditingController();

  @override
  void dispose() {
    _contrasena.dispose();
    super.dispose();
  }

  void _borrar() {
    // Enter en el teclado: con el pedido en camino no se manda otro.
    if (context.read<SesionBloc>().state.ocupado) return;
    if (!_formulario.currentState!.validate()) return;
    context.read<SesionBloc>().add(BorradoPedido(contrasena: _contrasena.text));
  }

  void _cancelar() {
    context.read<SesionBloc>().add(const AvisosDescartados());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Mientras se borra, el diálogo no se cierra (ni tocando afuera ni con atrás): si la
    // contraseña estaba mal, el error se ve aquí.
    final ocupado = context.select((SesionBloc bloc) => bloc.state.ocupado);
    return PopScope(
      canPop: !ocupado,
      child: BlocBuilder<SesionBloc, SesionState>(
        builder: (context, state) {
          final error = state.error;

          return AlertDialog(
            // En un celular bajo, con el teclado abierto, el diálogo se desplaza
            // en vez de desbordarse.
            scrollable: true,
            icon: const Icon(
              Icons.warning_amber_rounded,
              color: Paleta.peligro,
              size: 36,
            ),
            title: const Text('¿Borrar tu cuenta?'),
            actionsOverflowAlignment: accionesApiladas.alineacion,
            actionsOverflowDirection: accionesApiladas.direccion,
            actionsOverflowButtonSpacing: accionesApiladas.separacion,
            content: Form(
              key: _formulario,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Se borra para siempre, con todas sus sesiones. No se puede deshacer. '
                    'Escribe tu contraseña para confirmar.',
                  ),
                  const SizedBox(height: 16),
                  CampoDeContrasena(
                    key: const ValueKey('campo-contrasena-borrar'),
                    controlador: _contrasena,
                    etiqueta: 'Tu contraseña',
                    error: error?.de('current_password'),
                    habilitado: !state.ocupado,
                    pistasDeAutocompletado: const [],
                    alTerminar: _borrar,
                    validar: (texto) => (texto ?? '').isEmpty
                        ? 'Escribe tu contraseña para confirmar'
                        : null,
                  ),
                  if (error != null && error.generales.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    RecuadroDeAviso(
                      error.generales.join('\n'),
                      key: const ValueKey('error-de-cuenta'),
                      icono: Icons.error_outline_rounded,
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: state.ocupado ? null : _cancelar,
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: estiloDePeligro.merge(estiloDeBotonDeDialogo),
                onPressed: state.ocupado ? null : _borrar,
                child: const Text('Borrar cuenta'),
              ),
            ],
          );
        },
      ),
    );
  }
}
