import 'package:brilliant/amigos/modelos.dart';
import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../amigos/ayudantes_amigos.dart';
import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

Future<AmigosFalsos> _abrir(
  WidgetTester tester, {
  ListaDeAmigos lista = const ListaDeAmigos(),
  Size tamano = const Size(1000, 1400),
  bool conZonaSegura = false,
}) async {
  final amigos = AmigosFalsos(lista: lista);
  await abrirApp(
    tester,
    salas: SalasFalsas(),
    clasificacion: ClasificacionFalsa(),
    cola: ColaFalsa(),
    amigos: amigos,
    tamano: tamano,
    conZonaSegura: conZonaSegura,
  );
  await tocar(tester, pestana('amigos'));
  return amigos;
}

ListaDeAmigos _lista({
  List<String> amigos = const [],
  List<String> recibidas = const [],
  List<String> enviadas = const [],
  Map<String, String> estados = const {},
}) => ListaDeAmigos.desdeJson(
  listaAmigosJson(
    amigos: [for (final a in amigos) amigoJson(a, estado: estados[a] ?? 'en_linea')],
    recibidas: recibidas,
    enviadas: enviadas,
  ),
);

final _campo = find.byKey(const ValueKey('campo-amigo'));
final _mandar = find.byKey(const ValueKey('boton-mandar-solicitud'));
final _mensaje = find.byKey(const ValueKey('mensaje-de-amigos'));

String _texto(WidgetTester tester, Finder f) => tester.widget<Text>(f).data!;

void main() {
  testWidgets('Sin amigos dice cómo agregar uno', (tester) async {
    await _abrir(tester);

    expect(find.byKey(const ValueKey('sin-amigos')), findsOneWidget);
  });

  testWidgets('Los amigos salen con su estado y su rango, los que juegan primero', (tester) async {
    await _abrir(
      tester,
      lista: _lista(
        amigos: ['beto', 'carla', 'dani'],
        estados: {'beto': 'jugando', 'carla': 'desconectado', 'dani': 'buscando'},
      ),
    );

    expect(find.text('Jugando · Oro II · 45 LP'), findsOneWidget);
    expect(find.text('Desconectado · Oro II · 45 LP'), findsOneWidget);
    expect(find.text('Buscando partida · Oro II · 45 LP'), findsOneWidget);
    expect(find.byKey(const ValueKey('estado-beto')), findsOneWidget);
  });

  testWidgets('Mandar una solicitud: la manda, limpia el campo y dice a quién', (tester) async {
    final amigos = await _abrir(tester);

    await tester.enterText(_campo, 'beto');
    await tocar(tester, _mandar);

    expect(amigos.llamadas, contains('solicitar beto'));
    expect(_texto(tester, _mensaje), 'Solicitud enviada a beto.');
    expect(tester.widget<TextField>(_campo).controller!.text, isEmpty);
    expect(find.byKey(const ValueKey('enviada-beto')), findsOneWidget);
  });

  testWidgets('Si el otro ya te había pedido, quedan como amigos en el acto', (tester) async {
    await _abrir(tester, lista: _lista(recibidas: ['beto']));

    await tester.enterText(_campo, 'beto');
    await tocar(tester, _mandar);

    expect(_texto(tester, _mensaje), 'Ahora son amigos.');
    expect(find.byKey(const ValueKey('amigo-beto')), findsOneWidget);
    expect(find.byKey(const ValueKey('solicitud-beto')), findsNothing);
  });

  testWidgets('Sin escribir el nombre lo pide y no manda nada', (tester) async {
    final amigos = await _abrir(tester);
    amigos.llamadas.clear();

    await tocar(tester, _mandar);

    expect(_texto(tester, _mensaje), 'Escribe el nombre de tu amigo.');
    expect(amigos.llamadas, isEmpty);
  });

  for (final (codigo, mensaje) in [
    ('jugador_no_encontrado', 'No hay nadie con ese nombre.'),
    ('ya_son_amigos', 'Ya son amigos.'),
    ('ya_enviada', 'Ya le mandaste una solicitud.'),
    ('a_ti_mismo', 'No puedes agregarte a ti mismo.'),
    ('demasiados_amigos', 'Ya tienes 100 amigos.'),
  ]) {
    testWidgets('El servidor dice "$codigo": se le muestra su mensaje y se conserva lo escrito', (tester) async {
      final amigos = await _abrir(tester);
      amigos.errorEnElProximo = errorDeAmigos(codigo, mensaje);

      await tester.enterText(_campo, 'beto');
      await tocar(tester, _mandar);

      expect(_texto(tester, _mensaje), mensaje);
      expect(tester.widget<TextField>(_campo).controller!.text, 'beto', reason: 'para poder corregir');
    });
  }

  testWidgets('Sin conexión al mandar lo dice, y se puede volver a intentar', (tester) async {
    final amigos = await _abrir(tester);
    amigos.errorEnElProximo = sinRed;

    await tester.enterText(_campo, 'beto');
    await tocar(tester, _mandar);
    expect(_texto(tester, _mensaje), 'Sin conexión. Intenta de nuevo.');

    await tocar(tester, _mandar);
    expect(_texto(tester, _mensaje), 'Solicitud enviada a beto.');
  });

  testWidgets('Solicitudes recibidas: aceptar la pasa a amigos', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(recibidas: ['beto', 'carla']));
    expect(find.text('beto quiere ser tu amigo'), findsOneWidget);

    await tocar(tester, find.byKey(const ValueKey('aceptar-beto')));

    expect(amigos.llamadas, contains('aceptar beto'));
    expect(find.byKey(const ValueKey('amigo-beto')), findsOneWidget);
    expect(find.byKey(const ValueKey('solicitud-beto')), findsNothing);
    expect(find.byKey(const ValueKey('solicitud-carla')), findsOneWidget);
  });

  testWidgets('Solicitudes recibidas: rechazar la borra', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(recibidas: ['beto']));

    await tocar(tester, find.byKey(const ValueKey('rechazar-beto')));

    expect(amigos.llamadas, contains('rechazar beto'));
    expect(find.byKey(const ValueKey('solicitud-beto')), findsNothing);
    expect(find.byKey(const ValueKey('amigo-beto')), findsNothing);
  });

  testWidgets('Una solicitud enviada se puede cancelar', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(enviadas: ['beto']));
    expect(find.text('Esperando respuesta'), findsOneWidget);

    await tocar(tester, find.byKey(const ValueKey('cancelar-beto')));

    expect(amigos.llamadas, contains('quitar beto'));
    expect(find.byKey(const ValueKey('enviada-beto')), findsNothing);
  });

  testWidgets('Quitar a un amigo pide confirmación; "Cancelar" no hace nada', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(amigos: ['beto']));
    amigos.llamadas.clear();

    await tocar(tester, find.byKey(const ValueKey('menu-beto')));
    await tocar(tester, find.byKey(const ValueKey('quitar-beto')));
    expect(find.text('¿Quitar a beto?'), findsOneWidget);
    await tocar(tester, find.text('Cancelar'));

    expect(amigos.llamadas, isEmpty);
    expect(find.byKey(const ValueKey('amigo-beto')), findsOneWidget);
  });

  testWidgets('Quitar a un amigo confirmado lo saca de la lista y lo dice', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(amigos: ['beto']));

    await tocar(tester, find.byKey(const ValueKey('menu-beto')));
    await tocar(tester, find.byKey(const ValueKey('quitar-beto')));
    await tocar(tester, find.byKey(const ValueKey('confirmar-quitar-amigo')));

    expect(amigos.llamadas, contains('quitar beto'));
    expect(find.byKey(const ValueKey('amigo-beto')), findsNothing);
    expect(_texto(tester, _mensaje), 'beto ya no es tu amigo.');
  });

  testWidgets('Tocar a un amigo abre su perfil', (tester) async {
    final falsa = ClasificacionFalsa()
      ..perfiles['beto'] = PerfilDeJugador.desdeJson(perfilJson('beto', rangoJson('oro', 2, 45)));
    final amigos = AmigosFalsos(lista: _lista(amigos: ['beto']));
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa(), amigos: amigos);
    await tocar(tester, pestana('amigos'));

    await tocar(tester, find.byKey(const ValueKey('amigo-beto')));

    expect(falsa.llamadas, contains('perfil beto'));
    expect(find.text('Perfil'), findsOneWidget);
  });

  testWidgets('Si la lista no carga lo dice y se puede intentar de nuevo', (tester) async {
    final amigos = AmigosFalsos()..error = sinRed;
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: ClasificacionFalsa(), cola: ColaFalsa(), amigos: amigos);
    await tocar(tester, pestana('amigos'));
    expect(_texto(tester, find.byKey(const ValueKey('error-de-amigos'))), 'Sin conexión. Intenta de nuevo.');
    amigos
      ..error = null
      ..listaActual = _lista(amigos: ['beto']);

    await tocar(tester, find.byKey(const ValueKey('boton-reintentar-amigos')));

    expect(find.byKey(const ValueKey('error-de-amigos')), findsNothing);
    expect(find.byKey(const ValueKey('amigo-beto')), findsOneWidget);
  });

  testWidgets('Mientras se ve, la lista se vuelve a pedir cada 15 s; fuera de la pestaña, no', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(amigos: ['beto'], estados: {'beto': 'en_linea'}));
    amigos.llamadas.clear();
    amigos.listaActual = _lista(amigos: ['beto'], estados: {'beto': 'jugando'});

    await pasarSegundos(tester, 15);
    expect(amigos.llamadas.where((l) => l == 'lista'), isNotEmpty);
    expect(find.text('Jugando · Oro II · 45 LP'), findsOneWidget, reason: 'se enteró de que empezó a jugar');

    await tocar(tester, pestana('jugar'));
    amigos.llamadas.clear();
    await pasarSegundos(tester, 45);
    expect(amigos.llamadas.where((l) => l == 'lista'), isEmpty, reason: 'sin verla no se pide');
  });

  testWidgets('Al volver a la pestaña se actualiza enseguida', (tester) async {
    final amigos = await _abrir(tester, lista: _lista(amigos: ['beto']));
    await tocar(tester, pestana('jugar'));
    amigos.llamadas.clear();

    await tocar(tester, pestana('amigos'));
    await tester.pumpAndSettle();

    expect(amigos.llamadas, contains('lista'));
  });

  group('Se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre, con de todo', (tester) async {
        await _abrir(
          tester,
          tamano: tamano,
          lista: _lista(
            amigos: ['un_nombre_de_usuario_muy_largo_de_verdad', 'beto'],
            recibidas: ['otro_nombre_de_usuario_bastante_largo'],
            enviadas: ['carla'],
            estados: {'beto': 'buscando'},
          ),
        );

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('En una sola hoja, sin desplazar nada', () {
    ListaDeAmigos muchos() => _lista(
      amigos: [for (var i = 0; i < 25; i++) 'amigo${i.toString().padLeft(2, '0')}'],
      recibidas: ['pedro', 'luis'],
      enviadas: ['carla'],
    );

    for (final MapEntry(key: nombre, value: tamano) in tamanosSinDesplazar.entries) {
      testWidgets('con 25 amigos y solicitudes, en $nombre', (tester) async {
        await _abrir(tester, lista: muchos(), tamano: tamano, conZonaSegura: true);

        expect(tester.takeException(), isNull);
        expect(nadaSeDesplaza(tester), isTrue);
        for (final clave in ['campo-amigo', 'boton-mandar-solicitud', 'amigos-siguiente']) {
          expect(seVeEntero(tester, find.byKey(ValueKey(clave))), isTrue, reason: clave);
        }
      });
    }

    testWidgets('el nombre y el botón de mandar van en la misma fila', (tester) async {
      await _abrir(tester, tamano: const Size(360, 800), conZonaSegura: true);

      final campo = tester.getRect(find.byKey(const ValueKey('campo-amigo')));
      final boton = tester.getRect(find.byKey(const ValueKey('boton-mandar-solicitud')));
      expect(boton.left, greaterThanOrEqualTo(campo.right - 1));
      expect((boton.center.dy - campo.center.dy).abs(), lessThan(8));
    });

    testWidgets('las solicitudes que te llegaron van primero, después tus amigos y al final las que mandaste', (tester) async {
      await _abrir(tester, lista: muchos(), tamano: const Size(360, 800), conZonaSegura: true);

      expect(
        tester.getTopLeft(find.byKey(const ValueKey('solicitud-pedro'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('solicitud-luis'))).dy),
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('solicitud-luis'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('amigo-amigo00'))).dy),
      );
      await irALaPaginaCon(tester, find.byKey(const ValueKey('enviada-carla')), 'amigos');
      expect(find.byKey(const ValueKey('enviada-carla')), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('amigo-amigo24'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('enviada-carla'))).dy),
        reason: 'carla es lo último',
      );
    });

    testWidgets('aceptar o rechazar desde la lista funciona con los botones de la fila', (tester) async {
      final amigos = await _abrir(tester, lista: _lista(recibidas: ['pedro']), tamano: const Size(360, 800), conZonaSegura: true);

      await tocar(tester, find.byKey(const ValueKey('aceptar-pedro')));

      expect(amigos.llamadas, contains('aceptar pedro'));
      expect(find.byKey(const ValueKey('amigo-pedro')), findsOneWidget);
    });

    testWidgets('el mensaje tiene su lugar: al aparecer no mueve la lista', (tester) async {
      await _abrir(tester, lista: muchos(), tamano: const Size(360, 800), conZonaSegura: true);
      final antes = tester.getTopLeft(find.byKey(const ValueKey('solicitud-pedro')));

      await tester.enterText(find.byKey(const ValueKey('campo-amigo')), 'beto');
      await tocar(tester, find.byKey(const ValueKey('boton-mandar-solicitud')));

      expect(find.byKey(const ValueKey('mensaje-de-amigos')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('solicitud-pedro'))), antes);
    });

    testWidgets('con el teclado abierto, no se desborda y el campo se ve', (tester) async {
      await _abrir(tester, lista: muchos(), tamano: const Size(360, 640), conZonaSegura: true);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(seVeEntero(tester, find.byKey(const ValueKey('campo-amigo'))), isTrue);
    });
  });
}
