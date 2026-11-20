import 'dart:async';

import 'package:brilliant/cuenta/modo_de_juego.dart';
import 'package:brilliant/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../cuenta/ayudantes_cuenta.dart';
import '../../ayudantes_pantallas.dart';

/// "Entrar" tiene dos caras: la de la cuenta (en línea) si hay servidor, y la de sin
/// conexión si no. "Buscando…" nunca la cambia: mientras tanto se ve la del último modo.
void main() {
  final campoContrasena = find.byKey(const ValueKey('campo-contrasena'));
  final botonSinConexion = find.widgetWithText(FilledButton, 'Jugar sin conexión');

  testWidgets('Con servidor, la cara de la cuenta: contraseña, "Entrar", crear la cuenta y, '
      'discreto, "Jugar sin conexión"', (tester) async {
    await abrirApp(tester, conSesion: false);

    expect(campoContrasena, findsOneWidget);
    expect(botonEntrar, findsOneWidget);
    expect(enlaceCrearCuenta, findsOneWidget);
    expect(find.byKey(const ValueKey('enlace-sin-conexion')), findsOneWidget);
    expect(botonSinConexion, findsNothing);
  });

  testWidgets('Sin servidor, la cara de sin conexión: solo el nombre y "Jugar sin conexión", '
      'sin contraseña ni crear la cuenta', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, conSesion: false);

    expect(find.byKey(const ValueKey('campo-usuario')), findsOneWidget);
    expect(campoContrasena, findsNothing);
    expect(botonSinConexion, findsOneWidget);
    expect(enlaceCrearCuenta, findsNothing);
    expect(find.text('Iniciar sesión'), findsNothing);
    expect(indicadorDelServidor(tester), startsWith('Sin servidor'));
  });

  for (final (ultimo, conContrasena) in [
    (ModoDeJuego.enLinea, true),
    (ModoDeJuego.sinConexion, false),
  ]) {
    testWidgets('Mientras busca el servidor se ve la cara del último modo ($ultimo), y no '
        'cambia hasta saber', (tester) async {
      final servidor = ServidorFalso();
      final soltar = Completer<void>();
      servidor.esperaAntesDeContestar = soltar.future;
      // Sin `abrirApp`, que deja correr el reloj hasta que la búsqueda se rinde.
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BrilliantApp(
          cuentas: servidor.cliente(),
          almacen: AlmacenEnMemoria()..ultimoModo = ultimo,
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(indicadorDelServidor(tester), startsWith('Buscando'));
      expect(campoContrasena, conContrasena ? findsOneWidget : findsNothing);

      servidor.esperaAntesDeContestar = null;
      soltar.complete();
      await tester.pumpAndSettle();
      expect(campoContrasena, findsOneWidget, reason: 'con servidor, la de la cuenta');
    });
  }

  testWidgets('Sin conexión, cuando aparece un servidor, la cara pasa sola a la de la cuenta '
      'y el enlace "Iniciar sesión" no hace falta', (tester) async {
    final servidor = ServidorFalso()..apagado = true;
    await abrirApp(
      tester,
      servidor: servidor,
      conSesion: false,
      revisarCada: const Duration(seconds: 2),
    );
    expect(campoContrasena, findsNothing);

    servidor.apagado = false;
    await pasarSegundos(tester, 3);

    expect(campoContrasena, findsOneWidget);
    expect(botonEntrar, findsOneWidget);
  });
}
