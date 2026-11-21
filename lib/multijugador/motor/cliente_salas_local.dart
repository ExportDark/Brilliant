import 'dart:convert';

import '../bots/conductor_de_bots.dart';
import '../cliente_salas.dart';
import '../modelos.dart';
import 'motor_de_salas.dart';

/// Un [ClienteSalas] que juega contra un [MotorDeSalas] dentro de la app, como [usuario]:
/// sin conexión (contra bots) o el celular que hace de anfitrión en la WiFi. Nada de esto
/// le habla al servidor.
///
/// Cada vista pasa por `VistaDeSala.desdeJson`, igual que la que llega por HTTP: la
/// pantalla no sabe si la sala está en el celular o en el servidor.
class ClienteSalasLocal implements ClienteSalas {
  final MotorDeSalas motor;
  final String usuario;

  /// Los bots de la sala, si hay (contra bots): después de cada pedido se les avisa, por
  /// si les toca jugar.
  final ConductorDeBots? bots;

  ClienteSalasLocal(this.motor, this.usuario, {this.bots});

  @override
  Future<VistaDeSala> crear() async => _vista(motor.crear(usuario));

  @override
  Future<VistaDeSala> unirse(String codigo) async {
    motor.unirse(codigo, usuario);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala> elegirMapa(String codigo, int nivel) async {
    motor.elegirMapa(codigo, usuario, nivel);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala> empezar(String codigo) async {
    motor.empezar(codigo, usuario);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala> preparar(String codigo, Map<String, int> valores) async {
    motor.preparar(codigo, usuario, valores);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala> jugar(
    String codigo, {
    required int ronda,
    required int dadoAncla,
    required String casilla,
  }) async {
    motor.jugar(codigo, usuario, ronda, dadoAncla, casilla);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala> pasar(String codigo, {required int ronda}) async {
    motor.pasar(codigo, usuario, ronda);
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala?> rendirse(String codigo) async {
    if (!motor.rendirse(codigo, usuario)) return null;
    return _vista(codigo);
  }

  @override
  Future<VistaDeSala?> estado(String codigo, {int? version}) async {
    bots?.revisar();
    final datos = motor.estado(codigo, usuario, version: version);
    return datos == null ? null : _leer(datos);
  }

  VistaDeSala _vista(String codigo) {
    bots?.revisar();
    return _leer(motor.estado(codigo, usuario)!);
  }

  /// Pasa por JSON, como por HTTP: la vista llega con los mismos tipos.
  static VistaDeSala _leer(Map<String, Object?> datos) =>
      VistaDeSala.desdeJson(jsonDecode(jsonEncode(datos)) as Map<String, dynamic>);
}
