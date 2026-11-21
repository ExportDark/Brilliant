import 'package:brilliant/ui/widgets/dado_widget.dart';
import 'package:brilliant/ui/widgets/piezas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../cuenta/ayudantes_cuenta.dart';
import '../../multijugador/ayudantes_salas.dart';
import '../pantallas/ayudantes_pantallas.dart';

/// Toca [objetivo] como un dedo de verdad: lo apoya, lo deja [cuadros] cuadros (un dedo
/// queda apoyado unos 100 ms) y recién entonces lo levanta. `tester.tap` levanta el dedo
/// sin dibujar ningún cuadro en el medio, y así no se ve lo que pasa mientras está apoyado.
Future<void> tocarConElDedo(
  WidgetTester tester,
  Finder objetivo, {
  int cuadros = 6,
}) async {
  await tester.ensureVisible(objetivo);
  await tester.pump();
  final dedo = await tester.startGesture(tester.getCenter(objetivo));
  for (var i = 0; i < cuadros; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await dedo.up();
  await tester.pump();
}

void main() {
  testWidgets(
    'Un botón que se aplasta responde a un solo toque, aunque el dedo quede apoyado '
    'unos cuadros (antes se perdía el toque al aplastarse: había que tocar dos veces)',
    (tester) async {
      var toques = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PiezaPresionable(
                child: FilledButton(
                  onPressed: () => toques++,
                  child: const Text('Entrar'),
                ),
              ),
            ),
          ),
        ),
      );

      await tocarConElDedo(tester, find.text('Entrar'));
      expect(toques, 1);

      // Pasado el rebote, otra vez.
      await tester.pumpAndSettle();
      await tocarConElDedo(tester, find.text('Entrar'));
      expect(toques, 2);
    },
  );

  testWidgets('"Entrar" entra con un solo toque', (tester) async {
    final servidor = ServidorFalso()..cuentas['ana'] = contrasenaDePrueba;
    await abrirApp(tester, servidor: servidor, conSesion: false);
    await tester.pumpAndSettle();
    await escribir(tester, 'campo-usuario', 'ana');
    await escribir(tester, 'campo-contrasena', contrasenaDePrueba);

    await tocarConElDedo(tester, botonEntrar);
    await tester.pumpAndSettle();

    expect(inicioEnLinea, findsOneWidget);
  });

  testWidgets('En línea, un dado que está cayendo se elige de ancla con un solo toque', (
    tester,
  ) async {
    final salas = SalasFalsas();
    await abrirSalaSola(tester, salas);
    await crearSala(tester, salas, vistaDePrueba());
    salas.vista = partidaEnJuego(version: 9);
    await pasarSegundos(tester, 1);

    // La ronda nueva: los dados caen otra vez.
    salas.vista = vistaDePrueba(
      version: 10,
      estado: 'jugando',
      ronda: 2,
      dados: const [2, 5],
      segundosRestantes: 60,
      tablero: const {'E1': 1, 'A3': 3, 'C4': 4, 'F5': 5, 'B6': 6, 'E7': 2, 'D1': 3},
      jugadas: const [
        {'ancla': 2, 'valor': 5, 'casillas': ['D2']},
        {'ancla': 5, 'valor': 2, 'casillas': ['F4']},
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    // El dado todavía está cayendo, aplastado: mientras el dedo está apoyado (unos 0,3 s,
    // todavía un toque y no una pulsación larga) termina de asentarse.
    await tester.pump(const Duration(milliseconds: 300));

    await tocarConElDedo(tester, dadoEn(1), cuadros: 20);
    await tester.pumpAndSettle();

    expect(tester.widget<DadoWidget>(dadoEn(1)).anclado, isTrue);
  });
}
