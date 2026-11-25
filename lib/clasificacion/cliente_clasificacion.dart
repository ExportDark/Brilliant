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
  Future<TablaDeClasificacion> tabla();
  Future<PerfilDeJugador> perfil(String usuario);

  /// Cómo le fue a quien pregunta en la partida [codigo].
  Future<PartidaDeJugador> partida(String codigo);
}

class ClienteClasificacionHttp implements ClienteClasificacion {
  final ClienteCuentas _cuentas;
  final ConToken _conToken;

  ClienteClasificacionHttp(this._cuentas, this._conToken);

  @override
  Future<TablaDeClasificacion> tabla() => _pedir('clasificacion/', TablaDeClasificacion.desdeJson);

  @override
  Future<PerfilDeJugador> perfil(String usuario) =>
      _pedir('clasificacion/jugadores/${Uri.encodeComponent(usuario)}/', PerfilDeJugador.desdeJson);

  @override
  Future<PartidaDeJugador> partida(String codigo) =>
      _pedir('clasificacion/partidas/${Uri.encodeComponent(codigo)}/', PartidaDeJugador.desdeJson);

  Future<T> _pedir<T>(String ruta, T Function(Map<String, dynamic>) leer) {
    return _conToken((token) async {
      // Se reintenta solo: leer no cambia nada.
      final (:estado, :datos) = await _cuentas.enviar('GET', ruta, token: token);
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
