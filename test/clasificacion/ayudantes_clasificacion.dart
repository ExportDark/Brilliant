// Ayudantes de los tests de la clasificación. No termina en `_test.dart`.

import 'package:brilliant/clasificacion/cliente_clasificacion.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';

/// El `rango` que manda el servidor de alguien ya clasificado: [liga] ("oro"), [division]
/// (5 a 1, o `null` en Maestro y Retador) y [lp].
Map<String, dynamic> rangoJson(String liga, int? division, int lp, {String? nombre}) => {
  'clasificado': true,
  'jugadas_de_clasificacion': 5,
  'de_clasificacion': 5,
  'liga': liga,
  'division': division,
  'lp': lp,
  'nombre': nombre ?? _nombre(liga, division),
};

/// El `rango` de alguien que lleva [jugadas] de sus 5 partidas de clasificación.
Map<String, dynamic> rangoEnClasificacionJson(int jugadas) => {
  'clasificado': false,
  'jugadas_de_clasificacion': jugadas,
  'de_clasificacion': 5,
  'liga': null,
  'division': null,
  'lp': null,
  'nombre': null,
};

String _nombre(String liga, int? division) {
  final base = liga[0].toUpperCase() + liga.substring(1);
  const romanos = {1: 'I', 2: 'II', 3: 'III', 4: 'IV', 5: 'V'};
  return division == null ? base : '$base ${romanos[division]}';
}

Map<String, dynamic> filaJson(
  int? puesto,
  String usuario,
  Map<String, dynamic> rango, {
  int partidas = 10,
  int victorias = 5,
  String? marco,
}) => {
  'puesto': puesto,
  'usuario': usuario,
  'rango': rango,
  'partidas': partidas,
  'victorias': victorias,
  'porcentaje_de_victorias': partidas == 0 ? 0 : (100 * victorias / partidas).round(),
  'marco': ?marco,
};

/// El final del día (23:59:59, hora del aparato) dentro de [dias] días, como lo manda el servidor: siempre
/// faltan [dias] días de calendario, a cualquier hora que se corra la prueba.
String finDeDiaDentroDe(int dias) {
  final hoy = DateTime.now();
  return DateTime(hoy.year, hoy.month, hoy.day + dias, 23, 59, 59).toUtc().toIso8601String();
}

/// La `temporada` que manda el servidor.
Map<String, dynamic> temporadaJson(int numero, {String? termina}) =>
    {'numero': numero, 'empezo': '2026-11-01T00:00:00Z', 'termina': ?termina};

/// Una temporada que ya terminó, en el perfil.
Map<String, dynamic> pasadaJson(
  int temporada,
  Map<String, dynamic> rango, {
  String? mejorLiga,
  int? puesto,
  int? de,
  String? insignia,
}) => {
  'temporada': temporada,
  'rango': rango,
  'mejor_liga': mejorLiga,
  'partidas': 20,
  'victorias': 9,
  'puesto': ?puesto,
  'de': ?de,
  'insignia': ?insignia,
};

Map<String, dynamic> tablaJson(
  List<Map<String, dynamic>> filas, {
  int enClasificacion = 0,
  int? temporada,
  String? termina,
  List<Map<String, dynamic>> clasificandose = const [],
  int? total,
  int desde = 0,
  int? clasificados,
  Map<String, int>? ligas,
  Map<String, dynamic>? yo,
}) => {
  if (temporada != null) 'temporada': temporadaJson(temporada, termina: termina),
  'jugadores': filas,
  'en_clasificacion': enClasificacion,
  'clasificandose': clasificandose,
  'total': ?total,
  if (total != null || clasificados != null) 'desde': desde,
  'clasificados': ?clasificados,
  'ligas': ?ligas,
  'yo': ?yo,
};

/// El `yo` de la tabla: mi [puesto] (nulo si no me clasifiqué), mi fila y mi rango.
Map<String, dynamic> yoDeLaTablaJson(int? puesto, String usuario, Map<String, dynamic> rango, {Map<String, dynamic>? fila}) => {
  'puesto': puesto,
  'fila': puesto == null ? null : (fila ?? filaJson(puesto, usuario, rango)),
  'rango': rango,
};

/// Alguien que sigue en sus partidas de clasificación, en la tabla.
Map<String, dynamic> clasificandoseJson(String usuario, int jugadas, {String? marco}) =>
    {'usuario': usuario, 'jugadas_de_clasificacion': jugadas, 'marco': ?marco};

Map<String, dynamic> partidaJson({
  String codigo = 'K7M4QX',
  int puesto = 1,
  int jugadores = 3,
  int nivel = 2,
  int puntos = 24,
  String estado = 'activo',
  int? cambio,
  Map<String, dynamic>? antes,
  Map<String, dynamic>? despues,
  String terminada = '2026-11-21T15:30:00Z',
  bool anulada = false,
  int? id,
  String? proteccion,
  String? movimiento,
  List<Map<String, dynamic>>? participantes,
}) => {
  'id': ?id,
  'codigo': codigo,
  'terminada': terminada,
  'nivel': nivel,
  'jugadores': jugadores,
  'motivo': 'meta_alcanzada',
  'puesto': puesto,
  'puntos': puntos,
  'estado': estado,
  'cambio': cambio,
  'rango_antes': antes,
  'rango_despues': despues,
  'anulada': anulada,
  'proteccion': ?proteccion,
  'movimiento': ?movimiento,
  'participantes': ?participantes,
};

/// Uno de los que jugaron una partida, en su detalle.
Map<String, dynamic> participanteJson(
  String? usuario,
  int puesto, {
  int puntos = 20,
  String estado = 'activo',
  int? cambio,
  String? proteccion,
  String? movimiento,
  Map<String, dynamic>? antes,
  Map<String, dynamic>? despues,
}) => {
  'usuario': usuario,
  'puesto': puesto,
  'puntos': puntos,
  'primeros': puesto == 1 ? 1 : 0,
  'estado': estado,
  'cambio': cambio,
  'proteccion': proteccion,
  'movimiento': movimiento,
  'rango_antes': antes,
  'rango_despues': despues,
};

/// El detalle de una partida guardada.
Map<String, dynamic> detalleJson(
  int id,
  List<Map<String, dynamic>> participantes, {
  String codigo = 'K7M4QX',
  int nivel = 2,
  bool anulada = false,
  int? temporada = 1,
}) => {
  'id': id,
  'codigo': codigo,
  'terminada': '2026-11-21T15:30:00Z',
  'nivel': nivel,
  'jugadores': participantes.length,
  'motivo': 'meta_alcanzada',
  'anulada': anulada,
  'temporada': temporada,
  'participantes': participantes,
};

/// Lo que manda `GET clasificacion/yo/`.
Map<String, dynamic> yoJson(
  String usuario,
  Map<String, dynamic> rango, {
  int? puesto,
  int clasificados = 0,
  String? marco,
  List<Map<String, dynamic>> insignias = const [],
  Map<String, dynamic>? resumen,
  int? temporada = 1,
  int partidas = 10,
  int victorias = 5,
}) => {
  'usuario': usuario,
  if (temporada != null) 'temporada': temporadaJson(temporada),
  'rango': rango,
  'puesto': puesto,
  'clasificados': clasificados,
  'marco': marco,
  'insignias': insignias,
  'resumen_pendiente': resumen,
  'partidas': partidas,
  'victorias': victorias,
  'porcentaje_de_victorias': partidas == 0 ? 0 : (100 * victorias / partidas).round(),
};

/// El resumen de fin de temporada que manda `yo`.
Map<String, dynamic> resumenJson(
  int temporada,
  Map<String, dynamic> rango, {
  int? puesto = 17,
  int de = 140,
  String? insignia = 'oro',
}) => {
  'temporada': temporada,
  'rango': rango,
  'puesto': puesto,
  'de': de,
  'insignia': insignia == null ? null : {'temporada': temporada, 'liga': insignia},
  'partidas': 30,
  'victorias': 12,
};

Map<String, dynamic> perfilJson(
  String usuario,
  Map<String, dynamic> rango, {
  String? mejorLiga,
  int partidas = 10,
  int victorias = 5,
  List<Map<String, dynamic>> recientes = const [],
  int? temporada,
  String? termina,
  List<Map<String, dynamic>> pasadas = const [],
  int? puesto,
  String? marco,
  List<Map<String, dynamic>> insignias = const [],
}) => {
  'usuario': usuario,
  'puesto': ?puesto,
  'marco': ?marco,
  'insignias': insignias,
  'rango': rango,
  if (temporada != null) 'temporada': temporadaJson(temporada, termina: termina),
  'temporadas_pasadas': pasadas,
  'mejor_liga': mejorLiga,
  'partidas': partidas,
  'victorias': victorias,
  'porcentaje_de_victorias': partidas == 0 ? 0 : (100 * victorias / partidas).round(),
  'partidas_recientes': recientes,
};

/// Un cliente de la clasificación falso: contesta lo que el test le puso y anota cada
/// llamada. La tabla la entrega por páginas, filtrada por liga y buscada por nombre, a partir de
/// [tablaDeLaClasificacion]: así las pantallas se prueban con una tabla larga.
class ClasificacionFalsa implements ClienteClasificacion {
  TablaDeClasificacion tablaDeLaClasificacion = const TablaDeClasificacion(jugadores: [], enClasificacion: 0);
  final perfiles = <String, PerfilDeJugador>{};
  final partidas = <String, PartidaDeJugador>{};
  final detalles = <int, DetalleDePartida>{};
  final partidasPorJugador = <String, List<PartidaDeJugador>>{};
  final tablasDeTemporada = <int, TablaDeTemporada>{};
  final llamadas = <String>[];

  /// Lo que contesta `yo`; sin poner nada, alguien sin partidas.
  MiClasificacion? miClasificacion;
  ListaDeTemporadas listaDeTemporadas = const ListaDeTemporadas(actual: null, temporadas: []);

  /// Los resúmenes que la app avisó que ya vio.
  final resumenesVistos = <int>[];

  /// Si está puesto, el próximo pedido (y los que siguen) fallan con esto.
  Object? error;

  /// Cuántos pedidos de [partida] fallan con "no encontrada" antes de contestar.
  int noEncontradasAntes = 0;

  /// Los `desde` de [tabla] y [partidasDe] que fallan sin conexión (una página que no llega).
  final desdesQueFallan = <int>{};

  @override
  Future<TablaDeClasificacion> tabla({
    int? desde,
    int? cuantos,
    String? liga,
    String? buscar,
    bool conClasificandose = false,
  }) async {
    final sinParametros = desde == null && cuantos == null && liga == null && buscar == null && !conClasificandose;
    llamadas.add(
      sinParametros
          ? 'tabla'
          : 'tabla desde=$desde cuantos=$cuantos liga=$liga buscar=$buscar conClasificandose=$conClasificandose',
    );
    _fallarSiToca();
    if (desdesQueFallan.contains(desde)) throw sinConexion;
    final base = tablaDeLaClasificacion;
    if (sinParametros) return base;
    FilaDeClasificacion enClasificacion(JugadorEnClasificacion c) => FilaDeClasificacion(
      puesto: null,
      usuario: c.usuario,
      rango: RangoDeJugador(clasificado: false, jugadasDeClasificacion: c.jugadas, deClasificacion: 5),
      estadisticas: const Estadisticas(partidas: 0, victorias: 0, porcentajeDeVictorias: 0),
      marco: c.marco,
    );
    var filas = base.jugadores;
    if (liga == 'en_clasificacion') {
      filas = [for (final c in base.clasificandose) enClasificacion(c)];
    } else if (liga != null) {
      filas = [for (final f in filas) if (f.rango.liga?.codigo == liga) f];
    } else if (conClasificandose) {
      filas = [...filas, for (final c in base.clasificandose) enClasificacion(c)];
    }
    var clasificandose = base.clasificandose;
    if (buscar != null) {
      // Como el servidor: los clasificados que coinciden van en `jugadores`, y los que siguen en su
      // clasificación, aparte, en `clasificandose`.
      bool coincide(String usuario) => usuario.toLowerCase().contains(buscar.toLowerCase());
      filas = [for (final f in base.jugadores) if (coincide(f.usuario)) f];
      clasificandose = [for (final c in base.clasificandose) if (coincide(c.usuario)) c];
    }
    final inicio = desde ?? 0;
    return TablaDeClasificacion(
      jugadores: filas.skip(inicio).take(cuantos ?? 200).toList(),
      enClasificacion: base.enClasificacion,
      clasificandose: clasificandose,
      temporada: base.temporada,
      total: filas.length,
      desde: inicio,
      clasificados: base.clasificados,
      ligas: base.ligas,
      yo: base.yo,
    );
  }

  @override
  Future<PerfilDeJugador> perfil(String usuario) async {
    llamadas.add('perfil $usuario');
    _fallarSiToca();
    return perfiles[usuario] ?? (throw _noEncontrado('jugador_no_encontrado'));
  }

  @override
  Future<PartidaDeJugador> partida(String codigo) async {
    llamadas.add('partida $codigo');
    _fallarSiToca();
    if (noEncontradasAntes > 0) {
      noEncontradasAntes--;
      throw _noEncontrado('partida_no_encontrada');
    }
    return partidas[codigo] ?? (throw _noEncontrado('partida_no_encontrada'));
  }

  @override
  Future<MiClasificacion> yo() async {
    llamadas.add('yo');
    _fallarSiToca();
    return miClasificacion ??
        MiClasificacion(
          usuario: 'ana',
          temporada: tablaDeLaClasificacion.temporada,
          rango: const RangoDeJugador(clasificado: false, jugadasDeClasificacion: 0, deClasificacion: 5),
          estadisticas: const Estadisticas(partidas: 0, victorias: 0, porcentajeDeVictorias: 0),
          puesto: null,
          clasificados: tablaDeLaClasificacion.clasificados,
          marco: null,
          insignias: const [],
          resumenPendiente: null,
        );
  }

  @override
  Future<PaginaDePartidas> partidasDe(String usuario, {int desde = 0, int cuantos = 20}) async {
    llamadas.add('partidas-de $usuario desde=$desde cuantos=$cuantos');
    _fallarSiToca();
    if (desdesQueFallan.contains(desde)) throw sinConexion;
    final todas = partidasPorJugador[usuario] ?? perfiles[usuario]?.partidasRecientes ?? const [];
    return PaginaDePartidas(total: todas.length, desde: desde, partidas: todas.skip(desde).take(cuantos).toList());
  }

  @override
  Future<DetalleDePartida> detalle(int id) async {
    llamadas.add('detalle $id');
    _fallarSiToca();
    return detalles[id] ?? (throw _noEncontrado('partida_no_encontrada'));
  }

  @override
  Future<ListaDeTemporadas> temporadas() async {
    llamadas.add('temporadas');
    _fallarSiToca();
    return listaDeTemporadas;
  }

  @override
  Future<TablaDeTemporada> tablaDeTemporada(int numero, {int desde = 0, int cuantos = 20}) async {
    llamadas.add('tabla-de-temporada $numero desde=$desde cuantos=$cuantos');
    _fallarSiToca();
    final tabla = tablasDeTemporada[numero] ?? (throw _noEncontrado('temporada_no_encontrada'));
    return TablaDeTemporada(
      numero: tabla.numero,
      empezo: tabla.empezo,
      termino: tabla.termino,
      total: tabla.total,
      desde: desde,
      jugadores: tabla.jugadores.skip(desde).take(cuantos).toList(),
      yo: tabla.yo,
    );
  }

  @override
  Future<void> marcarResumenVisto(int numero) async {
    llamadas.add('visto $numero');
    _fallarSiToca();
    resumenesVistos.add(numero);
  }

  void _fallarSiToca() {
    final fallo = error;
    if (fallo != null) throw fallo;
  }

  static ErrorDeClasificacion _noEncontrado(String codigo) =>
      ErrorDeClasificacion(codigo: codigo, mensaje: 'No está.', estadoHttp: 404);

  /// Un `SinConexion` para [error].
  static const sinConexion = SinConexion();
}
