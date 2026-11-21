// Ayudantes compartidos por los tests de `juego/`. No termina en `_test.dart`,
// así que `flutter test` no lo corre: solo lo importan los tests.

import 'package:brilliant/juego/validacion_jugada.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:brilliant/modelo/tablero.dart';

Posicion pos(String notacion) => Posicion.desdeNotacion(notacion);

/// El tablero con los valores iniciales de la Partida 1 del manual
/// (C1=4, F2=1, B4=2, E4=5, C6=3, E7=6), más lo que traiga [ademas].
Tablero tableroPartida1({Map<String, int> ademas = const {}}) {
  final valores = {'C1': 4, 'F2': 1, 'B4': 2, 'E4': 5, 'C6': 3, 'E7': 6, ...ademas};
  return Tablero.mapaOriginal().conValores({
    for (final MapEntry(key: notacion, value: valor) in valores.entries) pos(notacion): valor,
  });
}

/// Los números que se reparten en las casillas iniciales de [mapa], en orden:
/// los de la Partida 1 del manual (4, 1, 2, 5, 3, 6). En el Nivel 4 se
/// cambian de lugar el 3 y el 6, porque su última inicial, B7, está en la
/// zona naranja "1-3" (y la primera, E1, en la "4-6", donde el 4 sí cabe).
List<int> repartoDePrueba(Mapa mapa) =>
    mapa == nivel4 ? const [4, 1, 2, 5, 6, 3] : const [4, 1, 2, 5, 3, 6];

/// El tablero de [mapa] con el [repartoDePrueba] en sus casillas iniciales,
/// más lo que traiga [ademas].
Tablero tableroPreparado(Mapa mapa, {Map<String, int> ademas = const {}}) {
  final numeros = repartoDePrueba(mapa);
  final valores = {
    for (final (indice, casilla) in mapa.casillasIniciales.indexed) casilla: numeros[indice],
    ...ademas,
  };
  return Tablero.desdeMapa(mapa).conValores({
    for (final MapEntry(key: notacion, value: valor) in valores.entries) pos(notacion): valor,
  });
}

/// Todo el tablero lleno menos [libre]. Las casillas sin valor en [valores]
/// llevan un 1; no se revisan las reglas al llenarlo.
Tablero llenoMenos(String libre, {Map<String, int> valores = const {}}) {
  final base = Tablero.mapaOriginal();
  return base.conValores({
    for (final celda in base.celdas)
      if (celda.posicion != pos(libre)) celda.posicion: valores[celda.posicion.notacion] ?? 1,
  });
}

/// E5 es la última casilla libre. Su zona roja ya tiene del 1 al 5, así que
/// solo el 6 cabe, y sus vecinas tienen 1 (E4, D5, F5) y 2 (E6).
Tablero soloCabeElSeisEnE5() =>
    llenoMenos('E5', valores: {'F5': 1, 'E6': 2, 'D6': 3, 'D7': 4, 'E7': 5});

/// Un dado que va sacando [caras] en orden, para que los tests sepan qué sale.
int Function() dadoConCaras(List<int> caras) {
  var siguiente = 0;
  return () => caras[siguiente++ % caras.length];
}

/// Las casillas de [tablero] que cumplen [condicion], en notación del manual.
Set<String> casillasDonde(Tablero tablero, bool Function(Posicion) condicion) => {
      for (final celda in tablero.celdas)
        if (condicion(celda.posicion)) celda.posicion.notacion,
    };

/// Dónde se puede anotar [valor] cuando el dado ancla sacó [ancla].
Set<String> posiblesEn(Tablero tablero, {required int ancla, required int valor}) =>
    casillasDonde(
      tablero,
      (posicion) => evaluarJugada(tablero, posicion, ancla: ancla, valor: valor) is JugadaValida,
    );

/// Las casillas junto a un número buscado donde la regla de color no deja
/// anotar [valor]: al tocarlas, la pantalla explica la regla.
Set<String> bloqueadasEn(Tablero tablero, {required int ancla, required int valor}) =>
    casillasDonde(
      tablero,
      (posicion) => evaluarJugada(tablero, posicion, ancla: ancla, valor: valor) is ReglaRota,
    );

/// [evaluarJugada] con la casilla escrita en notación del manual.
ResultadoJugada evaluarEn(
  Tablero tablero,
  String notacion, {
  required int ancla,
  required int valor,
}) =>
    evaluarJugada(tablero, pos(notacion), ancla: ancla, valor: valor);
