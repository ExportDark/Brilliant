import 'package:flutter/material.dart';

import '../../../clasificacion/modelos.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/insignia_de_temporada.dart';
import '../../widgets/piezas.dart';
import '../../widgets/dialogo_de_carton.dart';

/// El resumen de fin de temporada, que se muestra una sola vez: la primera vez que se abre la app después de
/// que cerró una temporada en la que se jugó. Dice en qué liga se terminó, en qué puesto, la insignia que se
/// lleva y que el emblema lleva el marco de esa liga hasta el próximo cierre.
Future<void> mostrarResumenDeTemporada(BuildContext context, ResumenDeTemporada resumen) {
  return mostrarDialogoDeCarton<void>(
    context: context,
    barrierDismissible: false,
    builder: (contexto) {
      final textos = Theme.of(contexto).textTheme;
      final clasificado = resumen.rango.clasificado;
      final insignia = resumen.insignia;
      return Dialog(
        key: const ValueKey('resumen-de-temporada'),
        backgroundColor: Paleta.cartonClaro,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // El emblema entra con su "¡ding!", ya con su marco.
                Center(
                  child: EmblemaConDing(rango: resumen.rango, tamano: 96, marco: insignia?.liga),
                ),
                const SizedBox(height: 12),
                Text(
                  'La temporada ${resumen.temporada} terminó',
                  key: const ValueKey('titulo-del-resumen'),
                  textAlign: TextAlign.center,
                  style: textos.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  clasificado
                      ? 'Quedaste ${resumen.rango.nombre}${resumen.puesto == null ? '' : ' · ${resumen.puesto}.º de ${resumen.de}'}.'
                      : 'No llegaste a clasificarte: te faltaron partidas de las 5.',
                  key: const ValueKey('resultado-del-resumen'),
                  textAlign: TextAlign.center,
                  style: textos.bodyLarge,
                ),
                if (insignia != null) ...[
                  const SizedBox(height: 10),
                  Center(child: InsigniaDeTemporadaPildora(insignia: insignia)),
                  const SizedBox(height: 6),
                  Text(
                    'Tu emblema lleva el marco de ${insignia.liga.nombre} hasta que cierre la próxima temporada.',
                    key: const ValueKey('nota-del-marco'),
                    textAlign: TextAlign.center,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
                ],
                const SizedBox(height: 16),
                PiezaPresionable(
                  child: FilledButton(
                    key: const ValueKey('cerrar-resumen-de-temporada'),
                    onPressed: () => Navigator.of(contexto).pop(),
                    child: const Text('Seguir'),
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
