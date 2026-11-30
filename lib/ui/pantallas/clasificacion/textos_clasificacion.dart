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

/// "hace un momento", "hace 5 min", "hace 2 h", "hace 3 días": cuánto pasó desde [fecha].
String haceCuanto(DateTime fecha, DateTime ahora) {
  final pasado = ahora.difference(fecha);
  if (pasado.inMinutes < 1) return 'hace un momento';
  if (pasado.inMinutes < 60) return 'hace ${pasado.inMinutes} min';
  if (pasado.inHours < 24) return 'hace ${pasado.inHours} h';
  return pasado.inDays == 1 ? 'hace 1 día' : 'hace ${pasado.inDays} días';
}

/// Cuántas victorias seguidas lleva, contando desde la partida más nueva. Las anuladas no
/// cuentan ni cortan la racha: no son de nadie. Irse de una partida corta la racha.
int victoriasSeguidas(List<PartidaDeJugador> recientes) {
  var racha = 0;
  for (final partida in recientes) {
    if (partida.anulada) continue;
    // Quien se fue de la partida no la ganó, aunque su puesto haya sido el primero.
    if (partida.puesto != 1 || partida.estado != 'activo') break;
    racha++;
  }
  return racha;
}

/// "Temporada 3", o "Temporada 3 · termina en 12 días" si tiene fecha de fin ("termina hoy", "termina
/// mañana").
String textoDeTemporada(TemporadaActual temporada, DateTime ahora) {
  final dias = temporada.diasQueFaltan(ahora);
  final base = 'Temporada ${temporada.numero}';
  if (dias == null) return base;
  return switch (dias) {
    0 => '$base · termina hoy',
    1 => '$base · termina mañana',
    _ => '$base · termina en $dias días',
  };
}
