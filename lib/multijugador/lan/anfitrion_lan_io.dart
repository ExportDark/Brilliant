import 'dart:io';

import 'package:nsd/nsd.dart' as nsd;
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'anfitrion_lan.dart';
import 'sala_lan.dart';

const sePuedeSerAnfitrion = true;

/// En Android (y en la PC): `shelf_io` en todas las IPs del aparato, y el anuncio con el
/// descubrimiento de servicios del sistema, a través del paquete nsd. Si no se puede
/// anunciar (sin WiFi, o el sistema no deja), la sala igual se encuentra probando
/// direcciones.
Future<AnfitrionLan> abrirAnfitrionLan(
  SalaLan sala, {
  required int puerto,
  required bool anunciar,
}) async {
  final servidor = await shelf_io.serve(sala.manejador, InternetAddress.anyIPv4, puerto);
  nsd.Registration? registro;
  if (anunciar) {
    try {
      registro = await nsd.register(
        nsd.Service(name: sala.nombre, type: tipoDeLaSalaLan, port: servidor.port),
      );
    } on Exception {
      // Sin anuncio: los demás la encuentran probando direcciones.
    }
  }
  return _AnfitrionIo(servidor, registro);
}

class _AnfitrionIo implements AnfitrionLan {
  final HttpServer _servidor;
  final nsd.Registration? _registro;

  _AnfitrionIo(this._servidor, this._registro);

  @override
  Future<void> cerrar() async {
    final registro = _registro;
    if (registro != null) {
      try {
        await nsd.unregister(registro);
      } on Exception {
        // Si ya no estaba anunciada, no importa.
      }
    }
    await _servidor.close(force: true);
  }
}
