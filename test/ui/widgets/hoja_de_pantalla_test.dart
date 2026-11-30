import 'package:brilliant/ui/tema.dart';
import 'package:brilliant/ui/widgets/hoja_de_pantalla.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pantallas/ayudantes_pantallas.dart';

Future<void> _abrir(
  WidgetTester tester,
  Size tamano,
  Widget hoja, {
  EdgeInsets zonaSegura = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: zonaSegura.top, bottom: zonaSegura.bottom);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: temaBrilliant(), home: Scaffold(body: hoja)));
  await tester.pumpAndSettle();
}

Widget _fijo(String clave, double alto) =>
    SizedBox(key: ValueKey(clave), height: alto, child: const ColoredBox(color: Colors.red));

void main() {
  group('HojaDePantalla', () {
    testWidgets('llena el alto: la parte flexible se queda con lo que sobra y el pie queda abajo', (tester) async {
      await _abrir(
        tester,
        const Size(360, 800),
        HojaDePantalla(
          cuerpo: [
            _fijo('arriba', 100),
            const ParteFlexible(minimo: 50, child: ColoredBox(key: ValueKey('flexible'), color: Colors.blue)),
            _fijo('abajo', 40),
          ],
          pie: SizedBox(key: const ValueKey('pie'), height: 58, child: Container(color: Colors.green)),
        ),
      );

      final hoja = tester.getRect(find.byType(Material).last);
      final flexible = tester.getRect(find.byKey(const ValueKey('flexible')));
      final arriba = tester.getRect(find.byKey(const ValueKey('arriba')));
      final abajo = tester.getRect(find.byKey(const ValueKey('abajo')));
      final pie = tester.getRect(find.byKey(const ValueKey('pie')));

      expect(flexible.top, arriba.bottom, reason: 'sigue al de arriba');
      expect(abajo.top, flexible.bottom, reason: 'y lo de después va justo debajo');
      expect(flexible.height, greaterThan(400), reason: 'se queda con lo que sobra');
      expect(pie.bottom, lessThan(hoja.bottom), reason: 'el pie está dentro de la hoja');
      expect(hoja.bottom - pie.bottom, lessThan(30), reason: 'y pegado a su borde de abajo');
      expect(abajo.bottom, lessThan(pie.top), reason: 'sin pisarse');
      expect(nadaSeDesplaza(tester), isTrue);
    });

    testWidgets('sin parte flexible, el pie igual queda abajo y no hay nada que desplazar', (tester) async {
      await _abrir(
        tester,
        const Size(360, 800),
        HojaDePantalla(
          cuerpo: [_fijo('uno', 80)],
          pie: SizedBox(key: const ValueKey('pie'), height: 58, child: Container(color: Colors.green)),
        ),
      );

      final hoja = tester.getRect(find.byType(Material).last);
      expect(tester.getRect(find.byKey(const ValueKey('pie'))).bottom, greaterThan(hoja.bottom - 30));
      expect(nadaSeDesplaza(tester), isTrue);
    });

    testWidgets('si no cabe, se desliza dentro de la hoja y el pie sigue fijo a la vista, sin desbordar', (tester) async {
      await _abrir(
        tester,
        const Size(320, 400),
        HojaDePantalla(
          cuerpo: [
            _fijo('arriba', 200),
            const ParteFlexible(minimo: 180, child: ColoredBox(key: ValueKey('flexible'), color: Colors.blue)),
          ],
          pie: SizedBox(key: const ValueKey('pie'), height: 58, child: Container(color: Colors.green)),
        ),
      );

      expect(tester.takeException(), isNull);
      final desplazable = tester.state<ScrollableState>(find.byType(Scrollable).first);
      expect(desplazable.position.maxScrollExtent, greaterThan(0), reason: 'no cabe: se desliza');
      expect(tester.getRect(find.byKey(const ValueKey('pie'))).bottom, lessThan(400), reason: 'el pie sigue a la vista');
      // La parte flexible no se achica por debajo de su mínimo.
      expect(tester.getRect(find.byKey(const ValueKey('flexible'))).height, 180);
    });

    testWidgets('la parte flexible puede llevar un LayoutBuilder: se arma de una sola pasada', (tester) async {
      double? alto;
      await _abrir(
        tester,
        const Size(360, 800),
        HojaDePantalla(
          cuerpo: [
            _fijo('arriba', 100),
            ParteFlexible(
              child: LayoutBuilder(
                builder: (context, restricciones) {
                  alto = restricciones.maxHeight;
                  return const SizedBox.expand();
                },
              ),
            ),
          ],
        ),
      );

      expect(alto, isNotNull);
      expect(alto, greaterThan(500));
      expect(tester.takeException(), isNull);
    });

    testWidgets('con la barra extendida, la hoja termina arriba de la tira y deja lo que sobresale la ficha', (tester) async {
      await _abrir(
        tester,
        const Size(360, 800),
        // Como el cuerpo de un Scaffold con extendBody: ve la barra como relleno de abajo.
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 800), padding: EdgeInsets.only(bottom: 62 + 22 + 24)),
          child: HojaDePantalla(
            sobresaleLaBarra: 22,
            cuerpo: [_fijo('uno', 50)],
            pie: SizedBox(key: const ValueKey('pie'), height: 58, child: Container(color: Colors.green)),
          ),
        ),
      );

      final hoja = tester.getRect(find.byType(Material).last);
      // La tira de la barra ocupa 62 + 24 de zona segura desde abajo.
      expect(hoja.bottom, lessThanOrEqualTo(800 - 62 - 24 - 2));
      // Y el pie no queda tapado por lo que sobresale la ficha: está más arriba que ese pedazo.
      expect(tester.getRect(find.byKey(const ValueKey('pie'))).bottom, lessThan(hoja.bottom - 10));
    });
  });

  group('LineaDeTinta y Seccion', () {
    testWidgets('la línea mide lo que dice y la sección pone su etiqueta y su acción', (tester) async {
      await _abrir(
        tester,
        const Size(360, 800),
        const Column(
          children: [
            Seccion(etiqueta: 'Los mejores', accion: Text('Ver todo'), child: SizedBox(height: 20)),
            LineaDeTinta(),
          ],
        ),
      );

      expect(find.text('Los mejores'), findsOneWidget);
      expect(find.text('Ver todo'), findsOneWidget);
      expect(tester.getSize(find.byType(LineaDeTinta)).height, LineaDeTinta.alto);
    });
  });
}
