import 'package:brilliant/ui/widgets/dialogo_de_carton.dart';
import 'package:brilliant/ui/widgets/fichas_de_opcion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../multijugador/ayudantes_cola.dart';
import '../../multijugador/ayudantes_salas.dart';
import '../pantallas/ayudantes_pantallas.dart';
import 'ayudantes_animacion.dart';

void main() {
  group('Los diálogos entran con rebote de goma', () {
    double escala(WidgetTester tester) => tester
        .widget<ScaleTransition>(find.ancestor(of: find.byKey(const ValueKey('cuerpo')), matching: find.byType(ScaleTransition)).first)
        .scale
        .value;

    Future<void> abrir(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => mostrarDialogoDeCarton<void>(
                context: context,
                builder: (_) => const Dialog(child: SizedBox(key: ValueKey('cuerpo'), width: 200, height: 100)),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
    }

    testWidgets('empieza más chico y termina en su tamaño, quieto', (tester) async {
      await abrir(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(escala(tester), lessThan(1), reason: 'creciendo');

      await tester.pumpAndSettle();
      expect(escala(tester), 1);
      expectQuieto(tester);
    });

    testWidgets('con "Quitar animaciones" aparece de una vez', (tester) async {
      conMovimientoReducido(tester);
      await abrir(tester);
      await tester.pump();

      expect(escala(tester), 1);
    });

    testWidgets('se cierra con el fondo y devuelve lo que se le dio', (tester) async {
      Object? devuelto = 'nada';
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => devuelto = await mostrarDialogoDeCarton<int>(
                context: context,
                builder: (c) => Dialog(child: TextButton(key: const ValueKey('si'), onPressed: () => Navigator.of(c).pop(7), child: const Text('si'))),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('si')));
      await tester.pumpAndSettle();

      expect(devuelto, 7);
      expect(find.byKey(const ValueKey('si')), findsNothing);
    });
  });

  group('Las fichas de opción', () {
    testWidgets('la elegida va en amarillo, tocar otra la cambia y cada ficha lleva su clave', (tester) async {
      var elegida = 2;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: FichasDeOpcion<int>(
                clave: 'cuantos',
                valores: const [1, 2, 3],
                elegida: elegida,
                etiqueta: (n) => '$n',
                alElegir: (n) => setState(() => elegida = n),
              ),
            ),
          ),
        ),
      );
      Color color(int n) => tester
          .widget<Material>(find.ancestor(of: find.byKey(ValueKey('cuantos-$n')), matching: find.byType(Material)).first)
          .color!;

      expect(find.byKey(const ValueKey('cuantos')), findsOneWidget);
      expect(color(2), isNot(color(1)));

      await tester.tap(find.byKey(const ValueKey('cuantos-3')));
      await tester.pumpAndSettle();

      expect(elegida, 3);
      expect(color(3), color(3));
      expect(color(2), color(1), reason: 'ya no está elegida');
    });

    testWidgets('el lector de pantalla dice cuál está elegida, como el SegmentedButton de antes', (tester) async {
      final semantica = tester.ensureSemantics();
      var elegida = 2;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: FichasDeOpcion<int>(
                clave: 'cuantos',
                valores: const [1, 2, 3],
                elegida: elegida,
                etiqueta: (n) => '$n',
                alElegir: (n) => setState(() => elegida = n),
              ),
            ),
          ),
        ),
      );
      void elegidaParaElLector(int n, bool si) => expect(
        tester.getSemantics(find.byKey(ValueKey('cuantos-$n'))),
        isSemantics(isSelected: si, isInMutuallyExclusiveGroup: true, isButton: true),
        reason: 'la ficha $n',
      );

      elegidaParaElLector(1, false);
      elegidaParaElLector(2, true);
      elegidaParaElLector(3, false);

      await tester.tap(find.byKey(const ValueKey('cuantos-1')));
      await tester.pumpAndSettle();

      elegidaParaElLector(1, true);
      elegidaParaElLector(2, false);
      semantica.dispose();
    });
  });

  group('"Partida encontrada" y el lobby', () {
    testWidgets('el anillo baja sin saltos y termina en lo que dice el servidor', (tester) async {
      final salas = SalasFalsas();
      final cola = ColaFalsa();
      await abrirApp(tester, salas: salas, cola: cola);
      await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));

      cola.actual = propuestaDePrueba(segundos: 15);
      await pasarSegundos(tester, 1);
      double anillo() => tester.widget<CircularProgressIndicator>(find.byKey(const ValueKey('anillo-de-aceptar'))).value!;
      expect(anillo(), closeTo(1, 0.01));

      cola.actual = propuestaDePrueba(segundos: 12);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));
      expect(anillo(), inExclusiveRange(0.8, 1.0), reason: 'a mitad de camino, no de golpe');

      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(anillo(), closeTo(0.8, 0.02));
    });

    testWidgets('los últimos 5 segundos el número se pone rojo', (tester) async {
      final cola = ColaFalsa();
      await abrirApp(tester, salas: SalasFalsas(), cola: cola);
      await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));

      cola.actual = propuestaDePrueba(segundos: 4);
      await pasarSegundos(tester, 1);

      final numero = tester.widget<Text>(find.byKey(const ValueKey('segundos-para-aceptar')));
      expect(numero.style?.color, isNot(equals(Colors.black)));
      expect(numero.data, '4');
    });

    testWidgets('quien llega al lobby después entra con rebote; los que ya estaban, no', (tester) async {
      final salas = SalasFalsas();
      await abrirMultijugador(tester, salas);
      await crearSala(tester, salas, vistaDePrueba());
      double escala(String u) => tester
          .widget<ScaleTransition>(find.descendant(of: find.byKey(ValueKey('entra-$u')), matching: find.byType(ScaleTransition)).first)
          .scale
          .value;
      expect(escala('ana'), 1);

      salas.vista = vistaDePrueba(
        version: 2,
        jugadores: [jugadorJson('ana', anfitrion: true), jugadorJson('beto'), jugadorJson('nuevo_de_ahora')],
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 60));
      expect(escala('nuevo_de_ahora'), lessThan(1), reason: 'está llegando');
      expect(escala('ana'), 1);

      await tester.pumpAndSettle();
      expect(escala('nuevo_de_ahora'), 1);
      expectQuieto(tester);
    });
  });
}
