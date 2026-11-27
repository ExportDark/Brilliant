import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/multijugador/cola.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../amigos/ayudantes_amigos.dart';
import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

const _deBeto = InvitacionRecibida(de: 'beto', codigo: 'K7M4QX');

final _dialogo = find.byKey(const ValueKey('dialogo-de-invitacion'));
final _unirme = find.byKey(const ValueKey('boton-unirme-a-la-invitacion'));
final _ahoraNo = find.byKey(const ValueKey('boton-ahora-no'));

Future<(AmigosFalsos, SalasFalsas, ColaFalsa)> _abrir(
  WidgetTester tester, {
  AvisosDeAmigos avisos = const AvisosDeAmigos(),
}) async {
  final amigos = AmigosFalsos(avisos: avisos);
  final salas = SalasFalsas();
  final cola = ColaFalsa();
  await abrirApp(tester, salas: salas, clasificacion: ClasificacionFalsa(), cola: cola, amigos: amigos);
  return (amigos, salas, cola);
}

void main() {
  testWidgets('El inicio pregunta por los avisos al abrir y cada 5 segundos', (tester) async {
    final (amigos, _, _) = await _abrir(tester);
    expect(amigos.llamadas.where((l) => l == 'avisos'), hasLength(1));

    await pasarSegundos(tester, 10);

    expect(amigos.llamadas.where((l) => l == 'avisos').length, greaterThanOrEqualTo(3));
  });

  testWidgets('Las solicitudes pendientes salen como número en la barra, en Amigos', (tester) async {
    await _abrir(tester, avisos: const AvisosDeAmigos(solicitudes: 3));

    expect(find.descendant(of: find.byKey(const ValueKey('avisos-de-amigos')), matching: find.text('3')), findsOneWidget);
  });

  testWidgets('Sin avisos no hay número', (tester) async {
    await _abrir(tester);

    expect(find.byKey(const ValueKey('avisos-de-amigos')), findsNothing);
  });

  testWidgets('Una invitación abre "beto te invita a su sala" con Unirme y Ahora no', (tester) async {
    await _abrir(tester, avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    await tester.pumpAndSettle();

    expect(_dialogo, findsOneWidget);
    expect(find.text('beto te invita a su sala'), findsOneWidget);
    expect(_unirme, findsOneWidget);
    expect(_ahoraNo, findsOneWidget);
  });

  testWidgets('Sale encima de cualquier pestaña, y no se cierra tocando afuera', (tester) async {
    final (amigos, _, _) = await _abrir(tester);
    await tocar(tester, pestana('ligas'));

    amigos.avisosActuales = const AvisosDeAmigos(invitaciones: [_deBeto]);
    await pasarSegundos(tester, 5);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(_dialogo, findsOneWidget);
  });

  testWidgets('"Ahora no" la rechaza en el servidor y no vuelve a salir', (tester) async {
    final (amigos, _, _) = await _abrir(tester, avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    await tester.pumpAndSettle();

    await tocar(tester, _ahoraNo);
    await pasarSegundos(tester, 15);

    expect(amigos.llamadas, contains('rechazar-invitacion beto'));
    expect(_dialogo, findsNothing);
  });

  testWidgets('Aunque siga vigente, la misma invitación no se muestra dos veces', (tester) async {
    final (amigos, salas, _) = await _abrir(tester, avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    salas.vista = vistaDePrueba(codigo: 'K7M4QX', estado: 'esperando', anfitrion: 'beto', yo: 'ana');
    await tester.pumpAndSettle();
    await tocar(tester, _ahoraNo);

    // El servidor, por lo que sea, la sigue mandando.
    amigos.avisosActuales = const AvisosDeAmigos(invitaciones: [_deBeto]);
    await pasarSegundos(tester, 15);

    expect(_dialogo, findsNothing);
  });

  testWidgets('"Unirme" entra a la sala del amigo con su código', (tester) async {
    final (amigos, salas, _) = await _abrir(tester, avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    salas.vista = vistaDePrueba(
      codigo: 'K7M4QX',
      estado: 'esperando',
      anfitrion: 'beto',
      jugadores: [jugadorJson('beto', anfitrion: true), jugadorJson('ana')],
    );
    await tester.pumpAndSettle();

    await tocar(tester, _unirme);
    await pasarSegundos(tester, 1);

    expect(salas.llamadas, contains('unirse K7M4QX'));
    expect(inicioEnLinea, findsNothing, reason: 'ya está en la sala, sin la barra');
    expect(find.byKey(const ValueKey('codigo-de-sala')), findsOneWidget);
    expect(amigos.llamadas, isNot(contains('rechazar-invitacion beto')));
  });

  testWidgets('Si estaba buscando partida, "Unirme" sale de la cola primero', (tester) async {
    final (amigos, salas, cola) = await _abrir(tester);
    await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));
    expect(cola.actual, isA<ColaBuscando>());
    salas.vista = vistaDePrueba(codigo: 'K7M4QX', estado: 'esperando', anfitrion: 'beto');

    amigos.avisosActuales = const AvisosDeAmigos(invitaciones: [_deBeto]);
    await pasarSegundos(tester, 5);
    await tocar(tester, _unirme);
    await pasarSegundos(tester, 1);

    expect(cola.llamadas, contains('salir'));
    expect(salas.llamadas, contains('unirse K7M4QX'));
  });

  testWidgets('Dentro de una sala no se pregunta por avisos', (tester) async {
    final (amigos, salas, _) = await _abrir(tester);
    await crearSala(tester, salas, vistaDePrueba(estado: 'esperando'));
    amigos.llamadas.clear();

    await pasarSegundos(tester, 20);

    expect(amigos.llamadas.where((l) => l == 'avisos'), isEmpty);
  });

  group('El diálogo se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final amigos = AmigosFalsos(
          avisos: const AvisosDeAmigos(
            invitaciones: [InvitacionRecibida(de: 'un_nombre_de_usuario_muy_largo_de_verdad', codigo: 'K7M4QX')],
          ),
        );
        await abrirApp(tester, salas: SalasFalsas(), clasificacion: ClasificacionFalsa(), cola: ColaFalsa(), amigos: amigos, tamano: tamano);
        await tester.pumpAndSettle();

        expect(_dialogo, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
