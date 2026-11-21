import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../modelo/mapa.dart';
import '../../../multijugador/modelos.dart';
import '../../animacion/cartoon.dart';
import '../../tema.dart';
import 'avisos_de_zona.dart';
import 'detalle_del_tablero.dart';
import 'marcador.dart';
import 'tablero_chico.dart';
import 'textos_multijugador.dart';

/// Los tableros chicos de los demás, en una fila arriba de mi tablero, **ordenados por
/// puntos de izquierda a derecha** (como el marcador: [compararPorPuntos]). Cuando cambia el
/// orden, cada ficha se desliza a su lugar, sin saltos; con "Quitar animaciones", cambia de
/// lugar sin moverse. Cada una con su nombre, sus puntos, si ya jugó la ronda (✓ o reloj de
/// arena), el robot si es un bot, y apagada si se fue. Se achican para que entren hasta 5
/// en una fila, también en un celular de 320. Tocar una abre su tablero en grande
/// ([mostrarTableroDe]).
///
/// Mientras se avisa que alguien llenó una zona ([AvisosDeZona]), esa zona parpadea en su
/// tablero chico.
class TablerosDeLosDemas extends StatelessWidget {
  final List<JugadorEnSala> jugadores;
  final Mapa mapa;

  const TablerosDeLosDemas({super.key, required this.jugadores, required this.mapa});

  static const _separacion = 8.0;
  static const _anchoMaximo = 96.0;

  /// Cuánto tarda una ficha en deslizarse a su lugar nuevo.
  static const deslizamiento = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final aviso = AvisosDeZona.actual(context);
    final ordenados = [...jugadores]..sort(compararPorPuntos);
    if (ordenados.isEmpty) return const SizedBox.shrink();
    final duracion = Cartoon.duracion(context, deslizamiento);

    return LayoutBuilder(
      builder: (context, restricciones) {
        final cuantos = ordenados.length;
        final ancho = math.min(
          _anchoMaximo,
          (restricciones.maxWidth - _separacion * (cuantos - 1)) / cuantos,
        );
        final inicio =
            (restricciones.maxWidth - (ancho * cuantos + _separacion * (cuantos - 1))) / 2;

        return Stack(
          key: const ValueKey('tableros-de-los-demas'),
          children: [
            // Le da el alto a la fila: una ficha igual, invisible, sin claves ni toque. Las
            // de verdad van encima, en su lugar, y se deslizan cuando cambia el orden.
            Opacity(
              opacity: 0,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: ancho,
                      child: _FichaDeJugador(
                        jugador: ordenados.first,
                        mapa: mapa,
                        aviso: null,
                        conClaves: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            for (final (i, jugador) in ordenados.indexed)
              AnimatedPositioned(
                key: ValueKey('lugar-de-${jugador.usuario}'),
                duration: duracion,
                curve: Curves.easeInOutCubic,
                left: inicio + i * (ancho + _separacion),
                top: 0,
                bottom: 0,
                width: ancho,
                child: _FichaDeJugador(
                  jugador: jugador,
                  mapa: mapa,
                  aviso: aviso?.llena.puesto.usuario == jugador.usuario ? aviso : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FichaDeJugador extends StatelessWidget {
  final JugadorEnSala jugador;
  final Mapa mapa;
  final AvisoDeZona? aviso;

  /// Sin claves: la ficha invisible que le da el alto a la fila.
  final bool conClaves;

  const _FichaDeJugador({
    required this.jugador,
    required this.mapa,
    required this.aviso,
    this.conClaves = true,
  });

  Key? _clave(String texto) => conClaves ? ValueKey(texto) : null;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final tinta = jugador.activo ? Paleta.tinta : Paleta.tintaSuave;
    final aviso = this.aviso;

    final salida = estadoDeSalida(jugador.estado);
    return Semantics(
      button: true,
      label: [
        'Tablero de ${jugador.usuario}: ${jugador.ocupadas.length} de 49 casillas ocupadas',
        '${jugador.puntos} puntos',
        if (salida.isNotEmpty) salida,
      ].join(', '),
      hint: 'Toca para verlo en grande',
      excludeSemantics: true,
      child: Material(
        color: Paleta.cartonClaro,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Paleta.tinta, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: _clave('tablero-de-${jugador.usuario}'),
          onTap: () => mostrarTableroDe(context, jugador.usuario),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 5, 4, 4),
            child: LayoutBuilder(
              builder: (context, restricciones) => Column(
                children: [
                  TableroChico(
                    key: _clave('tablero-chico-${jugador.usuario}'),
                    mapa: mapa,
                    usuario: jugador.usuario,
                    ocupadas: jugador.ocupadas.toSet(),
                    ultima: jugador.ultima,
                    apagado: !jugador.activo,
                    lado: math.min(restricciones.maxWidth, TableroChico.ladoNatural * 1.3),
                    resaltadas: aviso == null ? const {} : aviso.llena.zona.casillas.toSet(),
                    parpadeo: aviso?.vez ?? 0,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (jugador.esBot) ...[
                        Icon(
                          Icons.smart_toy_outlined,
                          key: _clave('bot-${jugador.usuario}'),
                          size: 12,
                          color: tinta,
                        ),
                        const SizedBox(width: 2),
                      ],
                      Flexible(
                        child: Text(
                          jugador.usuario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodySmall?.copyWith(
                            color: tinta,
                            fontWeight: FontWeight.w600,
                            decoration: jugador.activo ? null : TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          '${jugador.puntos} pts',
                          key: _clave('puntos-${jugador.usuario}-${jugador.puntos}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodySmall?.copyWith(
                            color: tinta,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      if (jugador.activo)
                        Icon(
                          jugador.listo
                              ? Icons.check_circle_rounded
                              : Icons.hourglass_empty_rounded,
                          key: _clave('listo-${jugador.usuario}'),
                          size: 13,
                          color: jugador.listo ? Paleta.disponible : Paleta.tintaSuave,
                        )
                      else
                        // Se fue: ya no juega.
                        Icon(
                          Icons.logout_rounded,
                          key: _clave('fuera-${jugador.usuario}'),
                          size: 13,
                          color: Paleta.tintaSuave,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
