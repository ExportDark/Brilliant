import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

const _iniciales = {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2};

final _jugadores = [jugadorJson('ana', anfitrion: true, puntos: 7), jugadorJson('beto', puntos: 5)];

List<Map<String, dynamic>> _zonas({bool conLaGris = false}) => [
      zonaJson(
        id: 4,
        tipo: 'azul',
        color: 'azul',
        casillas: ['C1', 'C2', 'D2', 'D3'],
        puestos: [
          {'usuario': 'beto', 'puesto': 1, 'ronda': 3},
          {'usuario': 'ana', 'puesto': 2, 'ronda': 5},
        ],
        puntosPorPuesto: [7, 5, 3],
      ),
      zonaJson(
        id: 10,
        tipo: 'gris',
        color: 'gris',
        casillas: ['D1', 'D7'],
        puestos: [
          if (conLaGris) {'usuario': 'beto', 'puesto': 1, 'ronda': 6},
        ],
        puntosPorPuesto: [5, 3, 2],
      ),
    ];

/// Los textos de "Lo que pasó", de arriba abajo.
List<String> _loQuePaso(WidgetTester tester) => [
      for (final fila in tester.widgetList<Padding>(
        find.descendant(
          of: find.byKey(const ValueKey('lo-que-paso')),
          matching: find.byWidgetPredicate(
            (w) => w is Padding && w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('paso-'),
          ),
        ),
      ))
        tester
            .widgetList<Text>(find.descendant(of: find.byWidget(fila), matching: find.byType(Text)))
            .map((t) => t.data)
            .join(' · '),
    ];

void main() {
  testWidgets('"Cómo va", junto a "Reglas", abre el marcador, lo que pasó y las zonas', (
    tester,
  ) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 6,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: _jugadores,
        zonas: _zonas(),
      ),
    );
    final como = tester.getCenter(find.byKey(const ValueKey('boton-como-va')));
    final reglas = tester.getCenter(find.byKey(const ValueKey('boton-reglas')));
    expect((como.dy - reglas.dy).abs(), lessThan(1), reason: 'van juntos en la barra');
    expect(
      tester.widget<IconButton>(find.byKey(const ValueKey('boton-como-va'))).tooltip,
      'Cómo va la partida',
    );

    await abrirComoVa(tester);

    expect(enLaHoja(find.text('Cómo va')), findsOneWidget);
    expect(enLaHoja(find.byKey(const ValueKey('marcador'))), findsOneWidget);
    expect(enLaHoja(find.byKey(const ValueKey('zona-4'))), findsOneWidget);
    // De la más nueva a la más vieja, con su ronda; lo mío dice "Llenaste".
    expect(_loQuePaso(tester), [
      'Ronda 5 · Llenaste una zona azul: 2.º, +5',
      'Ronda 3 · beto llenó una zona azul: 1.º, +7',
    ]);
  });

  testWidgets('Abierta, se pone al día sola', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 6,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: _jugadores,
        zonas: _zonas(),
      ),
    );
    await abrirComoVa(tester);

    salas.vista = vistaDePrueba(
      version: 9,
      estado: 'jugando',
      ronda: 7,
      dados: const [2, 5],
      tablero: _iniciales,
      jugadores: [jugadorJson('ana', anfitrion: true, puntos: 7), jugadorJson('beto', puntos: 10)],
      zonas: _zonas(conLaGris: true),
    );
    await pasarSegundos(tester, 3);

    expect(_loQuePaso(tester).first, 'Ronda 6 · beto llenó una zona gris: 1.º, +5');
    expect(enLaHoja(find.text('10 pts')), findsOneWidget);
  });

  testWidgets('Sin zonas llenas, lo dice', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, partidaEnJuego());
    await abrirComoVa(tester);

    expect(enLaHoja(find.text('Todavía nadie llenó una zona.')), findsOneWidget);
  });

  testWidgets('La barra dice el nombre del mapa en la partida; en el lobby, "Multijugador"', (
    tester,
  ) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, vistaDePrueba(nivel: 3));
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Multijugador')), findsOneWidget);

    salas.vista = vistaDePrueba(
      version: 9,
      estado: 'jugando',
      nivel: 3,
      ronda: 1,
      dados: const [1, 3],
      tablero: const {},
    );
    await pasarSegundos(tester, 1);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Nivel 3')), findsOneWidget);
  });

  testWidgets('Si el anfitrión cierra el lobby, no hay "Cómo va": no hubo partida', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, vistaDePrueba(yo: 'beto', anfitrion: 'ana'));

    salas.vista = vistaDePrueba(
      version: 9,
      yo: 'beto',
      anfitrion: 'ana',
      estado: 'terminada',
      resultado: {'motivo': 'sala_cerrada', 'ganadores': [], 'ranking': []},
    );
    await pasarSegundos(tester, 1);

    expect(find.text('El anfitrión cerró la sala.'), findsOneWidget);
    expect(find.byKey(const ValueKey('boton-como-va')), findsNothing);
  });

  group('"Cómo va" se abre sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final salas = SalasFalsas();
        await abrirMultijugador(tester, salas, tamano: tamano);
        await crearSala(
          tester,
          salas,
          vistaDePrueba(
            estado: 'jugando',
            ronda: 6,
            dados: const [1, 3],
            tablero: _iniciales,
            jugadores: [
              jugadorJson('ana', anfitrion: true, puntos: 7),
              for (final n in ['un_nombre_largo1', 'beto', 'carla', 'dani', 'elena'])
                jugadorJson(n, puntos: 5),
            ],
            zonas: _zonas(conLaGris: true),
          ),
        );
        await abrirComoVa(tester);
        expect(tester.takeException(), isNull);
        expect(hojaComoVa, findsOneWidget);
      });
    }
  });
}
