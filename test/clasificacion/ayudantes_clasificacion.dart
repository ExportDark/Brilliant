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
  int puesto,
  String usuario,
  Map<String, dynamic> rango, {
  int partidas = 10,
  int victorias = 5,
}) => {
  'puesto': puesto,
  'usuario': usuario,
  'rango': rango,
  'partidas': partidas,
  'victorias': victorias,
  'porcentaje_de_victorias': partidas == 0 ? 0 : (100 * victorias / partidas).round(),
};

/// La `temporada` que manda el servidor.
Map<String, dynamic> temporadaJson(int numero) => {'numero': numero, 'empezo': '2026-11-01T00:00:00Z'};

/// Una temporada que ya terminó, en el perfil.
Map<String, dynamic> pasadaJson(int temporada, Map<String, dynamic> rango, {String? mejorLiga}) => {
  'temporada': temporada,
  'rango': rango,
  'mejor_liga': mejorLiga,
  'partidas': 20,
  'victorias': 9,
};

Map<String, dynamic> tablaJson(
  List<Map<String, dynamic>> filas, {
  int enClasificacion = 0,
  int? temporada,
  List<Map<String, dynamic>> clasificandose = const [],
}) => {
  if (temporada != null) 'temporada': temporadaJson(temporada),
  'jugadores': filas,
  'en_clasificacion': enClasificacion,
  'clasificandose': clasificandose,
};

/// Alguien que sigue en sus partidas de clasificación, en la tabla.
Map<String, dynamic> clasificandoseJson(String usuario, int jugadas) =>
    {'usuario': usuario, 'jugadas_de_clasificacion': jugadas};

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
}) => {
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
};

Map<String, dynamic> perfilJson(
  String usuario,
  Map<String, dynamic> rango, {
  String? mejorLiga,
  int partidas = 10,
  int victorias = 5,
  List<Map<String, dynamic>> recientes = const [],
  int? temporada,
  List<Map<String, dynamic>> pasadas = const [],
}) => {
  'usuario': usuario,
  'rango': rango,
  if (temporada != null) 'temporada': temporadaJson(temporada),
  'temporadas_pasadas': pasadas,
  'mejor_liga': mejorLiga,
  'partidas': partidas,
  'victorias': victorias,
  'porcentaje_de_victorias': partidas == 0 ? 0 : (100 * victorias / partidas).round(),
  'partidas_recientes': recientes,
};

/// Un cliente de la clasificación falso: contesta lo que el test le puso y anota cada
/// llamada.
class ClasificacionFalsa implements ClienteClasificacion {
  TablaDeClasificacion tablaDeLaClasificacion = const TablaDeClasificacion(jugadores: [], enClasificacion: 0);
  final perfiles = <String, PerfilDeJugador>{};
  final partidas = <String, PartidaDeJugador>{};
  final llamadas = <String>[];

  /// Si está puesto, el próximo pedido (y los que siguen) fallan con esto.
  Object? error;

  /// Cuántos pedidos de [partida] fallan con "no encontrada" antes de contestar.
  int noEncontradasAntes = 0;

  @override
  Future<TablaDeClasificacion> tabla() async {
    llamadas.add('tabla');
    _fallarSiToca();
    return tablaDeLaClasificacion;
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

  void _fallarSiToca() {
    final fallo = error;
    if (fallo != null) throw fallo;
  }

  static ErrorDeClasificacion _noEncontrado(String codigo) =>
      ErrorDeClasificacion(codigo: codigo, mensaje: 'No está.', estadoHttp: 404);

  /// Un `SinConexion` para [error].
  static const sinConexion = SinConexion();
}
