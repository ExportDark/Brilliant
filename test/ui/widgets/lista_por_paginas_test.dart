import 'package:brilliant/ui/tema.dart';
import 'package:brilliant/ui/widgets/hoja_de_pantalla.dart';
import 'package:brilliant/ui/widgets/lista_por_paginas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pantallas/ayudantes_pantallas.dart';

const _clave = 'lista';

/// Una lista de [total] filas de 52 dp en una caja de [alto] dp.
Widget _lista({
  required int total,
  required double alto,
  Widget? fija,
  String? Function(int)? faltan,
  void Function(int, int)? necesita,
  ControladorDePaginas? controlador,
  bool reducir = false,
  VoidCallback? alReintentar,
}) {
  return MaterialApp(
    theme: temaBrilliant(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reducir, size: const Size(360, 800)),
      child: Scaffold(
        body: SizedBox(
          height: alto,
          child: ListaPorPaginas<String>(
            clave: _clave,
            total: total,
            elemento: (i) => faltan?.call(i) == null && faltan != null ? null : 'fila $i',
            necesita: necesita,
            fijaAbajo: fija,
            controlador: controlador,
            alReintentar: alReintentar,
            vacia: const Text('No hay nadie'),
            fila: (context, texto, i) => Text(texto, key: ValueKey('f$i')),
          ),
        ),
      ),
    ),
  );
}

int _filasVisibles(WidgetTester tester) => find.byKey(const ValueKey('$_clave-lista')).evaluate().isEmpty
    ? 0
    : tester
        .widgetList(find.descendant(of: find.byKey(const ValueKey('$_clave-lista')), matching: find.byType(SizedBox)))
        .length;

void main() {
  group('ListaPorPaginas', () {
    testWidgets('muestra tantas filas como quepan, con el paginador "1 de n"', (tester) async {
      // 5 filas de 52 + el paginador de 44.
      await tester.pumpWidget(_lista(total: 23, alto: 52 * 5 + 44));

      for (var i = 0; i < 5; i++) {
        expect(find.byKey(ValueKey('f$i')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('f5')), findsNothing);
      expect(find.byKey(const ValueKey('$_clave-pagina')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '1 de 5');
      expect(nadaSeDesplaza(tester), isTrue);
    });

    testWidgets('si todo cabe en una página, no hay flechas', (tester) async {
      await tester.pumpWidget(_lista(total: 4, alto: 52 * 5 + 44));

      expect(find.byKey(const ValueKey('f3')), findsOneWidget);
      expect(find.byKey(const ValueKey('$_clave-siguiente')), findsNothing);
    });

    testWidgets('siguiente y anterior cambian de página, y en los extremos no se puede seguir', (tester) async {
      await tester.pumpWidget(_lista(total: 12, alto: 52 * 5 + 44));
      IconButton boton(String nombre) => tester.widget<IconButton>(find.byKey(ValueKey('$_clave-$nombre')));
      expect(boton('anterior').onPressed, isNull);

      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(find.byKey(const ValueKey('f5')), findsOneWidget);
      expect(find.byKey(const ValueKey('f0')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '2 de 3');

      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(find.byKey(const ValueKey('f11')), findsOneWidget);
      expect(find.byKey(const ValueKey('f12')), findsNothing);
      expect(boton('siguiente').onPressed, isNull, reason: 'la última');

      await tocar(tester, find.byKey(const ValueKey('$_clave-anterior')));
      expect(find.byKey(const ValueKey('f5')), findsOneWidget);
    });

    testWidgets('un deslizamiento del dedo pasa de página', (tester) async {
      await tester.pumpWidget(_lista(total: 12, alto: 52 * 5 + 44));

      await tester.fling(find.byKey(const ValueKey('f1')), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('f5')), findsOneWidget);

      await tester.fling(find.byKey(const ValueKey('f6')), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('f0')), findsOneWidget);
    });

    testWidgets('la fila fija queda abajo, separada por una línea, y le quita lugar a la lista', (tester) async {
      await tester.pumpWidget(
        _lista(total: 23, alto: 52 * 5 + 44 + 52 + LineaDeTinta.alto, fija: const Text('tú', key: ValueKey('mia'))),
      );

      expect(find.byKey(const ValueKey('f4')), findsOneWidget);
      expect(find.byKey(const ValueKey('f5')), findsNothing, reason: 'cinco filas y la fija');
      expect(find.byKey(const ValueKey('mia')), findsOneWidget);
      expect(find.byType(LineaDeTinta), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('mia'))).dy, greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('f4'))).dy));
      expect(nadaSeDesplaza(tester), isTrue);
    });

    testWidgets('sin filas, muestra lo vacío', (tester) async {
      await tester.pumpWidget(_lista(total: 0, alto: 300));

      expect(find.text('No hay nadie'), findsOneWidget);
    });

    testWidgets('las filas que no están cargadas se ven vacías y se pide el rango de la página una sola vez',
        (tester) async {
      final pedidos = <(int, int)>[];
      await tester.pumpWidget(
        _lista(
          total: 12,
          alto: 52 * 5 + 44,
          faltan: (i) => i < 5 ? 'esta' : null,
          necesita: (desde, hasta) => pedidos.add((desde, hasta)),
        ),
      );
      expect(pedidos, isEmpty, reason: 'la primera página está completa');

      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(find.text('…'), findsNWidgets(5));
      expect(pedidos, [(5, 10)]);

      await tester.pump();
      await tester.pump();
      expect(pedidos, [(5, 10)], reason: 'no lo vuelve a pedir mientras sigue en la misma página');
    });

    testWidgets('si la página no se pudo traer, la primera fila que falta lo dice y deja intentar de nuevo', (
      tester,
    ) async {
      final pedidos = <(int, int)>[];
      var reintentos = 0;
      Widget lista({required bool conError}) => _lista(
        total: 12,
        alto: 52 * 5 + 44,
        faltan: (i) => i < 5 ? 'esta' : null,
        necesita: (desde, hasta) => pedidos.add((desde, hasta)),
        alReintentar: conError ? () => reintentos++ : null,
      );
      await tester.pumpWidget(lista(conError: false));
      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(pedidos, [(5, 10)]);

      // El pedido falló: quien trae las filas avisa con `alReintentar`.
      await tester.pumpWidget(lista(conError: true));
      expect(find.text('No se pudo cargar.'), findsOneWidget);
      expect(find.text('…'), findsNWidgets(4), reason: 'solo la primera que falta lo dice');
      expect(nadaSeDesplaza(tester), isTrue);

      await tocar(tester, find.byKey(const ValueKey('$_clave-reintentar')));
      expect(reintentos, 1);

      // Al reintentar se limpia el error: la lista vuelve a pedir la misma página (antes no la pedía
      // otra vez porque ya la había pedido).
      await tester.pumpWidget(lista(conError: false));
      await tester.pump();
      expect(pedidos.last, (5, 10));
      expect(pedidos.length, greaterThan(1));
      expect(find.text('No se pudo cargar.'), findsNothing);
    });

    testWidgets('deslizar más allá de la última o de la primera página no hace nada, ni la animación', (tester) async {
      await tester.pumpWidget(_lista(total: 12, alto: 52 * 5 + 44));
      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '3 de 3');

      await tester.fling(find.byKey(const ValueKey('f10')), const Offset(-300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.hasRunningAnimations, isFalse, reason: 'antes parpadeaba sin cambiar de página');
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '3 de 3');

      await tester.pumpAndSettle();
      await tocar(tester, find.byKey(const ValueKey('$_clave-anterior')));
      await tocar(tester, find.byKey(const ValueKey('$_clave-anterior')));
      await tester.fling(find.byKey(const ValueKey('f1')), const Offset(300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '1 de 3');
    });

    testWidgets('si cambia el alto (el teclado), conserva la fila de arriba y recalcula la página', (tester) async {
      await tester.pumpWidget(_lista(total: 40, alto: 52 * 5 + 44));
      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      await tocar(tester, find.byKey(const ValueKey('$_clave-siguiente')));
      expect(find.byKey(const ValueKey('f10')), findsOneWidget);

      await tester.pumpWidget(_lista(total: 40, alto: 52 * 3 + 44));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('f9')), findsOneWidget, reason: 'páginas de 3: la 4.ª empieza en la 9');
      expect(find.byKey(const ValueKey('f10')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con el texto grande, las filas ocupan más y caben menos', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: temaBrilliant(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: SizedBox(
                height: 52 * 1.5 * 3 + 44,
                child: ListaPorPaginas<String>(
                  clave: _clave,
                  total: 20,
                  elemento: (i) => 'fila $i',
                  fila: (context, texto, i) => Text(texto, key: ValueKey('f$i')),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('f2')), findsOneWidget);
      expect(find.byKey(const ValueKey('f3')), findsNothing);
    });

    testWidgets('el controlador lleva a la página donde está una fila', (tester) async {
      final controlador = ControladorDePaginas();
      await tester.pumpWidget(_lista(total: 40, alto: 52 * 5 + 44, controlador: controlador));

      controlador.irAlIndice(23);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('f23')), findsOneWidget);
      expect(find.byKey(const ValueKey('f20')), findsOneWidget, reason: 'la página 5 va de la 20 a la 24');
      expect(tester.widget<Text>(find.byKey(const ValueKey('$_clave-pagina'))).data, '5 de 8');
    });

    testWidgets('pasar de página anima y queda quieta; con movimiento reducido no hay nada pendiente', (tester) async {
      await tester.pumpWidget(_lista(total: 12, alto: 52 * 5 + 44));
      await tester.tap(find.byKey(const ValueKey('$_clave-siguiente')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.hasRunningAnimations, isTrue, reason: 'el cambio de página se anima');
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(_lista(total: 12, alto: 52 * 5 + 44, reducir: true));
      await tester.tap(find.byKey(const ValueKey('$_clave-anterior')));
      await tester.pump();
      // Cambió de página de una vez: la lista no empieza invisible ni corrida.
      final opacidad = tester.widget<Opacity>(
        find.ancestor(of: find.byKey(const ValueKey('$_clave-lista')), matching: find.byType(Opacity)).first,
      );
      expect(opacidad.opacity, 1);
      expect(find.byKey(const ValueKey('f0')), findsOneWidget);
      expect(_filasVisibles(tester), greaterThan(0));
    });
  });
}
