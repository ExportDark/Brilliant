import 'package:flutter/material.dart';

import '../../../multijugador/modelos.dart';
import '../../tema.dart';
import 'textos_multijugador.dart';

/// Los jugadores de la sala: el anfitrión marcado, sus puntos, y si ya jugó la ronda
/// (o ya repartió, en la preparación). Solo lo público: nunca sus números.
class ListaDeJugadores extends StatelessWidget {
  final List<JugadorEnSala> jugadores;
  final String yo;

  /// Si se muestran los puntos (en el lobby todavía no hay).
  final bool conPuntos;

  /// Si se muestra quién ya jugó o ya repartió.
  final bool conListo;

  /// Si se marca al anfitrión. En una partida que armó la cola nadie lo es.
  final bool conAnfitrion;

  /// En cuántas columnas se reparten (2 para que quepan más en poco alto).
  final int columnas;

  const ListaDeJugadores({
    super.key,
    required this.jugadores,
    required this.yo,
    this.conPuntos = false,
    this.conListo = false,
    this.conAnfitrion = true,
    this.columnas = 1,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    if (columnas > 1) {
      return LayoutBuilder(
        builder: (context, restricciones) {
          const separacion = 12.0;
          final ancho = (restricciones.maxWidth - separacion * (columnas - 1)) / columnas;
          return Wrap(
            spacing: separacion,
            children: [
              for (final jugador in jugadores)
                SizedBox(width: ancho, child: _fila(textos, jugador)),
            ],
          );
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final jugador in jugadores) _fila(textos, jugador),
      ],
    );
  }

  Widget _fila(TextTheme textos, JugadorEnSala jugador) {
    return
          Padding(
            key: ValueKey('jugador-${jugador.usuario}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  jugador.anfitrion && conAnfitrion
                      ? Icons.star_rounded
                      : jugador.esBot
                      ? Icons.smart_toy_outlined
                      : Icons.person_outline_rounded,
                  key: jugador.esBot ? ValueKey('bot-${jugador.usuario}') : null,
                  semanticLabel: jugador.esBot ? 'Bot' : null,
                  size: 20,
                  color: jugador.activo ? Paleta.acento : Paleta.tintaSuave,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _conUnaLinea(
                    Text(
                    _nombre(jugador),
                    style: textos.bodyLarge?.copyWith(
                      color: jugador.activo ? Paleta.tinta : Paleta.tintaSuave,
                      decoration: jugador.activo
                          ? null
                          : TextDecoration.lineThrough,
                    ),
                  ),
                  ),
                ),
                if (conPuntos)
                  Text(
                    '${jugador.puntos} pts',
                    key: ValueKey('puntos-${jugador.usuario}'),
                    style: textos.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (conListo && jugador.activo) ...[
                  const SizedBox(width: 10),
                  Icon(
                    jugador.listo
                        ? Icons.check_circle_rounded
                        : Icons.hourglass_empty_rounded,
                    key: ValueKey('listo-${jugador.usuario}'),
                    size: 20,
                    color: jugador.listo
                        ? Paleta.disponible
                        : Paleta.tintaSuave,
                  ),
                ],
              ],
            ),
          );
  }

  /// Con varias columnas, el nombre se achica en vez de partirse en dos líneas ("ana (tú, anfitrión)").
  Widget _conUnaLinea(Widget nombre) => columnas > 1
      ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: nombre)
      : nombre;

  String _nombre(JugadorEnSala jugador) {
    final etiquetas = [
      if (jugador.usuario == yo) 'tú',
      if (jugador.anfitrion && conAnfitrion) 'anfitrión',
      if (!jugador.activo) estadoDeSalida(jugador.estado),
    ];
    return etiquetas.isEmpty
        ? jugador.usuario
        : '${jugador.usuario} (${etiquetas.join(', ')})';
  }
}
