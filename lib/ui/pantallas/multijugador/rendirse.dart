import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../tema.dart';
import 'confirmar_salida.dart';
import 'salida_del_multijugador.dart';

/// Pregunta si rendirse y, si se confirma, manda que [sala] se rinde. El estado que se veía al tocar
/// es el que viaja: si la partida termina con el diálogo abierto, el "sí" ya no rinde a nadie.
Future<void> rendirseConConfirmacion(BuildContext context, VistaDeSala sala) async {
  final bloc = context.read<SalaBloc>();
  final desde = sala.estado;
  if (await confirmarRendirse(context, clasificatoria: SalidaDelMultijugador.deLaCola(context, sala.codigo))) {
    bloc.add(Rendirse(desde: desde));
  }
}

/// "Rendirme", en la barra de arriba durante la partida: una banderita con su texto de ayuda. Solo
/// quien sigue en la partida lo ve; mientras va un pedido, no responde (así no se manda dos veces).
class BotonDeRendirse extends StatelessWidget {
  const BotonDeRendirse({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SalaBloc>().state;
    final sala = state.vista;
    if (sala == null || !sala.yo.activo) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('boton-rendirse'),
      tooltip: 'Rendirme',
      icon: const Icon(Icons.flag_outlined, color: Paleta.sobreLaMesa),
      onPressed: state.ocupado ? null : () => rendirseConConfirmacion(context, sala),
    );
  }
}
