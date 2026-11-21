import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/pantallas/pantalla_contra_bots.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/dado_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../cuenta/ayudantes_cuenta.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

/// Contra bots, por la pantalla, sin servidor: elegir, repartir, jugar hasta el resultado
/// y "Jugar otra vez"; rendirse a la mitad; y que en línea no existe.
void main() {
  final botonEmpezar = find.byKey(const ValueKey('boton-empezar-contra-bots'));
  final jugarOtraVez = find.byKey(const ValueKey('boton-jugar-otra-vez'));

  Future<void> abrirContraBots(WidgetTester tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);
    await tocar(tester, find.byKey(const ValueKey('boton-multijugador')));
    await tocar(tester, find.byKey(const ValueKey('opcion-contra-bots')));
  }

  /// Juega el turno del jugador por la pantalla: pasa si tiene que pasar, o toca un dado
  /// con jugadas y una casilla iluminada. Devuelve si jugó.
  Future<bool> jugarMiTurno(WidgetTester tester) async {
    final pasar = find.byKey(const ValueKey('boton-pasar'));
    if (pasar.evaluate().isNotEmpty) {
      await tocar(tester, pasar);
      return true;
    }
    for (final indice in [0, 1]) {
      final dado = find.byKey(ValueKey('dado-$indice'));
      if (dado.evaluate().isEmpty || tester.widget<DadoWidget>(dado).alTocar == null) continue;
      await tocar(tester, dado);
      final legales = celdasDibujadasDonde(tester, (c) => c.iluminacion == Iluminacion.posible);
      if (legales.isEmpty) continue;
      await tocar(tester, casillaTocable(legales.first));
      return true;
    }
    return false;
  }

  testWidgets('Sin conexión, "Jugar con otros" > "Contra bots": se elige el mapa, los bots y '
      'la dificultad, y se juega hasta el resultado, sin reloj; "Jugar otra vez" empieza otra',
      (tester) async {
    await abrirContraBots(tester);
    expect(find.text('Las partidas sin conexión no se guardan.'), findsNothing);

    await tocar(tester, tarjetaDe(nivel2));
    await tocar(tester, find.text('3'));
    await tocar(tester, find.text('Difícil'));
    await tocar(tester, botonEmpezar);

    // El reparto, sin cuenta regresiva: arriba, el nombre del mapa (como jugando solo; "Reparte
    // tus números" no cabía en un celular de 360).
    expect(find.text('Prepara tu tablero'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Nivel 2')), findsOneWidget);
    expect(find.textContaining('Quedan'), findsNothing);
    await tocar(tester, find.widgetWithText(TextButton, 'Aleatorio'));
    await tocar(tester, find.widgetWithText(FilledButton, 'Inicio'));
    await pasarSegundos(tester, 3);

    // La partida: los tres bots, con su robot, y sin tiempo en la ronda.
    expect(rondaYTiempo(tester), startsWith('Ronda'));
    expect(rondaYTiempo(tester), isNot(contains(' s')));
    expect(find.byKey(const ValueKey('bot-Tito')), findsOneWidget);
    expect(find.byKey(const ValueKey('bot-Lola')), findsOneWidget);
    expect(find.byKey(const ValueKey('bot-Paco')), findsOneWidget);

    for (var turno = 0; turno < 200 && jugarOtraVez.evaluate().isEmpty; turno++) {
      await jugarMiTurno(tester);
      await pasarSegundos(tester, 3);
    }
    expect(jugarOtraVez, findsOneWidget, reason: 'la partida terminó');
    expect(find.textContaining(RegExp(r'Ganó|¡Ganaste!|Nadie ganó')), findsOneWidget);

    await tocar(tester, jugarOtraVez);
    expect(find.text('Prepara tu tablero'), findsOneWidget, reason: 'otra partida, igual');
  });

  testWidgets('Rendirse contra bots vuelve a "Elige un mapa"', (tester) async {
    await abrirContraBots(tester);
    await tocar(tester, botonEmpezar);
    await tocar(tester, find.widgetWithText(TextButton, 'Aleatorio'));
    await tocar(tester, find.widgetWithText(FilledButton, 'Inicio'));
    await pasarSegundos(tester, 3);

    await tocar(tester, find.byKey(const ValueKey('boton-rendirse')));
    await tocar(tester, find.widgetWithText(FilledButton, 'Rendirme'));
    await pasarSegundos(tester, 1);

    expect(find.text('Elige un mapa'), findsOneWidget);
    expect(find.byType(PantallaContraBots), findsNothing);
  });

  testWidgets('En línea no hay "Contra bots": el inicio es el de las salas del servidor',
      (tester) async {
    await abrirApp(tester, salas: SalasFalsas());
    expect(find.byKey(const ValueKey('opcion-contra-bots')), findsNothing);
    expect(find.byType(PantallaContraBots), findsNothing);
    expect(find.byKey(const ValueKey('boton-multijugador')), findsNothing);
  });
}
