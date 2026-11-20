import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../cuenta/ayudantes_cuenta.dart';
import '../../ayudantes_pantallas.dart';

void main() {
  testWidgets('PantallaEntrar: sin servidor no se puede entrar con la cuenta (la cara es la '
      'de sin conexión, y lo dice el indicador), y cuando el servidor aparece, la cara pasa '
      'sola a la de la cuenta y se entra', (tester) async {
    final servidor = ServidorFalso()
      ..apagado = true
      ..cuentas['ana'] = contrasenaDePrueba;
    await abrirApp(
      tester,
      servidor: servidor,
      conSesion: false,
      revisarCada: const Duration(seconds: 2),
    );

    expect(find.byKey(const ValueKey('campo-contrasena')), findsNothing);
    expect(botonEntrar, findsNothing);
    // Lo dice el indicador, una sola vez.
    expect(indicadorDelServidor(tester), startsWith('Sin servidor'));

    servidor.apagado = false;
    await pasarSegundos(tester, 3);

    expect(habilitado(tester, botonEntrar), isTrue);
    expect(indicadorDelServidor(tester), startsWith('Servidor disponible'));
    await entrarCon(tester, 'ana', contrasenaDePrueba);
    expect(inicioEnLinea, findsOneWidget);
  });
}
