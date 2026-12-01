import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

PerfilDeJugador _perfil(Map<String, dynamic> json) => PerfilDeJugador.desdeJson(json);

Map<String, dynamic> _partida(int i, {bool conId = true, int? cambio}) => partidaJson(
  codigo: 'P${i.toString().padLeft(3, '0')}',
  id: conId ? 100 + i : null,
  puesto: 1 + i % 3,
  jugadores: 3,
  cambio: cambio ?? (i.isEven ? 18 : -12),
  antes: rangoJson('oro', 3, 40),
  despues: rangoJson('oro', 3, 50),
);

Future<ClasificacionFalsa> _abrirPerfil(
  WidgetTester tester, {
  required Map<String, dynamic> perfil,
  List<Map<String, dynamic>> todas = const [],
  Size tamano = const Size(360, 800),
  Set<int> fallan = const {},
}) async {
  final falsa = ClasificacionFalsa()..perfiles['ana'] = _perfil(perfil);
  falsa.desdesQueFallan.addAll(fallan);
  if (todas.isNotEmpty) {
    falsa.partidasPorJugador['ana'] = [for (final p in todas) PartidaDeJugador.desdeJson(p)];
  }
  await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, tamano: tamano, conZonaSegura: true);
  await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));
  return falsa;
}

void main() {
  group('El perfil, en una hoja sin desplazar', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      testWidgets('con 20 partidas y temporadas pasadas, en $nombre', (tester) async {
        await _abrirPerfil(
          tester,
          tamano: tamano,
          perfil: perfilJson(
            'ana',
            rangoJson('oro', 2, 45),
            mejorLiga: 'Diamante V',
            partidas: 1234,
            victorias: 999,
            temporada: 3,
            puesto: 17,
            recientes: [for (var i = 0; i < 20; i++) _partida(i)],
            pasadas: [pasadaJson(2, rangoJson('plata', 1, 10), puesto: 5, de: 40)],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['usuario-del-perfil', 'barra-de-lp', 'ver-partidas', 'ver-temporadas', 'partidas-siguiente']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
        expect(tester.widget<Text>(find.byKey(const ValueKey('puesto-del-perfil'))).data, '17.º en la tabla');
      });
    }

    testWidgets('las partidas van por páginas y se llega a todas', (tester) async {
      await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 2, 45), recientes: [for (var i = 0; i < 20; i++) _partida(i)]),
        todas: [for (var i = 0; i < 20; i++) _partida(i)],
      );
      final vistas = <int>{};

      for (var vuelta = 0; vuelta < 20; vuelta++) {
        for (var i = 0; i < 20; i++) {
          if (find.byKey(ValueKey('partida-P${i.toString().padLeft(3, '0')}')).evaluate().isNotEmpty) vistas.add(i);
        }
        final siguiente = find.byKey(const ValueKey('partidas-siguiente'));
        if (tester.widget<IconButton>(siguiente).onPressed == null) break;
        await tocar(tester, siguiente);
      }

      expect(vistas, {for (var i = 0; i < 20; i++) i});
    });

    testWidgets('con más de 20 partidas, las demás se piden por páginas al servidor', (tester) async {
      final todas = [for (var i = 0; i < 45; i++) _partida(i)];
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 2, 45), recientes: todas.take(20).toList()),
        todas: todas,
      );

      expect(falsa.llamadas, contains('partidas-de ana desde=20 cuantos=20'), reason: 'para saber cuántas son');
      await irALaPaginaCon(tester, find.byKey(const ValueKey('partida-P044')), 'partidas');

      expect(find.byKey(const ValueKey('partida-P044')), findsOneWidget);
    });

    testWidgets('si las partidas de la 21.ª en adelante no llegan, lo dice al final y se puede reintentar', (
      tester,
    ) async {
      final todas = [for (var i = 0; i < 45; i++) _partida(i)];
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 2, 45), recientes: todas.take(20).toList()),
        todas: todas,
        fallan: {20},
      );

      // Antes se quedaba en 20 sin decir nada.
      await irALaPaginaCon(tester, find.text('No se pudo cargar.'), 'partidas');
      expect(find.text('No se pudo cargar.'), findsOneWidget);
      expect(nadaSeDesplaza(tester), isTrue);

      falsa.desdesQueFallan.clear();
      await tocar(tester, find.byKey(const ValueKey('partidas-reintentar')));
      await irALaPaginaCon(tester, find.byKey(const ValueKey('partida-P044')), 'partidas');

      expect(find.byKey(const ValueKey('partida-P044')), findsOneWidget);
      expect(find.text('No se pudo cargar.'), findsNothing);
    });

    testWidgets('los botones Partidas y Temporadas cambian lo que se ve, y sin temporadas no hay botones', (tester) async {
      await _abrirPerfil(
        tester,
        perfil: perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [_partida(1)],
          pasadas: [pasadaJson(1, rangoJson('plata', 1, 10), mejorLiga: 'Oro V')],
        ),
      );
      expect(find.byKey(const ValueKey('partida-P001')), findsOneWidget);
      expect(find.byKey(const ValueKey('temporada-1')), findsNothing);

      await tocar(tester, find.byKey(const ValueKey('ver-temporadas')));
      expect(find.byKey(const ValueKey('temporada-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('partida-P001')), findsNothing);

      await tocar(tester, find.byKey(const ValueKey('ver-partidas')));
      expect(find.byKey(const ValueKey('partida-P001')), findsOneWidget);
    });

    testWidgets('sin temporadas pasadas no hay botones para cambiar', (tester) async {
      await _abrirPerfil(tester, perfil: perfilJson('ana', rangoJson('oro', 2, 45), recientes: [_partida(1)]));

      expect(find.byKey(const ValueKey('ver-temporadas')), findsNothing);
    });
  });

  group('El detalle de una partida', () {
    testWidgets('al tocar una partida se ve quién jugó, con su puesto, sus puntos y sus LP', (tester) async {
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 3, 50), recientes: [_partida(1)]),
      );
      falsa.detalles[101] = DetalleDePartida.desdeJson(
        detalleJson(101, [
          participanteJson('ana', 1, puntos: 26, cambio: 18, antes: rangoJson('oro', 3, 32), despues: rangoJson('oro', 3, 50)),
          participanteJson('beto', 2, puntos: 20, cambio: -5, proteccion: 'colchon'),
          participanteJson(null, 3, puntos: 4, estado: 'se_rindio', cambio: -12),
        ], nivel: 3),
      );

      await tocar(tester, find.byKey(const ValueKey('partida-P001')));

      expect(find.byKey(const ValueKey('detalle-de-partida')), findsOneWidget);
      expect(falsa.llamadas, contains('detalle 101'));
      expect(find.text('ana (tú)'), findsOneWidget);
      expect(find.text('beto'), findsOneWidget);
      expect(find.text('Cuenta borrada'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('cambio-de-ana'))).data, '+18 LP');
      expect(tester.widget<Text>(find.byKey(const ValueKey('cambio-de-beto'))).data, '−5 LP');
      expect(find.textContaining('Colchón: no bajó de división'), findsOneWidget);
      expect(find.textContaining('26 pts'), findsOneWidget);
    });

    testWidgets('tocar a uno de los jugadores abre su perfil, y una cuenta borrada no se abre', (tester) async {
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 3, 50), recientes: [_partida(1)]),
      );
      falsa.perfiles['beto'] = _perfil(perfilJson('beto', rangoJson('plata', 1, 10)));
      falsa.detalles[101] = DetalleDePartida.desdeJson(
        detalleJson(101, [participanteJson('beto', 1, cambio: 10), participanteJson(null, 2)]),
      );
      await tocar(tester, find.byKey(const ValueKey('partida-P001')));

      await tocar(tester, find.byKey(const ValueKey('participante-borrada-2')));
      expect(falsa.llamadas.where((l) => l.startsWith('perfil beto')), isEmpty);

      await tocar(tester, find.byKey(const ValueKey('participante-beto')));
      expect(falsa.llamadas, contains('perfil beto'));
      expect(find.text('Perfil'), findsOneWidget);
    });

    testWidgets('una partida sin número (un servidor viejo) no se abre', (tester) async {
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 3, 50), recientes: [_partida(1, conId: false)]),
      );

      await tocar(tester, find.byKey(const ValueKey('partida-P001')));

      expect(find.byKey(const ValueKey('detalle-de-partida')), findsNothing);
      expect(falsa.llamadas.any((l) => l.startsWith('detalle')), isFalse);
    });

    testWidgets('si no carga, lo dice y se puede intentar de nuevo', (tester) async {
      final falsa = await _abrirPerfil(
        tester,
        perfil: perfilJson('ana', rangoJson('oro', 3, 50), recientes: [_partida(1)]),
      );
      await tocar(tester, find.byKey(const ValueKey('partida-P001')));

      expect(find.byKey(const ValueKey('error-del-detalle')), findsOneWidget);
      falsa.detalles[101] = DetalleDePartida.desdeJson(detalleJson(101, [participanteJson('ana', 1, cambio: 5)]));
      await tocar(tester, find.text('Intentar de nuevo'));

      expect(find.byKey(const ValueKey('error-del-detalle')), findsNothing);
      expect(find.text('ana (tú)'), findsOneWidget);
    });
  });
}
