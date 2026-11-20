import 'package:brilliant/cuenta/modo_de_juego.dart';
import 'package:brilliant/ui/pantallas/pantalla_entrar.dart';
import 'package:brilliant/ui/widgets/indicador_del_servidor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../cuenta/ayudantes_cuenta.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

/// Pasar de un modo al otro lo decide el jugador: nada cambia solo.
void main() {
  final enlaceSinConexion = find.byKey(const ValueKey('boton-jugar-sin-conexion'));

  testWidgets('En línea, "Mi cuenta" > "Jugar sin conexión" cierra la sesión de la cuenta y '
      'entra sin conexión con el mismo nombre', (tester) async {
    final servidor = ServidorFalso();
    final almacen = AlmacenEnMemoria(servidor.sesionIniciada('ana'));
    await abrirApp(tester, servidor: servidor, almacen: almacen);

    await tocar(tester, botonMiCuenta);
    await tocar(tester, enlaceSinConexion);

    expect(find.text('Elige un mapa'), findsOneWidget);
    expect(almacen.sesion, isNull);
    expect(almacen.nombreSinConexion, 'ana');
    expect(servidor.sesiones, isEmpty, reason: 'la sesión se cerró en el servidor');
  });

  testWidgets('Sin servidor, pasar a sin conexión deja el cierre de la sesión pendiente, y '
      'entra igual', (tester) async {
    final servidor = ServidorFalso();
    final almacen = AlmacenEnMemoria(servidor.sesionIniciada('ana'));
    await abrirApp(tester, servidor: servidor, almacen: almacen);
    servidor.apagado = true;

    await tocar(tester, botonMiCuenta);
    await tocar(tester, enlaceSinConexion);

    expect(find.text('Elige un mapa'), findsOneWidget);
    expect(almacen.porCerrar.map((s) => s.usuario), ['ana']);
  });

  testWidgets('En línea, si el servidor no contesta, el inicio muestra "Jugar sin conexión" '
      '(no cambia solo); con servidor, no', (tester) async {
    final servidor = ServidorFalso();
    await abrirApp(tester, servidor: servidor, salas: SalasFalsas());
    expect(enlaceSinConexion, findsNothing);

    servidor.apagado = true;
    await revisarElServidor(tester);

    expect(inicioEnLinea, findsOneWidget, reason: 'sigue en línea');
    expect(enlaceSinConexion, findsOneWidget);
    await tocar(tester, enlaceSinConexion);
    expect(find.text('Elige un mapa'), findsOneWidget);
  });

  testWidgets('Sin conexión el servidor no se busca solo, salvo en "Tu nombre": ahí se nota '
      'cuando aparece', (tester) async {
    final servidor = ServidorFalso()..apagado = true;
    await abrirApp(
      tester,
      servidor: servidor,
      sinConexion: true,
      revisarCada: const Duration(seconds: 2),
    );

    // En "Elige un mapa", nada.
    final antes = servidor.intentados.length;
    await pasarSegundos(tester, 6);
    expect(servidor.intentados.length, antes);

    // En "Tu nombre", sí.
    await tocar(tester, botonMiCuenta);
    expect(indicadorDelServidor(tester), startsWith('Sin servidor'));
    servidor.apagado = false;
    await pasarSegundos(tester, 3);
    expect(indicadorDelServidor(tester), startsWith('Servidor disponible'));

    // Y al volver, otra vez nada.
    servidor.apagado = true;
    await tester.pageBack();
    await tester.pumpAndSettle();
    final despues = servidor.intentados.length;
    await pasarSegundos(tester, 6);
    expect(servidor.intentados.length, despues);
  });

  testWidgets('Sin conexión, "Tu nombre" cambia el nombre, y "Iniciar sesión" vuelve a '
      '"Entrar" en la cara de la cuenta', (tester) async {
    final almacen = AlmacenEnMemoria()
      ..nombreSinConexion = 'beto'
      ..ultimoModo = ModoDeJuego.sinConexion;
    await abrirApp(tester, almacen: almacen);

    await tocar(tester, botonMiCuenta);
    await escribir(tester, 'campo-nombre', 'carla');
    await tocar(tester, find.byKey(const ValueKey('boton-guardar-nombre')));
    expect(almacen.nombreSinConexion, 'carla');
    expect(find.byKey(const ValueKey('usuario-de-la-sesion')), findsOneWidget);

    await tocar(tester, find.byKey(const ValueKey('boton-iniciar-sesion')));
    expect(find.byType(PantallaEntrar), findsOneWidget);
    expect(find.byKey(const ValueKey('campo-contrasena')), findsOneWidget);
    expect(almacen.nombreSinConexion, isNull);
    expect(indicadorDelServidor(tester), startsWith('Servidor disponible'));
    expect(find.byType(IndicadorDelServidor), findsOneWidget);
  });
}
