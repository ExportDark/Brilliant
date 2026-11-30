import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../widgets/recuadro_de_aviso.dart';

/// Los avisos de la sala que van arriba de la hoja de cada pantalla: que se perdió la conexión (o se
/// está reconectando) y el último error. Si no hay ninguno, no ocupa nada. Va como la primera
/// sección del cuerpo, así la parte flexible de la hoja se achica en vez de desbordarse.
class AvisosDeSala extends StatelessWidget {
  const AvisosDeSala({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SalaBloc>().state;
    final sinConexion = state.enSala && state.conexion != Conexion.conectada;
    final error = state.error;
    if (!sinConexion && error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sinConexion)
            RecuadroDeAviso(
              state.conexion == Conexion.reconectando ? 'Reconectando con el servidor…' : 'Se perdió la conexión.',
              key: const ValueKey('aviso-de-conexion'),
              icono: Icons.wifi_off_rounded,
            ),
          if (sinConexion && error != null) const SizedBox(height: 6),
          if (error != null)
            RecuadroDeAviso(error, key: const ValueKey('error-de-sala'), icono: Icons.error_outline_rounded),
        ],
      ),
    );
  }
}
