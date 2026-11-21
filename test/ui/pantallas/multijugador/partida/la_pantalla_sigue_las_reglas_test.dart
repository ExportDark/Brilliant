import 'package:brilliant/juego/validacion_jugada.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:brilliant/modelo/tablero.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

/// Las casillas donde las reglas de la app dejan anotar [valor] con [ancla] de ancla.
Set<String> _legales(Mapa mapa, Map<String, int> numeros, int ancla, int valor) {
  final tablero = Tablero.desdeMapa(mapa).conValores({
    for (final MapEntry(:key, :value) in numeros.entries) Posicion.desdeNotacion(key): value,
  });
  return {for (final p in jugadasLegales(tablero, ancla: ancla, valor: valor)) p.notacion};
}

Set<String> _encendidas(WidgetTester tester) =>
    celdasDibujadasDonde(tester, (celda) => celda.iluminacion == Iluminacion.posible);

/// Abre una ronda del mapa de [nivel] con [numeros] y los dados [a] y [b].
Future<SalasFalsas> _abrirRonda(
  WidgetTester tester, {
  int nivel = 1,
  Map<String, int>? numeros,
  int a = 4,
  int b = 3,
}) async {
  final mapa = mapas.firstWhere((m) => m.nivel == nivel);
  final salas = SalasFalsas();
  await abrirMultijugador(tester, salas);
  await crearSala(
    tester,
    salas,
    rondaConLasReglas(nivel: nivel, tablero: numeros ?? inicialesDePrueba(mapa), a: a, b: b),
  );
  return salas;
}

/// Unos dados distintos con los que los dos números tienen dónde anotar (si uno no
/// tuviera, la pantalla elegiría sola el otro).
(int, int) _dadosConDosJugadas(Mapa mapa, Map<String, int> numeros) {
  for (var a = 1; a <= 6; a++) {
    for (var b = a + 1; b <= 6; b++) {
      if (_legales(mapa, numeros, a, b).isNotEmpty && _legales(mapa, numeros, b, a).isNotEmpty) {
        return (a, b);
      }
    }
  }
  fail('${mapa.nombre}: ninguna tirada deja jugar con los dos dados');
}

void main() {
  for (final mapa in mapas) {
    testWidgets('${mapa.nombre}: con cada dado de ancla se encienden exactamente las casillas '
        'donde se puede anotar, y solo se resalta el número del ancla', (tester) async {
      final numeros = inicialesDePrueba(mapa);
      final (a, b) = _dadosConDosJugadas(mapa, numeros);
      await _abrirRonda(tester, nivel: mapa.nivel, a: a, b: b);

      await tocar(tester, dadoEn(0));
      expect(_encendidas(tester), _legales(mapa, numeros, a, b));
      expect(
        celdasDibujadasDonde(tester, (celda) => celda.numeroResaltado),
        {for (final MapEntry(:key, :value) in numeros.entries) if (value == a) key},
      );

      await tocar(tester, dadoEn(1));
      expect(_encendidas(tester), _legales(mapa, numeros, b, a));
    });
  }

  testWidgets('Al cambiar de dado ancla, la explicación anterior desaparece', (tester) async {
    await _abrirRonda(tester);
    await tocar(tester, dadoEn(0));
    await tocar(tester, casillaTocable('G7'));
    expect(explicacion, findsOneWidget);

    await tocar(tester, dadoEn(1));

    expect(explicacion, findsNothing);
  });

  testWidgets('Una casilla ocupada no responde: no explica ni manda nada', (tester) async {
    final salas = await _abrirRonda(tester);
    await tocar(tester, dadoEn(0));

    // C1 ya tiene el 4.
    expect(casillaTocable('C1'), findsNothing);
    await tocar(tester, dibujoDe('C1'));

    expect(explicacion, findsNothing);
    expect(salas.llamadas.where((l) => l.startsWith('jugar')), isEmpty);
  });

  testWidgets('Un número fuera del rango de una zona naranja explica el rango', (tester) async {
    // En el Nivel 4, con el reparto de prueba, se busca una tirada en la que una casilla
    // naranja pegada al número del ancla no acepte el otro número.
    final numeros = inicialesDePrueba(nivel4);
    final tablero = Tablero.desdeMapa(nivel4).conValores({
      for (final MapEntry(:key, :value) in numeros.entries) Posicion.desdeNotacion(key): value,
    });
    for (var ancla = 1; ancla <= 6; ancla++) {
      for (var valor = 1; valor <= 6; valor++) {
        if (ancla == valor || _legales(nivel4, numeros, ancla, valor).isEmpty) continue;
        for (final celda in tablero.celdas) {
          final resultado = evaluarJugada(tablero, celda.posicion, ancla: ancla, valor: valor);
          if (resultado is! ReglaRota || resultado.region.tipo.color.name != 'naranja') continue;

          final salas = await _abrirRonda(tester, nivel: 4, a: ancla, b: valor);
          await tocar(tester, dadoEn(0));
          await tocar(tester, casillaTocable(celda.posicion.notacion));

          expect(find.textContaining('Zona naranja — Solo del '), findsOneWidget);
          expect(salas.llamadas.where((l) => l.startsWith('jugar')), isEmpty);
          return;
        }
      }
    }
    fail('No hay ninguna tirada donde la zona naranja rechace el número');
  });

  testWidgets('Si la zona que rechaza el número está vacía, no dice "Ya tiene"', (tester) async {
    // Un tablero armado a mano: el Nivel 4 con solo un 4 en C2. C1, justo arriba, es de
    // la fila naranja "4-6", que sigue vacía. En una partida no pasa (E1 es inicial),
    // pero el mensaje no debe quedar con un "Ya tiene:" sin nada.
    await _abrirRonda(tester, nivel: 4, numeros: {'C2': 4}, a: 4, b: 2);
    await tocar(tester, dadoEn(0));

    await tocar(tester, casillaTocable('C1'));

    expect(find.textContaining('Zona naranja — Solo del 4 al 6.'), findsOneWidget);
    expect(find.textContaining('Ya tiene'), findsNothing);
  });

  testWidgets('Al anotar, se apaga toda la luz de la ronda', (tester) async {
    final salas = await _abrirRonda(tester);
    await tocar(tester, dadoEn(0));
    expect(_encendidas(tester), isNotEmpty);

    salas.vista = vistaDePrueba(
      version: 6,
      estado: 'jugando',
      nivel: 1,
      ronda: 1,
      dados: const [4, 3],
      segundosRestantes: 59,
      accion: 'coloco',
      tablero: {...inicialesDePrueba(nivel1), 'B1': 3},
    );
    await tocar(tester, casillaTocable('B1'));

    expect(salas.llamadas, contains('jugar 1 4 B1'));
    expect(_encendidas(tester), isEmpty);
    expect(celdasDibujadasDonde(tester, (celda) => celda.numeroResaltado), isEmpty);
  });
}
