import 'ligas.dart';

/// Lo que dice el servidor de una clasificación que la app no entiende (un servidor de otra
/// versión): se lee como "respuesta rara", igual que las salas.
class RespuestaRara implements Exception {
  final int estado;

  const RespuestaRara(this.estado);
}

/// El rango de un jugador: liga, división y LP, o cuántas partidas de clasificación lleva si
/// todavía no tiene.
class RangoDeJugador {
  final bool clasificado;
  final int jugadasDeClasificacion;
  final int deClasificacion;
  final Liga? liga;

  /// De 5 (la más baja) a 1; `null` en Maestro y Retador, o sin clasificar.
  final int? division;
  final int? lp;

  const RangoDeJugador({
    required this.clasificado,
    required this.jugadasDeClasificacion,
    required this.deClasificacion,
    this.liga,
    this.division,
    this.lp,
  });

  /// "Oro II", "Maestro"… o "En clasificación".
  String get nombre {
    final liga = this.liga;
    if (!clasificado || liga == null) return 'En clasificación';
    final division = this.division;
    return division == null ? liga.nombre : '${liga.nombre} ${romano(division)}';
  }

  /// "Oro II · 45 LP", o "3 de 5 partidas de clasificación".
  String get detalle {
    final lp = this.lp;
    if (!clasificado || lp == null) {
      return '$jugadasDeClasificacion de $deClasificacion partidas de clasificación';
    }
    return '$nombre · $lp LP';
  }

  factory RangoDeJugador.desdeJson(Map<String, dynamic> json) {
    final clasificado = json['clasificado'] as bool;
    final codigoDeLiga = json['liga'] as String?;
    final liga = codigoDeLiga == null ? null : Liga.desdeCodigo(codigoDeLiga);
    if (clasificado && liga == null) throw const FormatException('Liga desconocida');
    return RangoDeJugador(
      clasificado: clasificado,
      jugadasDeClasificacion: json['jugadas_de_clasificacion'] as int,
      deClasificacion: json['de_clasificacion'] as int,
      liga: liga,
      division: json['division'] as int?,
      lp: json['lp'] as int?,
    );
  }
}

/// Las estadísticas de un jugador.
class Estadisticas {
  final int partidas;
  final int victorias;
  final int porcentajeDeVictorias;

  const Estadisticas({
    required this.partidas,
    required this.victorias,
    required this.porcentajeDeVictorias,
  });

  factory Estadisticas.desdeJson(Map<String, dynamic> json) => Estadisticas(
    partidas: json['partidas'] as int,
    victorias: json['victorias'] as int,
    porcentajeDeVictorias: json['porcentaje_de_victorias'] as int,
  );
}

/// Una fila de la tabla de clasificación.
class FilaDeClasificacion {
  final int puesto;
  final String usuario;
  final RangoDeJugador rango;
  final Estadisticas estadisticas;

  const FilaDeClasificacion({
    required this.puesto,
    required this.usuario,
    required this.rango,
    required this.estadisticas,
  });

  factory FilaDeClasificacion.desdeJson(Map<String, dynamic> json) => FilaDeClasificacion(
    puesto: json['puesto'] as int,
    usuario: json['usuario'] as String,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    estadisticas: Estadisticas.desdeJson(json),
  );
}

/// La temporada en curso: un periodo de la clasificación que cierra a mano quien administra el
/// servidor. Un servidor de antes de las temporadas no la manda: queda en `null`.
class TemporadaActual {
  final int numero;
  final DateTime empezo;

  const TemporadaActual({required this.numero, required this.empezo});

  static TemporadaActual? desdeJson(Object? json) => json is Map<String, dynamic>
      ? TemporadaActual(numero: json['numero'] as int, empezo: DateTime.parse(json['empezo'] as String))
      : null;
}

/// Alguien que sigue en sus partidas de clasificación, y cuántas de 5 lleva.
class JugadorEnClasificacion {
  final String usuario;
  final int jugadas;

  const JugadorEnClasificacion({required this.usuario, required this.jugadas});

  factory JugadorEnClasificacion.desdeJson(Map<String, dynamic> json) => JugadorEnClasificacion(
    usuario: json['usuario'] as String,
    jugadas: json['jugadas_de_clasificacion'] as int,
  );
}

/// La tabla: los clasificados en orden, y quiénes siguen en sus partidas de clasificación.
class TablaDeClasificacion {
  final List<FilaDeClasificacion> jugadores;
  final int enClasificacion;

  /// Quiénes son los que siguen en clasificación (con cuántas llevan). Vacía si el servidor
  /// no la manda.
  final List<JugadorEnClasificacion> clasificandose;
  final TemporadaActual? temporada;

  const TablaDeClasificacion({
    required this.jugadores,
    required this.enClasificacion,
    this.clasificandose = const [],
    this.temporada,
  });

  factory TablaDeClasificacion.desdeJson(Map<String, dynamic> json) => TablaDeClasificacion(
    jugadores: [
      for (final fila in json['jugadores'] as List<dynamic>)
        FilaDeClasificacion.desdeJson(fila as Map<String, dynamic>),
    ],
    enClasificacion: json['en_clasificacion'] as int,
    clasificandose: [
      for (final c in (json['clasificandose'] as List<dynamic>?) ?? const [])
        JugadorEnClasificacion.desdeJson(c as Map<String, dynamic>),
    ],
    temporada: TemporadaActual.desdeJson(json['temporada']),
  );
}

/// Cómo le fue a un jugador en una partida: su puesto, cuántos LP ganó o perdió y su rango
/// antes y después. `cambio` y los rangos son `null` en las partidas de clasificación.
class PartidaDeJugador {
  final String codigo;
  final DateTime terminada;
  final int nivel;
  final int jugadores;
  final String motivo;
  final int puesto;
  final int puntos;
  final String estado;
  final int? cambio;
  final RangoDeJugador? rangoAntes;
  final RangoDeJugador? rangoDespues;

  /// Terminó por abandono antes de la ronda 3: a quien se quedó no se le toca nada; quien se
  /// fue pierde LP igual.
  final bool anulada;

  const PartidaDeJugador({
    required this.codigo,
    required this.terminada,
    required this.nivel,
    required this.jugadores,
    required this.motivo,
    required this.puesto,
    required this.puntos,
    required this.estado,
    this.cambio,
    this.rangoAntes,
    this.rangoDespues,
    this.anulada = false,
  });

  /// Si subió de división o de liga con esta partida.
  bool get subio => _orden(rangoDespues) > _orden(rangoAntes) && rangoAntes != null;

  /// Si bajó de división o de liga con esta partida.
  bool get bajo => _orden(rangoDespues) < _orden(rangoAntes) && rangoAntes != null;

  /// Si es la partida con que terminó la clasificación: entró a su primera liga.
  bool get terminoLaClasificacion => rangoAntes == null && rangoDespues != null;

  /// Una posición para comparar dos rangos: la liga y, dentro de ella, la división.
  static int _orden(RangoDeJugador? rango) {
    final liga = rango?.liga;
    if (rango == null || liga == null) return -1;
    return liga.index * 10 + (rango.division == null ? 0 : 6 - rango.division!);
  }

  factory PartidaDeJugador.desdeJson(Map<String, dynamic> json) {
    RangoDeJugador? rango(Object? valor) =>
        valor == null ? null : RangoDeJugador.desdeJson(valor as Map<String, dynamic>);
    return PartidaDeJugador(
      codigo: json['codigo'] as String,
      terminada: DateTime.parse(json['terminada'] as String),
      nivel: json['nivel'] as int,
      jugadores: json['jugadores'] as int,
      motivo: json['motivo'] as String,
      puesto: json['puesto'] as int,
      puntos: json['puntos'] as int,
      estado: json['estado'] as String,
      cambio: json['cambio'] as int?,
      rangoAntes: rango(json['rango_antes']),
      rangoDespues: rango(json['rango_despues']),
      anulada: json['anulada'] as bool? ?? false,
    );
  }
}

/// Cómo quedó un jugador en una temporada que ya terminó.
class TemporadaPasada {
  final int temporada;
  final RangoDeJugador rango;
  final String? mejorLiga;
  final int partidas;
  final int victorias;

  const TemporadaPasada({
    required this.temporada,
    required this.rango,
    required this.mejorLiga,
    required this.partidas,
    required this.victorias,
  });

  factory TemporadaPasada.desdeJson(Map<String, dynamic> json) => TemporadaPasada(
    temporada: json['temporada'] as int,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    mejorLiga: json['mejor_liga'] as String?,
    partidas: json['partidas'] as int,
    victorias: json['victorias'] as int,
  );
}

/// El perfil de un jugador: su rango, su mejor liga, sus estadísticas y sus últimas partidas.
class PerfilDeJugador {
  final String usuario;
  final RangoDeJugador rango;
  final String? mejorLiga;
  final Estadisticas estadisticas;
  final List<PartidaDeJugador> partidasRecientes;
  final TemporadaActual? temporada;

  /// Cómo quedó en las temporadas que ya terminaron, la más nueva primero.
  final List<TemporadaPasada> temporadasPasadas;

  const PerfilDeJugador({
    required this.usuario,
    required this.rango,
    required this.mejorLiga,
    required this.estadisticas,
    required this.partidasRecientes,
    this.temporada,
    this.temporadasPasadas = const [],
  });

  factory PerfilDeJugador.desdeJson(Map<String, dynamic> json) => PerfilDeJugador(
    usuario: json['usuario'] as String,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    mejorLiga: json['mejor_liga'] as String?,
    estadisticas: Estadisticas.desdeJson(json),
    partidasRecientes: [
      for (final p in json['partidas_recientes'] as List<dynamic>)
        PartidaDeJugador.desdeJson(p as Map<String, dynamic>),
    ],
    temporada: TemporadaActual.desdeJson(json['temporada']),
    temporadasPasadas: [
      for (final t in (json['temporadas_pasadas'] as List<dynamic>?) ?? const [])
        TemporadaPasada.desdeJson(t as Map<String, dynamic>),
    ],
  );
}
