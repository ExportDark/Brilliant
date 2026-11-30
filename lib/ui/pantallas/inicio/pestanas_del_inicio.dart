import 'package:flutter/material.dart';

import '../../animacion/cartoon.dart';
import '../../widgets/piezas.dart';
import 'pestanas.dart';

/// Las pestañas del inicio en línea. Cada una se arma **la primera vez que se visita** y después
/// se conserva (con su desplazamiento y lo que ya pidió al servidor): así no se vuelve a pedir
/// todo cada vez. Al cambiar, la nueva entra con un fundido y un desliz corto, hacia el lado de
/// donde viene.
class PestanasDelInicio extends StatefulWidget {
  final ValueNotifier<PestanaDelInicio> pestana;

  /// El contenido de cada pestaña. Las que tienen `conHojaPropia` arman su hoja; a las demás esto
  /// les pone la bandeja y el desplazamiento.
  final Widget Function(BuildContext context, PestanaDelInicio pestana) construir;

  const PestanasDelInicio({super.key, required this.pestana, required this.construir});

  @override
  State<PestanasDelInicio> createState() => _PestanasDelInicioState();
}

class _PestanasDelInicioState extends State<PestanasDelInicio> {
  late final _visitadas = <PestanaDelInicio>{widget.pestana.value};
  late var _anterior = widget.pestana.value;
  var _direccion = 1.0;

  @override
  void initState() {
    super.initState();
    widget.pestana.addListener(_alCambiar);
  }

  @override
  void didUpdateWidget(PestanasDelInicio antes) {
    super.didUpdateWidget(antes);
    if (antes.pestana != widget.pestana) {
      antes.pestana.removeListener(_alCambiar);
      widget.pestana.addListener(_alCambiar);
    }
  }

  @override
  void dispose() {
    widget.pestana.removeListener(_alCambiar);
    super.dispose();
  }

  void _alCambiar() {
    final nueva = widget.pestana.value;
    setState(() {
      _direccion = nueva.index >= _anterior.index ? 1 : -1;
      _anterior = nueva;
      _visitadas.add(nueva);
    });
  }

  @override
  Widget build(BuildContext context) {
    final actual = widget.pestana.value;
    return IndexedStack(
      index: actual.index,
      children: [
        for (final pestana in PestanaDelInicio.values)
          if (_visitadas.contains(pestana))
            _EntradaDePestana(
              key: ValueKey('contenido-${pestana.name}'),
              activa: pestana == actual,
              direccion: _direccion,
              // Lo que no se ve no se anima: sus animaciones se pausan hasta que vuelva.
              child: TickerMode(
                enabled: pestana == actual,
                child: pestana.conHojaPropia
                    ? widget.construir(context, pestana)
                    : _Pagina(child: widget.construir(context, pestana)),
              ),
            )
          else
            const SizedBox.shrink(),
      ],
    );
  }
}

/// Lo de una pestaña: su propio desplazamiento sobre la bandeja de cartón.
class _Pagina extends StatelessWidget {
  final Widget child;

  const _Pagina({required this.child});

  @override
  Widget build(BuildContext context) {
    // La barra de abajo se extiende bajo el cuerpo (`extendBody`): la zona segura de abajo ya la
    // incluye.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(child: Bandeja(anchoMaximo: 480, child: child)),
      ),
    );
  }
}

/// Fundido y desliz corto al volverse la pestaña a la vista: solo con transformaciones, y nada
/// con "Quitar animaciones". En reposo no se mueve.
class _EntradaDePestana extends StatefulWidget {
  final bool activa;
  final double direccion;
  final Widget child;

  const _EntradaDePestana({super.key, required this.activa, required this.direccion, required this.child});

  @override
  State<_EntradaDePestana> createState() => _EntradaDePestanaState();
}

class _EntradaDePestanaState extends State<_EntradaDePestana> with SingleTickerProviderStateMixin {
  late final _controlador = AnimationController(vsync: this, duration: Cartoon.encender, value: 1);
  late final _curva = CurvedAnimation(parent: _controlador, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(_EntradaDePestana antes) {
    super.didUpdateWidget(antes);
    if (widget.activa && !antes.activa && !Cartoon.quieto(context)) _controlador.forward(from: 0);
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curva,
      child: widget.child,
      builder: (context, hijo) => Opacity(
        opacity: _curva.value,
        child: Transform.translate(
          offset: Offset(widget.direccion * 24 * (1 - _curva.value), 0),
          child: hijo,
        ),
      ),
    );
  }
}
