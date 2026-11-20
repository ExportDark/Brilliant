import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/ui/pantallas/multijugador/pantalla_multijugador.dart';
import 'package:brilliant/ui/pantallas/pantalla_eleccion_de_mapa.dart';

import '../ui/pantallas/ayudantes_pantallas.dart';

void main() {
  testWidgets('BrilliantApp: sin conexión, con el nombre guardado, la app arranca en elegir '
      'el mapa', (tester) async {
    await abrirApp(tester, sinConexion: true);

    expect(find.byType(PantallaEleccionDeMapa), findsOneWidget);
    expect(find.text('Elige un mapa'), findsOneWidget);
  });

  testWidgets('BrilliantApp: con la sesión de la cuenta guardada, la app arranca en el inicio '
      'en línea (las salas), sin "Elige un mapa"', (tester) async {
    await abrirApp(tester);

    expect(find.byType(PantallaInicioEnLinea), findsOneWidget);
    expect(inicioEnLinea, findsOneWidget);
    expect(find.text('Elige un mapa'), findsNothing);
  });
}
