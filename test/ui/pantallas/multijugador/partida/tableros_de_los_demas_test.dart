import 'package:brilliant/ui/pantallas/multijugador/tablero_chico.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/tablero_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

const _iniciales = {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2};

final _detalle = find.byKey(const ValueKey('detalle-del-tablero'));

/// Lo que se ve escrito en la casilla [notacion] del detalle, o `null` si está vacía.
int? _numeroEnElDetalle(WidgetTester tester, String notacion) => tester
    .widget<CeldaWidget>(
      find.descendant(
        of: _detalle,
        matching: find.byWidgetPredicate(
          (w) => w is CeldaWidget && w.celda.posicion.notacion == notacion,
        ),
      ),
    )
    .celda
    .valor;

void main() {
  testWidgets('De arriba abajo: los tableros de los demás, mi tablero y, abajo, los dados', (
    tester,
  ) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, partidaEnJuego());

    final demas = tester.getRect(find.byKey(const ValueKey('tableros-de-los-demas')));
    final mio = tester.getRect(find.byType(TableroWidget));
    final dado = tester.getRect(dadoEn(0));
    expect(demas.bottom, lessThan(mio.top));
    expect(dado.top, greaterThan(mio.bottom));
    // El marcador y las zonas ya no van abajo: están en "Cómo va".
    expect(find.byKey(const ValueKey('marcador')), findsNothing);
    expect(find.byKey(const ValueKey('zona-10')), findsNothing);
  });

  testWidgets('Van en el orden de la sala, sin mí, aunque cambien los puntos', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 4,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: [
          jugadorJson('ana', anfitrion: true),
          jugadorJson('beto', puntos: 2),
          jugadorJson('carla', puntos: 9),
          jugadorJson('dani', puntos: 5),
        ],
      ),
    );

    double xDe(String usuario) =>
        tester.getTopLeft(find.byKey(ValueKey('tablero-de-$usuario'))).dx;
    expect(find.byKey(const ValueKey('tablero-de-ana')), findsNothing);
    expect(xDe('beto'), lessThan(xDe('carla')));
    expect(xDe('carla'), lessThan(xDe('dani')));
  });

  testWidgets('Un bot lleva su robot, y el de quien se fue va apagado', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 2,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: [
          jugadorJson('ana', anfitrion: true),
          {...jugadorJson('Tito'), 'bot': true},
          jugadorJson('beto', estado: 'se_rindio'),
        ],
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('tablero-de-Tito')),
        matching: find.byKey(const ValueKey('bot-Tito')),
      ),
      findsOneWidget,
    );
    expect(tester.widget<TableroChico>(find.byKey(const ValueKey('tablero-chico-beto'))).apagado, isTrue);
    expect(find.byKey(const ValueKey('fuera-beto')), findsOneWidget);
  });

  testWidgets('Tocar el tablero de otro lo abre en grande, encima, con sus números; el de la '
      'ronda en curso aparece cuando la ronda termina, sin cerrarlo', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 3,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: [
          jugadorJson('ana', anfitrion: true),
          // beto ya anotó un 3 en D1 en la ronda 2; en la 3 todavía no se ve lo suyo.
          jugadorJson(
            'beto',
            puntos: 4,
            ocupadas: [..._iniciales.keys, 'D1'],
            numeros: {..._iniciales, 'D1': 3},
            ultima: 'D1',
          ),
        ],
      ),
    );

    await tocar(tester, find.byKey(const ValueKey('tablero-de-beto')));

    expect(_detalle, findsOneWidget);
    expect(find.descendant(of: _detalle, matching: find.text('beto')), findsOneWidget);
    expect(find.descendant(of: _detalle, matching: find.text('4 pts')), findsOneWidget);
    expect(_numeroEnElDetalle(tester, 'D1'), 3);
    expect(_numeroEnElDetalle(tester, 'E1'), 1);
    expect(_numeroEnElDetalle(tester, 'D7'), isNull);
    // La de la última ronda, resaltada.
    expect(
      tester
          .widgetList<CeldaWidget>(find.descendant(of: _detalle, matching: find.byType(CeldaWidget)))
          .where((c) => c.numeroResaltado)
          .map((c) => c.celda.posicion.notacion),
      ['D1'],
    );

    // Termina la ronda 3: beto anotó un 5 en D7.
    salas.vista = vistaDePrueba(
      version: 9,
      estado: 'jugando',
      ronda: 4,
      dados: const [2, 5],
      tablero: _iniciales,
      jugadores: [
        jugadorJson('ana', anfitrion: true),
        jugadorJson(
          'beto',
          puntos: 4,
          ocupadas: [..._iniciales.keys, 'D1', 'D7'],
          numeros: {..._iniciales, 'D1': 3, 'D7': 5},
          ultima: 'D7',
        ),
      ],
    );
    await pasarSegundos(tester, 1);
    expect(_numeroEnElDetalle(tester, 'D7'), 5);

    await tocar(tester, find.byKey(const ValueKey('cerrar-detalle')));
    expect(_detalle, findsNothing);
  });

  testWidgets('En el resultado, el tablero chico de cada fila también se abre en grande', (
    tester,
  ) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'terminada',
        tablero: _iniciales,
        jugadores: [
          jugadorJson('ana', anfitrion: true),
          jugadorJson('beto', ocupadas: [..._iniciales.keys], numeros: _iniciales),
        ],
        resultado: {
          'motivo': 'tablero_lleno',
          'ganadores': ['ana'],
          'ranking': [
            {'usuario': 'ana', 'estado': 'activo', 'puntos': 7, 'primeros': 1},
            {'usuario': 'beto', 'estado': 'activo', 'puntos': 3, 'primeros': 0},
          ],
        },
      ),
    );

    await tocar(tester, find.byKey(const ValueKey('ver-tablero-beto')));

    expect(_detalle, findsOneWidget);
    expect(_numeroEnElDetalle(tester, 'B6'), 6);
  });

  group('Cinco tableros caben en una fila y el detalle se abre sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final salas = SalasFalsas();
        await abrirMultijugador(tester, salas, tamano: tamano);
        await crearSala(
          tester,
          salas,
          vistaDePrueba(
            estado: 'jugando',
            ronda: 2,
            dados: const [1, 3],
            segundosRestantes: 60,
            tablero: _iniciales,
            jugadores: [
              jugadorJson('ana', anfitrion: true),
              for (final nombre in ['anfitrion_largo', 'beto', 'carla', 'dani', 'elena'])
                jugadorJson(nombre, puntos: 12, ocupadas: [..._iniciales.keys], numeros: _iniciales),
            ],
          ),
        );
        expect(tester.takeException(), isNull);
        for (final nombre in ['anfitrion_largo', 'beto', 'carla', 'dani', 'elena']) {
          expect(cabeALoAncho(tester, find.byKey(ValueKey('tablero-de-$nombre'))), isTrue, reason: nombre);
        }
        final arriba = {
          for (final nombre in ['anfitrion_largo', 'elena'])
            tester.getTopLeft(find.byKey(ValueKey('tablero-de-$nombre'))).dy,
        };
        expect(arriba, hasLength(1), reason: 'en una sola fila');

        await tocar(tester, find.byKey(const ValueKey('tablero-de-anfitrion_largo')));
        expect(tester.takeException(), isNull);
        expect(_detalle, findsOneWidget);
      });
    }
  });
}
