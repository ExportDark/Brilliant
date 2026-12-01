import 'package:flutter/material.dart';

import '../../../amigos/modelos.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';
import '../../widgets/dialogo_de_carton.dart';

/// "beto te invita a su sala": "Unirme" o "Ahora no". Devuelve `true` si se quiere unir.
Future<bool> mostrarDialogoDeInvitacion(
  BuildContext context,
  InvitacionRecibida invitacion,
) async {
  final unirse = await mostrarDialogoDeCarton<bool>(
    context: context,
    barrierDismissible: false,
    builder: (contexto) {
      final textos = Theme.of(contexto).textTheme;
      return Dialog(
        key: const ValueKey('dialogo-de-invitacion'),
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
                const Center(
                  child: Insignia(icono: Icons.mail_rounded, tamano: 56),
                ),
                const SizedBox(height: 12),
                Text(
                  '${invitacion.de} te invita a su sala',
                  key: const ValueKey('texto-de-invitacion'),
                  textAlign: TextAlign.center,
                  style: textos.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Es una sala con código: no cuenta para el rango.',
                  textAlign: TextAlign.center,
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                ),
                const SizedBox(height: 16),
                PiezaPresionable(
                  child: FilledButton(
                    key: const ValueKey('boton-unirme-a-la-invitacion'),
                    onPressed: () => Navigator.of(contexto).pop(true),
                    child: const Text('Unirme'),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  key: const ValueKey('boton-ahora-no'),
                  onPressed: () => Navigator.of(contexto).pop(false),
                  child: const Text('Ahora no'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return unirse ?? false;
}
