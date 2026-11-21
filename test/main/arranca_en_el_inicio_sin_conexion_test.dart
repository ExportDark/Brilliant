import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/ui/pantallas/multijugador/pantalla_multijugador.dart';
import 'package:brilliant/ui/pantallas/pantalla_inicio_sin_conexion.dart';

import '../ui/pantallas/ayudantes_pantallas.dart';

void main() {
  testWidgets('BrilliantApp: sin conexión, con el nombre guardado, la app arranca en el inicio '
      'sin conexión: contra bots o en la WiFi', (tester) async {
    await abrirApp(tester, sinConexion: true);

    expect(find.byType(PantallaInicioSinConexion), findsOneWidget);
    expect(inicioSinConexion, findsOneWidget);
    expect(find.text('En esta WiFi'), findsOneWidget);
  });

  testWidgets('BrilliantApp: con la sesión de la cuenta guardada, la app arranca en el inicio '
      'en línea (las salas), sin contra bots ni la WiFi', (tester) async {
    await abrirApp(tester);

    expect(find.byType(PantallaInicioEnLinea), findsOneWidget);
    expect(inicioEnLinea, findsOneWidget);
    expect(inicioSinConexion, findsNothing);
  });
}
