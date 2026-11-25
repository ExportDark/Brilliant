import '../clasificacion/modelos.dart' show RespuestaRara;
import '../cuenta/cliente_cuentas.dart';
import 'cliente_salas.dart';
import 'cola.dart';

/// Habla con la cola de "Buscar partida" del servidor (`/cola/`). Solo existe en línea.
///
/// Es una interfaz para que las pantallas se prueben con una falsa. Todos los métodos
/// devuelven cómo va la búsqueda, y lanzan [ErrorDeCola] si el servidor rechaza el pedido,
/// [RespuestaRara] si contesta algo que la app no entiende, [SinConexion] si no se puede hablar
/// con él y [SesionVencida] si la sesión ya no vale.
abstract interface class ClienteCola {
  /// Se pone a buscar partida.
  Future<EstadoDeCola> buscar();

  /// Cómo va la búsqueda. Preguntar cuenta como estar conectado: la app lo hace cada segundo.
  Future<EstadoDeCola> estado();

  Future<EstadoDeCola> aceptar();
  Future<EstadoDeCola> rechazar();

  /// Deja de buscar.
  Future<EstadoDeCola> salir();
}

class ClienteColaHttp implements ClienteCola {
  final ClienteCuentas _cuentas;
  final ConToken _conToken;

  ClienteColaHttp(this._cuentas, this._conToken);

  @override
  Future<EstadoDeCola> buscar() => _pedir('POST', 'cola/');

  // Preguntar no cambia nada: se reintenta solo.
  @override
  Future<EstadoDeCola> estado() => _pedir('GET', 'cola/', reintentar: true);

  @override
  Future<EstadoDeCola> aceptar() => _pedir('POST', 'cola/aceptar/');

  @override
  Future<EstadoDeCola> rechazar() => _pedir('POST', 'cola/rechazar/');

  @override
  Future<EstadoDeCola> salir() => _pedir('POST', 'cola/salir/');

  Future<EstadoDeCola> _pedir(String metodo, String ruta, {bool reintentar = false}) {
    return _conToken((token) async {
      final (:estado, :datos) = await _cuentas.enviar(
        metodo,
        ruta,
        token: token,
        reintentar: reintentar,
      );
      if (estado == 401) throw const SesionVencida();
      if (estado >= 500) {
        throw ErrorDeCola(
          codigo: 'error_del_servidor',
          mensaje: 'El servidor tuvo un problema. Intenta de nuevo.',
          estadoHttp: estado,
        );
      }
      try {
        if (estado >= 200 && estado < 300) return EstadoDeCola.desdeJson(datos);
        final codigo = datos['codigo'] as String?;
        throw ErrorDeCola(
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
