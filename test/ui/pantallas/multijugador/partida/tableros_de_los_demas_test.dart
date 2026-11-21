import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/ui/pantallas/multijugador/tablero_chico.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/tablero_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../multijugador/ayudantes_salas.dart';
import '../../../animacion/ayudantes_animacion.dart';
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

  VistaDeSala conPuntos(int version, Map<String, int> puntos) => vistaDePrueba(
        version: version,
        estado: 'jugando',
        ronda: version,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: [
          jugadorJson('ana', anfitrion: true),
          for (final MapEntry(:key, :value) in puntos.entries) jugadorJson(key, puntos: value),
        ],
      );

  double xDe(WidgetTester tester, String usuario) =>
      tester.getTopLeft(find.byKey(ValueKey('tablero-de-$usuario'))).dx;

  testWidgets('Van ordenados por puntos, de izquierda a derecha, sin mí; cuando cambian los '
      'puntos, se reordenan deslizándose', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, conPuntos(4, {'beto': 2, 'carla': 9, 'dani': 5}));

    expect(find.byKey(const ValueKey('tablero-de-ana')), findsNothing);
    expect(xDe(tester, 'carla'), lessThan(xDe(tester, 'dani')));
    expect(xDe(tester, 'dani'), lessThan(xDe(tester, 'beto')));
    final primerLugar = xDe(tester, 'carla');
    final ultimoLugar = xDe(tester, 'beto');

    // beto pasa adelante: se desliza, no salta.
    salas.vista = conPuntos(5, {'beto': 12, 'carla': 9, 'dani': 5});
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final enCamino = xDe(tester, 'beto');
    expect(enCamino, lessThan(ultimoLugar));
    expect(enCamino, greaterThan(primerLugar), reason: 'a mitad de camino');

    await tester.pumpAndSettle();
    expect(xDe(tester, 'beto'), primerLugar);
    expect(xDe(tester, 'carla'), lessThan(xDe(tester, 'dani')));
  });

  testWidgets('Con "Quitar animaciones", cambian de lugar sin deslizarse', (tester) async {
    conMovimientoReducido(tester);
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    await crearSala(tester, salas, conPuntos(4, {'beto': 2, 'carla': 9}));
    final primerLugar = xDe(tester, 'carla');

    salas.vista = conPuntos(5, {'beto': 12, 'carla': 9});
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(xDe(tester, 'beto'), primerLugar);
  });

  testWidgets('Las casillas ocupadas llevan un punto, y las vacías no', (tester) async {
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
          jugadorJson('beto', ocupadas: [..._iniciales.keys, 'D1']),
        ],
      ),
    );

    var puntos = 0;
    expect(
      tester.renderObject(
        find.descendant(
          of: find.byKey(const ValueKey('tablero-chico-beto')),
          matching: find.byType(CustomPaint),
        ),
      ),
      paints
        ..everything((metodo, _) {
          if (metodo == #drawCircle) puntos++;
          return true;
        }),
    );
    expect(puntos, 7, reason: 'uno por cada casilla ocupada');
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

  testWidgets('Con un servidor que no manda los números, el detalle dibuja su tablero chico '
      'en grande y lo dice', (tester) async {
    final salas = SalasFalsas();
    await abrirMultijugador(tester, salas);
    final beto = jugadorJson('beto', ocupadas: [..._iniciales.keys, 'D1'])..remove('numeros');
    await crearSala(
      tester,
      salas,
      vistaDePrueba(
        estado: 'jugando',
        ronda: 2,
        dados: const [1, 3],
        tablero: _iniciales,
        jugadores: [jugadorJson('ana', anfitrion: true), beto],
      ),
    );

    await tocar(tester, find.byKey(const ValueKey('tablero-de-beto')));

    expect(find.descendant(of: _detalle, matching: find.byKey(const ValueKey('sin-numeros'))), findsOneWidget);
    final grande = tester.widget<TableroChico>(
      find.descendant(of: _detalle, matching: find.byType(TableroChico)),
    );
    expect(grande.ocupadas, {..._iniciales.keys, 'D1'});
    expect(find.descendant(of: _detalle, matching: find.byType(CeldaWidget)), findsNothing);
  });

  testWidgets('Si ese jugador ya no está en la sala, el detalle se cierra solo', (tester) async {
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
        jugadores: [jugadorJson('ana', anfitrion: true), jugadorJson('beto'), jugadorJson('carla')],
      ),
    );
    await tocar(tester, find.byKey(const ValueKey('tablero-de-carla')));
    expect(_detalle, findsOneWidget);

    salas.vista = vistaDePrueba(
      version: 9,
      estado: 'jugando',
      ronda: 3,
      dados: const [2, 5],
      tablero: _iniciales,
      jugadores: [jugadorJson('ana', anfitrion: true), jugadorJson('beto')],
    );
    await pasarSegundos(tester, 1);

    expect(_detalle, findsNothing);
    expect(find.byType(TableroWidget), findsOneWidget, reason: 'la partida sigue, sin nada encima');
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
