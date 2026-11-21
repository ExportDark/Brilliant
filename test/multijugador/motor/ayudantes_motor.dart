// Ayudantes de las pruebas del motor de salas: los mismos de las del servidor
// (`salas/tests/ayudantes.py`), un reloj y unos dados que decide la prueba, y atajos para
// armar una partida. No termina en `_test.dart`: solo lo importan las pruebas.

import 'dart:math';

import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:flutter_test/flutter_test.dart';

/// El reloj de las salas, que solo avanza cuando la prueba lo dice.
class RelojFalso {
  double ahora = 1000;

  double call() => ahora;

  void avanzar(double segundos) => ahora += segundos;
}

/// Los dados: salen primero los números que puso la prueba, y después, al azar con una
/// semilla fija.
class DadosFalsos {
  final cola = <int>[];
  final _azar = Random(7);

  void poner(List<int> caras) => cola.addAll(caras);

  int call() => cola.isNotEmpty ? cola.removeAt(0) : _azar.nextInt(6) + 1;
}

/// El mapa 2 (nivel 2): sus casillas iniciales son E1 A3 C4 F5 B6 E7, y su zona gris son D1
/// y D7. Con este reparto, el ancla 1 es la casilla E1 y el ancla 2 es la E7, las dos
/// vecinas de las casillas grises: con los dados (1, 3) se anota un 3 en D1, y con (2, 3),
/// un 3 en D7. Así se llena la zona gris, que es de solo dos casillas.
const nivel = 2;
const reparto = {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2};
const gris = 10;

/// Un motor con el reloj y los dados de la prueba.
class Banco {
  final reloj = RelojFalso();
  final dados = DadosFalsos();
  late final MotorDeSalas motor;

  Banco({TiemposDeSala tiempos = const TiemposDeSala()}) {
    var siguiente = 0;
    motor = MotorDeSalas(
      tiempos: tiempos,
      reloj: reloj.call,
      tirarDado: dados.call,
      azar: Random(3),
      codigoNuevo: () => 'SALA${(++siguiente).toString().padLeft(2, '0')}',
    );
  }

  /// Una sala en el lobby: el primero de [usuarios] es el anfitrión.
  String armarSala(List<String> usuarios, {int elNivel = nivel}) {
    final codigo = motor.crear(usuarios.first);
    for (final usuario in usuarios.skip(1)) {
      motor.unirse(codigo, usuario);
    }
    motor.elegirMapa(codigo, usuarios.first, elNivel);
    return codigo;
  }

  String empezarPreparacion(List<String> usuarios, {int elNivel = nivel}) {
    final codigo = armarSala(usuarios, elNivel: elNivel);
    motor.empezar(codigo, usuarios.first);
    return codigo;
  }

  /// Una partida ya en juego, en la ronda 1 con [primeraTirada], con todos preparados.
  String empezarPartida(List<String> usuarios, {List<int> primeraTirada = const [1, 3]}) {
    final codigo = empezarPreparacion(usuarios);
    dados.poner(primeraTirada);
    for (final usuario in usuarios) {
      motor.preparar(codigo, usuario, reparto);
    }
    return codigo;
  }

  /// Que [usuarios] le pregunten a la sala, como hace la app cada segundo.
  void latir(String codigo, List<String> usuarios) {
    for (final usuario in usuarios) {
      motor.estado(codigo, usuario);
    }
  }

  /// Deja pasar [segundos] con [usuarios] preguntándole a la sala cada 2 segundos, como la
  /// app.
  void pasarTiempo(String codigo, List<String> usuarios, double segundos) {
    var restante = segundos;
    while (restante > 0) {
      final paso = min(2.0, restante);
      reloj.avanzar(paso);
      restante -= paso;
      latir(codigo, usuarios);
    }
  }

  Map<String, Object?> vista(String codigo, String usuario) => motor.estado(codigo, usuario)!;

  Map<String, Object?> yo(String codigo, String usuario) =>
      vista(codigo, usuario)['yo']! as Map<String, Object?>;

  Map<String, Object?> jugador(String codigo, String quienMira, String usuario) =>
      (vista(codigo, quienMira)['jugadores']! as List)
          .cast<Map<String, Object?>>()
          .firstWhere((j) => j['usuario'] == usuario);

  int ronda(String codigo, String usuario) => vista(codigo, usuario)['ronda']! as int;
}

/// Que [accion] lance un [ErrorDeSala] con [codigo] (y [estadoHttp] y [motivo], si se
/// dan).
void expectError(void Function() accion, String codigo, {int? estadoHttp, String? motivo}) {
  expect(
    accion,
    throwsA(
      isA<ErrorDeSala>()
          .having((e) => e.codigo, 'codigo', codigo)
          .having((e) => e.estadoHttp, 'estadoHttp', estadoHttp ?? anything)
          .having((e) => e.motivo, 'motivo', motivo ?? anything),
    ),
  );
}
