import 'package:brilliant/cuenta/modo_de_juego.dart';
import 'package:brilliant/cuenta/reglas_de_cuenta.dart';
import 'package:brilliant/ui/pantallas/pantalla_entrar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../cuenta/ayudantes_cuenta.dart';
import '../../ayudantes_pantallas.dart';

/// Sin conexión se entra solo con un nombre: sin contraseña, sin servidor, y sin que se
/// le mande nada.
void main() {
  final botonSinConexion = find.widgetWithText(FilledButton, 'Jugar sin conexión');

  testWidgets('Sin servidor, con un nombre se entra a "Elige un mapa", y no se le pide nada '
      'al servidor', (tester) async {
    final servidor = ServidorFalso()..apagado = true;
    final almacen = AlmacenEnMemoria();
    await abrirApp(tester, servidor: servidor, conSesion: false, almacen: almacen);
    final antes = servidor.intentados.length;

    await escribir(tester, 'campo-usuario', 'beto');
    await tocar(tester, botonSinConexion);

    expect(find.text('Elige un mapa'), findsOneWidget);
    expect(almacen.nombreSinConexion, 'beto');
    expect(almacen.ultimoModo, ModoDeJuego.sinConexion);
    expect(servidor.intentados.length, antes);
  });

  testWidgets('Enter en el nombre también entra', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, conSesion: false);

    await escribir(tester, 'campo-usuario', 'beto');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('Elige un mapa'), findsOneWidget);
  });

  testWidgets('El nombre sigue las reglas del usuario de una cuenta, con el mismo mensaje bajo '
      'el campo', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, conSesion: false);

    await escribir(tester, 'campo-usuario', 'b');
    await tocar(tester, botonSinConexion);
    expect(find.byType(PantallaEntrar), findsOneWidget);
    expect(errorDelCampo(tester, 'campo-usuario'), usuarioDeOtroLargo);

    await escribir(tester, 'campo-usuario', 'josé');
    await tocar(tester, botonSinConexion);
    expect(errorDelCampo(tester, 'campo-usuario'), usuarioConCaracteresRaros);
  });

  testWidgets('Al reabrir, se entra directo sin conexión, con el mismo nombre', (tester) async {
    final almacen = AlmacenEnMemoria()
      ..nombreSinConexion = 'beto'
      ..ultimoModo = ModoDeJuego.sinConexion;
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, almacen: almacen);

    expect(find.text('Elige un mapa'), findsOneWidget);
    await tocar(tester, botonMiCuenta);
    expect(find.byKey(const ValueKey('usuario-de-la-sesion')), findsOneWidget);
    expect(find.text('beto'), findsWidgets);
  });

  testWidgets('Con un servidor disponible, el enlace "Jugar sin conexión" lleva a la misma '
      'entrada, con el usuario escrito', (tester) async {
    await abrirApp(tester, conSesion: false);
    await escribir(tester, 'campo-usuario', 'beto');

    await tocar(tester, find.byKey(const ValueKey('enlace-sin-conexion')));
    await tocar(tester, botonSinConexion);

    expect(find.text('Elige un mapa'), findsOneWidget);
  });
}
