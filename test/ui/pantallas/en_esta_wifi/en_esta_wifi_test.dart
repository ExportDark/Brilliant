import 'package:brilliant/cuenta/buscador_de_servidores.dart';
import 'package:brilliant/multijugador/lan/anfitrion_lan.dart';
import 'package:brilliant/multijugador/lan/cliente_lan.dart';
import 'package:brilliant/multijugador/lan/sala_lan.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:brilliant/ui/pantallas/pantalla_en_esta_wifi.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart' as shelf;

import '../../../cuenta/ayudantes_cuenta.dart';
import '../ayudantes_pantallas.dart';

/// Un cliente HTTP que les habla a las salas de [salas] (dirección -> sala) sin red: cada
/// pedido va directo a su manejador, como iría por la WiFi.
http.Client haciaLasSalas(Map<String, SalaLan> salas) => MockClient((pedido) async {
      final sala = salas[pedido.url.host];
      if (sala == null) throw http.ClientException('No hay nada ahí', pedido.url);
      final respuesta = await sala.manejador(
        shelf.Request(
          pedido.method,
          pedido.url,
          headers: pedido.headers,
          body: pedido.bodyBytes,
        ),
      );
      final cuerpo = await respuesta.read().expand((parte) => parte).toList();
      return http.Response.bytes(cuerpo, respuesta.statusCode, headers: respuesta.headers);
    });

/// "Encuentra" las direcciones que le dé [hosts] cada vez que busca.
class _BuscadorFijo implements BuscadorDeServidores {
  final List<String> Function() hosts;

  _BuscadorFijo(this.hosts);

  @override
  bool get puedeBuscar => true;

  @override
  Future<List<ServidorEncontrado>> buscar() async => [
        for (final host in hosts())
          ServidorEncontrado(nombre: '', direccion: Uri.parse('http://$host:8444/')),
      ];
}

class _AnfitrionFalso implements AnfitrionLan {
  SalaLan? sala;
  var cerrado = false;

  Future<AnfitrionLan> abrir(SalaLan laSala) async {
    sala = laSala;
    return this;
  }

  @override
  Future<void> cerrar() async => cerrado = true;
}

void main() {
  /// Abre "En esta WiFi" como "ana", sin conexión, con [salas] en la red.
  Future<void> abrir(
    WidgetTester tester, {
    Map<String, SalaLan> salas = const {},
    _AnfitrionFalso? anfitrion,
    Size tamano = const Size(1000, 1400),
  }) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true, tamano: tamano);
    final navegador = tester.state<NavigatorState>(find.byType(Navigator).first);
    navegador.push(
      MaterialPageRoute(
        builder: (_) => PantallaEnEstaWifi(
          buscador: _BuscadorFijo(() => [...salas.keys, '192.168.1.99']),
          cliente: ClienteLan(haciaLasSalas(salas)),
          abrir: (anfitrion ?? _AnfitrionFalso()).abrir,
          esperaAlCerrar: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Sin conexión, "Jugar con otros" tiene "En esta WiFi"', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);
    await tocar(tester, find.byKey(const ValueKey('boton-multijugador')));
    expect(find.byKey(const ValueKey('opcion-en-esta-wifi')), findsOneWidget);
  });

  testWidgets('La lista muestra las salas que contestan, con cuántos hay; la de otra versión '
      'se ve pero no se puede tocar', (tester) async {
    final beto = SalaLan('beto');
    final vieja = _SalaDeOtraVersion('zoe');
    await abrir(tester, salas: {'192.168.1.5': beto, '192.168.1.6': vieja});

    expect(find.text('Sala de beto'), findsOneWidget);
    expect(find.text('1 de 6'), findsOneWidget);
    expect(find.text('Sala de zoe'), findsOneWidget);
    expect(find.text('Es de otra versión de la app.'), findsOneWidget);
    expect(find.text('Sala de 192.168.1.99'), findsNothing, reason: 'no contesta: no aparece');
  });

  testWidgets('Sin salas lo dice, y "Buscar de nuevo" encuentra la que apareció', (tester) async {
    final salas = <String, SalaLan>{};
    await abrir(tester, salas: salas);
    expect(find.byKey(const ValueKey('sin-salas')), findsOneWidget);

    salas['192.168.1.7'] = SalaLan('carla');
    await tocar(tester, find.byKey(const ValueKey('boton-buscar-salas')));
    expect(find.text('Sala de carla'), findsOneWidget);
  });

  testWidgets('Unirse a una sala de la lista: el lobby dice el nombre de la sala, sin código '
      'para dictar; cuando el anfitrión empieza, se reparte', (tester) async {
    final beto = SalaLan('beto', motor: MotorDeSalas());
    await abrir(tester, salas: {'192.168.1.5': beto});

    await tocar(tester, find.text('Sala de beto'));
    expect(find.byKey(const ValueKey('nombre-de-la-sala')), findsOneWidget);
    expect(find.text('Sala de beto'), findsOneWidget);
    expect(find.text('Pueden entrar hasta 6.'), findsOneWidget);
    expect(find.byKey(const ValueKey('codigo-de-sala')), findsNothing);
    expect(find.text('ana (tú)'), findsOneWidget);

    beto.motor.empezar(beto.codigo, 'beto');
    await pasarSegundos(tester, 2);
    expect(find.text('Prepara tu tablero'), findsOneWidget);
  });

  testWidgets('Si el nombre ya está en la sala, lo dice y no entra', (tester) async {
    final beto = SalaLan('beto')..unirse('ana');
    await abrir(tester, salas: {'192.168.1.5': beto});

    await tocar(tester, find.text('Sala de beto'));
    expect(find.text('Ese nombre ya está en la sala.'), findsOneWidget);
    expect(find.byType(PantallaEnEstaWifi), findsOneWidget);
  });

  testWidgets('Crear sala: el anfitrión ve "Sala de ana" y cómo la encuentran los demás; '
      'quien se une aparece; al salir, la sala se cierra', (tester) async {
    final anfitrion = _AnfitrionFalso();
    await abrir(tester, anfitrion: anfitrion);

    await tocar(tester, find.byKey(const ValueKey('boton-crear-sala-wifi')));
    expect(find.text('Sala de ana'), findsOneWidget);
    expect(find.textContaining('Deja la app abierta mientras juegan.'), findsOneWidget);

    anfitrion.sala!.unirse('beto');
    await pasarSegundos(tester, 2);
    expect(find.text('beto'), findsOneWidget);

    // Salir del lobby: el anfitrión confirma que se cierra para todos.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tocar(tester, find.widgetWithText(FilledButton, 'Cerrar'));
    await pasarSegundos(tester, 1);
    expect(anfitrion.cerrado, isTrue);
    expect(find.text('Elige un mapa'), findsOneWidget);
  });

  testWidgets('Si no se puede abrir la sala, lo dice', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
          MaterialPageRoute(
            builder: (_) => PantallaEnEstaWifi(
              buscador: _BuscadorFijo(() => []),
              cliente: ClienteLan(haciaLasSalas({})),
              abrir: (_) async => throw const SocketExceptionFalsa(),
            ),
          ),
        );
    await tester.pumpAndSettle();

    await tocar(tester, find.byKey(const ValueKey('boton-crear-sala-wifi')));
    expect(find.text('No se pudo crear la sala. Intenta de nuevo.'), findsOneWidget);
  });

  group('"En esta WiFi" se abre sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        await abrir(tester, tamano: tamano, salas: {
          '192.168.1.5': SalaLan('anfitrion.de.nombre_largo'),
          '192.168.1.6': _SalaDeOtraVersion('zoe'),
        });
        expect(tester.takeException(), isNull);
      });
    }
  });
}

/// Una sala que dice ser de otra versión de la app.
class _SalaDeOtraVersion extends SalaLan {
  _SalaDeOtraVersion(super.anfitrion);

  @override
  InfoDeSalaLan get info {
    final de = super.info;
    return InfoDeSalaLan(
      nombre: de.nombre,
      anfitrion: de.anfitrion,
      jugadores: de.jugadores,
      estado: de.estado,
      version: versionDeLaSalaLan + 1,
    );
  }
}

class SocketExceptionFalsa implements Exception {
  const SocketExceptionFalsa();
}
