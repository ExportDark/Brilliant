import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/cola.dart';
import '../../../multijugador/cola_cubit.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';

/// "¡Partida encontrada!": con el tiempo que queda para aceptar, una marca por cada jugador
/// (llena si ya aceptó), y "Aceptar" y "Rechazar". Nunca dice contra quién se juega. Se cierra
/// sola cuando la partida se deshace; si todos aceptan, quien lo abrió se encarga de ir a la sala.
///
/// Se abre con [mostrarPartidaEncontrada]; necesita un [ColaCubit] más arriba.
Future<void> mostrarPartidaEncontrada(BuildContext context, ColaCubit cola) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BlocProvider.value(value: cola, child: const DialogoPartidaEncontrada()),
  );
}

class DialogoPartidaEncontrada extends StatelessWidget {
  const DialogoPartidaEncontrada({super.key});

  /// Los segundos que da el servidor para aceptar (para dibujar el anillo).
  static const segundosParaAceptar = 15;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ColaCubit, ColaState>(
      // Cualquier otra cosa que no sea una propuesta: se deshizo, o ya empezó la partida.
      listenWhen: (antes, ahora) => antes.hayPropuesta && !ahora.hayPropuesta,
      listener: (context, estado) {
        // Si todos aceptaron, `PantallaInicioEnLinea` cierra todo y abre la sala.
        if (estado.estado is! ColaLista) Navigator.of(context).pop();
      },
      builder: (context, estado) {
        final propuesta = estado.estado;
        return PopScope(
          canPop: false,
          child: Dialog(
            key: const ValueKey('dialogo-partida-encontrada'),
            backgroundColor: Paleta.cartonClaro,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: propuesta is ColaPropuesta
                    ? _Contenido(propuesta: propuesta, ocupado: estado.ocupado, error: estado.error)
                    : const SizedBox(height: 120),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Contenido extends StatelessWidget {
  final ColaPropuesta propuesta;
  final bool ocupado;
  final String? error;

  const _Contenido({required this.propuesta, required this.ocupado, required this.error});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cola = context.read<ColaCubit>();
    final segundos = propuesta.segundos;
    final fraccion = math.min(1.0, segundos / DialogoPartidaEncontrada.segundosParaAceptar);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '¡Partida encontrada!',
          textAlign: TextAlign.center,
          style: textos.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Clasificatoria · ${propuesta.jugadores} jugadores',
          textAlign: TextAlign.center,
          style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
        ),
        const SizedBox(height: 18),
        Semantics(
          container: true,
          label: 'Quedan $segundos segundos para aceptar',
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    key: const ValueKey('anillo-de-aceptar'),
                    value: fraccion,
                    strokeWidth: 7,
                    backgroundColor: Paleta.baseTablero,
                    color: segundos <= 5 ? Paleta.peligro : Paleta.ficha,
                  ),
                ),
                Text(
                  '$segundos',
                  key: const ValueKey('segundos-para-aceptar'),
                  style: textos.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          container: true,
          label: '${propuesta.aceptaron} de ${propuesta.jugadores} aceptaron',
          excludeSemantics: true,
          child: Row(
            key: const ValueKey('marcas-de-aceptar'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < propuesta.jugadores; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < propuesta.aceptaron ? Paleta.disponible : Paleta.cartonClaro,
                    border: Border.all(color: Paleta.tinta, width: 2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (propuesta.acepte)
          Text(
            'Esperando a los demás…',
            key: const ValueKey('esperando-a-los-demas'),
            textAlign: TextAlign.center,
            style: textos.bodyLarge?.copyWith(color: Paleta.tintaSuave),
          )
        else ...[
          PiezaPresionable(
            child: FilledButton(
              key: const ValueKey('boton-aceptar-partida'),
              onPressed: ocupado ? null : cola.aceptar,
              child: const Text('Aceptar'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const ValueKey('boton-rechazar-partida'),
            onPressed: ocupado ? null : cola.rechazar,
            child: const Text('Rechazar'),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 10),
          Text(
            error!,
            textAlign: TextAlign.center,
            style: textos.bodySmall?.copyWith(color: Paleta.peligro),
          ),
        ],
      ],
    );
  }
}
