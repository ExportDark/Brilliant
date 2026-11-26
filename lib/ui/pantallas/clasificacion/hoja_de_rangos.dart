import 'package:flutter/material.dart';

import '../../tema.dart';

/// Abre "¿Cómo funcionan los rangos?" en una hoja que sube desde abajo.
Future<void> mostrarHojaDeRangos(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => const HojaDeRangos(),
  );
}

/// Cómo funcionan los rangos, en pocas líneas: las divisiones, los LP, la clasificación, las
/// temporadas y qué partidas cuentan.
class HojaDeRangos extends StatelessWidget {
  const HojaDeRangos({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final alto = MediaQuery.sizeOf(context).height;

    Widget bloque(String titulo, String texto) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(texto, style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave)),
        ],
      ),
    );

    return ConstrainedBox(
      key: const ValueKey('hoja-de-rangos'),
      constraints: BoxConstraints(maxHeight: alto * 0.85),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Cómo funcionan los rangos?',
                style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              bloque(
                'Ligas y divisiones',
                'Bronce, Plata, Oro, Platino y Diamante, cada una con cinco divisiones, de la V '
                    '(la más baja) a la I. Después viene Maestro, y los 3 de Maestro con más LP '
                    '(100 o más) que jugaron en las últimas dos semanas son Retador.',
              ),
              bloque(
                'Puntos de liga (LP)',
                'Cada partida da hasta +20 LP al primero y quita hasta −20 al último. Con 100 LP '
                    'subes de división; si bajas de 0, bajas. Quien va por debajo de su nivel '
                    'sube más rápido.',
              ),
              bloque(
                'Clasificación',
                'Tus primeras 5 partidas de "Buscar partida" no dan LP: al terminarlas, el servidor '
                    'te pone en la división que te toca (como mucho, Platino I).',
              ),
              bloque(
                'Temporadas',
                'El servidor cierra una temporada cuando quiere: tu rango queda guardado en tu perfil '
                    'y arranca la siguiente, con tu nivel a medias y otras 5 partidas de clasificación.',
              ),
              bloque(
                'Qué partidas cuentan',
                'Solo las que arma "Buscar partida". Las salas con código son amistosas. Si alguien '
                    'se va antes de la ronda 3, la partida se anula: a quien se queda no le cambia '
                    'nada, y quien se fue pierde LP.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
