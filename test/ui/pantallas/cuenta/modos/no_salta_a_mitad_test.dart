import 'dart:async';

import 'package:brilliant/cuenta/servidor_cubit.dart';
import 'package:brilliant/ui/widgets/indicador_del_servidor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../cuenta/ayudantes_cuenta.dart';
import '../../ayudantes_pantallas.dart';

/// La cara de "Entrar" cambia sin saltos: nunca a mitad de algo, sin perder lo escrito, y
/// lo que el jugador eligió con un enlace se respeta.
void main() {
  final campoContrasena = find.byKey(const ValueKey('campo-contrasena'));
  final campoUsuario = find.byKey(const ValueKey('campo-usuario'));

  Future<void> revisar(WidgetTester tester) => revisarElServidor(tester);

  String escrito(WidgetTester tester) => tester
      .widget<EditableText>(find.descendant(of: campoUsuario, matching: find.byType(EditableText)))
      .controller
      .text;

  bool conFoco(WidgetTester tester) => tester
      .widget<EditableText>(find.descendant(of: campoUsuario, matching: find.byType(EditableText)))
      .focusNode
      .hasFocus;

  testWidgets('Con la contraseña escrita, si el servidor se va, la cara no cambia: "Entrar" se '
      'apaga y "Jugar sin conexión" está a mano', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, servidor: servidor, conSesion: false);
    await escribir(tester, 'campo-usuario', 'ana');
    await escribir(tester, 'campo-contrasena', contrasenaDePrueba);

    servidor.apagado = true;
    await revisar(tester);

    expect(campoContrasena, findsOneWidget);
    expect(habilitado(tester, botonEntrar), isFalse);
    expect(find.byKey(const ValueKey('enlace-sin-conexion')), findsOneWidget);
  });

  testWidgets('Sin la contraseña escrita, si el servidor se va, pasa a sin conexión, con el '
      'usuario escrito', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, servidor: servidor, conSesion: false);
    await escribir(tester, 'campo-usuario', 'ana');

    servidor.apagado = true;
    await revisar(tester);

    expect(campoContrasena, findsNothing);
    expect(escrito(tester), 'ana');
  });

  testWidgets('Al pasar de cara, el campo "Usuario" es el mismo: no pierde lo escrito ni el '
      'foco', (tester) async {
    final servidor = ServidorFalso()..apagado = true;
    await abrirApp(tester, servidor: servidor, conSesion: false);
    await tester.tap(campoUsuario);
    await escribir(tester, 'campo-usuario', 'beto');
    expect(conFoco(tester), isTrue);

    servidor.apagado = false;
    await revisar(tester);

    expect(campoContrasena, findsOneWidget, reason: 'pasó a la cara de la cuenta');
    expect(escrito(tester), 'beto');
    expect(conFoco(tester), isTrue);
  });

  testWidgets('Si el jugador eligió "Jugar sin conexión" con el enlace, el servidor ya no le '
      'cambia la cara; y con "Iniciar sesión" vuelve', (tester) async {
    await abrirApp(tester, conSesion: false);
    await tocar(tester, find.byKey(const ValueKey('enlace-sin-conexion')));
    expect(campoContrasena, findsNothing);

    await revisar(tester);
    expect(campoContrasena, findsNothing, reason: 'se respeta lo que eligió');

    await tocar(tester, find.byKey(const ValueKey('enlace-iniciar-sesion')));
    expect(campoContrasena, findsOneWidget);
  });

  testWidgets('"Buscando…" nunca cambia la cara', (tester) async {
    final servidor = ServidorFalso()..apagado = true;
    await abrirApp(tester, servidor: servidor, conSesion: false);
    expect(campoContrasena, findsNothing);

    // Una revisión que se queda buscando (el servidor tarda en contestar): la cara sigue
    // igual.
    final soltar = Completer<void>();
    servidor
      ..apagado = false
      ..esperaAntesDeContestar = soltar.future;
    unawaited(
      tester.element(find.byType(IndicadorDelServidor)).read<ServidorCubit>().revisar(),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(indicadorDelServidor(tester), startsWith('Buscando'));
    expect(campoContrasena, findsNothing);

    servidor.esperaAntesDeContestar = null;
    soltar.complete();
    await tester.pumpAndSettle();
  });
}
