import 'package:flutter/material.dart';

import '../tema.dart';
import 'piezas.dart';

/// Elegir una opción entre varias, como fichas de cartón en una fila: la elegida va en el amarillo de ficha y
/// todas se hunden al tocarlas (`PiezaPresionable`). Reemplaza al `SegmentedButton` de Material, que no
/// combinaba con el resto. La fila lleva [clave] y cada ficha, `'$clave-<valor>'`.
class FichasDeOpcion<T> extends StatelessWidget {
  final String clave;
  final List<T> valores;
  final T elegida;
  final String Function(T valor) etiqueta;

  /// El texto de ayuda de cada ficha (para el lector de pantalla), si lo tiene.
  final String? Function(T valor)? ayuda;
  final ValueChanged<T> alElegir;

  const FichasDeOpcion({
    super.key,
    required this.clave,
    required this.valores,
    required this.elegida,
    required this.etiqueta,
    this.ayuda,
    required this.alElegir,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Row(
      key: ValueKey(clave),
      children: [
        for (final (i, valor) in valores.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            // El lector de pantalla dice cuál está elegida, como el `SegmentedButton` de antes.
            child: Semantics(
              selected: valor == elegida,
              inMutuallyExclusiveGroup: true,
              button: true,
              child: PiezaPresionable(
                radio: 12,
                alto: 3,
                child: Tooltip(
                  message: ayuda?.call(valor) ?? '',
                  child: Material(
                    color: valor == elegida ? Paleta.ficha : Paleta.cartonClaro,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
                    ),
                    child: InkWell(
                      key: ValueKey('$clave-$valor'),
                      customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () => alElegir(valor),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(etiqueta(valor), style: textos.labelLarge?.copyWith(color: Paleta.tinta)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
