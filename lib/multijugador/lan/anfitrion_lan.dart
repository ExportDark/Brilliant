import 'anfitrion_lan_web.dart' if (dart.library.io) 'anfitrion_lan_io.dart' as plataforma;
import 'sala_lan.dart';

/// El celular que hace de anfitrión de una sala de la WiFi: atiende a los demás en el
/// puerto [puertoDeLaSalaLan] y anuncia la sala en la red (mDNS), mientras esté abierto.
abstract interface class AnfitrionLan {
  /// Deja de atender y de anunciar la sala.
  Future<void> cerrar();
}

/// Si en esta plataforma se puede ser anfitrión. En la web no: el navegador no deja abrir
/// un servidor.
bool get sePuedeSerAnfitrion => plataforma.sePuedeSerAnfitrion;

/// Empieza a atender la [sala] en [puerto] y, con [anunciar], la anuncia en la red.
Future<AnfitrionLan> abrirAnfitrionLan(
  SalaLan sala, {
  int puerto = puertoDeLaSalaLan,
  bool anunciar = true,
}) =>
    plataforma.abrirAnfitrionLan(sala, puerto: puerto, anunciar: anunciar);
