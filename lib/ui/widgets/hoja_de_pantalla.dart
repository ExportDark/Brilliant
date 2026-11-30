import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../tema.dart';

/// La hoja de cartón de una pantalla: **una sola hoja que llena el alto**, sin tarjetas adentro.
/// Las secciones se separan con espacio y una [LineaDeTinta]; el título va solo en la barra de
/// arriba.
///
/// Está pensada para que **todo se vea sin desplazarse**:
/// - [cuerpo] son las secciones, de arriba abajo; a lo sumo una va en una [ParteFlexible], que se
///   queda con el alto que sobra (una lista por páginas, un tablero).
/// - [pie] son los botones de acción: quedan **fijos abajo**, siempre a la vista.
/// - Si el cuerpo no cabe (un celular muy chico, o el teclado abierto) y no hay de dónde sacar
///   espacio, se desliza **dentro de la hoja**, y el pie sigue fijo. Nunca se desborda.
///
/// Con [sobresaleLaBarra], la hoja está debajo de una barra inferior que se extiende bajo el
/// cuerpo (`Scaffold.extendBody`): termina justo arriba de la tira de la barra, y deja libre el
/// pedazo que la ficha central sobresale.
class HojaDePantalla extends StatelessWidget {
  final List<Widget> cuerpo;
  final Widget? pie;
  final double? sobresaleLaBarra;
  final double anchoMaximo;
  final EdgeInsets relleno;

  const HojaDePantalla({
    super.key,
    required this.cuerpo,
    this.pie,
    this.sobresaleLaBarra,
    this.anchoMaximo = 480,
    this.relleno = const EdgeInsets.fromLTRB(16, 14, 16, 14),
  });

  @override
  Widget build(BuildContext context) {
    final conBarra = sobresaleLaBarra != null;
    // Con la barra extendida, el cuerpo ve su alto (y el de la zona segura) como relleno de abajo:
    // la hoja termina 4 dp arriba de la tira, y lo que sobresale la ficha queda bajo la hoja.
    final inferior = MediaQuery.paddingOf(context).bottom;
    final bajoLaHoja = conBarra ? math.max(0.0, inferior - sobresaleLaBarra!) : 0.0;
    return SafeArea(
      bottom: !conBarra,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 6, 12, bajoLaHoja + (conBarra ? 2 : 4)),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: anchoMaximo),
            child: Container(
              // Deja ver la sombra dura bajo la hoja.
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: sombraDura(6),
              ),
              child: Material(
                color: Paleta.carton,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
                ),
                child: Padding(
                  // Con la barra, la ficha de Jugar entra un poco en la hoja: ahí no va nada.
                  padding: relleno + EdgeInsets.only(bottom: conBarra ? sobresaleLaBarra! - 4 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, restricciones) => SingleChildScrollView(
                            child: PilaQueCabe(alto: restricciones.maxHeight, children: cuerpo),
                          ),
                        ),
                      ),
                      if (pie != null) ...[const SizedBox(height: 12), pie!],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una sección de una hoja: una etiqueta pequeña con una acción opcional a la derecha ("Ver
/// todo"), y su contenido. Sin tarjeta ni marco.
class Seccion extends StatelessWidget {
  final String? etiqueta;
  final Widget? accion;
  final Widget child;

  const Seccion({super.key, this.etiqueta, this.accion, required this.child});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (etiqueta != null || accion != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                if (etiqueta != null)
                  Expanded(
                    child: Text(
                      etiqueta!,
                      style: textos.bodySmall!.copyWith(fontWeight: FontWeight.w800, color: Paleta.tintaSuave),
                    ),
                  )
                else
                  const Spacer(),
                ?accion,
              ],
            ),
          ),
        child,
      ],
    );
  }
}

/// La línea fina de tinta que separa las secciones de una hoja.
class LineaDeTinta extends StatelessWidget {
  const LineaDeTinta({super.key});

  /// Lo que ocupa en alto: la línea y su aire de arriba y de abajo.
  static const alto = 21.5;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1.5,
      margin: const EdgeInsets.symmetric(vertical: 10),
      color: Paleta.tinta,
    );
  }
}

/// Marca el hijo de una [PilaQueCabe] que se queda con el alto que sobra. [minimo] es lo menos que
/// necesita (si no hay tanto, la pila se desliza).
class ParteFlexible extends ParentDataWidget<_DatosDePila> {
  final double minimo;

  const ParteFlexible({super.key, this.minimo = 0, required super.child});

  @override
  void applyParentData(RenderObject renderObject) {
    final datos = renderObject.parentData! as _DatosDePila;
    if (datos.minimo != minimo || !datos.flexible) {
      datos
        ..flexible = true
        ..minimo = minimo;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => PilaQueCabe;
}

/// Una columna que, si cabe en [alto], reparte lo que sobra a su [ParteFlexible] (y se queda del
/// alto justo, así no hay nada que desplazar); y si no cabe, crece lo necesario (para que lo
/// envuelva un desplazamiento). Se arma de una sola pasada y no usa tamaños intrínsecos, así que
/// el hijo flexible puede ser un `LayoutBuilder`.
///
/// Cuenta con un ancho acotado y un alto libre (la envuelve un `SingleChildScrollView`).
class PilaQueCabe extends MultiChildRenderObjectWidget {
  final double alto;

  const PilaQueCabe({super.key, required this.alto, required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPilaQueCabe(alto);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPilaQueCabe).alto = alto;
  }
}

class _DatosDePila extends ContainerBoxParentData<RenderBox> {
  bool flexible = false;
  double minimo = 0;
}

class _RenderPilaQueCabe extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _DatosDePila>, RenderBoxContainerDefaultsMixin<RenderBox, _DatosDePila> {
  _RenderPilaQueCabe(this._alto);

  double _alto;
  double get alto => _alto;
  set alto(double valor) {
    if (valor == _alto) return;
    _alto = valor;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox hijo) {
    if (hijo.parentData is! _DatosDePila) hijo.parentData = _DatosDePila();
  }

  @override
  void performLayout() {
    final ancho = constraints.maxWidth;
    final alLoAncho = BoxConstraints(minWidth: ancho, maxWidth: ancho);
    var fijo = 0.0;
    RenderBox? flexible;
    var minimo = 0.0;
    for (var hijo = firstChild; hijo != null; hijo = childAfter(hijo)) {
      final datos = hijo.parentData! as _DatosDePila;
      if (datos.flexible && flexible == null) {
        flexible = hijo;
        minimo = datos.minimo;
      } else {
        hijo.layout(alLoAncho, parentUsesSize: true);
        fijo += hijo.size.height;
      }
    }
    // Lo que sobra va al hijo flexible; si no hay (o no cabe), el alto es el que haga falta.
    final alto = math.max(_alto, fijo + minimo);
    flexible?.layout(alLoAncho.tighten(height: alto - fijo), parentUsesSize: true);
    var y = 0.0;
    for (var hijo = firstChild; hijo != null; hijo = childAfter(hijo)) {
      (hijo.parentData! as _DatosDePila).offset = Offset(0, y);
      y += hijo.size.height;
    }
    size = constraints.constrain(Size(ancho, alto));
  }

  @override
  double computeMinIntrinsicHeight(double ancho) => _alto;

  @override
  double computeMaxIntrinsicHeight(double ancho) => _alto;

  @override
  Size computeDryLayout(BoxConstraints restricciones) => restricciones.constrain(Size(restricciones.maxWidth, _alto));

  @override
  bool hitTestChildren(BoxHitTestResult resultado, {required Offset position}) =>
      defaultHitTestChildren(resultado, position: position);

  @override
  void paint(PaintingContext contexto, Offset offset) => defaultPaint(contexto, offset);
}
