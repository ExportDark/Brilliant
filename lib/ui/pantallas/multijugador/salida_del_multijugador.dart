import 'package:flutter/widgets.dart';

import '../inicio/pestanas.dart';

/// Cómo se sale del multijugador, para todo lo que está adentro: rendirse, "Salir" del
/// resultado, "Volver" cuando la sala se cerró...
///
/// Sin conexión, el multijugador se abre encima del inicio sin conexión, y salir lo cierra. En
/// línea, el multijugador **es** el inicio (la pantalla de abajo de todo): salir de la sala
/// no cierra nada, vuelve a "sin sala" con [volverAlInicio].
class SalidaDelMultijugador extends InheritedWidget {
  final VoidCallback? volverAlInicio;

  /// Contra bots: otra partida igual (mismo mapa, mismos bots), desde el resultado.
  final VoidCallback? jugarOtraVez;

  /// Si es una sala de la WiFi (un celular de anfitrión): el lobby dice el nombre de la
  /// sala y cómo la encuentran los demás, en lugar del código para dictar.
  final bool enLaWifi;

  /// El código de la sala que armó la cola de "Buscar partida", si es esa: es la única que
  /// cuenta para la clasificación. Las demás salas del servidor son amistosas.
  final String? codigoDeCola;

  /// La pestaña del inicio en línea que se ve (la barra de abajo la cambia). Solo en el inicio.
  final ValueNotifier<PestanaDelInicio>? pestana;

  const SalidaDelMultijugador({
    super.key,
    this.volverAlInicio,
    this.jugarOtraVez,
    this.enLaWifi = false,
    this.codigoDeCola,
    this.pestana,
    required super.child,
  });

  /// Si el multijugador es el inicio en línea.
  bool get esInicio => volverAlInicio != null;

  static SalidaDelMultijugador? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SalidaDelMultijugador>();

  /// Si la sala [codigo] es la que armó la cola de "Buscar partida": la única que cuenta para la
  /// clasificación, y donde nadie es el anfitrión.
  static bool deLaCola(BuildContext context, String codigo) {
    final salida = de(context);
    return (salida?.esInicio ?? false) && salida?.codigoDeCola == codigo;
  }

  @override
  bool updateShouldNotify(SalidaDelMultijugador oldWidget) =>
      oldWidget.volverAlInicio != volverAlInicio ||
      oldWidget.jugarOtraVez != jugarOtraVez ||
      oldWidget.enLaWifi != enLaWifi ||
      oldWidget.codigoDeCola != codigoDeCola ||
      oldWidget.pestana != pestana;
}

/// Se va de la sala: cierra lo que haya encima (un diálogo, la hoja de reglas) y vuelve a
/// la primera pantalla. En el inicio en línea, además, vuelve a "sin sala".
void irseDelMultijugador(BuildContext context) {
  final volver = SalidaDelMultijugador.de(context)?.volverAlInicio;
  Navigator.of(context).popUntil((ruta) => ruta.isFirst);
  volver?.call();
}
