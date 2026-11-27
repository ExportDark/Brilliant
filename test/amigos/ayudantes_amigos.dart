// Ayudantes de los tests de los amigos. No termina en `_test.dart`.

import 'package:brilliant/amigos/cliente_amigos.dart';
import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';

import '../clasificacion/ayudantes_clasificacion.dart';

/// Un amigo, como lo manda el servidor.
Map<String, dynamic> amigoJson(String usuario, {String estado = 'en_linea', Map<String, dynamic>? rango}) => {
  'usuario': usuario,
  'estado': estado,
  'rango': rango ?? rangoJson('oro', 2, 45),
};

/// Las tres listas, como las manda el servidor.
Map<String, dynamic> listaAmigosJson({
  List<Map<String, dynamic>> amigos = const [],
  List<String> recibidas = const [],
  List<String> enviadas = const [],
}) => {'amigos': amigos, 'recibidas': recibidas, 'enviadas': enviadas};

Map<String, dynamic> avisosJson({List<Map<String, String>> invitaciones = const [], int solicitudes = 0}) => {
  'invitaciones': invitaciones,
  'solicitudes': solicitudes,
};

/// Un amigo ya leído.
AmigoEnLista amigoDePrueba(String usuario, {String estado = 'en_linea'}) =>
    AmigoEnLista.desdeJson(amigoJson(usuario, estado: estado));

/// Un cliente de amigos falso: guarda las listas y las mueve como lo haría el servidor (pedir agrega
/// una enviada, aceptar la pasa a amigos...), anota cada llamada y puede fallar.
class AmigosFalsos implements ClienteAmigos {
  ListaDeAmigos listaActual;
  AvisosDeAmigos avisosActuales;

  /// Cada pedido que llegó, en orden: `lista`, `solicitar beto`, `aceptar beto`, `invitar beto K7M4QX`...
  final llamadas = <String>[];

  /// Si no es nulo, todo falla con esto.
  Object? error;

  /// Si no es nulo, el próximo pedido falla con esto (una sola vez).
  Object? errorEnElProximo;

  AmigosFalsos({ListaDeAmigos? lista, AvisosDeAmigos? avisos})
    : listaActual = lista ?? const ListaDeAmigos(),
      avisosActuales = avisos ?? const AvisosDeAmigos();

  void _fallarSiToca() {
    final fallo = errorEnElProximo ?? error;
    errorEnElProximo = null;
    if (fallo != null) throw fallo;
  }

  Future<ListaDeAmigos> _cambiar(String llamada, ListaDeAmigos Function(ListaDeAmigos) mover) async {
    llamadas.add(llamada);
    _fallarSiToca();
    return listaActual = mover(listaActual);
  }

  @override
  Future<ListaDeAmigos> lista() => _cambiar('lista', (l) => l);

  @override
  Future<ListaDeAmigos> solicitar(String usuario) => _cambiar(
    'solicitar $usuario',
    (l) => l.recibidas.contains(usuario)
        ? ListaDeAmigos(
            amigos: [...l.amigos, amigoDePrueba(usuario)],
            recibidas: [for (final u in l.recibidas) if (u != usuario) u],
            enviadas: l.enviadas,
          )
        : ListaDeAmigos(amigos: l.amigos, recibidas: l.recibidas, enviadas: [...l.enviadas, usuario]),
  );

  @override
  Future<ListaDeAmigos> aceptar(String usuario) => _cambiar(
    'aceptar $usuario',
    (l) => ListaDeAmigos(
      amigos: [...l.amigos, amigoDePrueba(usuario)],
      recibidas: [for (final u in l.recibidas) if (u != usuario) u],
      enviadas: l.enviadas,
    ),
  );

  @override
  Future<ListaDeAmigos> rechazar(String usuario) => _cambiar(
    'rechazar $usuario',
    (l) => ListaDeAmigos(
      amigos: l.amigos,
      recibidas: [for (final u in l.recibidas) if (u != usuario) u],
      enviadas: l.enviadas,
    ),
  );

  @override
  Future<ListaDeAmigos> quitar(String usuario) => _cambiar(
    'quitar $usuario',
    (l) => ListaDeAmigos(
      amigos: [for (final a in l.amigos) if (a.usuario != usuario) a],
      recibidas: l.recibidas,
      enviadas: [for (final u in l.enviadas) if (u != usuario) u],
    ),
  );

  @override
  Future<void> invitar(String usuario, String codigo) async {
    llamadas.add('invitar $usuario $codigo');
    _fallarSiToca();
  }

  @override
  Future<AvisosDeAmigos> avisos() async {
    llamadas.add('avisos');
    _fallarSiToca();
    return avisosActuales;
  }

  @override
  Future<void> rechazarInvitacion(String usuario) async {
    llamadas.add('rechazar-invitacion $usuario');
    _fallarSiToca();
    avisosActuales = AvisosDeAmigos(
      invitaciones: [for (final i in avisosActuales.invitaciones) if (i.de != usuario) i],
      solicitudes: avisosActuales.solicitudes,
    );
  }
}

/// El error que manda el servidor para un rechazo.
ErrorDeAmigos errorDeAmigos(String codigo, String mensaje, {int estado = 409}) =>
    ErrorDeAmigos(codigo: codigo, mensaje: mensaje, estadoHttp: estado);

/// Para los tests que necesitan un fallo de red.
const sinRed = SinConexion();

/// La lista de amigos desde su JSON.
abstract final class ListaDeAmigosDePrueba {
  static ListaDeAmigos de(List<Map<String, dynamic>> amigos) =>
      ListaDeAmigos.desdeJson(listaAmigosJson(amigos: amigos));
}
