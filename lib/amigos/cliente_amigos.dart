import '../clasificacion/modelos.dart' show RespuestaRara;
import '../cuenta/cliente_cuentas.dart';
import '../multijugador/cliente_salas.dart';
import 'modelos.dart';

/// El servidor rechazó un pedido de los amigos, con su código estable (por ejemplo
/// `jugador_no_encontrado` o `ya_son_amigos`) y su mensaje, ya en español.
class ErrorDeAmigos implements Exception {
  final String codigo;
  final String mensaje;
  final int estadoHttp;

  const ErrorDeAmigos({
    required this.codigo,
    required this.mensaje,
    required this.estadoHttp,
  });

  @override
  String toString() => 'ErrorDeAmigos($codigo): $mensaje';
}

/// Habla con los amigos del servidor (`/amigos/`, ver `Brilliant-servidor/README.md`). Solo existe
/// en línea.
///
/// Es una interfaz para que las pantallas se prueben con una falsa. Lanza [ErrorDeAmigos] si el
/// servidor rechaza el pedido, [RespuestaRara] si contesta algo que la app no entiende,
/// [SinConexion] si no se puede hablar con él y [SesionVencida] si la sesión ya no vale.
abstract interface class ClienteAmigos {
  Future<ListaDeAmigos> lista();

  /// Manda la solicitud de amistad a [usuario] (si ya te la había mandado, quedan como amigos).
  Future<ListaDeAmigos> solicitar(String usuario);
  Future<ListaDeAmigos> aceptar(String usuario);
  Future<ListaDeAmigos> rechazar(String usuario);

  /// Quita al amigo, o cancela la solicitud que se le mandó.
  Future<ListaDeAmigos> quitar(String usuario);

  /// Invita a [usuario] a la sala [codigo], en la que estás.
  Future<void> invitar(String usuario, String codigo);

  /// Lo que la app pregunta seguido: las invitaciones y cuántas solicitudes esperan.
  Future<AvisosDeAmigos> avisos();

  /// Rechaza la invitación que te mandó [usuario].
  Future<void> rechazarInvitacion(String usuario);
}

class ClienteAmigosHttp implements ClienteAmigos {
  final ClienteCuentas _cuentas;
  final ConToken _conToken;

  ClienteAmigosHttp(this._cuentas, this._conToken);

  static String _u(String usuario) => Uri.encodeComponent(usuario);

  @override
  Future<ListaDeAmigos> lista() =>
      _pedir('GET', 'amigos/', ListaDeAmigos.desdeJson, reintentar: true);

  @override
  Future<ListaDeAmigos> solicitar(String usuario) => _pedir(
    'POST',
    'amigos/solicitudes/',
    ListaDeAmigos.desdeJson,
    cuerpo: {'usuario': usuario},
  );

  @override
  Future<ListaDeAmigos> aceptar(String usuario) => _pedir(
    'POST',
    'amigos/solicitudes/${_u(usuario)}/aceptar/',
    ListaDeAmigos.desdeJson,
  );

  @override
  Future<ListaDeAmigos> rechazar(String usuario) => _pedir(
    'POST',
    'amigos/solicitudes/${_u(usuario)}/rechazar/',
    ListaDeAmigos.desdeJson,
  );

  @override
  Future<ListaDeAmigos> quitar(String usuario) => _pedir(
    'DELETE',
    'amigos/quitar/${_u(usuario)}/',
    ListaDeAmigos.desdeJson,
  );

  @override
  Future<void> invitar(String usuario, String codigo) => _pedir(
    'POST',
    'amigos/${_u(usuario)}/invitar/',
    (_) {},
    cuerpo: {'codigo': codigo},
  );

  @override
  Future<AvisosDeAmigos> avisos() => _pedir(
    'GET',
    'amigos/avisos/',
    AvisosDeAmigos.desdeJson,
    reintentar: true,
  );

  @override
  Future<void> rechazarInvitacion(String usuario) =>
      _pedir('DELETE', 'amigos/invitaciones/${_u(usuario)}/', (_) {});

  Future<T> _pedir<T>(
    String metodo,
    String ruta,
    T Function(Map<String, dynamic>) leer, {
    Map<String, Object?>? cuerpo,
    bool reintentar = false,
  }) {
    return _conToken((token) async {
      // Solo preguntar se reintenta solo: lo demás cambia algo y el pedido pudo haber llegado.
      final (:estado, :datos) = await _cuentas.enviar(
        metodo,
        ruta,
        token: token,
        cuerpo: cuerpo,
        reintentar: reintentar,
      );
      if (estado == 401) throw const SesionVencida();
      if (estado >= 500) {
        throw ErrorDeAmigos(
          codigo: 'error_del_servidor',
          mensaje: 'El servidor tuvo un problema. Intenta de nuevo.',
          estadoHttp: estado,
        );
      }
      try {
        if (estado >= 200 && estado < 300) return leer(datos);
        final codigo = datos['codigo'] as String?;
        throw ErrorDeAmigos(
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
