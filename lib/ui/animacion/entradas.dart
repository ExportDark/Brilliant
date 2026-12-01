import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../clasificacion/ligas.dart';
import '../../clasificacion/modelos.dart';
import '../widgets/emblema_de_rango.dart';
import 'ambiente.dart';
import 'cartoon.dart';

/// Una pieza que **entra** cuando aparece en pantalla: sube un poco, crece de golpe con el rebote
/// de goma y se hace visible, una tras otra con [orden] (cada una un rato después de la anterior).
/// Una sola vez; después no se mueve. Solo transformaciones y opacidad: no cambia el tamaño en el
/// layout. Con "Quitar animaciones", aparece sin más.
class EntradaEscalonada extends StatefulWidget {
  /// Cuántas piezas la preceden: la demora es [demoraPorPieza] por cada una, hasta [maximoDeOrden].
  final int orden;

  /// Cuánto sube al entrar, en píxeles.
  final double desliz;
  final Widget child;

  const EntradaEscalonada({super.key, this.orden = 0, this.desliz = 16, required this.child});

  static const demoraPorPieza = Duration(milliseconds: 55);

  /// Desde esta pieza en adelante entran todas a la vez, para que una lista larga no tarde.
  static const maximoDeOrden = 8;

  @override
  State<EntradaEscalonada> createState() => _EntradaEscalonadaState();
}

class _EntradaEscalonadaState extends State<EntradaEscalonada> with SingleTickerProviderStateMixin {
  late final Duration _demora = EntradaEscalonada.demoraPorPieza * math.min(widget.orden, EntradaEscalonada.maximoDeOrden);
  late final _controlador = AnimationController(vsync: this, duration: _demora + Cartoon.entrada, value: 1);
  var _porEntrar = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_porEntrar) {
      _porEntrar = false;
      if (!Cartoon.quieto(context)) _controlador.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controlador,
        child: widget.child,
        builder: (context, hijo) {
          final total = _controlador.duration!.inMilliseconds;
          final u = ((_controlador.value * total - _demora.inMilliseconds) / Cartoon.entrada.inMilliseconds).clamp(0.0, 1.0);
          if (u >= 1) return hijo!;
          final posicion = curvaDeGoma.transform(u);
          return Opacity(
            opacity: Curves.easeOut.transform((u / 0.4).clamp(0.0, 1.0)),
            child: Transform.translate(
              offset: Offset(0, widget.desliz * (1 - posicion)),
              child: Transform.scale(scale: 0.94 + 0.06 * posicion, child: hijo),
            ),
          );
        },
      ),
    );
  }
}

/// Un número entero que **cuenta** desde 0 hasta [valor] (los LP, las partidas, el porcentaje), y
/// si [valor] cambia, cuenta desde donde estaba. [construir] dibuja el número de cada momento.
class NumeroQueCuenta extends StatelessWidget {
  final int valor;
  final Widget Function(BuildContext context, int actual) construir;

  const NumeroQueCuenta({super.key, required this.valor, required this.construir});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor.toDouble()),
      duration: Cartoon.duracion(context, Cartoon.conteo),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => construir(context, v.round()),
    );
  }
}

/// Una fracción de 0 a 1 que **se llena**, con un pequeño pasarse y volver (la barra de LP).
class FraccionQueSeLlena extends StatelessWidget {
  final double fraccion;
  final Widget Function(BuildContext context, double actual) construir;

  const FraccionQueSeLlena({super.key, required this.fraccion, required this.construir});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraccion),
      duration: Cartoon.duracion(context, Cartoon.conteo),
      curve: Curves.easeOutBack,
      builder: (context, v, _) => construir(context, v.clamp(0.0, 1.0)),
    );
  }
}

/// El emblema de un rango con su "¡ding!": entra de golpe con el rebote de goma y suelta rayitas de
/// brillo. Con [brilloCada], además lo repite de vez en cuando, solo las rayitas (si el ambiente
/// está encendido, a 12 cuadros por segundo: ver [Ambiente]). El brillo va a un lado, sin cambiar el
/// tamaño.
class EmblemaConDing extends StatefulWidget {
  final RangoDeJugador? rango;
  final double tamano;

  /// Cada cuánto vuelve a brillar en reposo; `null` no brilla solo.
  final Duration? brilloCada;

  /// La liga de su marco, si lo tiene (ver `EmblemaDeRango.marco`).
  final Liga? marco;

  const EmblemaConDing({super.key, required this.rango, this.tamano = 44, this.brilloCada, this.marco});

  @override
  State<EmblemaConDing> createState() => _EmblemaConDingState();
}

class _EmblemaConDingState extends State<EmblemaConDing> with TickerProviderStateMixin {
  late final _entrada = AnimationController(vsync: this, duration: Cartoon.insignia, value: 1);
  late final _brillo = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: 1);
  Timer? _reloj;
  var _porEntrar = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_porEntrar) {
      _porEntrar = false;
      if (!Cartoon.quieto(context)) {
        _entrada.forward(from: 0);
        // Las rayitas salen cuando ya entró.
        _reloj = Timer(const Duration(milliseconds: 170), () {
          if (mounted) _brillo.forward(from: 0);
        });
      }
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _entrada.dispose();
    _brillo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tamano = widget.tamano;
    final centro = Offset(tamano / 2, tamano * 0.55);

    // El brillo de vez en cuando (ambiente, a 12 cuadros por segundo) va por fuera del "¡ding!".
    return Ambiente(
      cada: widget.brilloCada ?? const Duration(hours: 1),
      activa: widget.brilloCada != null,
      desfase: const Duration(seconds: 2),
      duracion: const Duration(milliseconds: 450),
      builder: (context, ambiente) => CustomPaint(
        foregroundPainter: RayitasDeBrillo(progreso: ambiente, centro: centro, radio: tamano * 0.5),
        child: AnimatedBuilder(
          animation: Listenable.merge([_entrada, _brillo]),
          builder: (context, _) {
            final t = _brillo.value;
            return CustomPaint(
              foregroundPainter: RayitasDeBrillo(
                progreso: t >= 1 ? 1 : EnDos(Curves.linear, _brillo.duration!).transform(t),
                centro: centro,
                radio: tamano * 0.5,
              ),
              child: Transform.scale(
                scale: _entrada.value >= 1 ? 1 : curvaDeGoma.transform(_entrada.value),
                child: EmblemaDeRango(rango: widget.rango, tamano: tamano, marco: widget.marco),
              ),
            );
          },
        ),
      ),
    );
  }
}
