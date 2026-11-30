import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/ui/animacion/ambiente.dart';
import 'package:brilliant/ui/animacion/entradas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../amigos/ayudantes_amigos.dart';
import '../../clasificacion/ayudantes_clasificacion.dart';
import '../../multijugador/ayudantes_cola.dart';
import '../../multijugador/ayudantes_salas.dart';
import '../pantallas/ayudantes_pantallas.dart';

Widget _en(Widget hijo, {bool reducir = false, bool ambiente = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reducir),
    child: AjustesDeAnimacion(ambiente: ambiente, child: Scaffold(body: Center(child: hijo))),
  ),
);

double _opacidad(WidgetTester tester, Finder dentroDe) =>
    tester.widget<Opacity>(find.descendant(of: dentroDe, matching: find.byType(Opacity)).first).opacity;

void main() {
  group('EntradaEscalonada', () {
    testWidgets('entra: empieza casi invisible y más abajo, y termina en su sitio, quieta', (tester) async {
      Widget pieza() => _en(const EntradaEscalonada(child: SizedBox(key: ValueKey('x'), width: 50, height: 50)));
      await tester.pumpWidget(pieza());
      await tester.pumpAndSettle();
      final fin = tester.getTopLeft(find.byKey(const ValueKey('x')));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(pieza());
      expect(tester.getTopLeft(find.byKey(const ValueKey('x'))).dy, greaterThan(fin.dy), reason: 'empieza más abajo');
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.byKey(const ValueKey('x'))).dy, greaterThan(fin.dy), reason: 'sube al entrar');

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('x'))), fin);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('las de más abajo entran un rato después de las de arriba', (tester) async {
      await tester.pumpWidget(
        _en(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EntradaEscalonada(child: SizedBox(key: ValueKey('a'), width: 50, height: 50)),
              EntradaEscalonada(orden: 4, child: SizedBox(key: ValueKey('b'), width: 50, height: 50)),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(_opacidad(tester, find.ancestor(of: find.byKey(const ValueKey('a')), matching: find.byType(EntradaEscalonada))), greaterThan(0.3));
      expect(_opacidad(tester, find.ancestor(of: find.byKey(const ValueKey('b')), matching: find.byType(EntradaEscalonada))), 0.0, reason: 'todavía espera su turno');

      await tester.pumpAndSettle();
    });

    testWidgets('con "Quitar animaciones" aparece de una, sin moverse', (tester) async {
      await tester.pumpWidget(_en(const EntradaEscalonada(orden: 5, child: SizedBox(key: ValueKey('x'), width: 50, height: 50)), reducir: true));

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.descendant(of: find.byType(EntradaEscalonada), matching: find.byType(Opacity)), findsNothing, reason: 'sin envolturas');
    });

    testWidgets('un orden muy grande no demora más que el máximo', (tester) async {
      await tester.pumpWidget(_en(const EntradaEscalonada(orden: 500, child: SizedBox(key: ValueKey('x'), width: 50, height: 50))));

      await tester.pump(EntradaEscalonada.demoraPorPieza * EntradaEscalonada.maximoDeOrden + const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Números y barras', () {
    testWidgets('el número cuenta hasta su valor', (tester) async {
      await tester.pumpWidget(_en(NumeroQueCuenta(valor: 45, construir: (_, n) => Text('$n LP'))));
      expect(find.text('0 LP'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      final aMedias = int.parse(tester.widget<Text>(find.byType(Text)).data!.split(' ').first);
      expect(aMedias, inInclusiveRange(1, 44));

      await tester.pumpAndSettle();
      expect(find.text('45 LP'), findsOneWidget);
    });

    testWidgets('si el valor cambia, sigue desde donde estaba', (tester) async {
      Widget con(int v) => _en(NumeroQueCuenta(valor: v, construir: (_, n) => Text('$n')));
      await tester.pumpWidget(con(10));
      await tester.pumpAndSettle();

      await tester.pumpWidget(con(30));
      await tester.pump(const Duration(milliseconds: 100));
      final aMedias = int.parse(tester.widget<Text>(find.byType(Text)).data!);
      expect(aMedias, inInclusiveRange(11, 29));
      await tester.pumpAndSettle();
      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('con "Quitar animaciones" muestra el valor de una vez', (tester) async {
      await tester.pumpWidget(_en(NumeroQueCuenta(valor: 45, construir: (_, n) => Text('$n LP')), reducir: true));

      expect(find.text('45 LP'), findsOneWidget);
    });

    testWidgets('la barra se llena hasta su fracción', (tester) async {
      await tester.pumpWidget(_en(FraccionQueSeLlena(fraccion: 0.45, construir: (_, f) => Text(f.toStringAsFixed(2)))));
      expect(find.text('0.00'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('0.45'), findsOneWidget);
    });
  });

  group('EmblemaConDing', () {
    final rango = RangoDeJugador.desdeJson(rangoJson('oro', 2, 45));

    testWidgets('entra con el rebote y termina quieto, con el emblema a la vista', (tester) async {
      await tester.pumpWidget(_en(EmblemaConDing(rango: rango, tamano: 64)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('emblema-de-rango')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('con "Quitar animaciones" no hay nada pendiente', (tester) async {
      await tester.pumpWidget(_en(EmblemaConDing(rango: rango, brilloCada: const Duration(seconds: 12)), reducir: true));

      await tester.pump(const Duration(seconds: 30));

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Ambiente', () {
    Widget probar(List<double> vistos, {bool activa = true, Duration desfase = Duration.zero}) => Ambiente(
      cada: const Duration(seconds: 10),
      duracion: const Duration(milliseconds: 400),
      desfase: desfase,
      activa: activa,
      builder: (context, t) {
        vistos.add(t);
        return const SizedBox(width: 10, height: 10);
      },
    );

    testWidgets('en reposo no se mueve; a los 10 s da una ráfaga y vuelve a quedar quieto', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos), ambiente: true));

      await tester.pump(const Duration(seconds: 9));
      expect(vistos.every((t) => t == 0), isTrue, reason: 'antes de tiempo, nada');

      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(vistos.any((t) => t > 0), isTrue, reason: 'ráfaga');

      await tester.pump(const Duration(seconds: 1));
      vistos.clear();
      await tester.pump(const Duration(seconds: 3));
      expect(vistos.every((t) => t == 0), isTrue);
      expect(tester.hasRunningAnimations, isFalse, reason: 'entre ráfagas no hay cuadros');
    });

    testWidgets('el desfase retrasa la primera ráfaga', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos, desfase: const Duration(seconds: 5)), ambiente: true));

      await tester.pump(const Duration(seconds: 12));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(vistos.every((t) => t == 0), isTrue, reason: 'a los 10 s todavía no: va a los 15');

      await tester.pump(const Duration(seconds: 3));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(vistos.any((t) => t > 0), isTrue);
    });

    testWidgets('con el ambiente apagado (sin ajustes) nunca se mueve', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos)));

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 10));
      }

      expect(vistos.every((t) => t == 0), isTrue);
    });

    testWidgets('con "Quitar animaciones" nunca se mueve', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos), ambiente: true, reducir: true));

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 10));
      }

      expect(vistos.every((t) => t == 0), isTrue);
    });

    testWidgets('apagada (activa: false) no lanza nada', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos, activa: false), ambiente: true));

      await tester.pump(const Duration(seconds: 40));

      expect(vistos.every((t) => t == 0), isTrue);
    });

    testWidgets('si no está a la vista (TickerMode apagado), no se mueve', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(TickerMode(enabled: false, child: probar(vistos)), ambiente: true));

      await tester.pump(const Duration(seconds: 25));

      expect(vistos.every((t) => t == 0), isTrue);
    });

    testWidgets('al salir de pantalla no deja temporizadores vivos', (tester) async {
      final vistos = <double>[];
      await tester.pumpWidget(_en(probar(vistos), ambiente: true));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 60));

      expect(tester.takeException(), isNull);
    });
  });

  group('En la app', () {
    Future<void> abrir(WidgetTester tester, {bool ambiente = false}) => abrirApp(
      tester,
      salas: SalasFalsas(),
      clasificacion: ClasificacionFalsa(),
      cola: ColaFalsa(),
      amigos: AmigosFalsos(),
      ambiente: ambiente,
    );

    testWidgets('con el ambiente apagado el botón de jugar no se mueve nunca', (tester) async {
      await abrir(tester);
      final quieto = tester.getCenter(pestana('jugar'));

      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 1));
        expect(tester.getCenter(pestana('jugar')), quieto);
      }
    });

    testWidgets('con el ambiente encendido el botón de jugar da un brinco cada tanto y vuelve a su sitio', (tester) async {
      await abrir(tester, ambiente: true);
      final quieto = tester.getCenter(pestana('jugar'));

      await tester.pump(const Duration(seconds: 17));
      var subio = false;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (tester.getCenter(pestana('jugar')).dy < quieto.dy - 2) subio = true;
      }
      expect(subio, isTrue, reason: 'brinca');

      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(pestana('jugar')), quieto, reason: 'vuelve');
    });

    testWidgets('al elegir una pestaña, su ícono rebota y al final todo queda quieto', (tester) async {
      await abrir(tester);
      final antes = tester.getCenter(find.descendant(of: pestana('ligas'), matching: find.byType(Icon)));

      await tester.tap(pestana('ligas'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();

      expect(tester.getCenter(find.descendant(of: pestana('ligas'), matching: find.byType(Icon))), antes);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('la barra de LP y el número cuentan al abrir el inicio', (tester) async {
      final falsa = ClasificacionFalsa()
        ..perfiles['ana'] = PerfilDeJugador.desdeJson(perfilJson('ana', rangoJson('oro', 2, 45)));
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());

      // `abrirApp` deja todo asentado: el valor final.
      expect(find.text('45 / 100 LP'), findsOneWidget);
    });
  });
}
