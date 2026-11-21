import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../animacion/cartoon.dart';
import '../../tema.dart';
import 'lo_que_paso.dart';
import 'marcador.dart';

/// Cuánto se ve cada aviso.
const duracionDelAviso = Duration(milliseconds: 2500);

/// El aviso que se está mostrando: qué zona se llenó y cuántas veces se avisó (para que el
/// tablero chico de quien la llenó sepa cuándo parpadear).
class AvisoDeZona {
  final ZonaLlena llena;
  final int vez;

  const AvisoDeZona(this.llena, this.vez);
}

/// Avisa cuando alguien llena una zona en la partida: "Lola llenó una zona verde: 1.º, +5"
/// (o "Llenaste…"). Un recuadro arriba de [child], encima (no mueve nada de la pantalla ni
/// se puede tocar), que baja y se va solo a los [duracionDelAviso]. Si se llenan varias en
/// la misma ronda, salen de a una. Con "Quitar animaciones", aparece sin moverse.
///
/// Compara los puestos de cada zona con los que ya vio: con la primera vista de una sala
/// (al entrar o retomarla) no avisa nada, y en el resultado tampoco. El aviso de ahora se
/// lee con [AvisosDeZona.actual], para que el tablero chico parpadee.
class AvisosDeZona extends StatefulWidget {
  final Widget child;

  const AvisosDeZona({super.key, required this.child});

  /// El aviso que se está mostrando, o `null`.
  static AvisoDeZona? actual(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AvisoActual>()?.aviso;

  @override
  State<AvisosDeZona> createState() => _AvisosDeZonaState();
}

class _AvisosDeZonaState extends State<AvisosDeZona> {
  /// Las zonas llenas que ya se vieron (o se avisaron), de la sala [_codigo].
  final _vistas = <String>{};
  String? _codigo;
  final _cola = <ZonaLlena>[];
  AvisoDeZona? _actual;
  var _vez = 0;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _mirar(context.read<SalaBloc>().state.vista, avisar: false);
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  /// Anota las zonas llenas de [sala]; con [avisar], las nuevas van a la cola.
  void _mirar(VistaDeSala? sala, {required bool avisar}) {
    if (sala == null) {
      _olvidar();
      return;
    }
    final llenas = zonasLlenas(sala);
    if (sala.codigo != _codigo) {
      // Una sala nueva (o retomada): lo que ya pasó no se avisa.
      _olvidar();
      _codigo = sala.codigo;
      _vistas.addAll(llenas.map((z) => z.clave));
      return;
    }
    // De la más vieja a la más nueva, y en la misma ronda, por puesto.
    final nuevas = [
      for (final llena in llenas)
        if (_vistas.add(llena.clave)) llena,
    ]..sort((a, b) {
        final porRonda = a.puesto.ronda.compareTo(b.puesto.ronda);
        return porRonda != 0 ? porRonda : a.puesto.puesto.compareTo(b.puesto.puesto);
      });
    if (!avisar || sala.estado != EstadoDeSala.jugando) {
      // En el resultado no se avisa: el final ya lo dice.
      if (sala.estado == EstadoDeSala.terminada) _callar();
      return;
    }
    if (nuevas.isEmpty) return;
    _cola.addAll(nuevas);
    if (_actual == null) _siguiente();
  }

  void _olvidar() {
    _vistas.clear();
    _codigo = null;
    _callar();
  }

  void _callar() {
    _cola.clear();
    _reloj?.cancel();
    if (_actual != null && mounted) setState(() => _actual = null);
  }

  void _siguiente() {
    _reloj?.cancel();
    if (!mounted) return;
    if (_cola.isEmpty) {
      setState(() => _actual = null);
      return;
    }
    setState(() => _actual = AvisoDeZona(_cola.removeAt(0), ++_vez));
    _reloj = Timer(duracionDelAviso, _siguiente);
  }

  @override
  Widget build(BuildContext context) {
    final aviso = _actual;
    final yo = context.select((SalaBloc bloc) => bloc.state.vista?.yo.usuario) ?? '';

    return BlocListener<SalaBloc, SalaState>(
      listenWhen: (antes, ahora) => !identical(antes.vista, ahora.vista),
      listener: (context, state) => _mirar(state.vista, avisar: true),
      child: _AvisoActual(
        aviso: aviso,
        child: Stack(
          children: [
            widget.child,
            Positioned(
              top: 8,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: AnimatedSwitcher(
                      duration: Cartoon.duracion(context, const Duration(milliseconds: 260)),
                      switchInCurve: Curves.easeOutBack,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (hijo, animacion) => FadeTransition(
                        opacity: animacion,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, -0.6),
                            end: Offset.zero,
                          ).animate(animacion),
                          child: hijo,
                        ),
                      ),
                      child: aviso == null
                          ? const SizedBox.shrink(key: ValueKey('sin-aviso'))
                          : _Recuadro(
                              key: ValueKey('aviso-${aviso.vez}'),
                              llena: aviso.llena,
                              yo: yo,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvisoActual extends InheritedWidget {
  final AvisoDeZona? aviso;

  const _AvisoActual({required this.aviso, required super.child});

  @override
  bool updateShouldNotify(_AvisoActual antes) => antes.aviso != aviso;
}

/// El recuadro del aviso: un punto del color de la zona y qué pasó.
class _Recuadro extends StatelessWidget {
  final ZonaLlena llena;
  final String yo;

  const _Recuadro({super.key, required this.llena, required this.yo});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = colorDeZona(llena.zona.color);

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('aviso-de-zona'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Paleta.ficha,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Paleta.tinta, width: grosorDeTinta),
          boxShadow: sombraDura(3),
        ),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: color == null ? Paleta.tintaSuave : coloresDeZona[color],
                shape: BoxShape.circle,
                border: Border.all(color: Paleta.tinta, width: 1.5),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                llena.texto(yo),
                style: textos.bodyMedium?.copyWith(
                  color: Paleta.tinta,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
