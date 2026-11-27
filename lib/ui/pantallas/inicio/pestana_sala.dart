import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/cola_cubit.dart';
import '../../tema.dart';
import '../multijugador/sala_con_codigo.dart';

/// La pestaña "Sala": jugar con amigos, creando una sala o entrando con el código que dictó quien
/// la creó. Esas salas son amistosas: no cuentan para el rango.
class PestanaSala extends StatelessWidget {
  const PestanaSala({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    // Buscando partida no se crea ni se entra a una sala: el servidor tampoco lo deja.
    final buscando = context.select((ColaCubit cola) => cola.state.enLaCola);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Jugar con amigos',
          textAlign: TextAlign.center,
          style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Crea una sala y dicta el código, o entra a la de un amigo. Pueden jugar de 2 a 6. '
          'Las salas con código no cuentan para tu rango.',
          textAlign: TextAlign.center,
          style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
        ),
        const SizedBox(height: 18),
        SalaConCodigo(libre: !buscando),
        if (buscando) ...[
          const SizedBox(height: 12),
          Text(
            'Estás buscando partida: cancela la búsqueda para crear una sala.',
            key: const ValueKey('sala-buscando'),
            textAlign: TextAlign.center,
            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
          ),
        ],
      ],
    );
  }
}
