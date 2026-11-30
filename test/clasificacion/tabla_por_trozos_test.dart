import 'dart:async';

import 'package:brilliant/clasificacion/tabla_por_trozos.dart';
import 'package:flutter_test/flutter_test.dart';

/// Una tabla de 120 filas "fila 0", "fila 1"… que anota cada pedido y se contesta cuando el test quiere.
class _Servidor {
  final pedidos = <(int, int)>[];
  final _pendientes = <Completer<({int total, List<String> filas})>>[];
  var total = 120;
  Object? falla;

  Future<({int total, List<String> filas})> pedir(int desde, int cuantos) {
    pedidos.add((desde, cuantos));
    final fallo = falla;
    if (fallo != null) return Future.error(fallo);
    final completar = Completer<({int total, List<String> filas})>();
    _pendientes.add(completar);
    return completar.future;
  }

  /// Contesta el pedido que sigue.
  void contestar([int? numero]) {
    final (desde, cuantos) = pedidos[numero ?? pedidos.length - _pendientes.length];
    final hasta = (desde + cuantos).clamp(0, total);
    _pendientes.removeAt(0).complete((total: total, filas: [for (var i = desde; i < hasta; i++) 'fila $i']));
  }
}

void main() {
  test('pide solo el trozo que se va a ver, y no antes de saber que lo necesita', () {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);

    expect(servidor.pedidos, isEmpty);
    expect(tabla[0], isNull);
    expect(tabla.total, isNull);

    tabla.necesita(0, 10);

    expect(servidor.pedidos, [(0, 50)]);
    expect(tabla.cargando, isTrue);
  });

  test('al llegar, las filas del trozo están, el total se sabe y avisa', () async {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);
    var avisos = 0;
    tabla.addListener(() => avisos++);

    tabla.necesita(0, 10);
    servidor.contestar();
    await pumpEventQueue();

    expect(tabla[0], 'fila 0');
    expect(tabla[49], 'fila 49');
    expect(tabla[50], isNull, reason: 'el siguiente trozo no se pidió');
    expect(tabla.total, 120);
    expect(tabla.cargando, isFalse);
    expect(avisos, greaterThanOrEqualTo(2), reason: 'al pedir y al llegar');
  });

  test('lo que ya se trajo no se vuelve a pedir, ni lo que está en camino', () async {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);

    tabla.necesita(0, 10);
    tabla.necesita(5, 20);
    expect(servidor.pedidos, hasLength(1), reason: 'el trozo 0 ya está en camino');
    servidor.contestar();
    await pumpEventQueue();
    tabla.necesita(0, 50);

    expect(servidor.pedidos, hasLength(1));
  });

  test('un rango que cruza dos trozos pide los dos', () {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);

    tabla.necesita(45, 55);

    expect(servidor.pedidos, [(0, 50), (50, 50)]);
  });

  test('el último trozo llega incompleto y lo que sobra no existe', () async {
    final servidor = _Servidor()..total = 120;
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);

    tabla.necesita(100, 120);
    servidor.contestar();
    await pumpEventQueue();

    expect(tabla[119], 'fila 119');
    expect(tabla[120], isNull);
  });

  test('si un pedido falla queda el error y no se vuelve a pedir hasta reintentar', () async {
    final servidor = _Servidor()..falla = StateError('sin red');
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);

    tabla.necesita(0, 10);
    await pumpEventQueue();
    tabla.necesita(0, 10);
    tabla.necesita(0, 10);

    expect(tabla.error, isA<StateError>());
    expect(servidor.pedidos, hasLength(1), reason: 'no insiste solo');

    servidor.falla = null;
    tabla.reintentar();
    expect(tabla.error, isNull);
    tabla.necesita(0, 10);
    expect(servidor.pedidos, hasLength(2));
  });

  test('reiniciar olvida todo, y lo que estaba en camino se descarta', () async {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);
    tabla.necesita(0, 10);
    servidor.contestar();
    await pumpEventQueue();
    tabla.necesita(50, 60);

    tabla.reiniciar();
    servidor.contestar();
    await pumpEventQueue();

    expect(tabla[0], isNull);
    expect(tabla[50], isNull, reason: 'la respuesta vieja se descartó');
    expect(tabla.total, isNull);
    expect(tabla.cargando, isFalse);
    tabla.necesita(0, 10);
    expect(servidor.pedidos.last, (0, 50), reason: 'se vuelve a pedir');
  });

  test('con otro tamaño de trozo, los trozos se alinean a ese tamaño', () {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir, tamanoDelTrozo: 20);

    tabla.necesita(25, 26);

    expect(servidor.pedidos, [(20, 20)]);
  });

  test('una respuesta que llega después de cerrar no rompe nada', () async {
    final servidor = _Servidor();
    final tabla = TablaPorTrozos<String>(pedir: servidor.pedir);
    tabla.necesita(0, 10);

    tabla.dispose();
    servidor.contestar();
    await pumpEventQueue();

    expect(tabla.total, isNull, reason: 'lo que llegó tarde no se guarda');
  });
}
