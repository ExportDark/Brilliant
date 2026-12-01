import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../animacion/cartoon.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/piezas.dart';
import '../clasificacion/textos_clasificacion.dart';

/// El resultado de una partida en línea para la clasificación, como una **escena** corta: cuántos LP
/// ganó o perdió quien mira (el número aparece con rebote), la barra de LP que se llena o se vacía de
/// donde estaba a donde quedó, y, si cambió de división, el emblema que se da vuelta: al subir, el nuevo
/// entra con su "¡ding!"; al bajar, tiembla y cae. Con el colchón o en Bronce V dice por qué no bajó. En
/// las partidas de clasificación dice cuántas lleva. Si no se puede ver (el servidor no contesta), no
/// estorba: no aparece.
///
/// La escena empieza cuando ya se cerró el iris del final y llegaron los datos. Con "Quitar animaciones"
/// se ve directo cómo quedó.
///
/// El servidor guarda la partida al terminar, pero otro jugador puede ver el resultado un
/// instante antes de que esté lista: si todavía no está, se vuelve a pedir un par de veces.
class TarjetaClasificatoria extends StatefulWidget {
  final String codigo;
  final String usuario;

  /// Cuánto se espera entre un intento y el siguiente. Las pruebas lo acortan.
  final Duration espera;

  const TarjetaClasificatoria({
    super.key,
    required this.codigo,
    required this.usuario,
    this.espera = const Duration(seconds: 1),
  });

  /// Cuántas veces se pide, en total, si la partida todavía no está.
  static const intentos = 4;

  /// Lo que dura la escena (sin contar la espera a que se cierre el iris).
  static const duracionDeLaEscena = Duration(milliseconds: 1300);

  @override
  State<TarjetaClasificatoria> createState() => _TarjetaClasificatoriaState();
}

class _TarjetaClasificatoriaState extends State<TarjetaClasificatoria> with SingleTickerProviderStateMixin {
  PartidaDeJugador? _partida;

  /// Cuántas partidas de clasificación lleva, si esta fue una de ellas.
  int? _deClasificacion;

  /// Mi puesto en la tabla ahora, si ya estoy clasificado.
  int? _puesto;
  var _fallo = false;
  Timer? _reintento;

  /// Cuándo se montó, en el reloj de los cuadros (el mismo con que corre el iris; en las pruebas, el
  /// de mentira): con un cronómetro de verdad, una máquina lenta podía saltarse la espera.
  final _montadaEn = SchedulerBinding.instance.currentSystemFrameTimeStamp;

  /// El reloj de toda la escena: la espera a que se cierre el iris y después la escena misma. Empieza
  /// terminado: sin datos no hay nada que animar.
  late final _escena = AnimationController(vsync: this, value: 1);
  var _espera = Duration.zero;

  @override
  void initState() {
    super.initState();
    _pedir(1);
  }

  @override
  void dispose() {
    _reintento?.cancel();
    _escena.dispose();
    super.dispose();
  }

  Future<void> _pedir(int intento) async {
    final cliente = context.read<ClienteClasificacion>();
    try {
      final partida = await cliente.partida(widget.codigo);
      int? jugadas;
      int? puesto;
      if (partida.cambio == null && partida.rangoDespues == null && !partida.anulada) {
        // Una de las 5 de clasificación: mi rango dice cuántas llevo (esta fue la última). Es un
        // adorno: si no llega, la escena sale igual, sin el "x de 5".
        try {
          jugadas = (await cliente.yo()).rango.jugadasDeClasificacion;
        } on Object {
          jugadas = null;
        }
      } else if (partida.rangoDespues != null) {
        // Dónde quedó en la tabla: un adorno, si no llega no pasa nada.
        try {
          puesto = (await cliente.yo()).puesto;
        } on Object {
          puesto = null;
        }
      }
      if (!mounted) return;
      setState(() {
        _partida = partida;
        _deClasificacion = jugadas;
        _puesto = puesto;
      });
      _empezarLaEscena();
    } on ErrorDeClasificacion catch (error) {
      if (!mounted) return;
      if (error.codigo == 'partida_no_encontrada' && intento < TarjetaClasificatoria.intentos) {
        _reintento = Timer(widget.espera, () => _pedir(intento + 1));
      } else {
        setState(() => _fallo = true);
      }
    } on Object {
      if (!mounted) return;
      setState(() => _fallo = true);
    }
  }

  /// Arranca la escena cuando ya pasó el cierre del iris (si los datos llegaron antes, espera lo que falta).
  /// Lo que pasó se mide con la hora del último cuadro: mientras corre el iris hay un cuadro cada 16 ms, y
  /// si los datos llegan tarde, el iris ya terminó y no hay nada que esperar.
  void _empezarLaEscena() {
    if (Cartoon.quieto(context)) {
      _escena.value = 1;
      return;
    }
    final pasado = SchedulerBinding.instance.currentSystemFrameTimeStamp - _montadaEn;
    _espera = pasado >= Cartoon.irisCierre ? Duration.zero : Cartoon.irisCierre - pasado;
    _escena.duration = _espera + TarjetaClasificatoria.duracionDeLaEscena;
    _escena.forward(from: 0);
  }

  /// Cómo va la escena, de 0 a 1 (sin contar la espera).
  double get _t {
    final total = _escena.duration;
    if (total == null) return 1;
    final dentro = _escena.value * total.inMilliseconds - _espera.inMilliseconds;
    return (dentro / TarjetaClasificatoria.duracionDeLaEscena.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final partida = _partida;
    if (_fallo) return const SizedBox.shrink();
    if (partida == null) {
      // Quieto a propósito: sin animaciones sin fin.
      return const Padding(
        key: ValueKey('clasificatoria-cargando'),
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_rounded, size: 22, color: Paleta.tintaSuave),
            SizedBox(width: 12),
            Expanded(child: Text('Calculando tu rango…')),
          ],
        ),
      );
    }
    return AnimatedBuilder(
      animation: _escena,
      builder: (context, _) => _Contenido(
        partida: partida,
        deClasificacion: _deClasificacion,
        puesto: _puesto,
        t: _t,
      ),
    );
  }
}

/// Un tramo de la escena, de [inicio] a [fin], como un número de 0 a 1.
double _tramo(double t, double inicio, double fin, [Curve curva = Curves.easeOutCubic]) =>
    curva.transform(((t - inicio) / (fin - inicio)).clamp(0.0, 1.0));

class _Contenido extends StatelessWidget {
  final PartidaDeJugador partida;
  final int? deClasificacion;
  final int? puesto;

  /// Cómo va la escena, de 0 a 1.
  final double t;

  const _Contenido({required this.partida, required this.deClasificacion, required this.puesto, required this.t});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final antes = partida.rangoAntes;
    final despues = partida.rangoDespues;
    final cambio = partida.cambio;
    final sube = partida.subio;
    final baja = partida.bajo;
    // Si cambió de división, el emblema se da vuelta a mitad de la escena.
    final cambioDeDivision = (sube || baja) && !partida.anulada;
    final yaCambio = !cambioDeDivision || t >= 0.45;

    final String titular;
    final String detalle;
    final Color color;
    if (partida.anulada) {
      // Terminó por abandono antes de la ronda 3: a quien se quedó no se le toca nada.
      final meFui = partida.estado != 'activo';
      titular = meFui && cambio != null && cambio != 0 ? cambioDeLp(partida) : meFui ? 'Clasificación' : 'Partida anulada';
      detalle = meFui
          ? 'Te fuiste al empezar la partida.'
          : cambio == null
          ? 'Alguien se fue al empezar: esta partida no cuenta para tu clasificación.'
          : 'Alguien se fue al empezar: no ganas ni pierdes LP.';
      color = meFui ? Paleta.peligro : Paleta.tintaSuave;
    } else if (cambio != null && despues != null) {
      titular = cambioDeLp(partida);
      detalle = sube
          ? '¡Subiste a ${despues.nombre}!'
          : baja
          ? 'Bajaste a ${despues.nombre}.'
          : despues.detalle;
      color = cambio == 0
          ? Paleta.tintaSuave
          : cambio > 0
          ? Paleta.disponible
          : Paleta.peligro;
    } else if (partida.terminoLaClasificacion && despues != null) {
      titular = '¡Clasificado!';
      detalle = 'Terminaste tus 5 partidas de clasificación: quedaste en ${despues.nombre}.';
      color = Paleta.disponible;
    } else {
      titular = 'Clasificación';
      detalle = deClasificacion == null
          ? 'Esta partida cuenta para tu clasificación.'
          : 'Partida de clasificación $deClasificacion de 5.';
      color = Paleta.tinta;
    }

    // La barra (o, en Maestro y Retador, solo los LP): cuando hay un cambio de LP que mostrar.
    final conBarra = !partida.anulada && cambio != null && despues != null;
    final proteccion = switch (partida.proteccion) {
      'colchon' => 'Colchón: no bajas de división',
      'suelo' => 'No se baja de Bronce V',
      _ => null,
    };

    return Column(
      key: const ValueKey('tarjeta-clasificatoria'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Emblema(antes: antes, despues: despues, yaCambio: yaCambio, sube: sube, baja: baja, t: t),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // El número entra con rebote de goma.
                  Transform.scale(
                    scale: 0.4 + 0.6 * _tramo(t, 0, 0.27, curvaDeGoma),
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(titular, key: const ValueKey('cambio-de-lp'), style: textos.headlineSmall?.copyWith(color: color)),
                          ),
                        ),
                        if (proteccion != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Opacity(
                              opacity: _tramo(t, 0.35, 0.5),
                              child: Container(
                                key: const ValueKey('proteccion-de-lp'),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: decoracionDePieza(color: Paleta.aviso, radio: 10, alto: 0, borde: 1.8),
                                child: Text(
                                  proteccion,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textos.bodySmall?.copyWith(color: Paleta.tinta, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (conBarra) _BarraDeLp(partida: partida, t: t),
                  Text(
                    detalle,
                    key: const ValueKey('detalle-clasificatoria'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
                  if (puesto != null)
                    Opacity(
                      opacity: _tramo(t, 0.7, 0.95),
                      child: Text(
                        '$puesto.º del servidor',
                        key: const ValueKey('puesto-en-la-tabla'),
                        style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// El emblema de la escena: el de antes, y si cambió de división, el nuevo que lo reemplaza a mitad de
/// camino (al subir, con su "¡ding!"; al bajar, después de un temblor y una caída).
class _Emblema extends StatelessWidget {
  final RangoDeJugador? antes;
  final RangoDeJugador? despues;
  final bool yaCambio;
  final bool sube;
  final bool baja;
  final double t;

  const _Emblema({
    required this.antes,
    required this.despues,
    required this.yaCambio,
    required this.sube,
    required this.baja,
    required this.t,
  });

  static const _tamano = 52.0;

  @override
  Widget build(BuildContext context) {
    final cambia = sube || baja;
    final Widget emblema;
    if (!cambia) {
      emblema = EmblemaDeRango(rango: despues, tamano: _tamano);
    } else if (!yaCambio) {
      // El de antes se achica un poco antes de irse.
      final achica = 1 - 0.25 * _tramo(t, 0.3, 0.45, Curves.easeIn);
      emblema = Transform.scale(scale: achica, child: EmblemaDeRango(rango: antes, tamano: _tamano));
    } else {
      // El nuevo: al subir entra con su "¡ding!"; al bajar, sin él.
      emblema = sube
          ? EmblemaConDing(key: ValueKey('emblema-nuevo-${despues?.nombre}'), rango: despues, tamano: _tamano)
          : EmblemaDeRango(rango: despues, tamano: _tamano);
    }
    // Al bajar, tiembla un instante y cae unos puntos.
    final caida = baja && t >= 0.35 ? 6 * _tramo(t, 0.35, 0.5) : 0.0;
    final temblor = baja && t >= 0.35 && t < 0.5 ? math.sin(t * 90) * 0.06 : 0.0;
    return SizedBox(
      width: _tamano + 4,
      height: _tamano * 1.1 + 8,
      child: Center(
        child: Transform.translate(
          offset: Offset(0, caida),
          child: Transform.rotate(angle: temblor, child: emblema),
        ),
      ),
    );
  }
}

/// La barra de LP de la escena: de donde estaba a donde quedó. Al subir llega a 100 y vuelve a empezar en la
/// división nueva; al bajar se vacía y se vuelve a llenar hasta donde cae. Mide siempre lo mismo.
class _BarraDeLp extends StatelessWidget {
  final PartidaDeJugador partida;
  final double t;

  const _BarraDeLp({required this.partida, required this.t});

  /// Los LP que se muestran en este momento.
  double _lp() {
    final antes = (partida.rangoAntes?.lp ?? 0).toDouble();
    final despues = (partida.rangoDespues?.lp ?? 0).toDouble();
    if (partida.subio) {
      if (t < 0.45) return antes + (100 - antes) * _tramo(t, 0.05, 0.4);
      return despues * _tramo(t, 0.5, 0.9);
    }
    if (partida.bajo) {
      if (t < 0.45) return antes * (1 - _tramo(t, 0.05, 0.35));
      return 100 + (despues - 100) * _tramo(t, 0.5, 0.85);
    }
    // Sin cambio de división (también cuando el colchón o el suelo la frenan): de donde estaba a donde quedó.
    return antes + (despues - antes) * _tramo(t, 0.1, 0.7);
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lp = _lp();
    final sinTope = partida.rangoDespues?.division == null;
    if (sinTope) {
      // En Maestro y Retador los LP no tienen tope: no hay barra que llenar.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text('${lp.round()} LP', key: const ValueKey('lp-de-la-escena'), style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Container(
              key: const ValueKey('barra-de-lp-de-la-escena'),
              height: 10,
              decoration: BoxDecoration(
                color: Paleta.baseTablero,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: Paleta.tinta, width: 1.5),
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (lp / 100).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Paleta.tinta, borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${lp.round()} / 100',
            key: const ValueKey('lp-de-la-escena'),
            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Una sala con código del servidor: se juega igual, pero no toca el rango. Una sola línea.
class TarjetaAmistosa extends StatelessWidget {
  const TarjetaAmistosa({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Text(
      'Partida amistosa: no cuenta para tu rango. Para subir de liga, usa "Buscar partida".',
      key: const ValueKey('tarjeta-amistosa'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
    );
  }
}
