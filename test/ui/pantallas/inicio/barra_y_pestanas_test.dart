import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/ui/pantallas/inicio/barra_del_inicio.dart';
import 'package:brilliant/ui/pantallas/inicio/pestanas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

final _barra = find.byKey(const ValueKey('barra-del-inicio'));

Future<(ClasificacionFalsa, SalasFalsas, ColaFalsa)> _abrir(
  WidgetTester tester, {
  Size tamano = const Size(1000, 1400),
}) async {
  final falsa = ClasificacionFalsa()
    ..perfiles['ana'] = PerfilDeJugador.desdeJson(perfilJson('ana', rangoJson('oro', 2, 45), temporada: 1))
    ..tablaDeLaClasificacion = TablaDeClasificacion.desdeJson(
      tablaJson([filaJson(1, 'carla', rangoJson('oro', 1, 10))], temporada: 1),
    );
  final salas = SalasFalsas();
  final cola = ColaFalsa();
  await abrirApp(tester, salas: salas, clasificacion: falsa, cola: cola, tamano: tamano);
  return (falsa, salas, cola);
}

String _titulo(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: find.byType(AppBar), matching: find.byType(Text)).first).data!;

void main() {
  testWidgets('La barra de abajo tiene las cinco pestañas, con Jugar al centro y elegida', (tester) async {
    await _abrir(tester);

    expect(_barra, findsOneWidget);
    for (final p in PestanaDelInicio.values) {
      expect(pestana(p.name), findsOneWidget, reason: p.name);
    }
    final x = [for (final p in PestanaDelInicio.values) tester.getCenter(pestana(p.name)).dx];
    expect(x, [...x]..sort(), reason: 'de izquierda a derecha, en orden');
    expect(
      (tester.getCenter(pestana('jugar')).dx - tester.getSize(find.byType(Scaffold).first).width / 2).abs(),
      lessThan(2),
      reason: 'Jugar, al centro',
    );
    expect(_titulo(tester), 'Brilliant');
    expect(find.byKey(const ValueKey('boton-buscar-partida')), findsOneWidget);
  });

  testWidgets('La barra está abajo y fuera de lo que se desplaza', (tester) async {
    await _abrir(tester);

    final pantalla = tester.getSize(find.byType(Scaffold).first);
    expect(tester.getBottomLeft(_barra).dy, closeTo(pantalla.height, 1));
    expect(find.descendant(of: find.byType(SingleChildScrollView), matching: _barra), findsNothing);
  });

  testWidgets('Cada pestaña muestra lo suyo y cambia el título de arriba', (tester) async {
    await _abrir(tester);

    await tocar(tester, pestana('sala'));
    expect(_titulo(tester), 'Sala');
    expect(find.byKey(const ValueKey('boton-crear-sala')), findsOneWidget);
    expect(find.byKey(const ValueKey('campo-codigo')), findsOneWidget);

    await tocar(tester, pestana('clasificacion'));
    expect(_titulo(tester), 'Clasificación');
    expect(find.byKey(const ValueKey('titulo-de-la-clasificacion')), findsOneWidget);

    await tocar(tester, pestana('ligas'));
    expect(_titulo(tester), 'Ligas');
    expect(find.byKey(const ValueKey('liga-oro')), findsOneWidget);

    await tocar(tester, pestana('amigos'));
    expect(_titulo(tester), 'Amigos');

    await tocar(tester, pestana('jugar'));
    expect(_titulo(tester), 'Brilliant');
    expect(find.byKey(const ValueKey('boton-buscar-partida')), findsOneWidget);
  });

  testWidgets('Las pestañas se arman al visitarlas y se conservan: no se vuelve a pedir todo', (tester) async {
    final (falsa, _, _) = await _abrir(tester);
    int tablas() => falsa.llamadas.where((l) => l == 'tabla' || l.startsWith('tabla desde')).length;
    expect(tablas(), 1, reason: 'solo el podio de Jugar');

    await tocar(tester, pestana('clasificacion'));
    expect(tablas(), 2);
    await tocar(tester, pestana('ligas'));
    expect(tablas(), 3);
    await tocar(tester, pestana('jugar'));
    await tocar(tester, pestana('clasificacion'));
    await tocar(tester, pestana('ligas'));

    expect(tablas(), 3, reason: 'al volver no se pide de nuevo');
  });

  testWidgets('Al cambiar de pestaña lo nuevo entra y todo termina quieto', (tester) async {
    await _abrir(tester);

    await tocar(tester, pestana('ligas'));
    await tester.pumpAndSettle();

    final opacidad = tester.widget<Opacity>(find.descendant(of: find.byKey(const ValueKey('contenido-ligas')), matching: find.byType(Opacity)).first);
    expect(opacidad.opacity, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('"Ver clasificación", en el podio, cambia a esa pestaña', (tester) async {
    await _abrir(tester);

    await tocar(tester, find.byKey(const ValueKey('ver-clasificacion')));

    expect(_titulo(tester), 'Clasificación');
  });

  testWidgets('La flecha de atrás vuelve a Jugar antes de salir', (tester) async {
    await _abrir(tester);
    await tocar(tester, pestana('ligas'));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(_titulo(tester), 'Brilliant');
    expect(_barra, findsOneWidget);
  });

  testWidgets('Dentro de una sala no hay barra, y al volver sigue la pestaña donde se estaba', (tester) async {
    final (_, salas, _) = await _abrir(tester);

    await crearSala(tester, salas, vistaDePrueba(estado: 'esperando'));
    expect(_barra, findsNothing);

    await tocar(tester, find.byKey(const ValueKey('boton-salir')));
    await tocar(tester, find.byKey(const ValueKey('confirmar-cerrar-sala')));
    await tester.pumpAndSettle();

    expect(_barra, findsOneWidget);
    expect(find.byKey(const ValueKey('boton-crear-sala')), findsOneWidget, reason: 'de vuelta en la pestaña Sala');
  });

  testWidgets('Buscando partida, el botón del centro muestra un reloj de arena en cualquier pestaña', (tester) async {
    await _abrir(tester);
    await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));
    await tocar(tester, pestana('ligas'));

    expect(find.descendant(of: pestana('jugar'), matching: find.byIcon(Icons.hourglass_top_rounded)), findsOneWidget);
    expect(find.descendant(of: pestana('jugar'), matching: find.byIcon(Icons.casino_rounded)), findsNothing);
  });

  testWidgets('En la pestaña Sala, buscando partida no se puede crear sala y lo dice', (tester) async {
    await _abrir(tester);
    await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));

    await tocar(tester, pestana('sala'));

    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-crear-sala'))).onPressed, isNull);
    expect(find.byKey(const ValueKey('sala-buscando')), findsOneWidget);
  });

  group('La barra, sola', () {
    Future<void> montar(WidgetTester tester, {int avisos = 0, required ValueChanged<PestanaDelInicio> alElegir, double ancho = 360}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: Size(ancho, 640)),
              child: Scaffold(
                bottomNavigationBar: BarraDelInicio(actual: PestanaDelInicio.jugar, alElegir: alElegir, avisosDeAmigos: avisos),
              ),
            ),
          ),
        );

    testWidgets('tocar cada botón lo elige', (tester) async {
      final elegidas = <PestanaDelInicio>[];
      await montar(tester, alElegir: elegidas.add);

      for (final p in PestanaDelInicio.values) {
        await tester.tap(pestana(p.name));
      }

      expect(elegidas, PestanaDelInicio.values);
    });

    testWidgets('el globo de avisos sale en Amigos, con "9+" desde 10, y sin avisos no sale', (tester) async {
      await montar(tester, alElegir: (_) {});
      expect(find.byKey(const ValueKey('avisos-de-amigos')), findsNothing);

      await montar(tester, alElegir: (_) {}, avisos: 3);
      expect(find.descendant(of: find.byKey(const ValueKey('avisos-de-amigos')), matching: find.text('3')), findsOneWidget);

      await montar(tester, alElegir: (_) {}, avisos: 12);
      expect(find.text('9+'), findsOneWidget);
    });

    for (final ancho in [320.0, 360.0, 480.0, 1000.0]) {
      testWidgets('cabe en $ancho px de ancho', (tester) async {
        await montar(tester, alElegir: (_) {}, avisos: 5, ancho: ancho);

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Se ve sin desbordarse en los cinco tamaños, en cada pestaña', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        await _abrir(tester, tamano: tamano);
        for (final p in PestanaDelInicio.values) {
          await tocar(tester, pestana(p.name));
          expect(tester.takeException(), isNull, reason: '${p.name} en $nombre');
        }
      });
    }
  });
}
