import 'dart:math';

import '../../modelo/mapa.dart';
import '../modelos.dart';
import 'tablero_del_bot.dart';

/// Qué tan bien juega un bot.
enum Dificultad {
  /// Reparte y juega al azar, entre lo que se puede.
  facil('Fácil'),

  /// Busca llenar zonas que todavía pagan y no trabarse.
  normal('Normal'),

  /// Además pesa cada zona por lo que paga, mira la carrera con los demás y piensa en la
  /// tirada siguiente.
  dificil('Difícil');

  final String nombre;

  const Dificultad(this.nombre);
}

/// Lo que decide un bot en su turno.
sealed class DecisionDelBot {
  const DecisionDelBot();
}

/// Anotar el otro dado en [casilla], con el dado ancla en [ancla].
final class Anotar extends DecisionDelBot {
  final int ancla;
  final String casilla;

  const Anotar(this.ancla, this.casilla);
}

/// Pasar: con esta tirada no hay dónde anotar.
final class Pasar extends DecisionDelBot {
  const Pasar();
}

/// Un jugador que juega solo, sin conexión (contra bots).
///
/// Decide con **la misma vista que vería un jugador** ([VistaDeSala]): su tablero, sus
/// jugadas legales, las zonas con sus puestos y, de los demás, solo lo público (qué casillas
/// ocuparon, nunca con qué número). Así nunca hace trampa: no tiene cómo.
class Bot {
  final Dificultad dificultad;
  final Random _azar;

  Bot(this.dificultad, {Random? azar}) : _azar = azar ?? Random();

  /// Una semilla de su azar, para que decida en otro isolate con un azar nuevo cada vez
  /// (y, con un azar fijo, siempre igual).
  int semillaNueva() => _azar.nextInt(1 << 31);

  /// Cuántos repartos al azar prueba antes de elegir el que deja más jugadas.
  int get _repartosQuePrueba => switch (dificultad) {
        Dificultad.facil => 1,
        Dificultad.normal => 24,
        Dificultad.dificil => 80,
      };

  /// El reparto de los números iniciales: uno válido al azar (fácil), o el que deja más
  /// tiradas con jugada de los que prueba.
  Map<String, int> repartir(VistaDeSala sala) {
    final mapa = _mapaDe(sala);
    final iniciales = sala.yo.iniciales;
    final vacio = TableroDelBot(mapa, const {});
    Map<String, int>? mejor;
    var mejorPuntaje = double.negativeInfinity;
    for (var intento = 0; intento < _repartosQuePrueba; intento++) {
      final reparto = _repartoAlAzar(iniciales, vacio);
      if (dificultad == Dificultad.facil) return reparto;
      final puntaje = TableroDelBot(mapa, reparto).probabilidadDeJugar() + _azar.nextDouble() / 1000;
      if (puntaje > mejorPuntaje) {
        mejorPuntaje = puntaje;
        mejor = reparto;
      }
    }
    return mejor!;
  }

  Map<String, int> _repartoAlAzar(List<String> iniciales, TableroDelBot vacio) {
    while (true) {
      final numeros = [1, 2, 3, 4, 5, 6]..shuffle(_azar);
      final cabe = [
        for (final (i, casilla) in iniciales.indexed) vacio.aceptaComoInicial(casilla, numeros[i]),
      ].every((c) => c);
      if (cabe) return {for (final (i, casilla) in iniciales.indexed) casilla: numeros[i]};
    }
  }

  /// La jugada del turno: una al azar (fácil), o la de mejor puntaje.
  DecisionDelBot jugar(VistaDeSala sala) {
    final yo = sala.yo;
    final opciones = [
      for (final jugada in yo.jugadas)
        for (final casilla in jugada.casillas) (jugada.ancla, jugada.valor, casilla),
    ];
    if (yo.puedePasar || opciones.isEmpty) return const Pasar();
    if (dificultad == Dificultad.facil) {
      final (ancla, _, casilla) = opciones[_azar.nextInt(opciones.length)];
      return Anotar(ancla, casilla);
    }

    final antes = TableroDelBot(_mapaDe(sala), yo.tablero);
    final dificil = dificultad == Dificultad.dificil;
    (int, int, String)? mejor;
    var mejorPuntaje = double.negativeInfinity;
    for (final opcion in opciones) {
      final puntaje = dificil ? _conMirada(sala, antes, opcion) : _puntaje(sala, antes, opcion);
      // Un poco de azar para desempatar: así no juega siempre igual.
      final conAzar = puntaje + _azar.nextDouble() / 100;
      if (conAzar > mejorPuntaje) {
        mejorPuntaje = conAzar;
        mejor = opcion;
      }
    }
    final (ancla, _, casilla) = mejor!;
    return Anotar(ancla, casilla);
  }

  // Los pesos de los puntajes. Los del difícil se eligieron jugando cientos de partidas
  // contra el normal (2026-11-20): con ellos le gana entre el 61 % y el 64 % de las veces.
  static const _mirada = 0.8;
  static const _sinJugada = 20.0;
  static const _cerrarDificil = 12.0;
  static const _avanzarDificil = 8.0;
  static const _jugarDificil = 25.0;

  /// El difícil: el puntaje de [opcion] más lo que espera sacar en la ronda siguiente (el
  /// promedio, sobre las 21 tiradas, de su mejor jugada; quedarse sin jugada cuesta).
  double _conMirada(VistaDeSala sala, TableroDelBot antes, (int, int, String) opcion) {
    final (_, valor, casilla) = opcion;
    final despues = antes.copia()..poner(casilla, valor);
    var siguiente = 0.0;
    for (var a = 1; a <= 6; a++) {
      for (var b = a; b <= 6; b++) {
        var mejor = -_sinJugada;
        for (final (ancla, otro) in a == b ? [(a, b)] : [(a, b), (b, a)]) {
          for (final legal in despues.casillasLegales(ancla, otro)) {
            final puntaje = _puntaje(sala, despues, (ancla, otro, legal));
            if (puntaje > mejor) mejor = puntaje;
          }
        }
        siguiente += (a == b ? 1 : 2) / 36 * mejor;
      }
    }
    return _puntaje(sala, antes, opcion) + _mirada * siguiente;
  }

  /// Lo que vale anotar [opcion] ahora. El normal: cerrar una zona que todavía paga, avanzar
  /// la que menos le falta, no dejar casillas muertas y conservar jugadas. El difícil, lo
  /// mismo pesando cada zona por los puntos que espera sacar de ella (el puesto que sigue,
  /// menos los que van adelante), y la chance de cerrar la próxima las que están por llenarse.
  double _puntaje(VistaDeSala sala, TableroDelBot antes, (int, int, String) opcion) {
    final (_, valor, casilla) = opcion;
    final despues = antes.copia()..poner(casilla, valor);
    final zona = despues.zonaDe(casilla);
    final enSala = _zonaEnSala(sala, zona);
    final dificil = dificultad == Dificultad.dificil;

    // Lo que daría esta zona si la lleno (difícil: según el puesto que espero sacar).
    final paga = enSala != null && !enSala.agotada;
    final valorDeLaZona = !paga
        ? 0.0
        : dificil
            ? _puntosEsperados(sala, despues, zona, enSala).toDouble()
            : 6.0;

    var puntaje = 0.0;
    final perdidaAntes = antes.muertasEn(zona) > 0;
    final perdidaDespues = despues.muertasEn(zona) > 0;
    if (despues.faltanEn(zona) == 0 && paga) {
      // La cierro ahora: el puesto que sigue es mío.
      puntaje += dificil ? _cerrarDificil * enSala.puntosSiguiente : 100;
    } else if (paga && !perdidaDespues) {
      final avance = 1 - despues.faltanEn(zona) / despues.tamanoDe(zona);
      puntaje += dificil ? _avanzarDificil * valorDeLaZona * avance * avance : 10 * avance;
    }
    // Dejar casillas donde ya no cabe nada traba el tablero; perder una zona que paga, más.
    final nuevasMuertas = despues.muertasEn(zona) - antes.muertasEn(zona);
    puntaje -= (dificil ? 35 : 25) * nuevasMuertas;
    if (dificil && !perdidaAntes && perdidaDespues) puntaje -= 6 * valorDeLaZona;

    // Conservar jugadas para la ronda siguiente.
    puntaje += (dificil ? _jugarDificil : 20) * despues.probabilidadDeJugar();

    if (dificil) {
      // Las zonas a las que les falta una sola casilla: la chance de cerrarlas la próxima.
      for (var z = 0; z < despues.cantidadDeZonas; z++) {
        final ultima = despues.ultimaQueFaltaEn(z);
        final laZona = _zonaEnSala(sala, z);
        if (ultima == null || laZona == null || laZona.agotada) continue;
        puntaje += 8 *
            _puntosEsperados(sala, despues, z, laZona) *
            despues.probabilidadDeLlenar(ultima) /
            6;
      }
    }
    return puntaje;
  }

  /// Los puntos que espera sacar de la zona [zona] si la llena: el puesto que sigue, menos
  /// los que van adelante (los demás a los que les faltan menos casillas, por sus tableros
  /// chicos, que no dicen números).
  int _puntosEsperados(VistaDeSala sala, TableroDelBot mio, int zona, ZonaEnSala enSala) {
    final casillas = mio.casillasDeLaZona(zona).toSet();
    final meFaltan = mio.faltanEn(zona);
    final yaLaLlenaron = {for (final p in enSala.puestos) p.usuario};
    var adelante = 0;
    for (final otro in sala.jugadores) {
      if (otro.usuario == sala.yo.usuario || !otro.activo || yaLaLlenaron.contains(otro.usuario)) {
        continue;
      }
      final leFaltan = casillas.length - otro.ocupadas.where(casillas.contains).length;
      if (leFaltan < meFaltan) adelante++;
    }
    final puesto = enSala.puestos.length + 1 + adelante;
    final pagos = enSala.puntosPorPuesto;
    return puesto <= pagos.length ? pagos[puesto - 1] : 0;
  }

  static ZonaEnSala? _zonaEnSala(VistaDeSala sala, int zona) {
    for (final enSala in sala.zonas) {
      if (enSala.id == zona + 1) return enSala;
    }
    return null;
  }

  static Mapa _mapaDe(VistaDeSala sala) => mapas.firstWhere((m) => m.nivel == sala.nivel);
}

/// Los nombres de los bots: de una lista fija y amable, nunca el del jugador.
List<String> nombresDeBots(String jugador, int cuantos) {
  const nombres = ['Tito', 'Lola', 'Paco', 'Nina', 'Rita', 'Memo', 'Lupe'];
  return [
    for (final nombre in nombres)
      if (nombre.toLowerCase() != jugador.trim().toLowerCase()) nombre,
  ].take(cuantos).toList();
}
