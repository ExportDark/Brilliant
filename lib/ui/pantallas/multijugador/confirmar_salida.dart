import 'package:flutter/material.dart';

import '../../widgets/confirmacion.dart';

/// Pregunta antes de rendirse: el mismo diálogo desde el botón "Rendirme" y desde la
/// flecha de atrás, durante el reparto o la partida.
/// En una partida que cuenta para el rango ([clasificatoria]) avisa que se pierden LP.
Future<bool> confirmarRendirse(BuildContext context, {bool clasificatoria = false}) => confirmar(
  context,
  titulo: '¿Rendirte?',
  texto: clasificatoria
      ? 'Quedarás fuera de la partida y perderás LP como último.'
      : 'Quedarás fuera de la partida.',
  si: 'Rendirme',
  claveSi: const ValueKey('confirmar-rendirse'),
);

/// Pregunta al anfitrión antes de cerrar la sala desde el lobby: los demás quedan fuera.
Future<bool> confirmarCerrarSala(BuildContext context) => confirmar(
  context,
  titulo: '¿Cerrar la sala?',
  texto: 'Los demás quedarán fuera.',
  si: 'Cerrar',
  no: 'Seguir en la sala',
  claveSi: const ValueKey('confirmar-cerrar-sala'),
);
