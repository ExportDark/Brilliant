// Ayudantes de los tests de "Buscar partida". No termina en `_test.dart`.

import 'package:brilliant/multijugador/cliente_cola.dart';
import 'package:brilliant/multijugador/cola.dart';

/// El JSON de la cola, como lo manda el servidor.
Map<String, dynamic> colaJson(
  String estado, {
  int buscando = 1,
  int? segundos,
  String? aviso,
  String? motivo,
  int? jugadores,
  int? aceptaron,
  bool? acepte,
  String? codigo,
}) => {
  'estado': estado,
  'buscando': buscando,
  'segundos': ?segundos,
  if (estado == 'buscando') 'aviso': aviso,
  if (estado == 'fuera') 'motivo': motivo,
  'jugadores': ?jugadores,
  'aceptaron': ?aceptaron,
  'acepte': ?acepte,
  'codigo': ?codigo,
};

/// Una cola falsa: contesta [actual] a todo, y cada pedido que cambia algo lo mueve como lo
/// haría el servidor. El test cambia [actual] para simular lo que pasa mientras tanto (por
/// ejemplo, que aparezca una partida encontrada).
class ColaFalsa implements ClienteCola {
  EstadoDeCola actual = const ColaFuera();

  /// Cada pedido que llegó, en orden: `buscar`, `estado`, `aceptar`, `rechazar`, `salir`.
  final llamadas = <String>[];

  /// Si no es nulo, cada pedido falla con esto.
  Object? error;

  /// Si no es nulo, el próximo pedido falla con esto (una sola vez).
  Object? errorEnElProximo;

  /// Cada pedido se queda esperando a que el test lo suelte, si no es nulo.
  Future<void>? esperaAntesDeContestar;

  /// Lo que pasa al aceptar: por defecto, todos aceptan y la partida queda lista en [codigoDeLaSala].
  String? codigoDeLaSala;

  Future<EstadoDeCola> _contestar(String llamada, EstadoDeCola Function() mover) async {
    llamadas.add(llamada);
    final espera = esperaAntesDeContestar;
    if (espera != null) await espera;
    final fallo = errorEnElProximo ?? error;
    errorEnElProximo = null;
    if (fallo != null) throw fallo;
    return actual = mover();
  }

  @override
  Future<EstadoDeCola> buscar() => _contestar('buscar', () {
    final estado = actual;
    return estado is ColaBuscando || estado is ColaPropuesta ? estado : const ColaBuscando(segundos: 0, buscando: 1);
  });

  @override
  Future<EstadoDeCola> estado() => _contestar('estado', () => actual);

  @override
  Future<EstadoDeCola> aceptar() => _contestar('aceptar', () {
    final codigo = codigoDeLaSala;
    if (codigo != null) return ColaLista(codigo: codigo);
    final estado = actual;
    return estado is ColaPropuesta
        ? ColaPropuesta(
            buscando: estado.buscando,
            jugadores: estado.jugadores,
            aceptaron: estado.aceptaron + 1,
            acepte: true,
            segundos: estado.segundos,
          )
        : estado;
  });

  @override
  Future<EstadoDeCola> rechazar() =>
      _contestar('rechazar', () => const ColaFuera(motivo: MotivoDeSalida.rechazaste));

  @override
  Future<EstadoDeCola> salir() => _contestar('salir', () => const ColaFuera());
}

/// Una partida encontrada con [jugadores], de la que [aceptaron] ya aceptaron.
ColaPropuesta propuestaDePrueba({int jugadores = 4, int aceptaron = 0, bool acepte = false, int segundos = 15}) =>
    ColaPropuesta(
      buscando: jugadores,
      jugadores: jugadores,
      aceptaron: aceptaron,
      acepte: acepte,
      segundos: segundos,
    );
