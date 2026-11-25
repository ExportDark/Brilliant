import 'package:flutter/material.dart';

import '../../tema.dart';
import 'sala_con_codigo.dart';

/// Antes de estar en una sala, fuera del inicio en línea: crear una, o unirse con el código
/// que dictó quien la creó. (El inicio en línea tiene el suyo: `VistaInicioEnLinea`.)
class VistaSinSala extends StatelessWidget {
  const VistaSinSala({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Jugar con otros',
          textAlign: TextAlign.center,
          style: textos.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'Crea una sala y dicta el código, o entra a la de otro jugador. '
          'Pueden jugar de 2 a 6.',
          textAlign: TextAlign.center,
          style: textos.bodyLarge?.copyWith(color: Paleta.tintaSuave),
        ),
        const SizedBox(height: 24),
        const SalaConCodigo(),
      ],
    );
  }
}
