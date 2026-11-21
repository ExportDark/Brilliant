// Una sala de la WiFi atendida desde la PC, como la de un celular anfitrión, para probar la
// app como invitado (en el emulador, la PC es 10.0.2.2: la encuentra probando direcciones).
//
//   dart run tool/anfitrion_lan.dart [nombre] [--con=N] [--dificultad=normal]
//
// Atiende en el puerto de las salas de la WiFi (8444). El anfitrión lo juega un bot: empieza
// cuando hay N jugadores (2 por defecto), reparte y juega cada ronda. Muestra en qué va la
// sala, y termina unos segundos después de que termina la partida.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:brilliant/multijugador/bots/bot.dart';
import 'package:brilliant/multijugador/lan/sala_lan.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main(List<String> argumentos) async {
  final nombre = argumentos.firstWhere((a) => !a.startsWith('--'), orElse: () => 'pc');
  final con = int.tryParse(_opcion(argumentos, 'con') ?? '') ?? 2;
  final dificultad = Dificultad.values.firstWhere(
    (d) => d.name == _opcion(argumentos, 'dificultad'),
    orElse: () => Dificultad.normal,
  );

  final sala = SalaLan(nombre);
  final servidor = await shelf_io.serve(sala.manejador, InternetAddress.anyIPv4, puertoDeLaSalaLan);
  stdout.writeln('${sala.nombre}: puerto ${servidor.port}, código ${sala.codigo}');

  final bot = Bot(dificultad);
  String? visto;
  var ronda = 0;
  while (true) {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final vista = VistaDeSala.desdeJson(
      jsonDecode(jsonEncode(sala.motor.estado(sala.codigo, nombre))) as Map<String, dynamic>,
    );
    final estado = '${vista.estado.name} (${vista.jugadores.map((j) => '${j.usuario}:${j.estado}').join(', ')})';
    if (estado != visto) {
      visto = estado;
      stdout.writeln('sala: $estado');
    }
    try {
      switch (vista.estado) {
        case EstadoDeSala.esperando:
          if (vista.jugadores.where((j) => j.activo).length >= con) {
            sala.motor.empezar(sala.codigo, nombre);
          }
        case EstadoDeSala.preparando when !vista.yo.preparado:
          sala.motor.preparar(sala.codigo, nombre, bot.repartir(vista));
        case EstadoDeSala.jugando when vista.yo.activo && vista.yo.accion == 'pendiente':
          if (vista.ronda != ronda) {
            ronda = vista.ronda;
            stdout.writeln('ronda $ronda, dados ${vista.dados}');
          }
          switch (bot.jugar(vista)) {
            case Anotar(:final ancla, :final casilla):
              sala.motor.jugar(sala.codigo, nombre, vista.ronda, ancla, casilla);
            case Pasar():
              sala.motor.pasar(sala.codigo, nombre, vista.ronda);
          }
        case EstadoDeSala.terminada:
          final resultado = vista.resultado;
          stdout.writeln('terminó: ${resultado?.motivo}, ganó ${resultado?.ganadores}');
          await Future<void>.delayed(const Duration(seconds: 15));
          await servidor.close(force: true);
          return;
        default:
          break;
      }
    } on ErrorDeSala catch (error) {
      stdout.writeln('rechazado: ${error.codigo}');
    }
  }
}

String? _opcion(List<String> argumentos, String nombre) {
  for (final argumento in argumentos) {
    if (argumento.startsWith('--$nombre=')) return argumento.substring(nombre.length + 3);
  }
  return null;
}
