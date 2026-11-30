import '../cuenta/cliente_cuentas.dart';
import '../multijugador/cliente_salas.dart';
import 'modelos.dart';

/// El servidor rechazó un pedido de la clasificación, con su código estable (por ejemplo
/// `jugador_no_encontrado` o `partida_no_encontrada`).
class ErrorDeClasificacion implements Exception {
  final String codigo;
  final String mensaje;
  final int estadoHttp;

  const ErrorDeClasificacion({required this.codigo, required this.mensaje, required this.estadoHttp});

  @override
  String toString() => 'ErrorDeClasificacion($codigo): $mensaje';
}

/// Habla con la clasificación del servidor (`/clasificacion/`, ver `Brilliant-servidor/
/// README.md`). Solo existe en línea: sin conexión no hay clasificación.
///
/// Es una interfaz para que las pantallas se prueben con una falsa. Lanza
/// [ErrorDeClasificacion] si el servidor rechaza el pedido, [RespuestaRara] si contesta algo
/// que la app no entiende, [SinConexion] si no se puede hablar con él y [SesionVencida] si la
/// sesión ya no vale.
abstract interface class ClienteClasificacion {
  /// La tabla. Sin parámetros, los 200 primeros. Con [desde] y [cuantos], una página; con [liga]
  /// (el código de una liga, o `en_clasificacion`), solo esa; con [buscar], los que tienen ese texto
  /// en el nombre; y con [conClasificandose], los que siguen en clasificación van al final de la
  /// misma lista (con puesto nulo).
  Future<TablaDeClasificacion> tabla({
    int? desde,
    int? cuantos,
    String? liga,
    String? buscar,
    bool conClasificandose = false,
  });
  Future<PerfilDeJugador> perfil(String usuario);

  /// Cómo le fue a quien pregunta en la partida [codigo].
  Future<PartidaDeJugador> partida(String codigo);

  /// Mi rango, mi puesto, el marco de mi emblema, mis insignias y el resumen de fin de temporada
  /// que tenga pendiente.
  Future<MiClasificacion> yo();

  /// El historial de [usuario] por páginas (las más nuevas primero).
  Future<PaginaDePartidas> partidasDe(String usuario, {int desde = 0, int cuantos = 20});

  /// Una partida guardada con todos los que la jugaron.
  Future<DetalleDePartida> detalle(int id);

  /// Las temporadas que ya terminaron, y cuál es la actual.
  Future<ListaDeTemporadas> temporadas();

  /// La tabla final de una temporada que ya terminó, por páginas.
  Future<TablaDeTemporada> tablaDeTemporada(int numero, {int desde = 0, int cuantos = 20});

  /// Avisa que ya vi el resumen de fin de temporada [numero]: no se vuelve a mostrar.
  Future<void> marcarResumenVisto(int numero);
}

class ClienteClasificacionHttp implements ClienteClasificacion {
  final ClienteCuentas _cuentas;
  final ConToken _conToken;

  ClienteClasificacionHttp(this._cuentas, this._conToken);

  @override
  Future<TablaDeClasificacion> tabla({
    int? desde,
    int? cuantos,
    String? liga,
    String? buscar,
    bool conClasificandose = false,
  }) => _pedir(
    'clasificacion/${_consulta({
      'desde': desde,
      'cuantos': cuantos,
      'liga': liga,
      'buscar': buscar,
      if (conClasificandose) 'con_clasificandose': 1,
    })}',
    TablaDeClasificacion.desdeJson,
  );

  /// `?a=1&b=2` con lo que no es `null`, escrito como va en una dirección; vacío si no hay nada.
  static String _consulta(Map<String, Object?> parametros) {
    final usados = {
      for (final p in parametros.entries)
        if (p.value != null) p.key: '${p.value}',
    };
    return usados.isEmpty ? '' : '?${Uri(queryParameters: usados).query}';
  }

  @override
  Future<PerfilDeJugador> perfil(String usuario) =>
      _pedir('clasificacion/jugadores/${Uri.encodeComponent(usuario)}/', PerfilDeJugador.desdeJson);

  @override
  Future<PartidaDeJugador> partida(String codigo) =>
      _pedir('clasificacion/partidas/${Uri.encodeComponent(codigo)}/', PartidaDeJugador.desdeJson);

  @override
  Future<MiClasificacion> yo() => _pedir('clasificacion/yo/', MiClasificacion.desdeJson);

  @override
  Future<PaginaDePartidas> partidasDe(String usuario, {int desde = 0, int cuantos = 20}) => _pedir(
    'clasificacion/jugadores/${Uri.encodeComponent(usuario)}/partidas/${_consulta({'desde': desde, 'cuantos': cuantos})}',
    PaginaDePartidas.desdeJson,
  );

  @override
  Future<DetalleDePartida> detalle(int id) => _pedir('clasificacion/detalle/$id/', DetalleDePartida.desdeJson);

  @override
  Future<ListaDeTemporadas> temporadas() => _pedir('clasificacion/temporadas/', ListaDeTemporadas.desdeJson);

  @override
  Future<TablaDeTemporada> tablaDeTemporada(int numero, {int desde = 0, int cuantos = 20}) => _pedir(
    'clasificacion/temporadas/$numero/${_consulta({'desde': desde, 'cuantos': cuantos})}',
    TablaDeTemporada.desdeJson,
  );

  @override
  Future<void> marcarResumenVisto(int numero) =>
      _pedir('clasificacion/temporadas/$numero/visto/', (_) {}, metodo: 'POST');

  Future<T> _pedir<T>(String ruta, T Function(Map<String, dynamic>) leer, {String metodo = 'GET'}) {
    return _conToken((token) async {
      // Se reintenta solo: leer no cambia nada, y avisar que vi un resumen se puede repetir.
      final (:estado, :datos) = await _cuentas.enviar(metodo, ruta, token: token);
      if (estado == 401) throw const SesionVencida();
      if (estado >= 500) {
        throw ErrorDeClasificacion(
          codigo: 'error_del_servidor',
          mensaje: 'El servidor tuvo un problema. Intenta de nuevo.',
          estadoHttp: estado,
        );
      }
      try {
        if (estado >= 200 && estado < 300) return leer(datos);
        final codigo = datos['codigo'] as String?;
        throw ErrorDeClasificacion(
          codigo: codigo ?? 'desconocido',
          mensaje: codigo != null && datos['detail'] is String
              ? datos['detail'] as String
              : 'El servidor tuvo un problema. Intenta de nuevo.',
          estadoHttp: estado,
        );
      } on TypeError {
        throw RespuestaRara(estado);
      } on FormatException {
        throw RespuestaRara(estado);
      }
    });
  }
}
