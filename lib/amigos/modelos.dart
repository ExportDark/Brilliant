import '../clasificacion/ligas.dart';
import '../clasificacion/modelos.dart';

/// Qué está haciendo un amigo, como lo cuenta el servidor.
enum EstadoDeAmigo {
  jugando('Jugando'),
  buscando('Buscando partida'),
  enSala('En una sala'),
  enLinea('En línea'),
  desconectado('Desconectado');

  final String texto;

  const EstadoDeAmigo(this.texto);

  /// Si se le puede invitar a una sala: está en la app y no ocupado en una partida.
  bool get seLePuedeInvitar => this == enLinea;

  static EstadoDeAmigo? desdeCodigo(String codigo) => switch (codigo) {
    'jugando' => jugando,
    'buscando' => buscando,
    'en_sala' => enSala,
    'en_linea' => enLinea,
    'desconectado' => desconectado,
    _ => null,
  };
}

/// Un amigo, con su rango y qué hace.
class AmigoEnLista {
  final String usuario;
  final EstadoDeAmigo estado;
  final RangoDeJugador rango;

  /// La liga del marco de su emblema (su mejor liga de la última temporada que cerró), si tiene.
  final Liga? marco;

  const AmigoEnLista({
    required this.usuario,
    required this.estado,
    required this.rango,
    this.marco,
  });

  factory AmigoEnLista.desdeJson(Map<String, dynamic> json) {
    final estado = EstadoDeAmigo.desdeCodigo(json['estado'] as String);
    if (estado == null) {
      throw const FormatException('Estado de amigo desconocido');
    }
    return AmigoEnLista(
      usuario: json['usuario'] as String,
      estado: estado,
      rango: RangoDeJugador.desdeJson(json['rango'] as Map<String, dynamic>),
      marco: json['marco'] is String ? Liga.desdeCodigo(json['marco'] as String) : null,
    );
  }
}

/// Las tres listas de la pestaña "Amigos".
class ListaDeAmigos {
  final List<AmigoEnLista> amigos;

  /// Quiénes me mandaron una solicitud.
  final List<String> recibidas;

  /// A quiénes les mandé una solicitud.
  final List<String> enviadas;

  const ListaDeAmigos({
    this.amigos = const [],
    this.recibidas = const [],
    this.enviadas = const [],
  });

  factory ListaDeAmigos.desdeJson(Map<String, dynamic> json) => ListaDeAmigos(
    amigos: [
      for (final a in json['amigos'] as List<dynamic>)
        AmigoEnLista.desdeJson(a as Map<String, dynamic>),
    ],
    recibidas: [
      for (final u in json['recibidas'] as List<dynamic>) u as String,
    ],
    enviadas: [for (final u in json['enviadas'] as List<dynamic>) u as String],
  );
}

/// Un amigo que me invita a su sala.
class InvitacionRecibida {
  final String de;
  final String codigo;

  const InvitacionRecibida({required this.de, required this.codigo});

  factory InvitacionRecibida.desdeJson(Map<String, dynamic> json) =>
      InvitacionRecibida(
        de: json['de'] as String,
        codigo: json['codigo'] as String,
      );

  @override
  bool operator ==(Object other) =>
      other is InvitacionRecibida && other.de == de && other.codigo == codigo;

  @override
  int get hashCode => Object.hash(de, codigo);
}

/// Lo que se pregunta seguido: las invitaciones y cuántas solicitudes esperan.
class AvisosDeAmigos {
  final List<InvitacionRecibida> invitaciones;
  final int solicitudes;

  const AvisosDeAmigos({this.invitaciones = const [], this.solicitudes = 0});

  factory AvisosDeAmigos.desdeJson(Map<String, dynamic> json) => AvisosDeAmigos(
    invitaciones: [
      for (final i in json['invitaciones'] as List<dynamic>)
        InvitacionRecibida.desdeJson(i as Map<String, dynamic>),
    ],
    solicitudes: json['solicitudes'] as int,
  );
}
