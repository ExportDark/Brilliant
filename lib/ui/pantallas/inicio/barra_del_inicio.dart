import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../animacion/ambiente.dart';
import '../../animacion/cartoon.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';
import 'pestanas.dart';

/// La barra de abajo del inicio en línea: Clasificación, Ligas, **Jugar** (la ficha grande del
/// centro), Sala y Amigos. Está fuera de las pestañas: no se mueve cuando cambian. En la partida
/// no se ve.
///
/// El elegido sube como ficha amarilla con un rebote de goma. Jugar muestra un reloj de arena
/// mientras se busca partida, para que se vea desde cualquier pestaña; Amigos, cuántas
/// solicitudes e invitaciones hay.
class BarraDelInicio extends StatelessWidget {
  final PestanaDelInicio actual;
  final ValueChanged<PestanaDelInicio> alElegir;

  /// Cuántas solicitudes de amistad e invitaciones esperan respuesta.
  final int avisosDeAmigos;

  /// Si se está buscando partida.
  final bool buscando;

  const BarraDelInicio({
    super.key,
    required this.actual,
    required this.alElegir,
    this.avisosDeAmigos = 0,
    this.buscando = false,
  });

  /// El alto de la tira de cartón, y lo que sobresale la ficha de Jugar por arriba.
  static const alto = 62.0;
  static const sobresale = 22.0;
  static const diametroDeJugar = 64.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('barra-del-inicio'),
      height: alto + sobresale + MediaQuery.paddingOf(context).bottom,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: sobresale,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Paleta.carton,
                border: Border(top: BorderSide(color: Paleta.tinta, width: grosorDeTinta)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    for (final pestana in PestanaDelInicio.values)
                      Expanded(
                        child: pestana == PestanaDelInicio.jugar
                            ? _EtiquetaDeJugar(elegida: actual == pestana)
                            : _ItemDeBarra(
                                pestana: pestana,
                                elegida: actual == pestana,
                                avisos: pestana == PestanaDelInicio.amigos ? avisosDeAmigos : 0,
                                alTocar: () => alElegir(pestana),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _FichaDeJugar(
                elegida: actual == PestanaDelInicio.jugar,
                buscando: buscando,
                alTocar: () => alElegir(PestanaDelInicio.jugar),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uno de los cuatro botones de los lados: su ícono (en una ficha amarilla si es el elegido, que
/// rebota al llegar) y su nombre.
class _ItemDeBarra extends StatefulWidget {
  final PestanaDelInicio pestana;
  final bool elegida;
  final int avisos;
  final VoidCallback alTocar;

  const _ItemDeBarra({
    required this.pestana,
    required this.elegida,
    required this.avisos,
    required this.alTocar,
  });

  @override
  State<_ItemDeBarra> createState() => _ItemDeBarraState();
}

class _ItemDeBarraState extends State<_ItemDeBarra> with SingleTickerProviderStateMixin {
  /// El rebote al elegirlo. Empieza terminado: en reposo no se mueve nada.
  late final _rebote = AnimationController(vsync: this, duration: Cartoon.brinco, value: 1);

  @override
  void didUpdateWidget(_ItemDeBarra antes) {
    super.didUpdateWidget(antes);
    if (widget.elegida && !antes.elegida && !Cartoon.quieto(context)) _rebote.forward(from: 0);
  }

  @override
  void dispose() {
    _rebote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final elegida = widget.elegida;

    return Semantics(
      button: true,
      selected: elegida,
      label: widget.pestana.nombre,
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('pestana-${widget.pestana.name}'),
        onTap: widget.alTocar,
        radius: 36,
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _rebote,
                    builder: (context, hijo) => Transform.scale(
                      // Al llegar: se achica y vuelve pasándose, con la goma.
                      scale: _rebote.value >= 1 ? 1 : 0.7 + 0.3 * curvaDeGoma.transform(_rebote.value),
                      child: hijo,
                    ),
                    child: AnimatedContainer(
                      duration: Cartoon.duracion(context, const Duration(milliseconds: 120)),
                      width: 46,
                      height: 30,
                      decoration: BoxDecoration(
                        color: elegida ? Paleta.ficha : Colors.transparent,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: elegida ? Paleta.tinta : Colors.transparent,
                          width: grosorDeTinta,
                        ),
                      ),
                      child: Icon(
                        widget.pestana.icono,
                        size: 22,
                        color: elegida ? Paleta.tinta : Paleta.tintaSuave,
                      ),
                    ),
                  ),
                  if (widget.avisos > 0)
                    Positioned(right: -2, top: -6, child: _GloboDeAvisos(widget.avisos)),
                ],
              ),
              const SizedBox(height: 2),
              // "Clasificación" es largo: se achica antes que cortarse.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.pestana.nombre,
                    style: textos.labelSmall?.copyWith(
                      fontWeight: elegida ? FontWeight.w800 : FontWeight.w600,
                      color: elegida ? Paleta.tinta : Paleta.tintaSuave,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El número rojo de Amigos: cuántas cosas esperan una respuesta. Entra con el "¡ding!" de goma y,
/// cada vez que el número cambia, da un saltito.
class _GloboDeAvisos extends StatefulWidget {
  final int cuantos;

  const _GloboDeAvisos(this.cuantos);

  @override
  State<_GloboDeAvisos> createState() => _GloboDeAvisosState();
}

class _GloboDeAvisosState extends State<_GloboDeAvisos> with SingleTickerProviderStateMixin {
  late final _ding = AnimationController(vsync: this, duration: Cartoon.brinco, value: 1);
  var _porEntrar = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_porEntrar) {
      _porEntrar = false;
      if (!Cartoon.quieto(context)) _ding.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(_GloboDeAvisos antes) {
    super.didUpdateWidget(antes);
    if (widget.cuantos != antes.cuantos && !Cartoon.quieto(context)) _ding.forward(from: 0);
  }

  @override
  void dispose() {
    _ding.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ding,
      builder: (context, hijo) => Transform.scale(
        scale: _ding.value >= 1 ? 1 : curvaDeGoma.transform(_ding.value),
        child: hijo,
      ),
      child: Container(
        key: const ValueKey('avisos-de-amigos'),
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Paleta.peligro,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Paleta.tinta, width: 1.8),
        ),
        child: Text(
          widget.cuantos > 9 ? '9+' : '${widget.cuantos}',
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1),
        ),
      ),
    );
  }
}

/// El nombre de Jugar, abajo en la tira, bajo la ficha grande.
class _EtiquetaDeJugar extends StatelessWidget {
  final bool elegida;

  const _EtiquetaDeJugar({required this.elegida});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: ExcludeSemantics(
          child: Text(
            PestanaDelInicio.jugar.nombre,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: elegida ? FontWeight.w800 : FontWeight.w600,
              color: elegida ? Paleta.tinta : Paleta.tintaSuave,
            ),
          ),
        ),
      ),
    );
  }
}

/// La ficha redonda y amarilla del centro: un dado, o un reloj de arena mientras se busca
/// partida. Al tocarla se hunde como todas las piezas. De vez en cuando da un brinco (cada ~10 s) y,
/// mientras se busca, late y el reloj de arena se da vuelta (cada ~2,5 s): así se nota que busca,
/// desde cualquier pestaña.
class _FichaDeJugar extends StatelessWidget {
  final bool elegida;
  final bool buscando;
  final VoidCallback alTocar;

  const _FichaDeJugar({required this.elegida, required this.buscando, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    return Ambiente(
      cada: buscando ? const Duration(milliseconds: 2500) : const Duration(seconds: 10),
      duracion: const Duration(milliseconds: 520),
      desfase: const Duration(seconds: 3),
      builder: (context, t) {
        // El brinco: sube y baja en parábola y se aplasta al caer. Buscando, late en su lugar.
        final salto = buscando ? 0.0 : -14 * 4 * t * (1 - t);
        final aplastado = buscando || t < 0.8 ? 0.0 : 0.14 * math.sin(math.pi * (t - 0.8) / 0.2);
        final latido = buscando ? 1 + 0.06 * math.sin(math.pi * t) : 1.0;
        // El reloj de arena se da vuelta "en dos".
        final giro = buscando ? math.pi * EnDos(Curves.easeInOut, const Duration(milliseconds: 520)).transform(t) : 0.0;
        return Transform.translate(
          offset: Offset(0, salto),
          child: Transform.scale(
            scale: latido,
            child: AplastarYEstirar(aplastado: aplastado, child: _ficha(giro)),
          ),
        );
      },
    );
  }

  Widget _ficha(double giro) {
    const d = BarraDelInicio.diametroDeJugar;
    return Semantics(
      button: true,
      selected: elegida,
      label: buscando ? 'Jugar, buscando partida' : 'Jugar',
      excludeSemantics: true,
      child: PiezaPresionable(
        radio: d / 2,
        alto: 4,
        child: Material(
          color: Paleta.ficha,
          shape: const CircleBorder(side: BorderSide(color: Paleta.tinta, width: grosorDeTinta)),
          child: InkWell(
            key: const ValueKey('pestana-jugar'),
            customBorder: const CircleBorder(),
            onTap: alTocar,
            child: SizedBox.square(
              dimension: d,
              child: Transform.rotate(
                angle: giro,
                child: Icon(
                  buscando ? Icons.hourglass_top_rounded : PestanaDelInicio.jugar.icono,
                  size: 34,
                  color: Paleta.tinta,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
