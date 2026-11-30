import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

/// Un perfil y un podio como los de alguien que ya juega: todo cargado.
ClasificacionFalsa _clasificacion() => ClasificacionFalsa()
  ..perfiles['ana'] = PerfilDeJugador.desdeJson(
    perfilJson(
      'ana',
      rangoJson('diamante', 1, 95),
      temporada: 12,
      termina: null,
      recientes: [
        partidaJson(codigo: 'A', puesto: 1, jugadores: 6, nivel: 4, cambio: 20, antes: rangoJson('diamante', 1, 75), despues: rangoJson('diamante', 1, 95)),
        partidaJson(codigo: 'B', puesto: 1, cambio: 10),
      ],
    ),
  )
  ..tablaDeLaClasificacion = TablaDeClasificacion.desdeJson(
    tablaJson(
      [
        filaJson(1, 'un_nombre_de_usuario_muy_largo', rangoJson('retador', null, 340)),
        filaJson(2, 'dani', rangoJson('maestro', null, 80)),
        filaJson(3, 'eli', rangoJson('diamante', 4, 10)),
      ],
      enClasificacion: 2,
      temporada: 12,
    ),
  );

Future<ColaFalsa> _abrir(WidgetTester tester, Size tamano) async {
  final cola = ColaFalsa();
  await abrirApp(
    tester,
    salas: SalasFalsas(),
    clasificacion: _clasificacion(),
    cola: cola,
    tamano: tamano,
    conZonaSegura: true,
  );
  return cola;
}

void main() {
  group('Las pestañas Jugar y Sala caben en una hoja, sin desplazar nada', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      testWidgets('Jugar, en $nombre (${tamano.width.toInt()}×${tamano.height.toInt()})', (tester) async {
        await _abrir(tester, tamano);

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue, reason: 'ni siquiera con el podio y la última partida');
        for (final clave in ['tu-rango-inicio', 'boton-buscar-partida', 'ultima-partida', 'podio', 'barra-del-inicio']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
        // Lo de la hoja termina arriba de la tira de la barra (la ficha de Jugar sobresale 22 dp).
        final tira = tester.getTopLeft(find.byKey(const ValueKey('barra-del-inicio'))).dy + 22;
        expect(tester.getBottomLeft(find.byKey(const ValueKey('podio'))).dy, lessThan(tira));
      });

      testWidgets('Sala, en $nombre', (tester) async {
        await _abrir(tester, tamano);
        await irALaSala(tester);

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['boton-crear-sala', 'boton-unirse', 'fichas-del-codigo']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });
    }

    testWidgets('en un celular chico (320×568) no se desborda: se desliza por dentro de la hoja', (tester) async {
      await _abrir(tester, const Size(320, 568));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('boton-buscar-partida')), findsOneWidget);
      await irALaSala(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('boton-crear-sala')), findsOneWidget);
    });
  });

  group('Buscar partida no mueve nada', () {
    testWidgets('al empezar a buscar, la última partida y el podio siguen en su lugar', (tester) async {
      await _abrir(tester, const Size(360, 800));
      final antesUltima = tester.getTopLeft(find.byKey(const ValueKey('ultima-partida')));
      final antesPodio = tester.getTopLeft(find.byKey(const ValueKey('podio')));
      final antesBoton = tester.getSize(find.byKey(const ValueKey('boton-buscar-partida')));

      await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));

      expect(find.byKey(const ValueKey('buscando-partida')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('ultima-partida'))).dy, closeTo(antesUltima.dy, 1));
      expect(tester.getTopLeft(find.byKey(const ValueKey('podio'))).dy, closeTo(antesPodio.dy, 1));
      expect(antesBoton.height, greaterThan(50));
      expect(nadaSeDesplaza(tester), isTrue);

      await tocar(tester, find.byKey(const ValueKey('boton-cancelar-busqueda')));
      expect(tester.getTopLeft(find.byKey(const ValueKey('podio'))).dy, closeTo(antesPodio.dy, 1));
    });
  });

  group('El podio se queda con el alto que sobra', () {
    testWidgets('en un celular alto caben los tres; en uno bajo, los que quepan', (tester) async {
      await _abrir(tester, const Size(360, 800));
      expect(find.byKey(const ValueKey('podio-un_nombre_de_usuario_muy_largo')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-eli')), findsOneWidget);

      await _abrir(tester, const Size(360, 640));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('podio-un_nombre_de_usuario_muy_largo')), findsOneWidget);
      expect(find.byKey(const ValueKey('podio-eli')), findsNothing, reason: 'no cabe el tercero');
      expect(nadaSeDesplaza(tester), isTrue);
    });
  });

  group('La temporada con fecha de fin', () {
    testWidgets('dice cuántos días faltan', (tester) async {
      final falsa = ClasificacionFalsa()
        ..perfiles['ana'] = PerfilDeJugador.desdeJson(
          perfilJson(
            'ana',
            rangoJson('oro', 2, 45),
            temporada: 3,
            termina: DateTime.now().add(const Duration(days: 12, hours: 3)).toUtc().toIso8601String(),
          ),
        );
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());

      expect(tester.widget<Text>(find.byKey(const ValueKey('temporada-del-inicio'))).data, 'Temporada 3 · termina en 13 días');
    });
  });
}
