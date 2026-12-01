import 'ligas.dart';

/// Lo que dice el servidor de una clasificación que la app no entiende (un servidor de otra
/// versión): se lee como "respuesta rara", igual que las salas.
class RespuestaRara implements Exception {
  final int estado;

  const RespuestaRara(this.estado);
}

/// La liga de un `marco` o una `insignia` que manda el servidor, o `null` si no hay (o si es de una
/// liga que esta versión no conoce: un adorno que falta no rompe nada).
Liga? _ligaOpcional(Object? codigo) => codigo is String ? Liga.desdeCodigo(codigo) : null;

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
  /// El puesto en toda la tabla; `null` para quien todavía se está clasificando.
  final int? puesto;
  final String usuario;
  final RangoDeJugador rango;
  final Estadisticas estadisticas;

  /// La liga del marco de su emblema (su mejor liga de la última temporada que cerró), si tiene.
  final Liga? marco;

  const FilaDeClasificacion({
    required this.puesto,
    required this.usuario,
    required this.rango,
    required this.estadisticas,
    this.marco,
  });

  factory FilaDeClasificacion.desdeJson(Map<String, dynamic> json) => FilaDeClasificacion(
    puesto: json['puesto'] as int?,
    usuario: json['usuario'] as String,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    estadisticas: Estadisticas.desdeJson(json),
    marco: _ligaOpcional(json['marco']),
  );
}

/// La temporada en curso: un periodo de la clasificación que cierra a mano quien administra el
/// servidor. Un servidor de antes de las temporadas no la manda: queda en `null`.
class TemporadaActual {
  final int numero;
  final DateTime empezo;

  /// Cuándo termina, si el servidor le puso fecha.
  final DateTime? termina;

  const TemporadaActual({required this.numero, required this.empezo, this.termina});

  /// Cuántos días **de calendario** faltan para que termine, en la hora del aparato: 0 si termina hoy (o
  /// ya pasó), 1 si mañana. `null` si no tiene fecha.
  int? diasQueFaltan(DateTime ahora) {
    final fin = termina;
    if (fin == null) return null;
    final dia = fin.toLocal();
    final hoy = ahora.toLocal();
    // Los dos días a medianoche en UTC: así un cambio de horario no corre la cuenta una hora.
    final dias = DateTime.utc(dia.year, dia.month, dia.day).difference(DateTime.utc(hoy.year, hoy.month, hoy.day)).inDays;
    return dias < 0 ? 0 : dias;
  }

  static TemporadaActual? desdeJson(Object? json) => json is Map<String, dynamic>
      ? TemporadaActual(
          numero: json['numero'] as int,
          empezo: DateTime.parse(json['empezo'] as String),
          termina: json['termina'] is String ? DateTime.parse(json['termina'] as String) : null,
        )
      : null;
}

/// Alguien que sigue en sus partidas de clasificación, y cuántas de 5 lleva.
class JugadorEnClasificacion {
  final String usuario;
  final int jugadas;
  final Liga? marco;

  const JugadorEnClasificacion({required this.usuario, required this.jugadas, this.marco});

  factory JugadorEnClasificacion.desdeJson(Map<String, dynamic> json) => JugadorEnClasificacion(
    usuario: json['usuario'] as String,
    jugadas: json['jugadas_de_clasificacion'] as int,
    marco: _ligaOpcional(json['marco']),
  );
}

/// Dónde estoy en la tabla, aunque no salga en la página que se pidió.
class MiPuestoEnLaTabla {
  /// `null` si todavía no terminé mi clasificación.
  final int? puesto;
  final FilaDeClasificacion? fila;
  final RangoDeJugador rango;

  const MiPuestoEnLaTabla({required this.puesto, required this.fila, required this.rango});

  static MiPuestoEnLaTabla? desdeJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final fila = json['fila'];
    return MiPuestoEnLaTabla(
      puesto: json['puesto'] as int?,
      fila: fila is Map<String, dynamic> ? FilaDeClasificacion.desdeJson(fila) : null,
      rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    );
  }
}

/// La tabla: los clasificados en orden, y quiénes siguen en sus partidas de clasificación.
class TablaDeClasificacion {
  /// La página que se pidió (o los 200 primeros, si no se pidió ninguna).
  final List<FilaDeClasificacion> jugadores;
  final int enClasificacion;

  /// Quiénes son los que siguen en clasificación (con cuántas llevan). Vacía si el servidor
  /// no la manda.
  final List<JugadorEnClasificacion> clasificandose;
  final TemporadaActual? temporada;

  /// Cuántas filas tiene la lista que se pidió (toda la tabla, una liga, o la búsqueda), de la
  /// que [jugadores] es una página que empieza en [desde].
  final int? _total;
  final int desde;
  final int? _clasificados;

  /// Cuántos clasificados hay en cada liga, de toda la tabla (vacío si el servidor no lo manda).
  final Map<Liga, int> ligas;

  /// Mi puesto y mi rango, aunque no salgan en esta página.
  final MiPuestoEnLaTabla? yo;

  const TablaDeClasificacion({
    required this.jugadores,
    required this.enClasificacion,
    this.clasificandose = const [],
    this.temporada,
    int? total,
    this.desde = 0,
    int? clasificados,
    this.ligas = const {},
    this.yo,
  }) :
       // ignore: prefer_initializing_formals
       _total = total,
       // ignore: prefer_initializing_formals
       _clasificados = clasificados;

  int get total => _total ?? jugadores.length;

  /// Cuántos clasificados hay en toda la tabla.
  int get clasificados => _clasificados ?? jugadores.length;

  factory TablaDeClasificacion.desdeJson(Map<String, dynamic> json) {
    final jugadores = [
      for (final fila in json['jugadores'] as List<dynamic>)
        FilaDeClasificacion.desdeJson(fila as Map<String, dynamic>),
    ];
    final ligas = <Liga, int>{};
    final porLiga = json['ligas'];
    if (porLiga is Map<String, dynamic>) {
      for (final entrada in porLiga.entries) {
        final liga = Liga.desdeCodigo(entrada.key);
        if (liga != null) ligas[liga] = entrada.value as int;
      }
    }
    return TablaDeClasificacion(
      jugadores: jugadores,
      enClasificacion: json['en_clasificacion'] as int,
      clasificandose: [
        for (final c in (json['clasificandose'] as List<dynamic>?) ?? const [])
          JugadorEnClasificacion.desdeJson(c as Map<String, dynamic>),
      ],
      temporada: TemporadaActual.desdeJson(json['temporada']),
      total: json['total'] as int?,
      desde: json['desde'] as int? ?? 0,
      clasificados: json['clasificados'] as int?,
      ligas: ligas,
      yo: MiPuestoEnLaTabla.desdeJson(json['yo']),
    );
  }
}

/// Uno de los que jugaron una partida, en su detalle. [usuario] es `null` si su cuenta se borró.
/// Nunca trae el rating oculto ni los tableros.
class ParticipanteDePartida {
  final String? usuario;
  final int puesto;
  final int puntos;
  final int primeros;
  final String estado;
  final int? cambio;
  final String? proteccion;
  final String? movimiento;
  final RangoDeJugador? rangoAntes;
  final RangoDeJugador? rangoDespues;

  const ParticipanteDePartida({
    required this.usuario,
    required this.puesto,
    required this.puntos,
    this.primeros = 0,
    required this.estado,
    this.cambio,
    this.proteccion,
    this.movimiento,
    this.rangoAntes,
    this.rangoDespues,
  });

  /// Si se fue de la partida (se rindió o se desconectó).
  bool get seFue => estado != 'activo';

  factory ParticipanteDePartida.desdeJson(Map<String, dynamic> json) {
    RangoDeJugador? rango(Object? valor) =>
        valor == null ? null : RangoDeJugador.desdeJson(valor as Map<String, dynamic>);
    return ParticipanteDePartida(
      usuario: json['usuario'] as String?,
      puesto: json['puesto'] as int,
      puntos: json['puntos'] as int,
      primeros: json['primeros'] as int? ?? 0,
      estado: json['estado'] as String,
      cambio: json['cambio'] as int?,
      proteccion: json['proteccion'] as String?,
      movimiento: json['movimiento'] as String?,
      rangoAntes: rango(json['rango_antes']),
      rangoDespues: rango(json['rango_despues']),
    );
  }
}

/// Una partida guardada con todos los que la jugaron.
class DetalleDePartida {
  final int id;
  final String codigo;
  final DateTime terminada;
  final int nivel;
  final int jugadores;
  final String motivo;
  final bool anulada;

  /// El número de temporada en que se jugó.
  final int? temporada;
  final List<ParticipanteDePartida> participantes;

  const DetalleDePartida({
    required this.id,
    required this.codigo,
    required this.terminada,
    required this.nivel,
    required this.jugadores,
    required this.motivo,
    required this.anulada,
    this.temporada,
    required this.participantes,
  });

  factory DetalleDePartida.desdeJson(Map<String, dynamic> json) => DetalleDePartida(
    id: json['id'] as int,
    codigo: json['codigo'] as String,
    terminada: DateTime.parse(json['terminada'] as String),
    nivel: json['nivel'] as int,
    jugadores: json['jugadores'] as int,
    motivo: json['motivo'] as String,
    anulada: json['anulada'] as bool? ?? false,
    temporada: json['temporada'] as int?,
    participantes: [
      for (final p in json['participantes'] as List<dynamic>)
        ParticipanteDePartida.desdeJson(p as Map<String, dynamic>),
    ],
  );
}

/// Cómo le fue a un jugador en una partida: su puesto, cuántos LP ganó o perdió y su rango
/// antes y después. `cambio` y los rangos son `null` en las partidas de clasificación.
class PartidaDeJugador {
  /// El número de la partida guardada, con el que se pide su detalle (un servidor viejo no lo manda).
  final int? id;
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

  /// Qué frenó la pérdida de LP: `colchon` (acaba de subir) o `suelo` (Bronce V); `null` si nada.
  /// Con esto, [cambio] es lo que de verdad se movió, no lo que tocaba.
  final String? proteccion;

  /// `sube` o `baja` si cambió de división con esta partida; `null` si no.
  final String? movimiento;

  /// Todos los que la jugaron (solo la partida por código los trae; el historial no).
  final List<ParticipanteDePartida> participantes;

  const PartidaDeJugador({
    this.id,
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
    this.proteccion,
    this.movimiento,
    this.participantes = const [],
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
      id: json['id'] as int?,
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
      proteccion: json['proteccion'] as String?,
      movimiento: json['movimiento'] as String?,
      participantes: [
        for (final p in (json['participantes'] as List<dynamic>?) ?? const [])
          ParticipanteDePartida.desdeJson(p as Map<String, dynamic>),
      ],
    );
  }
}

/// La insignia que se lleva quien se clasifica en una temporada: su mejor liga de entonces.
class InsigniaDeTemporada {
  final int temporada;
  final Liga liga;

  const InsigniaDeTemporada({required this.temporada, required this.liga});

  @override
  bool operator ==(Object other) =>
      other is InsigniaDeTemporada && other.temporada == temporada && other.liga == liga;

  @override
  int get hashCode => Object.hash(temporada, liga);

  /// Las que la app entiende (una liga desconocida se salta).
  static List<InsigniaDeTemporada> lista(Object? json) => [
    for (final i in (json as List<dynamic>?) ?? const [])
      if (_ligaOpcional((i as Map<String, dynamic>)['liga']) case final liga?)
        InsigniaDeTemporada(temporada: i['temporada'] as int, liga: liga),
  ];
}

/// Cómo quedó un jugador en una temporada que ya terminó.
class TemporadaPasada {
  final int temporada;
  final RangoDeJugador rango;
  final String? mejorLiga;
  final int partidas;
  final int victorias;

  /// El puesto con que terminó, de [de] clasificados (si se clasificó).
  final int? puesto;
  final int? de;

  /// La liga de su insignia de esa temporada.
  final Liga? insignia;

  const TemporadaPasada({
    required this.temporada,
    required this.rango,
    required this.mejorLiga,
    required this.partidas,
    required this.victorias,
    this.puesto,
    this.de,
    this.insignia,
  });

  factory TemporadaPasada.desdeJson(Map<String, dynamic> json) => TemporadaPasada(
    temporada: json['temporada'] as int,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    mejorLiga: json['mejor_liga'] as String?,
    partidas: json['partidas'] as int,
    victorias: json['victorias'] as int,
    puesto: json['puesto'] as int?,
    de: json['de'] as int?,
    insignia: _ligaOpcional(json['insignia']),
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

  /// Su puesto en la tabla (si ya se clasificó), el marco de su emblema y sus insignias.
  final int? puesto;
  final Liga? marco;
  final List<InsigniaDeTemporada> insignias;

  const PerfilDeJugador({
    required this.usuario,
    required this.rango,
    required this.mejorLiga,
    required this.estadisticas,
    required this.partidasRecientes,
    this.temporada,
    this.temporadasPasadas = const [],
    this.puesto,
    this.marco,
    this.insignias = const [],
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
    puesto: json['puesto'] as int?,
    marco: _ligaOpcional(json['marco']),
    insignias: InsigniaDeTemporada.lista(json['insignias']),
  );
}

/// El resumen de fin de temporada que todavía no vi: cómo terminé la última que cerró. La app lo
/// muestra una vez y avisa al servidor.
class ResumenDeTemporada {
  final int temporada;
  final RangoDeJugador rango;

  /// Mi puesto final, de [de] clasificados; `null` si no me clasifiqué.
  final int? puesto;
  final int de;
  final InsigniaDeTemporada? insignia;
  final int partidas;
  final int victorias;

  const ResumenDeTemporada({
    required this.temporada,
    required this.rango,
    required this.puesto,
    required this.de,
    required this.insignia,
    required this.partidas,
    required this.victorias,
  });

  static ResumenDeTemporada? desdeJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final insignias = InsigniaDeTemporada.lista([json['insignia']].where((i) => i != null).toList());
    return ResumenDeTemporada(
      temporada: json['temporada'] as int,
      rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
      puesto: json['puesto'] as int?,
      de: json['de'] as int? ?? 0,
      insignia: insignias.firstOrNull,
      partidas: json['partidas'] as int,
      victorias: json['victorias'] as int,
    );
  }
}

/// Mi clasificación (`GET clasificacion/yo/`): mi rango, mi puesto, el marco de mi emblema, mis
/// insignias y el resumen de fin de temporada si lo tengo pendiente.
class MiClasificacion {
  final String usuario;
  final TemporadaActual? temporada;
  final RangoDeJugador rango;
  final Estadisticas estadisticas;

  /// Mi puesto en la tabla; `null` si todavía no terminé mi clasificación.
  final int? puesto;
  final int clasificados;
  final Liga? marco;
  final List<InsigniaDeTemporada> insignias;
  final ResumenDeTemporada? resumenPendiente;

  const MiClasificacion({
    required this.usuario,
    required this.temporada,
    required this.rango,
    required this.estadisticas,
    required this.puesto,
    required this.clasificados,
    required this.marco,
    required this.insignias,
    required this.resumenPendiente,
  });

  factory MiClasificacion.desdeJson(Map<String, dynamic> json) => MiClasificacion(
    usuario: json['usuario'] as String,
    temporada: TemporadaActual.desdeJson(json['temporada']),
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    estadisticas: Estadisticas.desdeJson(json),
    puesto: json['puesto'] as int?,
    clasificados: json['clasificados'] as int? ?? 0,
    marco: _ligaOpcional(json['marco']),
    insignias: InsigniaDeTemporada.lista(json['insignias']),
    resumenPendiente: ResumenDeTemporada.desdeJson(json['resumen_pendiente']),
  );
}

/// Una página del historial de un jugador.
class PaginaDePartidas {
  final int total;
  final int desde;
  final List<PartidaDeJugador> partidas;

  const PaginaDePartidas({required this.total, required this.desde, required this.partidas});

  factory PaginaDePartidas.desdeJson(Map<String, dynamic> json) => PaginaDePartidas(
    total: json['total'] as int,
    desde: json['desde'] as int,
    partidas: [
      for (final p in json['partidas'] as List<dynamic>) PartidaDeJugador.desdeJson(p as Map<String, dynamic>),
    ],
  );
}

/// Una temporada que ya terminó.
class TemporadaCerrada {
  final int numero;
  final DateTime empezo;
  final DateTime termino;
  final int clasificados;

  const TemporadaCerrada({
    required this.numero,
    required this.empezo,
    required this.termino,
    required this.clasificados,
  });

  factory TemporadaCerrada.desdeJson(Map<String, dynamic> json) => TemporadaCerrada(
    numero: json['numero'] as int,
    empezo: DateTime.parse(json['empezo'] as String),
    termino: DateTime.parse(json['termino'] as String),
    clasificados: json['clasificados'] as int,
  );
}

/// Las temporadas que ya terminaron, la más nueva primero, y cuál es la actual.
class ListaDeTemporadas {
  final TemporadaActual? actual;
  final List<TemporadaCerrada> temporadas;

  const ListaDeTemporadas({required this.actual, required this.temporadas});

  factory ListaDeTemporadas.desdeJson(Map<String, dynamic> json) => ListaDeTemporadas(
    actual: TemporadaActual.desdeJson(json['actual']),
    temporadas: [
      for (final t in json['temporadas'] as List<dynamic>) TemporadaCerrada.desdeJson(t as Map<String, dynamic>),
    ],
  );
}

/// Una fila de la tabla final de una temporada que ya terminó.
class FilaDeTemporada {
  final int puesto;
  final String usuario;
  final RangoDeJugador rango;
  final Liga? insignia;
  final Estadisticas estadisticas;

  const FilaDeTemporada({
    required this.puesto,
    required this.usuario,
    required this.rango,
    required this.insignia,
    required this.estadisticas,
  });

  factory FilaDeTemporada.desdeJson(Map<String, dynamic> json) => FilaDeTemporada(
    puesto: json['puesto'] as int,
    usuario: json['usuario'] as String,
    rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
    insignia: _ligaOpcional(json['insignia']),
    estadisticas: Estadisticas.desdeJson(json),
  );
}

/// La tabla final de una temporada que ya terminó, por páginas.
class TablaDeTemporada {
  final int numero;
  final DateTime empezo;
  final DateTime termino;
  final int total;
  final int desde;
  final List<FilaDeTemporada> jugadores;

  /// Mi fila, si jugué esa temporada y me clasifiqué.
  final FilaDeTemporada? yo;

  const TablaDeTemporada({
    required this.numero,
    required this.empezo,
    required this.termino,
    required this.total,
    required this.desde,
    required this.jugadores,
    required this.yo,
  });

  factory TablaDeTemporada.desdeJson(Map<String, dynamic> json) {
    final temporada = json['temporada'] as Map<String, dynamic>;
    final mia = (json['yo'] as Map<String, dynamic>?)?['fila'];
    return TablaDeTemporada(
      numero: temporada['numero'] as int,
      empezo: DateTime.parse(temporada['empezo'] as String),
      termino: DateTime.parse(temporada['termino'] as String),
      total: json['total'] as int,
      desde: json['desde'] as int,
      jugadores: [
        for (final f in json['jugadores'] as List<dynamic>) FilaDeTemporada.desdeJson(f as Map<String, dynamic>),
      ],
      yo: mia is Map<String, dynamic> ? FilaDeTemporada.desdeJson(mia) : null,
    );
  }
}
