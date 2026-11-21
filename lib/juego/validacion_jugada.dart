import '../modelo/extraer_valores.dart';
import '../modelo/posicion.dart';
import '../modelo/region.dart';
import '../modelo/tablero.dart';

/// Lo que pasaría si se anotara un número en una casilla del tablero.
sealed class ResultadoJugada {
  const ResultadoJugada();
}

/// La casilla está libre, pegada a una casilla con el número del dado ancla,
/// y la regla de su zona acepta el número.
class JugadaValida extends ResultadoJugada {
  const JugadaValida();
}

/// La casilla ya tiene un número, como las 6 casillas iniciales.
class CasillaOcupada extends ResultadoJugada {
  const CasillaOcupada();
}

/// La casilla está libre, pero ninguna de sus vecinas (arriba, abajo,
/// izquierda o derecha) tiene el [numero] que se busca, el del dado ancla.
class SinVecinoConNumero extends ResultadoJugada {
  final int numero;

  const SinVecinoConNumero(this.numero);
}

/// La casilla está libre y pegada a una casilla con el número del dado ancla,
/// pero el número rompería la regla de su zona.
class ReglaRota extends ResultadoJugada {
  /// La zona cuya regla no lo permite.
  final Region region;

  /// Lo que la zona ya tiene anotado, para poder explicar el rechazo.
  final List<int> valoresEnZona;

  const ReglaRota(this.region, this.valoresEnZona);
}

/// Decide si [valor] se puede anotar en [posicion] cuando el dado ancla sacó
/// [ancla]: la casilla tiene que estar libre, pegada (sin diagonales) a una
/// casilla del tablero que tenga ese número, y la regla de su zona tiene que
/// aceptar [valor].
///
/// El ancla es solo uno de los dos dados: en el tablero no hay anclas, solo
/// casillas que tienen el número que salió en ese dado.
///
/// Lanza [ArgumentError] si [posicion] no es una casilla del tablero.
ResultadoJugada evaluarJugada(
  Tablero tablero,
  Posicion posicion, {
  required int ancla,
  required int valor,
}) {
  final celda = tablero.celdaEn(posicion);
  final region = tablero.regionEn(posicion);
  if (celda == null || region == null) {
    throw ArgumentError.value(posicion, 'posicion', 'no es una casilla del tablero');
  }

  if (!celda.estaVacia) return const CasillaOcupada();

  final pegadaAlNumero = posicion.vecinas.any(
    (vecina) => tablero.celdaEn(vecina)?.valor == ancla,
  );
  if (!pegadaAlNumero) return SinVecinoConNumero(ancla);

  final valores = extraerValores(region);
  if (region.tipo.regla.puedeAgregar(valores, valor)) return const JugadaValida();
  return ReglaRota(region, valores);
}

/// Verdadero si alguna casilla del tablero acepta [valor] pegada a una
/// casilla con el número [ancla] que sacó el dado ancla.
bool hayJugada(Tablero tablero, {required int ancla, required int valor}) {
  return tablero.celdas.any(
    (celda) =>
        evaluarJugada(tablero, celda.posicion, ancla: ancla, valor: valor) is JugadaValida,
  );
}

/// Las casillas donde se puede anotar [valor] con el dado ancla en [ancla], en el orden
/// del tablero (zona por zona). Es `jugadas_legales` del servidor.
List<Posicion> jugadasLegales(Tablero tablero, {required int ancla, required int valor}) => [
      for (final celda in tablero.celdas)
        if (evaluarJugada(tablero, celda.posicion, ancla: ancla, valor: valor) is JugadaValida)
          celda.posicion,
    ];

/// Si alguna tirada posible (cualquier ancla y cualquier otro dado) tendría jugada. Cuando
/// no la hay, el tablero ya no puede avanzar. Es `hay_jugada_posible` del servidor.
bool hayJugadaPosible(Tablero tablero) {
  for (var ancla = 1; ancla <= 6; ancla++) {
    for (var valor = 1; valor <= 6; valor++) {
      if (hayJugada(tablero, ancla: ancla, valor: valor)) return true;
    }
  }
  return false;
}
