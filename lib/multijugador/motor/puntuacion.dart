/// Los puntos de las zonas: cuántos da cada una según el mapa, el color y el puesto en que
/// se llena. Es `juego/puntuacion.py` del servidor, igual: una prueba de cada lado exige
/// que den lo mismo (`tool/exportado/puntos.json`).
///
/// Cada zona se paga por separado y tiene sus propios tres puestos. Cuando varios jugadores
/// llenan la misma zona en la misma ronda, todos toman el mismo puesto, y el siguiente se
/// salta: dos primeros, y el siguiente es el tercero.
library;

import '../../modelo/tipo_region.dart';

/// Puntos del 1.º, 2.º y 3.º puesto, por mapa (nivel) y color.
const puntos = <int, Map<String, List<int>>>{
  1: {
    'azul': [7, 5, 3],
    'verde': [4, 3, 2],
    'rojo': [6, 4, 2],
    'morado': [6, 4, 2],
    'amarillo': [8, 6, 4],
  },
  2: {
    'amarillo': [6, 4, 2],
    'morado': [6, 4, 2],
    'rojo': [6, 4, 2],
    'azul': [7, 5, 3],
    'verde': [4, 3, 2],
    'gris': [3, 2, 1],
  },
  3: {
    'morado': [7, 5, 3],
    'rojo': [6, 4, 2],
    'azul': [7, 5, 3],
    'verde': [6, 5, 4],
    'gris': [8, 6, 4],
    'amarillo': [7, 5, 3],
  },
  4: {
    'morado': [7, 5, 3],
    'azul': [8, 6, 4],
    'rojo': [6, 4, 2],
    'naranja': [6, 4, 3],
    'amarillo': [8, 6, 4],
    'verde': [3, 2, 1],
  },
};

const puestosQuePagan = 3;

/// La meta: gana la partida el primero que llega a estos puntos, según cuántos la empiezan.
const metaPorJugadores = {2: 26, 3: 24, 4: 22, 5: 20, 6: 20};

/// El nombre de cada tipo de zona, el mismo que usa el servidor (`juego/datos/mapas.json`).
String nombreDelTipo(TipoRegion tipo) {
  if (identical(tipo, tipoAmarillo)) return 'amarillo';
  if (identical(tipo, tipoVerde)) return 'verde';
  if (identical(tipo, tipoMorado)) return 'morado';
  if (identical(tipo, tipoAzul)) return 'azul';
  if (identical(tipo, tipoRojo)) return 'rojo';
  if (identical(tipo, tipoGris)) return 'gris';
  if (identical(tipo, tipoNaranjaBajo)) return 'naranja_bajo';
  if (identical(tipo, tipoNaranjaAlto)) return 'naranja_alto';
  throw StateError('Tipo de zona sin nombre: $tipo');
}

/// El color de un tipo de zona: las dos zonas naranjas pagan igual.
String colorDe(String tipo) => tipo.startsWith('naranja') ? 'naranja' : tipo;

/// Los puntos que da el [puesto] (1, 2, 3...) de una zona de [tipo] en el mapa [nivel].
/// Del cuarto en adelante, 0.
int puntosDelPuesto(int nivel, String tipo, int puesto) {
  if (puesto < 1) throw ArgumentError.value(puesto, 'puesto', 'Puesto inválido');
  final tabla = puntos[nivel]?[colorDe(tipo)];
  if (tabla == null) throw ArgumentError('El mapa $nivel no tiene zonas $tipo');
  return puesto <= puestosQuePagan ? tabla[puesto - 1] : 0;
}

/// Los puntos a los que hay que llegar para ganar con [jugadores] en la partida. Con menos
/// de 2 (un lobby donde todavía no entró nadie más), la de 2; con más de 6, la de 6.
int metaPara(int jugadores) => metaPorJugadores[jugadores.clamp(2, 6)]!;

/// El puesto que toman los que la llenan ahora, si [yaLaLlenaron] personas la habían
/// llenado antes. Cuenta personas, no puestos: dos primeros dejan al siguiente en el
/// tercero.
int puestoQueSigue(int yaLaLlenaron) => yaLaLlenaron + 1;

/// Si ya no da puntos a nadie: los tres puestos que pagan están tomados.
bool agotada(int yaLaLlenaron) => yaLaLlenaron >= puestosQuePagan;
