import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/main.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/pantallas/pantalla_entrar.dart';

import '../../cuenta/ayudantes_cuenta.dart';
import '../../juego/ayudantes.dart';
import '../pantallas/ayudantes_pantallas.dart';

void main() {
  testWidgets('Camino feliz de las cuentas: crear la cuenta, el inicio en línea, pasar a jugar '
      'sin conexión y volver, cerrar sesión, volver a entrar, reabrir la app y borrar la '
      'cuenta', (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final servidor = ServidorFalso();
    final almacen = AlmacenEnMemoria();
    Future<void> abrirLaApp() async {
      await tester.pumpWidget(
        BrilliantApp(cuentas: servidor.cliente(), almacen: almacen, tirarDado: dadoConCaras([4, 3])),
      );
      await tester.pumpAndSettle();
    }

    // 1. Sin cuenta, la app pide entrar.
    await abrirLaApp();
    expect(find.byType(PantallaEntrar), findsOneWidget);

    // 2. Crear la cuenta lleva directo al inicio en línea: las salas, sin "Elige un mapa".
    await tocar(tester, enlaceCrearCuenta);
    await escribir(tester, 'campo-usuario-nuevo', 'carla');
    await escribir(tester, 'campo-contrasena-nueva', contrasenaDePrueba);
    await escribir(tester, 'campo-contrasena-repetida', contrasenaDePrueba);
    await tocar(tester, botonCrearCuenta);
    expect(inicioEnLinea, findsOneWidget);
    expect(find.text('Elige un mapa'), findsNothing);

    // 3. Para jugar solo, se pasa a sin conexión desde "Mi cuenta": con el mismo nombre, y
    //    la sesión de la cuenta se cierra.
    await tocar(tester, botonMiCuenta);
    await tocar(tester, find.widgetWithText(TextButton, 'Jugar sin conexión'));
    expect(find.text('Elige un mapa'), findsOneWidget);
    expect(almacen.sesion, isNull);
    await tocar(tester, tarjetaDe(nivel1));
    await tocar(tester, find.widgetWithText(TextButton, 'Aleatorio'));
    await tocar(tester, find.widgetWithText(FilledButton, 'Inicio'));
    await tocar(tester, botonTirar);
    expect(find.text('Turno 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tocar(tester, find.widgetWithText(FilledButton, 'Salir'));
    expect(find.text('Elige un mapa'), findsOneWidget);

    // 4. "Iniciar sesión" desde "Tu nombre" vuelve a "Entrar", con el nombre escrito.
    await tocar(tester, botonMiCuenta);
    await tocar(tester, find.byKey(const ValueKey('boton-iniciar-sesion')));
    expect(find.byType(PantallaEntrar), findsOneWidget);

    // 5. Volver a entrar con la misma cuenta.
    await entrarCon(tester, 'carla', contrasenaDePrueba);
    expect(inicioEnLinea, findsOneWidget);

    // 6. Cerrar sesión vuelve a "Entrar", sin aviso.
    await tocar(tester, botonMiCuenta);
    await tocar(tester, find.widgetWithText(FilledButton, 'Cerrar sesión'));
    expect(find.byType(PantallaEntrar), findsOneWidget);
    expect(find.byKey(const ValueKey('aviso-de-sesion')), findsNothing);
    await entrarCon(tester, 'carla', contrasenaDePrueba);

    // 7. Al reabrir la app, la sesión se recuerda: no hay que volver a entrar.
    await tester.pumpWidget(const SizedBox());
    await abrirLaApp();
    expect(inicioEnLinea, findsOneWidget);
    expect(find.byType(PantallaEntrar), findsNothing);

    // 8. Borrar la cuenta, confirmando con la contraseña.
    await tocar(tester, botonMiCuenta);
    await tocar(tester, find.widgetWithText(TextButton, 'Borrar cuenta'));
    await escribir(tester, 'campo-contrasena-borrar', contrasenaDePrueba);
    await tocar(tester, find.widgetWithText(FilledButton, 'Borrar cuenta'));
    expect(find.text('Cuenta borrada.'), findsOneWidget);
    expect(servidor.cuentas, isEmpty);
    expect(almacen.sesion, isNull);

    // 9. Con la cuenta borrada ya no se puede entrar.
    await entrarCon(tester, 'carla', contrasenaDePrueba);
    expect(
      find.text('Usuario o contraseña incorrectos.'),
      findsOneWidget,
    );
  });
}
