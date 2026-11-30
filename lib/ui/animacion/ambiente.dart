import 'dart:async';

import 'package:flutter/widgets.dart';

import 'cartoon.dart';

/// Si la app deja que las cosas se muevan solas de vez en cuando (el brinco del botón de jugar, el
/// brillo del emblema). Lo enciende la raíz de la app; sin él (por ejemplo, en las pruebas), no se
/// mueve nada en reposo.
class AjustesDeAnimacion extends InheritedWidget {
  /// Si lo ambiental está encendido.
  final bool ambiente;

  const AjustesDeAnimacion({super.key, this.ambiente = false, required super.child});

  /// Si lo ambiental está encendido para lo que está en [context].
  static bool ambienteEn(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AjustesDeAnimacion>()?.ambiente ?? false;

  @override
  bool updateShouldNotify(AjustesDeAnimacion antes) => ambiente != antes.ambiente;
}

/// Algo que se mueve **de vez en cuando**, en una ráfaga corta, y el resto del tiempo está quieto:
/// cada [cada] (con un [desfase] al empezar, para que varios no se muevan a la vez) lanza una
/// ráfaga de [duracion], y [builder] recibe cuánto va de 0 a 1.
///
/// Es barato a propósito:
/// - en reposo no dibuja nada (solo hay un temporizador);
/// - la ráfaga es corta y **va a 12 cuadros por segundo** ("animar en dos", como las caricaturas
///   viejas): un temporizador cambia el valor cada [cuadro], en vez de redibujar en cada
///   refresco de la pantalla (60 por segundo). Medido en el emulador, eso es lo que más gastaba;
/// - no se mueve si el ambiente está apagado ([AjustesDeAnimacion]), si el sistema pide reducir el
///   movimiento, ni si no está a la vista (una pestaña de abajo, otra pantalla encima).
class Ambiente extends StatefulWidget {
  /// Cada cuánto da una ráfaga.
  final Duration cada;
  final Duration duracion;
  final Duration desfase;

  /// Cada cuánto cambia el valor durante la ráfaga: 12 cuadros por segundo.
  static const cuadro = Duration(milliseconds: 83);

  /// Si se apaga, no lanza más ráfagas (por ejemplo, mientras no se busca partida).
  final bool activa;
  final Widget Function(BuildContext context, double progreso) builder;

  const Ambiente({
    super.key,
    required this.cada,
    this.duracion = const Duration(milliseconds: 500),
    this.desfase = Duration.zero,
    this.activa = true,
    required this.builder,
  });

  @override
  State<Ambiente> createState() => _AmbienteState();
}

class _AmbienteState extends State<Ambiente> {
  /// Cuánto va de la ráfaga, de 0 a 1 (0 en reposo).
  final _progreso = ValueNotifier<double>(0);
  Timer? _reloj;
  Timer? _cuadros;
  var _primera = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reloj == null && widget.activa) _programar();
  }

  @override
  void didUpdateWidget(Ambiente antes) {
    super.didUpdateWidget(antes);
    if (widget.activa && !antes.activa) {
      _programar();
    } else if (!widget.activa && antes.activa) {
      _reloj?.cancel();
      _reloj = null;
    }
  }

  void _programar() {
    _reloj?.cancel();
    final espera = _primera ? widget.desfase + widget.cada : widget.cada;
    _primera = false;
    _reloj = Timer(espera, _lanzar);
  }

  void _lanzar() {
    if (!mounted) return;
    if (AjustesDeAnimacion.ambienteEn(context) && !Cartoon.quieto(context) && TickerMode.valuesOf(context).enabled) {
      _cuadros?.cancel();
      _cuadros = Timer.periodic(Ambiente.cuadro, _avanzar);
    }
    if (widget.activa) _programar();
  }

  void _avanzar(Timer t) {
    // Por cuántos cuadros van (no por el reloj): así no depende de cuánto tardó cada uno.
    final u = t.tick * Ambiente.cuadro.inMilliseconds / widget.duracion.inMilliseconds;
    if (u >= 1) {
      t.cancel();
      _progreso.value = 0;
    } else {
      _progreso.value = u;
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _cuadros?.cancel();
    _progreso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _progreso,
        builder: (context, progreso, _) => widget.builder(context, progreso),
      ),
    );
  }
}
