import 'package:flutter/material.dart';

import '../../tema.dart';

/// La pestaña "Amigos".
class PestanaAmigos extends StatelessWidget {
  const PestanaAmigos({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Amigos',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Paleta.tintaSuave),
    );
  }
}
