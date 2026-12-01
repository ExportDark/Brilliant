import 'package:flutter/material.dart';

import '../../clasificacion/modelos.dart';
import '../tema.dart';
import 'piezas.dart';

/// La insignia de una temporada: una píldora con el número de la temporada y la mejor liga que se alcanzó
/// ("T2 · Oro"), con un punto del color de la liga. Se la lleva quien se clasificó en esa temporada.
class InsigniaDeTemporadaPildora extends StatelessWidget {
  final InsigniaDeTemporada insignia;

  const InsigniaDeTemporadaPildora({super.key, required this.insignia});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Container(
      key: ValueKey('insignia-T${insignia.temporada}'),
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration: decoracionDePieza(color: Paleta.cartonClaro, radio: 12, alto: 0, borde: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: insignia.liga.color,
              shape: BoxShape.circle,
              border: Border.all(color: Paleta.tinta, width: 1.5),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'T${insignia.temporada} · ${insignia.liga.nombre}',
            style: textos.bodySmall?.copyWith(color: Paleta.tinta, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Una fila de insignias: las que quepan en una línea, y "+N" por las que sobran.
class FilaDeInsignias extends StatelessWidget {
  final List<InsigniaDeTemporada> insignias;
  final int maximo;

  const FilaDeInsignias({super.key, required this.insignias, this.maximo = 3});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final vistas = insignias.take(maximo).toList();
    final sobran = insignias.length - vistas.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        children: [
          for (final insignia in vistas) ...[
            InsigniaDeTemporadaPildora(insignia: insignia),
            const SizedBox(width: 6),
          ],
          if (sobran > 0)
            Text('+$sobran', key: const ValueKey('mas-insignias'), style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
