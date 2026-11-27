import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../amigos/ayudantes_amigos.dart';
import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

final _boton = find.byKey(const ValueKey('boton-invitar-amigos'));
final _hoja = find.byKey(const ValueKey('hoja-de-invitar'));

Future<(AmigosFalsos, SalasFalsas)> _enElLobby(WidgetTester tester, {List<Map<String, dynamic>> amigos = const []}) async {
  final falsos = AmigosFalsos(lista: ListaDeAmigosDePrueba.de(amigos));
  final salas = SalasFalsas();
  await abrirApp(tester, salas: salas, clasificacion: ClasificacionFalsa(), cola: ColaFalsa(), amigos: falsos);
  await crearSala(tester, salas, vistaDePrueba(codigo: 'K7M4QX', estado: 'esperando'));
  return (falsos, salas);
}

void main() {
  testWidgets('En el lobby de una sala con código hay "Invitar amigos"', (tester) async {
    await _enElLobby(tester);

    expect(_boton, findsOneWidget);
  });

  testWidgets('Contra bots y en la WiFi no hay "Invitar amigos"', (tester) async {
    final salas = SalasFalsas();
    await abrirSalaSola(tester, salas);
    await crearSala(tester, salas, vistaDePrueba(estado: 'esperando'));

    expect(_boton, findsNothing);
  });

  testWidgets('La hoja lista a los amigos y solo deja invitar a los que están en línea', (tester) async {
    await _enElLobby(tester, amigos: [
      amigoJson('beto', estado: 'en_linea'),
      amigoJson('carla', estado: 'jugando'),
      amigoJson('dani', estado: 'desconectado'),
    ]);

    await tocar(tester, _boton);

    expect(_hoja, findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-invitar-beto'))).onPressed, isNotNull);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-invitar-carla'))).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-invitar-dani'))).onPressed, isNull);
    expect(find.text('Jugando'), findsOneWidget);
  });

  testWidgets('Invitar manda el código de la sala y el botón pasa a "Invitado"', (tester) async {
    final (amigos, _) = await _enElLobby(tester, amigos: [amigoJson('beto')]);
    await tocar(tester, _boton);

    await tocar(tester, find.byKey(const ValueKey('boton-invitar-beto')));

    expect(amigos.llamadas, contains('invitar beto K7M4QX'));
    expect(find.text('Invitado'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-invitar-beto'))).onPressed, isNull);
  });

  testWidgets('Si la invitación falla lo dice y se puede volver a intentar', (tester) async {
    final (amigos, _) = await _enElLobby(tester, amigos: [amigoJson('beto')]);
    await tocar(tester, _boton);
    amigos.errorEnElProximo = errorDeAmigos('no_estas_en_esa_sala', 'Esa sala ya no está abierta para invitar.');

    await tocar(tester, find.byKey(const ValueKey('boton-invitar-beto')));

    expect(tester.widget<Text>(find.byKey(const ValueKey('error-de-invitar'))).data, 'Esa sala ya no está abierta para invitar.');
    expect(find.text('Invitar'), findsOneWidget);
    await tocar(tester, find.byKey(const ValueKey('boton-invitar-beto')));
    expect(find.text('Invitado'), findsOneWidget);
  });

  testWidgets('Sin amigos dice dónde agregarlos', (tester) async {
    await _enElLobby(tester);

    await tocar(tester, _boton);

    expect(find.byKey(const ValueKey('invitar-sin-amigos')), findsOneWidget);
  });

  group('La hoja se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final falsos = AmigosFalsos(
          lista: ListaDeAmigosDePrueba.de([
            amigoJson('un_nombre_de_usuario_muy_largo_de_verdad'),
            amigoJson('beto', estado: 'jugando'),
          ]),
        );
        final salas = SalasFalsas();
        await abrirApp(tester, salas: salas, clasificacion: ClasificacionFalsa(), cola: ColaFalsa(), amigos: falsos, tamano: tamano);
        await crearSala(tester, salas, vistaDePrueba(estado: 'esperando'));
        await tocar(tester, _boton);

        expect(_hoja, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
