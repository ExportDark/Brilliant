import 'package:flutter/material.dart';

import '../animacion/cartoon.dart';

/// Abre un diálogo (cualquiera de la app) con la misma entrada de caricatura: **crece con el rebote de goma
/// desde un poco más chico** mientras aparece. Con "Quitar animaciones" aparece de una vez. Se usa en lugar de
/// `showDialog`; el diálogo en sí (su forma, su cartón, su borde de tinta) lo da el tema.
Future<T?> mostrarDialogoDeCarton<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final tema = Theme.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    transitionDuration: Cartoon.duracion(context, Cartoon.toque),
    pageBuilder: (contexto, _, _) => Theme(
      data: tema,
      child: SafeArea(child: Builder(builder: builder)),
    ),
    transitionBuilder: (contexto, animacion, _, hijo) {
      final entrada = CurvedAnimation(parent: animacion, curve: curvaDeGoma, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: CurvedAnimation(parent: animacion, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.8, end: 1).animate(entrada),
          child: hijo,
        ),
      );
    },
  );
}
