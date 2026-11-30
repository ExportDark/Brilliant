import 'package:flutter/material.dart';

import '../../../modelo/mapa.dart';
import '../../../multijugador/modelos.dart';
import '../../tema.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/lista_por_paginas.dart';
import '../../widgets/piezas.dart';
import 'avisos_de_sala.dart';
import 'detalle_del_tablero.dart';
import 'marcador.dart';
import 'tarjeta_clasificatoria.dart';
import 'textos_multijugador.dart';

/// El final de la partida, en una hoja que no se desplaza: quién ganó y por qué terminó, cómo le fue a quien
/// mira en la clasificación (la escena de LP), y el ranking con los puntos y el tablero chico de cada uno,
/// **por páginas que caben** (al tocar una fila se ve el tablero en grande, con todo). Los botones de abajo,
/// [pie], quedan fijos. Cómo se repartieron las zonas está en "Cómo quedó", arriba.
class VistaResultado extends StatelessWidget {
  final VistaDeSala sala;

  /// Si es una partida del servidor: lleva la escena de cuántos LP ganó o perdió quien mira.
  final bool clasificatoria;

  /// Si es una sala con código del servidor: dice que es amistosa y no cuenta para el rango.
  final bool amistosa;

  /// Los botones de abajo (Salir, Jugar otra vez).
  final Widget? pie;

  const VistaResultado({
    super.key,
    required this.sala,
    this.clasificatoria = false,
    this.amistosa = false,
    this.pie,
  });

  /// El alto de cada fila del ranking.
  static const _altoDeFila = 56.0;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final resultado = sala.resultado!;
    final gane = resultado.ganadores.contains(sala.yo.usuario);
    final jugadores = {for (final j in sala.jugadores) j.usuario: j};
    final mapa = mapas.where((m) => m.nivel == sala.nivel).firstOrNull;
    // Los empatados en puntos y primeros comparten puesto.
    final puestos = puestosConEmpates(
      resultado.ranking,
      (f) => (f.estado == 'activo', f.puntos, f.primeros),
    );

    final titulo = gane
        ? (resultado.ganadores.length > 1
              ? '¡Empataste y ganaste!'
              : '¡Ganaste!')
        : resultado.ganadores.isEmpty
        ? 'Nadie ganó'
        : 'Ganó ${resultado.ganadores.join(' y ')}';

    final nadie = resultado.ganadores.isEmpty;

    return HojaDePantalla(
      key: const ValueKey('resultado'),
      pie: pie,
      cuerpo: [
        const AvisosDeSala(),
        // El cartel del final, en una fila: amarillo si ganaste; si no, de cartón, con el trofeo del
        // que ganó (o una bandera, si nadie ganó). El trofeo es la primera `Insignia`: el iris se cierra
        // sobre ella.
        Container(
          key: const ValueKey('cartel-del-resultado'),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: decoracionDePieza(
            color: gane ? Paleta.ficha : Paleta.cartonClaro,
            radio: 16,
          ),
          child: Row(
            children: [
              Insignia(
                icono: nadie ? Icons.flag_rounded : Icons.emoji_events_rounded,
                tamano: 48,
                color: gane
                    ? Paleta.cartonClaro
                    : nadie
                    ? Paleta.baseTablero
                    : Paleta.ficha,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      key: const ValueKey('titulo-del-resultado'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textos.titleLarge?.copyWith(color: Paleta.tinta),
                    ),
                    Text(
                      motivoDelFin(resultado.motivo, meta: sala.meta),
                      key: const ValueKey('motivo-del-fin'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodySmall?.copyWith(color: gane ? Paleta.tinta : Paleta.tintaSuave),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (clasificatoria)
          TarjetaClasificatoria(
            key: ValueKey('clasificatoria-${sala.codigo}'),
            codigo: sala.codigo,
            usuario: sala.yo.usuario,
          )
        else if (amistosa)
          const TarjetaAmistosa(),
        const LineaDeTinta(),
        // El ranking se queda con el alto que sobra, por páginas.
        ParteFlexible(
          minimo: 2 * _altoDeFila + ListaPorPaginas.altoDelPaginador,
          child: ListaPorPaginas<FilaDelRanking>(
            clave: 'ranking',
            total: resultado.ranking.length,
            altoDeFila: _altoDeFila,
            elemento: (i) => resultado.ranking[i],
            fila: (context, fila, i) => _FilaDelResultado(
              fila: fila,
              puesto: puestos[i],
              jugador: jugadores[fila.usuario],
              mapa: mapa,
              meta: sala.meta,
              mia: fila.usuario == sala.yo.usuario,
              lider: resultado.ganadores.contains(fila.usuario),
            ),
          ),
        ),
      ],
    );
  }
}

/// Un jugador en el resultado: su puesto, su tablero chico (al tocar la fila se ve en grande), su nombre y los
/// puntos.
class _FilaDelResultado extends StatelessWidget {
  final FilaDelRanking fila;
  final int puesto;
  final JugadorEnSala? jugador;
  final Mapa? mapa;
  final int? meta;
  final bool mia;
  final bool lider;

  const _FilaDelResultado({
    required this.fila,
    required this.puesto,
    required this.jugador,
    required this.mapa,
    required this.meta,
    required this.mia,
    required this.lider,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final fuera = fila.estado != 'activo';
    final tinta = fuera ? Paleta.tintaSuave : Paleta.tinta;
    final detalle = etiquetasDeJugador(mia: mia, estado: fila.estado, primeros: fila.primeros) ?? '';

    return Container(
      key: ValueKey('fila-${fila.usuario}'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: mia ? Paleta.ficha.withValues(alpha: 0.3) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          // La pista de puntos: cuánto llegó a llenar de la meta, como una raya fina abajo de la fila.
          if (meta != null && meta! > 0)
            Positioned(
              left: 4,
              right: 4,
              bottom: 0,
              child: PistaDePuntos(key: ValueKey('pista-${fila.usuario}'), avance: (fila.puntos / meta!).clamp(0.0, 1.0), apagada: fuera),
            ),
          _contenido(textos, fuera, tinta, detalle),
        ],
      ),
    );
  }

  Widget _contenido(TextTheme textos, bool fuera, Color tinta, String detalle) {
    return Builder(
      builder: (context) => Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: lider && !fuera ? Paleta.ficha : Paleta.baseTablero,
              border: lider && !fuera ? Border.all(color: Paleta.tinta, width: 2) : null,
              shape: BoxShape.circle,
            ),
            child: Text('$puesto', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Paleta.tinta)),
          ),
          const SizedBox(width: 8),
          // El tablero chico: al tocarlo (o la fila) se ve en grande.
          ?tableroChicoDe(mapa, jugador, lado: 44, alTocar: () => mostrarTableroDe(context, fila.usuario)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (jugador?.esBot ?? false) ...[
                      Icon(Icons.smart_toy_outlined, key: ValueKey('bot-${fila.usuario}'), size: 16, color: tinta, semanticLabel: 'Bot'),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        fila.usuario,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textos.bodyLarge?.copyWith(
                          color: tinta,
                          fontWeight: mia || lider ? FontWeight.w700 : FontWeight.w500,
                          decoration: fuera ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ],
                ),
                if (detalle.isNotEmpty)
                  Text(
                    detalle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${fila.puntos}', style: textos.titleLarge?.copyWith(color: tinta)),
                TextSpan(text: ' pts', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
              ],
            ),
            key: ValueKey('puntos-${fila.usuario}-${fila.puntos}'),
          ),
        ],
      ),
    );
  }
}
