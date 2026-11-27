import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../amigos/avisos_cubit.dart';

/// Mientras está en pantalla (solo el inicio en línea, fuera de una sala), le pregunta al servidor
/// por las invitaciones y solicitudes de amigos cada [cadaCuanto]. En una sala no se pregunta.
class SondeoDeAvisos extends StatefulWidget {
  final Duration cadaCuanto;
  final Widget child;

  const SondeoDeAvisos({
    super.key,
    this.cadaCuanto = const Duration(seconds: 5),
    required this.child,
  });

  @override
  State<SondeoDeAvisos> createState() => _SondeoDeAvisosState();
}

class _SondeoDeAvisosState extends State<SondeoDeAvisos> {
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    context.read<AvisosCubit>().revisar();
    _reloj = Timer.periodic(
      widget.cadaCuanto,
      (_) => context.read<AvisosCubit>().revisar(),
    );
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
