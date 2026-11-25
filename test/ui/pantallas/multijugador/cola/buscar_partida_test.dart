import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/multijugador/cola.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../../multijugador/ayudantes_cola.dart';
import '../../../../multijugador/ayudantes_salas.dart';
import '../../ayudantes_pantallas.dart';

final _buscar = find.byKey(const ValueKey('boton-buscar-partida'));
final _cancelar = find.byKey(const ValueKey('boton-cancelar-busqueda'));
final _aceptar = find.byKey(const ValueKey('boton-aceptar-partida'));
final _rechazar = find.byKey(const ValueKey('boton-rechazar-partida'));
final _dialogo = find.byKey(const ValueKey('dialogo-partida-encontrada'));
final _buscando = find.byKey(const ValueKey('buscando-partida'));

String _texto(WidgetTester tester, String clave) => tester.widget<Text>(find.byKey(ValueKey(clave))).data!;

Future<(ColaFalsa, SalasFalsas)> _abrir(WidgetTester tester, {Size tamano = const Size(1000, 1400)}) async {
  final cola = ColaFalsa();
  final salas = SalasFalsas();
  await abrirApp(tester, cola: cola, salas: salas, clasificacion: ClasificacionFalsa(), tamano: tamano);
  return (cola, salas);
}

void main() {
  testWidgets('El inicio en línea ofrece "Buscar partida", clasificatoria y de hasta 4', (tester) async {
    await _abrir(tester);

    expect(_buscar, findsOneWidget);
    expect(find.text('Clasificatoria · hasta 4 jugadores'), findsOneWidget);
    expect(inicioEnLinea, findsOneWidget, reason: 'las salas con código siguen ahí, para jugar con amigos');
    expect(find.text('Con amigos'), findsOneWidget);
  });

  testWidgets('Buscar mete a la cola: se ve cuánto lleva y cuántos buscan, y no se puede crear sala', (tester) async {
    final (cola, _) = await _abrir(tester);

    await tocar(tester, _buscar);

    expect(cola.llamadas, ['buscar']);
    expect(_buscando, findsOneWidget);
    expect(_buscar, findsNothing);
    expect(_texto(tester, 'tiempo-de-cola'), '0:00 · 1 buscando');
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-crear-sala'))).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('boton-unirse'))).onPressed, isNull);
  });

  testWidgets('La espera avanza con lo que dice el servidor', (tester) async {
    final (cola, _) = await _abrir(tester);
    await tocar(tester, _buscar);

    cola.actual = const ColaBuscando(segundos: 72, buscando: 3);
    await pasarSegundos(tester, 1);

    expect(_texto(tester, 'tiempo-de-cola'), '1:12 · 3 buscando');
    expect(cola.llamadas, contains('estado'), reason: 'preguntar cuenta como estar conectado');
  });

  testWidgets('Cancelar sale de la cola y vuelve el botón', (tester) async {
    final (cola, _) = await _abrir(tester);
    await tocar(tester, _buscar);

    await tocar(tester, _cancelar);

    expect(cola.llamadas.last, 'salir');
    expect(_buscando, findsNothing);
    expect(_buscar, findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('boton-crear-sala'))).onPressed, isNotNull);
  });

  testWidgets('Si no hay conexión mientras busca, se avisa y la búsqueda sigue', (tester) async {
    final (cola, _) = await _abrir(tester);
    await tocar(tester, _buscar);

    cola.error = const SinConexion();
    await pasarSegundos(tester, 1);

    expect(_texto(tester, 'error-de-cola'), 'Sin conexión con el servidor.');
    expect(_buscando, findsOneWidget);
    cola.error = null;
    await pasarSegundos(tester, 1);
    expect(find.byKey(const ValueKey('error-de-cola')), findsNothing);
  });

  group('La partida encontrada', () {
    Future<ColaFalsa> encontrada(WidgetTester tester, {int jugadores = 4}) async {
      final (cola, _) = await _abrir(tester);
      await tocar(tester, _buscar);
      cola.actual = propuestaDePrueba(jugadores: jugadores, aceptaron: 1, segundos: 12);
      await pasarSegundos(tester, 1);
      return cola;
    }

    testWidgets('sale encima, con los segundos, los que aceptaron y sin decir contra quién', (tester) async {
      final semantica = tester.ensureSemantics();
      await encontrada(tester);

      expect(_dialogo, findsOneWidget);
      expect(find.text('¡Partida encontrada!'), findsWidgets);
      expect(find.text('Clasificatoria · 4 jugadores'), findsOneWidget);
      expect(_texto(tester, 'segundos-para-aceptar'), '12');
      expect(find.bySemanticsLabel('1 de 4 aceptaron'), findsOneWidget);
      expect(_aceptar, findsOneWidget);
      expect(_rechazar, findsOneWidget);
      semantica.dispose();
    });

    testWidgets('no se cierra con tocar afuera ni con la flecha de atrás', (tester) async {
      await encontrada(tester);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_dialogo, findsOneWidget);
    });

    testWidgets('Aceptar lo manda y pasa a esperar a los demás, sin botones', (tester) async {
      final cola = await encontrada(tester);
      cola.codigoDeLaSala = null;

      await tocar(tester, _aceptar);

      expect(cola.llamadas, contains('aceptar'));
      expect(find.byKey(const ValueKey('esperando-a-los-demas')), findsOneWidget);
      expect(_aceptar, findsNothing);
      expect(_rechazar, findsNothing);
    });

    testWidgets('Rechazar cierra el diálogo, sale de la cola y lo dice', (tester) async {
      final cola = await encontrada(tester);

      await tocar(tester, _rechazar);

      expect(cola.llamadas, contains('rechazar'));
      expect(_dialogo, findsNothing);
      expect(_buscando, findsNothing);
      expect(_texto(tester, 'motivo-de-salida'), 'Rechazaste la partida: saliste de la cola.');
    });

    testWidgets('Si alguien no acepta, se cierra y se vuelve a buscar con un aviso', (tester) async {
      final cola = await encontrada(tester);

      cola.actual = const ColaBuscando(segundos: 40, buscando: 3, alguienNoAcepto: true);
      await pasarSegundos(tester, 1);

      expect(_dialogo, findsNothing);
      expect(_buscando, findsOneWidget);
      expect(find.byKey(const ValueKey('alguien-no-acepto')), findsOneWidget);
    });

    testWidgets('Si no se acepta a tiempo, se sale de la cola y lo dice', (tester) async {
      final cola = await encontrada(tester);

      cola.actual = const ColaFuera(motivo: MotivoDeSalida.noAceptaste);
      await pasarSegundos(tester, 1);

      expect(_dialogo, findsNothing);
      expect(_texto(tester, 'motivo-de-salida'), 'No aceptaste a tiempo: saliste de la cola.');
    });

    testWidgets('Si todos aceptan, se entra a la sala y la cola deja de preguntar', (tester) async {
      final (cola, salas) = await _abrir(tester);
      salas.vista = vistaDePrueba(codigo: 'K7M4QX', estado: 'preparando', segundosRestantes: 60);
      await tocar(tester, _buscar);
      cola.actual = propuestaDePrueba();
      await pasarSegundos(tester, 1);
      cola.codigoDeLaSala = 'K7M4QX';

      await tocar(tester, _aceptar);
      await pasarSegundos(tester, 1);

      expect(_dialogo, findsNothing);
      expect(salas.llamadas.any((l) => l.startsWith('estado')), isTrue, reason: 'entra a la sala que armó la cola');
      expect(inicioEnLinea, findsNothing);
      cola.llamadas.clear();
      await pasarSegundos(tester, 3);
      expect(cola.llamadas, isEmpty);
    });

    testWidgets('Aparece encima de otras pantallas (la clasificación), y al aceptar lleva a la sala', (tester) async {
      final (cola, salas) = await _abrir(tester);
      salas.vista = vistaDePrueba(codigo: 'K7M4QX', estado: 'preparando', segundosRestantes: 60);
      cola.codigoDeLaSala = 'K7M4QX';
      await tocar(tester, _buscar);
      await tocar(tester, find.byKey(const ValueKey('opcion-clasificacion')));
      expect(find.text('Clasificación'), findsWidgets);

      cola.actual = propuestaDePrueba();
      await pasarSegundos(tester, 1);
      expect(_dialogo, findsOneWidget);
      await tocar(tester, _aceptar);
      await pasarSegundos(tester, 1);

      expect(_dialogo, findsNothing);
      expect(find.byKey(const ValueKey('opcion-clasificacion')), findsNothing, reason: 'ya está en la sala');
      expect(salas.llamadas.any((l) => l.startsWith('estado')), isTrue);
    });
  });

  group('Se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre: buscando y con la partida encontrada', (tester) async {
        final (cola, _) = await _abrir(tester, tamano: tamano);
        expect(tester.takeException(), isNull, reason: 'sin buscar');

        await tocar(tester, _buscar);
        cola.actual = const ColaBuscando(segundos: 125, buscando: 12, alguienNoAcepto: true);
        await pasarSegundos(tester, 1);
        expect(tester.takeException(), isNull, reason: 'buscando');

        cola.actual = propuestaDePrueba(jugadores: 6, aceptaron: 3, segundos: 4);
        await pasarSegundos(tester, 1);
        expect(_dialogo, findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'partida encontrada');
      });
    }
  });

  testWidgets('Contra bots y en la WiFi no hay "Buscar partida" (nada se le pide al servidor)', (tester) async {
    final salas = SalasFalsas();
    await abrirSalaSola(tester, salas);

    expect(_buscar, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
