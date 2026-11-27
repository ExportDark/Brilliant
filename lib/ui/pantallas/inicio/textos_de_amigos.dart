import 'package:flutter/material.dart';

import '../../../amigos/cliente_amigos.dart';
import '../../../amigos/modelos.dart';
import '../../../clasificacion/modelos.dart' show RespuestaRara;
import '../../../cuenta/cliente_cuentas.dart';
import '../../tema.dart';

/// Qué decirle al jugador cuando algo de los amigos no salió. `null` si no es un error que se
/// muestre (la sesión vencida la maneja la raíz de la app).
String? textoDelErrorDeAmigos(Object error) => switch (error) {
  SinConexion() => 'Sin conexión. Intenta de nuevo.',
  RespuestaRara() => 'La app no es compatible con este servidor. Actualízala.',
  ErrorDeAmigos(:final mensaje) => mensaje,
  SesionVencida() => null,
  _ => 'No se pudo. Intenta de nuevo.',
};

/// El color del puntito de cada estado.
Color colorDelEstado(EstadoDeAmigo estado) => switch (estado) {
  EstadoDeAmigo.enLinea => Paleta.disponible,
  EstadoDeAmigo.jugando => const Color(0xFF3F7FD1),
  EstadoDeAmigo.buscando || EstadoDeAmigo.enSala => const Color(0xFFB98700),
  EstadoDeAmigo.desconectado => Paleta.tintaSuave,
};
