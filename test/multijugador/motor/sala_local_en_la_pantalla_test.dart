import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/cliente_salas_local.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:brilliant/multijugador/sala_bloc.dart';
import 'package:brilliant/multijugador/sala_event.dart';
import 'package:brilliant/ui/pantallas/multijugador/pantalla_multijugador.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../ui/pantallas/ayudantes_pantallas.dart';
import 'ayudantes_motor.dart';

/// Una sala que vive en el celular, con las pantallas de siempre: el `SalaBloc` la retoma
/// por su código, y la pantalla del multijugador arranca dentro de ella.
void main() {
  test('El SalaBloc retoma una sala que ya existe y pregunta por ella', () async {
    final banco = Banco(tiempos: const TiemposDeSala.sinLimites());
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    final bloc = SalaBloc(ClienteSalasLocal(banco.motor, 'ana'), intervalo: null)
      ..add(SalaRetomada(codigo));
    addTearDown(bloc.close);

    await bloc.stream.firstWhere((s) => s.enSala);
    expect(bloc.state.vista!.codigo, codigo);
    expect(bloc.state.vista!.estado, EstadoDeSala.preparando);

    // Lo que pasa en la sala se ve al preguntar, como con el servidor.
    banco.motor.preparar(codigo, 'beto', reparto);
    bloc.add(const Preguntar());
    await bloc.stream.firstWhere(
      (s) => s.vista!.jugadores.any((j) => j.usuario == 'beto' && j.listo),
    );
  });

  testWidgets('La pantalla del multijugador arranca en el reparto de una sala local, sin '
      'cuenta regresiva si no hay límites', (tester) async {
    final banco = Banco(tiempos: const TiemposDeSala.sinLimites());
    final codigo = banco.empezarPreparacion(['ana', 'beto']);
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: PantallaMultijugador(
          salas: ClienteSalasLocal(banco.motor, 'ana'),
          codigoInicial: codigo,
          intervalo: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Toca una casilla con estrella y elige su número.'), findsOneWidget);
    expect(find.textContaining('Quedan'), findsNothing);

    await tocar(tester, find.widgetWithText(TextButton, 'Aleatorio'));
    await tocar(tester, find.widgetWithText(FilledButton, 'Inicio'));
    expect(banco.yo(codigo, 'ana')['preparado'], isTrue);
  });
}
