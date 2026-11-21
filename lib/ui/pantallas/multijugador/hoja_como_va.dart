import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import 'lo_que_paso.dart';
import 'detalle_del_tablero.dart';
import 'marcador.dart';
import 'panel_de_zonas.dart';

/// El botón "Cómo va" de la barra de arriba, junto a "Reglas": abre [HojaComoVa]. Con la
/// partida terminada dice "Cómo quedó".
class BotonComoVa extends StatelessWidget {
  final bool terminada;

  const BotonComoVa({super.key, this.terminada = false});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('boton-como-va'),
      tooltip: terminada ? 'Cómo quedó' : 'Cómo va la partida',
      icon: const Icon(Icons.leaderboard_rounded),
      onPressed: () => mostrarComoVa(context),
    );
  }
}

/// Abre "Cómo va" en una hoja que sube desde abajo, sin dejar la partida.
Future<void> mostrarComoVa(BuildContext context) {
  final bloc = context.read<SalaBloc>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => BlocProvider.value(value: bloc, child: const HojaComoVa()),
  );
}

/// Cómo va la partida: el marcador (puestos, puntos y la pista hacia la meta), "Lo que
/// pasó" (cada zona llena, con su ronda) y las zonas (qué sigue dando puntos). Se
/// actualiza sola mientras está abierta. Con la partida terminada, "Cómo quedó": sin el
/// marcador, que ya está en el resultado.
class HojaComoVa extends StatelessWidget {
  const HojaComoVa({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final alto = MediaQuery.sizeOf(context).height;

    return BlocBuilder<SalaBloc, SalaState>(
      // Solo cuando llega otra sala: no con cada segundo de la cuenta regresiva.
      buildWhen: (antes, ahora) => !identical(antes.vista, ahora.vista),
      builder: (context, state) {
        final sala = state.vista;
        if (sala == null) {
          // La sala ya no está: la hoja se cierra sola, en vez de quedar vacía.
          cerrarSiSigueAbierta(context);
          return const SizedBox.shrink();
        }
        final terminada = sala.estado == EstadoDeSala.terminada;

        return ConstrainedBox(
          key: const ValueKey('hoja-como-va'),
          constraints: BoxConstraints(maxHeight: alto * 0.85),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        terminada ? 'Cómo quedó' : 'Cómo va',
                        style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      if (!terminada) ...[
                        Marcador(
                          jugadores: sala.jugadores,
                          yo: sala.yo.usuario,
                          zonas: sala.zonas,
                          meta: sala.meta,
                        ),
                        const SizedBox(height: 14),
                      ],
                      LoQuePaso(sala: sala),
                      const SizedBox(height: 14),
                      PanelDeZonas(zonas: sala.zonas),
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
