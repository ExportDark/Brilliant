import 'package:flutter/material.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/motor/puntuacion.dart';
import '../../tema.dart';
import '../../widgets/explicacion_de_jugada.dart';
import 'marcador.dart';
import 'textos_multijugador.dart';

/// Una zona que alguien llenó: cuál, quién, en qué puesto, en qué ronda y cuánto le dio.
class ZonaLlena {
  final ZonaEnSala zona;
  final PuestoTomado puesto;
  final int puntos;

  const ZonaLlena({required this.zona, required this.puesto, required this.puntos});

  /// Qué la distingue de las demás: la zona y quién la llenó (cada uno la llena una vez).
  String get clave => '${zona.id}-${puesto.usuario}';

  /// "Lola llenó una zona verde: 1.º, +5", o "Llenaste…" si fue [yo]. Si ya no daba
  /// puntos: "…: 4.º, sin puntos".
  String texto(String yo) {
    final quien = puesto.usuario == yo ? 'Llenaste' : '${puesto.usuario} llenó';
    final color = colorDeZona(zona.color);
    final deQueColor = color == null ? '' : ' ${nombreDeZona(color)}';
    final cuanto = puntos > 0 ? '+$puntos' : 'sin puntos';
    return '$quien una zona$deQueColor: ${ordinal(puesto.puesto)}, $cuanto';
  }
}

/// Lo que da el [puesto] de [zona]: lo que manda la sala, o la tabla de puntos si no lo
/// manda (un servidor viejo).
int puntosDelPuestoEn(VistaDeSala sala, ZonaEnSala zona, int puesto) {
  if (puesto >= 1 && puesto <= zona.puntosPorPuesto.length) {
    return zona.puntosPorPuesto[puesto - 1];
  }
  try {
    return puntosDelPuesto(sala.nivel, zona.tipo, puesto);
  } on ArgumentError {
    return 0;
  }
}

/// Todas las zonas llenas de [sala], de la más nueva a la más vieja (en la misma ronda,
/// por puesto). Sale de los puestos de cada zona: se ve entera aunque uno entre a mitad
/// de la partida.
List<ZonaLlena> zonasLlenas(VistaDeSala sala) => [
      for (final zona in sala.zonas)
        for (final puesto in zona.puestos)
          ZonaLlena(
            zona: zona,
            puesto: puesto,
            puntos: puntosDelPuestoEn(sala, zona, puesto.puesto),
          ),
    ]..sort((a, b) {
        final porRonda = b.puesto.ronda.compareTo(a.puesto.ronda);
        return porRonda != 0 ? porRonda : a.puesto.puesto.compareTo(b.puesto.puesto);
      });

/// "Lo que pasó": cada zona llena, de la más nueva a la más vieja, con su ronda. Por si se
/// pasó un aviso.
class LoQuePaso extends StatelessWidget {
  final VistaDeSala sala;

  const LoQuePaso({super.key, required this.sala});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final llenas = zonasLlenas(sala);

    return TarjetaDeSeccion(
      key: const ValueKey('lo-que-paso'),
      titulo: 'Lo que pasó',
      child: llenas.isEmpty
          ? Text(
              'Todavía nadie llenó una zona.',
              style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final llena in llenas)
                  Padding(
                    key: ValueKey('paso-${llena.clave}'),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 64,
                          child: Text(
                            'Ronda ${llena.puesto.ronda}',
                            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, right: 8),
                          child: _Punto(color: llena.zona.color),
                        ),
                        Expanded(
                          child: Text(llena.texto(sala.yo.usuario), style: textos.bodyMedium),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Un punto del color de una zona.
class _Punto extends StatelessWidget {
  final String color;

  const _Punto({required this.color});

  @override
  Widget build(BuildContext context) {
    final zona = colorDeZona(color);
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: zona == null ? Paleta.tintaSuave : coloresDeZona[zona],
        shape: BoxShape.circle,
        border: Border.all(color: Paleta.tinta, width: 1),
      ),
    );
  }
}
