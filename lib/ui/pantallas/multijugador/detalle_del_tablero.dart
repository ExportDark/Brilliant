import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../modelo/mapa.dart';
import '../../../modelo/posicion.dart';
import '../../../modelo/tablero.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import '../../widgets/tablero_widget.dart';
import 'marcador.dart';
import 'tablero_chico.dart';
import 'textos_multijugador.dart';
import '../../widgets/dialogo_de_carton.dart';

/// Abre el tablero de [usuario] en grande, encima de la partida.
Future<void> mostrarTableroDe(BuildContext context, String usuario) {
  final bloc = context.read<SalaBloc>();
  return mostrarDialogoDeCarton<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: DetalleDelTablero(usuario: usuario),
    ),
  );
}

/// El tablero de otro jugador en grande, con sus números: lo que ya jugó, sin la casilla
/// de la ronda en curso (la sala no la manda hasta que la ronda termina). El número que
/// anotó en la última ronda va resaltado. Se actualiza solo mientras está abierto: si
/// termina una ronda, aparece su número nuevo.
class DetalleDelTablero extends StatelessWidget {
  final String usuario;

  const DetalleDelTablero({super.key, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return BlocBuilder<SalaBloc, SalaState>(
      // Solo cuando llega otra sala: no con cada segundo de la cuenta regresiva.
      buildWhen: (antes, ahora) => !identical(antes.vista, ahora.vista),
      builder: (context, state) {
        final sala = state.vista;
        final jugador = sala?.jugadores.where((j) => j.usuario == usuario).firstOrNull;
        final mapa = mapas.where((m) => m.nivel == sala?.nivel).firstOrNull;
        if (sala == null || jugador == null || mapa == null) {
          // La sala (o ese jugador) ya no está: el detalle se cierra solo, en vez de
          // quedar vacío con la pantalla tapada.
          cerrarSiSigueAbierta(context);
          return const SizedBox.shrink();
        }
        // Un servidor viejo manda las casillas ocupadas, pero no sus números.
        final sinNumeros = jugador.ocupadas.any((c) => !jugador.numeros.containsKey(c));

        final tablero = Tablero.desdeMapa(mapa).conValores({
          for (final MapEntry(:key, :value) in jugador.numeros.entries)
            Posicion.desdeNotacion(key): value,
        });
        final ultima = jugador.ultima == null ? null : Posicion.desdeNotacion(jugador.ultima!);
        final colorPorZona = {for (final z in sala.zonas) z.id: colorDeZona(z.color)};
        final zonas = [for (final id in jugador.zonas) ?colorPorZona[id]];

        return Dialog(
          key: const ValueKey('detalle-del-tablero'),
          backgroundColor: Paleta.carton,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (jugador.esBot) ...[
                        const Icon(Icons.smart_toy_outlined, color: Paleta.tinta, semanticLabel: 'Bot'),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          jugador.usuario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        '${jugador.puntos} pts',
                        key: const ValueKey('puntos-del-detalle'),
                        style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      '${jugador.ocupadas.length} de 49 casillas',
                      ?etiquetasDeJugador(mia: false, estado: jugador.estado),
                    ].join('. '),
                    style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                  ),
                  const SizedBox(height: 12),
                  if (sinNumeros) ...[
                    LayoutBuilder(
                      builder: (context, restricciones) => Center(
                        child: TableroChico(
                          mapa: mapa,
                          usuario: jugador.usuario,
                          ocupadas: jugador.ocupadas.toSet(),
                          ultima: jugador.ultima,
                          lado: restricciones.maxWidth,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Este servidor todavía no manda los números.',
                      key: const ValueKey('sin-numeros'),
                      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ] else
                    TableroWidget(
                      tablero: tablero,
                      numeroResaltadoEn: (posicion) => posicion == ultima,
                    ),
                  const SizedBox(height: 10),
                  if (ultima != null && !sinNumeros)
                    Text(
                      'Resaltado, lo que anotó en la última ronda.',
                      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                    ),
                  if (zonas.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text('Zonas que llenó: ', style: textos.bodySmall),
                        Expanded(
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final color in zonas)
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: coloresDeZona[color],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('cerrar-detalle'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Cierra la ruta (el diálogo o la hoja) en la que está [context], después de este cuadro,
/// si sigue abierta: cuando lo que mostraba ya no existe.
void cerrarSiSigueAbierta(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    final ruta = ModalRoute.of(context);
    if (ruta != null && ruta.isActive) Navigator.of(context).removeRoute(ruta);
  });
}
