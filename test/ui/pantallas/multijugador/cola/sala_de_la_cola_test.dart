import 'package:brilliant/multijugador/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../../multijugador/ayudantes_cola.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

final _botonRendirse = find.byKey(const ValueKey('boton-rendirse'));

VistaDeSala _preparando() => vistaDePrueba(
  estado: 'preparando',
  preparado: true,
  segundosRestantes: 40,
  jugadores: [jugadorJson('ana', anfitrion: true, listo: true), jugadorJson('beto')],
);

Future<SalasFalsas> _salaDeLaCola(WidgetTester tester, VistaDeSala vista) async {
  final salas = SalasFalsas();
  final cola = ColaFalsa();
  await abrirApp(tester, salas: salas, clasificacion: ClasificacionFalsa(), cola: cola);
  await jugarUnaPartidaDeLaCola(tester, cola: cola, salas: salas, vista: vista);
  return salas;
}

Future<SalasFalsas> _salaConCodigo(WidgetTester tester, VistaDeSala vista) async {
  final salas = SalasFalsas();
  await abrirApp(tester, salas: salas, clasificacion: ClasificacionFalsa(), cola: ColaFalsa());
  await crearSala(tester, salas, vista);
  return salas;
}

void main() {
  group('En la sala que armó la cola nadie es el anfitrión', () {
    testWidgets('la lista de la preparación no marca a nadie', (tester) async {
      await _salaDeLaCola(tester, _preparando());

      expect(find.byKey(const ValueKey('esperando-la-preparacion')), findsOneWidget);
      expect(find.textContaining('anfitrión'), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
    });

    testWidgets('en una sala con código, sí', (tester) async {
      await _salaConCodigo(tester, _preparando());

      expect(find.textContaining('anfitrión'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });
  });

  group('Rendirse avisa lo que cuesta', () {
    testWidgets('en una partida de la cola, que se pierden LP como último', (tester) async {
      await _salaDeLaCola(tester, partidaEnJuego());

      await tocar(tester, _botonRendirse);

      expect(find.text('Quedarás fuera de la partida y perderás LP como último.'), findsOneWidget);
    });

    testWidgets('en una sala con código, solo que quedas fuera', (tester) async {
      await _salaConCodigo(tester, partidaEnJuego());

      await tocar(tester, _botonRendirse);

      expect(find.text('Quedarás fuera de la partida.'), findsOneWidget);
      expect(find.textContaining('LP'), findsNothing);
    });
  });
}
