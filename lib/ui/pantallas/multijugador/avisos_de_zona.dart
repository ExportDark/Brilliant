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
const duracionDelAviso = Duration(seconds: 2);

/// El aviso que se está mostrando: qué zona se llenó y cuántas veces se avisó (para que el
/// tablero chico de quien la llenó sepa cuándo parpadear).
class AvisoDeZona {
  final ZonaLlena llena;
  final int vez;

  const AvisoDeZona(this.llena, this.vez);
}

/// Avisa cuando alguien llena una zona en la partida: "Lola llenó una zona verde: 1.º, +5"
/// (o "Llenaste…"). Lleva la cola de avisos: cada uno se ve [duracionDelAviso] y, si se
/// llenan varias en la misma ronda, salen de a uno. Lo pinta [PildoraDeAviso], encima de la
/// línea de indicación de la partida; el detalle queda en "Lo que pasó".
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
    return BlocListener<SalaBloc, SalaState>(
      listenWhen: (antes, ahora) => !identical(antes.vista, ahora.vista),
      listener: (context, state) => _mirar(state.vista, avisar: true),
      child: _AvisoActual(aviso: _actual, child: widget.child),
    );
  }
}

class _AvisoActual extends InheritedWidget {
  final AvisoDeZona? aviso;

  const _AvisoActual({required this.aviso, required super.child});

  @override
  bool updateShouldNotify(_AvisoActual antes) => antes.aviso != aviso;
}

/// El aviso que se está mostrando, como una píldora de una línea: un punto del color de la
/// zona y qué pasó. Se pone encima de la línea de indicación de la partida (no tapa los
/// puntos, el reloj ni los tableros), aparece con un pop y se va sola; sin aviso, nada. No
/// se puede tocar.
class PildoraDeAviso extends StatelessWidget {
  /// Quién mira: lo suyo dice "Llenaste".
  final String yo;

  const PildoraDeAviso({super.key, required this.yo});

  @override
  Widget build(BuildContext context) {
    final aviso = AvisosDeZona.actual(context);
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: Cartoon.duracion(context, const Duration(milliseconds: 220)),
        switchInCurve: curvaDeGoma,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (hijo, animacion) => FadeTransition(
          opacity: animacion,
          child: ScaleTransition(scale: animacion, child: hijo),
        ),
        child: aviso == null
            ? const SizedBox.shrink(key: ValueKey('sin-aviso'))
            : _Pildora(key: ValueKey('aviso-${aviso.vez}'), llena: aviso.llena, yo: yo),
      ),
    );
  }
}

class _Pildora extends StatelessWidget {
  final ZonaLlena llena;
  final String yo;

  const _Pildora({super.key, required this.llena, required this.yo});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = colorDeZona(llena.zona.color);

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('aviso-de-zona'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Paleta.ficha,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Paleta.tinta, width: 2),
          boxShadow: sombraDura(2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color == null ? Paleta.tintaSuave : coloresDeZona[color],
                shape: BoxShape.circle,
                border: Border.all(color: Paleta.tinta, width: 1.5),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                llena.texto(yo),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
