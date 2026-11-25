import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/cliente_cuentas.dart';

/// Qué decirle al jugador cuando la clasificación no se pudo leer. `null` si no es un error
/// que se muestre (la sesión vencida la maneja la raíz de la app).
String? textoDelError(Object error) => switch (error) {
  SinConexion() => 'Sin conexión. Intenta de nuevo.',
  RespuestaRara() => 'La app no es compatible con este servidor. Actualízala.',
  ErrorDeClasificacion(:final codigo, :final mensaje) =>
    codigo == 'jugador_no_encontrado' ? 'Ese jugador ya no existe.' : mensaje,
  SesionVencida() => null,
  _ => 'No se pudo leer la clasificación. Intenta de nuevo.',
};

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// "21 nov", en la hora del aparato.
String fechaCorta(DateTime fecha) {
  final local = fecha.toLocal();
  return '${local.day} ${_meses[local.month - 1]}';
}

/// "1.º de 4".
String puestoDe(int puesto, int jugadores) => '$puesto.º de $jugadores';

/// Lo que cambió con una partida: "+18 LP", "−12 LP", "Clasificación" (sin LP todavía) o
/// "Sin cambio".
String cambioDeLp(PartidaDeJugador partida) {
  final cambio = partida.cambio;
  if (cambio == null) return 'Clasificación';
  if (cambio == 0) return 'Sin cambio';
  return cambio > 0 ? '+$cambio LP' : '−${-cambio} LP';
}
