import 'anfitrion_lan.dart';
import 'sala_lan.dart';

/// En la web el navegador no deja abrir un servidor: no hay "En esta WiFi".
const sePuedeSerAnfitrion = false;

Future<AnfitrionLan> abrirAnfitrionLan(
  SalaLan sala, {
  required int puerto,
  required bool anunciar,
}) =>
    throw UnsupportedError('En la web no se puede ser anfitrión de una sala de la WiFi');
