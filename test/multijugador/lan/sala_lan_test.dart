import 'dart:io';

import 'package:brilliant/cuenta/buscador_de_servidores.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:brilliant/multijugador/cliente_salas.dart';
import 'package:brilliant/multijugador/lan/cliente_lan.dart';
import 'package:brilliant/multijugador/lan/sala_lan.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/cliente_salas_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Una sala de la WiFi de verdad, en `localhost`: el anfitrión juega dentro de la app y los
/// invitados por HTTP, con el cliente de salas de siempre.
///
/// Sin `testWidgets`: así no se instala el cliente HTTP falso de las pruebas de pantalla, y
/// los pedidos van de verdad.
void main() {
  late SalaLan sala;
  late HttpServer servidor;
  late Uri direccion;
  late ClienteLan cliente;

  setUp(() async {
    sala = SalaLan('ana');
    servidor = await shelf_io.serve(sala.manejador, InternetAddress.loopbackIPv4, 0);
    direccion = Uri.parse('http://127.0.0.1:${servidor.port}/');
    cliente = ClienteLan();
  });
  tearDown(() => servidor.close(force: true));

  Future<ClienteSalas> invitado(String nombre) async {
    final union = await cliente.unirse(direccion, nombre);
    expect(union.codigo, sala.codigo);
    return cliente.salas(direccion, union.token);
  }

  test('La sala dice qué es, sin token: el nombre, el anfitrión, cuántos hay y la versión',
      () async {
    final info = (await cliente.info(direccion))!;
    expect(info.nombre, 'Sala de ana');
    expect(info.anfitrion, 'ana');
    expect(info.jugadores, 1);
    expect(info.estado, 'esperando');
    expect(info.abierta, isTrue);
    expect(info.version, versionDeLaSalaLan);
  });

  test('Unirse con un nombre: el invitado ve la sala como la ve el servidor de la PC', () async {
    final beto = await invitado('beto');
    final vista = (await beto.estado(sala.codigo))!;
    expect(vista.yo.usuario, 'beto');
    expect(vista.anfitrion, 'ana');
    expect(vista.jugadores.map((j) => j.usuario), ['ana', 'beto']);
    expect((await cliente.info(direccion))!.jugadores, 2);
  });

  test('Un nombre repetido (sin importar mayúsculas) o que no sigue las reglas se rechaza con '
      'su mensaje', () async {
    await invitado('beto');
    await expectLater(
      cliente.unirse(direccion, 'BETO'),
      throwsA(isA<ErrorDeSala>()
          .having((e) => e.codigo, 'codigo', 'nombre_repetido')
          .having((e) => e.mensaje, 'mensaje', 'Ese nombre ya está en la sala.')),
    );
    await expectLater(
      cliente.unirse(direccion, 'ANA'),
      throwsA(isA<ErrorDeSala>().having((e) => e.codigo, 'codigo', 'nombre_repetido')),
    );
    await expectLater(
      cliente.unirse(direccion, 'b'),
      throwsA(isA<ErrorDeSala>().having((e) => e.codigo, 'codigo', 'nombre_invalido')),
    );
  });

  test('Sin token, o con uno inventado, la sala no deja hacer nada (401)', () async {
    final intruso = cliente.salas(direccion, 'inventado');
    await expectLater(intruso.estado(sala.codigo), throwsA(isA<SesionVencida>()));
    final sinToken = await http.get(direccion.resolve('salas/${sala.codigo}/'));
    expect(sinToken.statusCode, 401);
  });

  test('Preguntar con la misma versión da 304 (null)', () async {
    final beto = await invitado('beto');
    final vista = (await beto.estado(sala.codigo))!;
    expect(await beto.estado(sala.codigo, version: vista.version), isNull);
  });

  test('Un cuerpo demasiado grande se rechaza sin leerlo entero (413)', () async {
    final respuesta = await http.post(
      direccion.resolve('lan/unirse/'),
      headers: {'Content-Type': 'application/json'},
      body: '{"nombre": "${'x' * 10000}"}',
    );
    expect(respuesta.statusCode, 413);
  });

  test('Una partida entera de 3: el anfitrión juega dentro de la app y dos invitados por la '
      'WiFi; nadie manda nada que se rechace', () async {
    final ana = ClienteSalasLocal(sala.motor, 'ana');
    final beto = await invitado('beto');
    final carla = await invitado('carla');
    final codigo = sala.codigo;

    await ana.empezar(codigo);
    expect((await cliente.info(direccion))!.abierta, isFalse, reason: 'ya no espera');
    await expectLater(
      cliente.unirse(direccion, 'dani'),
      throwsA(isA<ErrorDeSala>().having((e) => e.codigo, 'codigo', 'ya_empezo')),
    );

    final jugadores = {'ana': ana, 'beto': beto, 'carla': carla};
    for (final cliente in jugadores.values) {
      final vista = (await cliente.estado(codigo))!;
      final valores = {for (final (i, c) in vista.yo.iniciales.indexed) c: i + 1};
      try {
        await cliente.preparar(codigo, valores);
      } on ErrorDeSala {
        // En el mapa 1 todos los números caben en cualquier casilla inicial: no pasa.
        fail('reparto rechazado');
      }
    }

    VistaDeSala? fin;
    for (var vuelta = 0; vuelta < 500 && fin == null; vuelta++) {
      for (final cliente in jugadores.values) {
        final vista = (await cliente.estado(codigo))!;
        if (vista.estado == EstadoDeSala.terminada) {
          fin = vista;
          break;
        }
        if (vista.estado != EstadoDeSala.jugando || vista.yo.accion != 'pendiente') continue;
        final jugada = vista.yo.jugadas.firstWhere(
          (j) => j.casillas.isNotEmpty,
          orElse: () => const JugadaLegal(ancla: 0, valor: 0, casillas: []),
        );
        if (jugada.casillas.isEmpty) {
          await cliente.pasar(codigo, ronda: vista.ronda);
        } else {
          await cliente.jugar(
            codigo,
            ronda: vista.ronda,
            dadoAncla: jugada.ancla,
            casilla: jugada.casillas.first,
          );
        }
      }
    }
    expect(fin, isNotNull, reason: 'la partida terminó');
    expect(fin!.resultado!.ganadores, isNotEmpty);
  });

  test('Si el anfitrión se va, los invitados ven que ganaron', () async {
    final ana = ClienteSalasLocal(sala.motor, 'ana');
    final beto = await invitado('beto');
    final carla = await invitado('carla');
    await ana.empezar(sala.codigo);

    await ana.rendirse(sala.codigo);
    final vista = (await beto.estado(sala.codigo))!;
    expect(vista.estado, EstadoDeSala.terminada);
    expect(vista.resultado!.motivo, 'anfitrion_se_fue');
    expect(vista.resultado!.ganadores, ['beto', 'carla']);
    expect((await carla.estado(sala.codigo))!.resultado, isNotNull);
  });

  test('Buscar: lo que contesta como una sala aparece con su nombre; lo demás, no', () async {
    final otro = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    otro.listen((pedido) => pedido.response
      ..statusCode = 404
      ..close());
    addTearDown(() => otro.close(force: true));

    final encontradas = await cliente.buscar(_BuscadorFijo([
      direccion,
      Uri.parse('http://127.0.0.1:${otro.port}/'),
      Uri.parse('http://127.0.0.1:1/'),
    ]));

    expect(encontradas.map((s) => s.info.nombre), ['Sala de ana']);
    expect(encontradas.single.direccion, direccion);
  });
}

class _BuscadorFijo implements BuscadorDeServidores {
  final List<Uri> direcciones;

  _BuscadorFijo(this.direcciones);

  @override
  bool get puedeBuscar => true;

  @override
  Future<List<ServidorEncontrado>> buscar() async => [
        for (final d in direcciones) ServidorEncontrado(nombre: '', direccion: d),
      ];
}
