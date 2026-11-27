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
/// Es barato a propósito: en reposo no dibuja nada (solo hay un temporizador), y la ráfaga es
/// corta. No se mueve si el ambiente está apagado ([AjustesDeAnimacion]), si el sistema pide reducir
/// el movimiento, ni si no está a la vista (una pestaña de abajo, otra pantalla encima).
class Ambiente extends StatefulWidget {
  final Duration cada;
  final Duration duracion;
  final Duration desfase;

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

class _AmbienteState extends State<Ambiente> with SingleTickerProviderStateMixin {
  late final _controlador = AnimationController(vsync: this, duration: widget.duracion);
  Timer? _reloj;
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
      _controlador.forward(from: 0);
    }
    if (widget.activa) _programar();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controlador,
        builder: (context, _) => widget.builder(context, _controlador.isAnimating ? _controlador.value : 0),
      ),
    );
  }
}
