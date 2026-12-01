import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

const _tamano = Size(360, 800);

String _usuario(int i) => 'j${i.toString().padLeft(3, '0')}';

/// [cuantos] jugadores clasificados, del puesto 1 al [cuantos]; el del puesto [yo] es "ana".
List<Map<String, dynamic>> _filas(int cuantos, {int? yo}) => [
  for (var i = 1; i <= cuantos; i++)
    filaJson(
      i,
      i == yo ? 'ana' : _usuario(i),
      rangoJson('oro', 3, i % 100),
      partidas: 10 + i,
      victorias: 5,
    ),
];

Future<ClasificacionFalsa> _abrir(
  WidgetTester tester, {
  List<Map<String, dynamic>> filas = const [],
  Map<String, dynamic>? yo,
  List<Map<String, dynamic>> clasificandose = const [],
  int enClasificacion = 0,
  int? temporada,
  String? termina,
  Size tamano = _tamano,
}) async {
  final falsa = ClasificacionFalsa()
    ..tablaDeLaClasificacion = TablaDeClasificacion.desdeJson(
      tablaJson(
        filas,
        enClasificacion: enClasificacion,
        clasificandose: clasificandose,
        temporada: temporada,
        termina: termina,
        yo: yo,
      ),
    );
  await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, tamano: tamano, conZonaSegura: true);
  await tocar(tester, pestana('clasificacion'));
  return falsa;
}

/// Los números de las filas (de _usuario) que se ven ahora.
List<int> _visibles(WidgetTester tester, int hasta) => [
  for (var i = 1; i <= hasta; i++)
    if (find.byKey(ValueKey('jugador-${_usuario(i)}')).evaluate().isNotEmpty) i,
];

String _pagina(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('clasificacion-pagina'))).data!;

Iterable<String> _pedidosDeTabla(ClasificacionFalsa falsa) => falsa.llamadas.where((l) => l.startsWith('tabla desde'));

void main() {
  group('La tabla por páginas', () {
    testWidgets('muestra las filas que caben, en orden, con las flechas "1 de n"', (tester) async {
      await _abrir(tester, filas: _filas(40));

      final primeras = _visibles(tester, 40);
      expect(primeras.first, 1);
      expect(primeras.length, greaterThan(3));
      expect(primeras.length, lessThan(40));
      expect(primeras, [for (var i = 1; i <= primeras.length; i++) i], reason: 'seguidas, desde la primera');
      expect(_pagina(tester), startsWith('1 de '));
      expect(nadaSeDesplaza(tester), isTrue);
    });

    testWidgets('con las flechas se llega a todas las filas, una tras otra y sin repetir', (tester) async {
      await _abrir(tester, filas: _filas(40));
      final vistas = <int>[];

      for (var i = 0; i < 30; i++) {
        vistas.addAll(_visibles(tester, 40));
        final siguiente = find.byKey(const ValueKey('clasificacion-siguiente'));
        if (tester.widget<IconButton>(siguiente).onPressed == null) break;
        await tocar(tester, siguiente);
      }

      expect(vistas, [for (var i = 1; i <= 40; i++) i]);
    });

    testWidgets('solo pide al servidor el trozo que se va a ver, y avanza por trozos de 50', (tester) async {
      final falsa = await _abrir(tester, filas: _filas(160));

      expect(_pedidosDeTabla(falsa), ['tabla desde=0 cuantos=50 liga=null buscar=null conClasificandose=true']);

      await irALaPaginaCon(tester, find.byKey(ValueKey('jugador-${_usuario(60)}')), 'clasificacion');

      expect(find.byKey(ValueKey('jugador-${_usuario(60)}')), findsOneWidget);
      expect(_pedidosDeTabla(falsa), contains('tabla desde=50 cuantos=50 liga=null buscar=null conClasificandose=true'));
      expect(_pedidosDeTabla(falsa).any((l) => l.startsWith('tabla desde=100')), isFalse, reason: 'el de 100 todavía no');
    });

    testWidgets('una página que no llegó dice que no se pudo y deja intentar de nuevo (antes quedaba en "…")', (
      tester,
    ) async {
      final falsa = await _abrir(tester, filas: _filas(160));
      falsa.desdesQueFallan.add(50);

      await irALaPaginaCon(tester, find.text('No se pudo cargar.'), 'clasificacion');
      expect(find.text('No se pudo cargar.'), findsOneWidget);
      expect(nadaSeDesplaza(tester), isTrue);

      falsa.desdesQueFallan.clear();
      await tocar(tester, find.byKey(const ValueKey('clasificacion-reintentar')));

      expect(find.text('No se pudo cargar.'), findsNothing);
      expect(find.text('…'), findsNothing, reason: 'llegaron las filas');
      expect(_pedidosDeTabla(falsa).where((l) => l.startsWith('tabla desde=50')).length, 2);
    });

    testWidgets('mi puesto queda fijo abajo aunque esté lejos, y "ir a mi página" me lleva a mi fila', (tester) async {
      final falsa = await _abrir(
        tester,
        filas: _filas(160, yo: 154),
        yo: yoDeLaTablaJson(154, 'ana', rangoJson('oro', 3, 54), fila: filaJson(154, 'ana', rangoJson('oro', 3, 54))),
      );

      expect(find.byKey(const ValueKey('jugador-ana')), findsNothing, reason: 'estoy lejos');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mi-puesto'))).data, '154.º');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mi-rango'))).data, 'Oro III · 54 LP');

      await tocar(tester, find.byKey(const ValueKey('ir-a-mi-pagina')));

      expect(find.byKey(const ValueKey('jugador-ana')), findsOneWidget);
      expect(find.text('ana (tú)'), findsOneWidget);
      expect(_pedidosDeTabla(falsa).any((l) => l.startsWith('tabla desde=150')), isTrue, reason: 'pide lo que le falta');
    });

    testWidgets('fuera de las 200 primeras, igual se ve mi puesto (antes decía que no tenía rango)', (tester) async {
      await _abrir(
        tester,
        filas: _filas(30),
        yo: yoDeLaTablaJson(2468, 'ana', rangoJson('plata', 2, 33), fila: filaJson(2468, 'ana', rangoJson('plata', 2, 33))),
      );

      expect(tester.widget<Text>(find.byKey(const ValueKey('mi-puesto'))).data, '2468.º');
      expect(find.textContaining('Todavía no tienes rango'), findsNothing);
    });

    testWidgets('quien sigue en su clasificación ve cuántas lleva, en vez de "no tienes rango"', (tester) async {
      await _abrir(
        tester,
        filas: _filas(3),
        yo: yoDeLaTablaJson(null, 'ana', rangoEnClasificacionJson(3)),
        clasificandose: [clasificandoseJson('ana', 3)],
        enClasificacion: 1,
      );

      expect(tester.widget<Text>(find.byKey(const ValueKey('mi-rango'))).data, 'En clasificación · 3 de 5');
      expect(find.textContaining('Todavía no tienes rango'), findsNothing);
      expect(find.byKey(const ValueKey('mi-puesto')), findsNothing);
      expect(find.byKey(const ValueKey('ir-a-mi-pagina')), findsNothing, reason: 'no tengo puesto al que ir');
    });

    testWidgets('quien todavía no jugó ninguna lo ve así', (tester) async {
      await _abrir(tester, filas: _filas(3), yo: yoDeLaTablaJson(null, 'ana', rangoEnClasificacionJson(0)));

      expect(find.textContaining('Juega 5 partidas en línea para clasificarte.'), findsOneWidget);
    });

    testWidgets('los que siguen en clasificación van al final de la tabla, sin puesto, con su "x de 5"', (tester) async {
      await _abrir(
        tester,
        filas: _filas(2),
        clasificandose: [clasificandoseJson('dani', 4), clasificandoseJson('eli', 1)],
        enClasificacion: 2,
      );

      expect(find.byKey(const ValueKey('jugador-dani')), findsOneWidget);
      expect(find.text('En clasificación · 4 de 5'), findsOneWidget);
      expect(find.text('En clasificación · 1 de 5'), findsOneWidget);
      final orden = [_usuario(1), _usuario(2), 'dani', 'eli']
          .map((u) => tester.getTopLeft(find.byKey(ValueKey('jugador-$u'))).dy)
          .toList();
      expect(orden, [...orden]..sort(), reason: 'primero los clasificados');
    });

    testWidgets('la temporada y cuánto falta para que termine', (tester) async {
      await _abrir(
        tester,
        filas: _filas(3),
        temporada: 3,
        termina: finDeDiaDentroDe(12),
      );

      expect(tester.widget<Text>(find.byKey(const ValueKey('titulo-de-la-clasificacion'))).data, 'Temporada 3');
      expect(tester.widget<Text>(find.byKey(const ValueKey('termina-la-temporada'))).data, 'Termina en 12 días');
    });

    testWidgets('una temporada sin fecha no dice nada de cuándo termina', (tester) async {
      await _abrir(tester, filas: _filas(3), temporada: 3);

      expect(find.byKey(const ValueKey('termina-la-temporada')), findsNothing);
    });

    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      testWidgets('con una tabla larga no se desplaza nada, en $nombre', (tester) async {
        await _abrir(
          tester,
          filas: _filas(120, yo: 77),
          yo: yoDeLaTablaJson(77, 'ana', rangoJson('oro', 3, 77), fila: filaJson(77, 'ana', rangoJson('oro', 3, 77))),
          clasificandose: [clasificandoseJson('dani', 4)],
          tamano: tamano,
        );

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['clasificacion-siguiente', 'tu-rango', 'boton-buscar-jugador']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });
    }
  });

  group('Buscar a alguien por su nombre', () {
    Future<void> escribirYEsperar(WidgetTester tester, String texto) async {
      await tester.enterText(find.byKey(const ValueKey('campo-buscar-jugador')), texto);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    testWidgets('abre el campo, muestra a los que coinciden con su puesto real y vuelve', (tester) async {
      final falsa = await _abrir(
        tester,
        filas: [
          filaJson(1, 'carla', rangoJson('oro', 1, 10)),
          filaJson(2, 'Ana Lía', rangoJson('plata', 1, 5)),
          filaJson(3, 'banana', rangoJson('plata', 5, 0)),
        ],
      );

      await tocar(tester, find.byKey(const ValueKey('boton-buscar-jugador')));
      expect(find.byKey(const ValueKey('campo-buscar-jugador')), findsOneWidget);
      expect(find.byKey(const ValueKey('boton-actualizar-clasificacion')), findsNothing, reason: 'el campo ocupa la cabecera');

      await escribirYEsperar(tester, 'ANA');

      expect(find.byKey(const ValueKey('jugador-Ana Lía')), findsOneWidget);
      expect(find.byKey(const ValueKey('jugador-banana')), findsOneWidget);
      expect(find.byKey(const ValueKey('jugador-carla')), findsNothing);
      expect(
        tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('jugador-banana')), matching: find.text('3'))).data,
        '3',
        reason: 'su puesto es el de toda la tabla',
      );
      expect(falsa.llamadas.any((l) => l.contains('buscar=ANA')), isTrue);

      await tocar(tester, find.byKey(const ValueKey('boton-cerrar-busqueda')));

      expect(find.byKey(const ValueKey('campo-buscar-jugador')), findsNothing);
      expect(find.byKey(const ValueKey('jugador-carla')), findsOneWidget, reason: 'vuelve la tabla');
    });

    testWidgets('también aparecen los que siguen en clasificación', (tester) async {
      await _abrir(
        tester,
        filas: [filaJson(1, 'carla', rangoJson('oro', 1, 10))],
        clasificandose: [clasificandoseJson('analia', 2)],
        enClasificacion: 1,
      );

      await tocar(tester, find.byKey(const ValueKey('boton-buscar-jugador')));
      await escribirYEsperar(tester, 'ana');

      expect(find.byKey(const ValueKey('jugador-analia')), findsOneWidget);
      expect(find.text('En clasificación · 2 de 5'), findsOneWidget);
    });

    testWidgets('si no hay nadie con ese nombre lo dice, y no pide con cada letra', (tester) async {
      final falsa = await _abrir(tester, filas: [filaJson(1, 'carla', rangoJson('oro', 1, 10))]);
      await tocar(tester, find.byKey(const ValueKey('boton-buscar-jugador')));
      final antes = falsa.llamadas.length;

      await tester.enterText(find.byKey(const ValueKey('campo-buscar-jugador')), 'z');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byKey(const ValueKey('campo-buscar-jugador')), 'zz');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byKey(const ValueKey('campo-buscar-jugador')), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('sin-resultados')), findsOneWidget);
      expect(find.text('No hay nadie con ese nombre.'), findsOneWidget);
      expect(falsa.llamadas.length - antes, 1, reason: 'solo cuando deja de escribir');
    });

    testWidgets('al tocar a un resultado se abre su perfil', (tester) async {
      final falsa = await _abrir(tester, filas: [filaJson(1, 'carla', rangoJson('oro', 1, 10))]);
      falsa.perfiles['carla'] = PerfilDeJugador.desdeJson(perfilJson('carla', rangoJson('oro', 1, 10)));
      await tocar(tester, find.byKey(const ValueKey('boton-buscar-jugador')));
      await escribirYEsperar(tester, 'car');

      await tocar(tester, find.byKey(const ValueKey('jugador-carla')));

      expect(falsa.llamadas, contains('perfil carla'));
    });
  });
}
