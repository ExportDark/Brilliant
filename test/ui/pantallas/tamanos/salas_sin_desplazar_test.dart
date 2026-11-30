import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/ui/widgets/tablero_widget.dart';

import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

final _nombres = ['ana', 'beto_con_un_nombre_muy_largo', 'carla.perez-2', 'dario', 'elena', 'fernando_el_ultimo'];

List<Map<String, dynamic>> _jugadores({int cuantos = 6, bool listos = false, int puntos = 0}) => [
  for (final (i, n) in _nombres.take(cuantos).indexed)
    jugadorJson(n, anfitrion: i == 0, listo: listos && i > 0, puntos: puntos),
];

Future<SalasFalsas> _entrar(WidgetTester tester, Size tamano, vista) async {
  final salas = SalasFalsas();
  await abrirMultijugador(tester, salas, tamano: tamano, conZonaSegura: true);
  await crearSala(tester, salas, vista);
  return salas;
}

// A 360×800 todo cabe sin desplazar. A 360×640 (con las dos barras del sistema) las salas llevan más
// de lo que entra y se deslizan por dentro de la hoja, con lo importante (los botones, los dados, mi
// tablero) siempre a la vista.
void main() {
  setUpAll(cargarLasFuentes);

  for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
    group('Sin desplazar nada, en $nombre (${tamano.width.toInt()}×${tamano.height.toInt()})', () {
      testWidgets('el lobby del anfitrión con 6 jugadores: Empezar y Cerrar siempre a la vista', (tester) async {
        await _entrar(tester, tamano, vistaDePrueba(jugadores: _jugadores()));

        expect(tester.takeException(), isNull);
        if (tamano.height >= 800) expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['codigo-de-sala', 'boton-invitar-amigos', 'mapa-1', 'mapa-4', 'boton-empezar', 'boton-salir']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });

      testWidgets('el lobby de un invitado', (tester) async {
        await _entrar(
          tester,
          tamano,
          vistaDePrueba(
            anfitrion: 'beto',
            jugadores: [jugadorJson('beto', anfitrion: true), jugadorJson('ana')],
            yo: 'ana',
          ),
        );

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['mapa-elegido', 'esperando-al-anfitrion', 'boton-salir']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });

      testWidgets('repartir mis números: el tablero, los números y "Inicio" a la vista', (tester) async {
        await _entrar(tester, tamano, vistaDePrueba(estado: 'preparando', segundosRestantes: 60));

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        expect(seVeEntero(tester, find.byType(TableroWidget)), isTrue);
        for (final v in [1, 6]) {
          expect(seVeEntero(tester, find.byKey(ValueKey('numero-$v'))), isTrue, reason: 'numero-$v');
        }
        expect(seVeEntero(tester, find.widgetWithText(FilledButton, 'Inicio')), isTrue);
      });

      testWidgets('esperar a los demás, con 6 jugadores', (tester) async {
        await _entrar(
          tester,
          tamano,
          vistaDePrueba(estado: 'preparando', preparado: true, segundosRestantes: 41, jugadores: _jugadores(listos: true)),
        );

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
      });

      testWidgets('la partida con 5 tableros de los demás: mi tablero y los dados a la vista, y "Rendirme" arriba',
          (tester) async {
        await _entrar(
          tester,
          tamano,
          vistaDePrueba(
            estado: 'jugando',
            ronda: 7,
            dados: const [1, 3],
            segundosRestantes: 40,
            tablero: const {'E1': 1, 'A3': 3, 'D1': 3},
            jugadores: _jugadores(listos: true, puntos: 6),
          ),
        );

        expect(tester.takeException(), isNull);
        if (tamano.height >= 800) expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['dado-0', 'dado-1', 'boton-rendirse', 'indicacion']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
        expect(seVeEntero(tester, find.byType(TableroWidget).last), isTrue, reason: 'mi tablero');
        expect(find.byKey(const ValueKey('tablero-de-fernando_el_ultimo')), findsOneWidget);
      });
    });
  }

  group('Rendirme, en la barra de arriba', () {
    testWidgets('está arriba, tiene su texto de ayuda, y pregunta antes de rendirse', (tester) async {
      final salas = await _entrar(tester, const Size(360, 800), partidaEnJuego());

      expect(find.byKey(const ValueKey('boton-rendirse')), findsOneWidget);
      expect(find.byTooltip('Rendirme'), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('boton-rendirse'))).dy, lessThan(100), reason: 'en la barra');

      await tocar(tester, find.byKey(const ValueKey('boton-rendirse')));
      expect(find.text('¿Rendirte?'), findsOneWidget);
      expect(salas.llamadas.where((l) => l.startsWith('rendirse')), isEmpty);

      await tocar(tester, find.byKey(const ValueKey('confirmar-rendirse')));
      expect(salas.llamadas, contains('rendirse'));
    });

    testWidgets('en el lobby y en el reparto no está', (tester) async {
      await _entrar(tester, const Size(360, 800), vistaDePrueba());

      expect(find.byKey(const ValueKey('boton-rendirse')), findsNothing);
    });
  });

  group('El tablero se achica para caber en el alto que le toca', () {
    // Cada prueba abre la app una vez: la del alto chico anota lo que midió, y la del alto grande lo compara.
    double? alturaConPocoAlto;

    testWidgets('con poco alto, el tablero mide menos que el ancho (sus fichas se achican)', (tester) async {
      final salas = SalasFalsas();
      await abrirMultijugador(tester, salas, tamano: const Size(360, 560), conZonaSegura: true);
      await crearSala(tester, salas, partidaEnJuego());

      alturaConPocoAlto = tester.getSize(find.byType(TableroWidget).last).height;

      expect(tester.takeException(), isNull);
      expect(alturaConPocoAlto, lessThan(300));
    });

    testWidgets('con mucho alto, el tablero es más alto: solo lo frena el ancho', (tester) async {
      final salas = SalasFalsas();
      await abrirMultijugador(tester, salas, tamano: const Size(360, 1000), conZonaSegura: true);
      await crearSala(tester, salas, partidaEnJuego());

      final grande = tester.getSize(find.byType(TableroWidget).last).height;

      expect(grande, greaterThan(alturaConPocoAlto ?? 0));
    });
  });
}
