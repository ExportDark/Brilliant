/// Cómo va la búsqueda de partida ("Buscar partida"), como la cuenta el servidor
/// (`/cola/`, ver `Brilliant-servidor/README.md`).
sealed class EstadoDeCola {
  /// Cuántos jugadores buscan partida ahora.
  final int buscando;

  const EstadoDeCola({this.buscando = 0});

  /// Lee la respuesta del servidor. Lanza [FormatException] o [TypeError] si no es lo que
  /// se espera: quien llama lo trata como una "respuesta rara".
  factory EstadoDeCola.desdeJson(Map<String, dynamic> json) {
    final buscando = json['buscando'] as int? ?? 0;
    return switch (json['estado'] as String) {
      'fuera' => ColaFuera(buscando: buscando, motivo: MotivoDeSalida.desdeCodigo(json['motivo'] as String?)),
      'buscando' => ColaBuscando(
        buscando: buscando,
        segundos: json['segundos'] as int,
        alguienNoAcepto: json['aviso'] == 'alguien_no_acepto',
      ),
      'propuesta' => ColaPropuesta(
        buscando: buscando,
        jugadores: json['jugadores'] as int,
        aceptaron: json['aceptaron'] as int,
        acepte: json['acepte'] as bool,
        segundos: json['segundos'] as int,
      ),
      'lista' => ColaLista(buscando: buscando, codigo: json['codigo'] as String),
      _ => throw const FormatException('Estado de la cola desconocido'),
    };
  }
}

/// Por qué se salió de la cola sin querer.
enum MotivoDeSalida {
  noAceptaste,
  rechazaste,
  sinRespuesta;

  static MotivoDeSalida? desdeCodigo(String? codigo) => switch (codigo) {
    'no_aceptaste' => noAceptaste,
    'rechazaste' => rechazaste,
    'sin_respuesta' => sinRespuesta,
    _ => null,
  };
}

/// No está buscando. [motivo] dice por qué dejó de hacerlo, si fue sin querer.
final class ColaFuera extends EstadoDeCola {
  final MotivoDeSalida? motivo;

  const ColaFuera({super.buscando, this.motivo});
}

/// Buscando partida desde hace [segundos]. [alguienNoAcepto]: volvió a la cola porque una
/// partida encontrada se deshizo.
final class ColaBuscando extends EstadoDeCola {
  final int segundos;
  final bool alguienNoAcepto;

  const ColaBuscando({super.buscando, required this.segundos, this.alguienNoAcepto = false});
}

/// "¡Partida encontrada!": [jugadores] en total, [aceptaron] ya aceptaron, y quedan
/// [segundos] para aceptar. Nunca dice contra quién se juega.
final class ColaPropuesta extends EstadoDeCola {
  final int jugadores;
  final int aceptaron;
  final bool acepte;
  final int segundos;

  const ColaPropuesta({
    super.buscando,
    required this.jugadores,
    required this.aceptaron,
    required this.acepte,
    required this.segundos,
  });
}

/// Todos aceptaron: la sala [codigo] ya existe y está en el reparto.
final class ColaLista extends EstadoDeCola {
  final String codigo;

  const ColaLista({super.buscando, required this.codigo});
}

/// El servidor rechazó un pedido de la cola, con su código estable (por ejemplo
/// `sin_partida_encontrada` o `ya_estas_en_una_sala`).
class ErrorDeCola implements Exception {
  final String codigo;
  final String mensaje;
  final int estadoHttp;

  const ErrorDeCola({required this.codigo, required this.mensaje, required this.estadoHttp});

  @override
  String toString() => 'ErrorDeCola($codigo): $mensaje';
}
