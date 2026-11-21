import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../modelo/mapa.dart';
import '../../../modelo/tablero.dart';
import '../../animacion/cartoon.dart';
import '../../tema.dart';

/// El tablero chico de un jugador: qué casillas tiene ocupadas, sin los números (no
/// caben; en grande se ven en el detalle de su tablero). Las ocupadas van con el color
/// pleno de su zona y **un punto oscuro al centro**, como una ficha puesta; las vacías,
/// muy aclaradas hacia el cartón. Así se distinguen aunque el tablero sea chiquito, por el
/// punto y por la claridad, y no solo por el color. La que ocupó en la última ronda lleva un aro amarillo,
/// dibujado sobre la tinta de alrededor para que se vea aunque la casilla sea amarilla.
///
/// Con [resaltadas] (la zona que acaba de llenar), esas casillas llevan un aro claro que
/// parpadea tres veces cada vez que cambia [parpadeo], y después queda fijo; con "Quitar
/// animaciones", fijo desde el principio.
///
/// Se dibuja con un solo `CustomPainter`: se redibuja cada vez que llega la sala, y así no
/// son 49 widgets por jugador.
class TableroChico extends StatefulWidget {
  final Mapa mapa;
  final String usuario;
  final Set<String> ocupadas;
  final String? ultima;

  /// Si el jugador ya no está en la partida: se ve apagado.
  final bool apagado;

  /// El lado del tablero entero; por defecto, [ladoNatural].
  final double lado;

  /// Las casillas que se resaltan (la zona que acaba de llenar), o ninguna.
  final Set<String> resaltadas;

  /// Cambia cada vez que hay que volver a parpadear.
  final int parpadeo;

  const TableroChico({
    super.key,
    required this.mapa,
    required this.usuario,
    required this.ocupadas,
    this.ultima,
    this.apagado = false,
    this.lado = ladoNatural,
    this.resaltadas = const {},
    this.parpadeo = 0,
  });

  /// El tamaño de cada casilla, el espacio entre ellas y el borde de la base, sin escalar.
  static const celda = 7.0;
  static const separacion = 1.5;
  static const borde = 3.0;

  /// El lado del tablero entero, sin escalar.
  static const ladoNatural = 7 * celda + 6 * separacion + 2 * borde;

  /// El color de una casilla de una zona de color [zona]: pleno si está ocupada, y si no,
  /// aclarado hacia el cartón.
  static Color colorDeCasilla(Color zona, {required bool ocupada}) =>
      ocupada ? zona : Color.lerp(zona, Paleta.cartonClaro, 0.78)!;

  /// El radio del punto de una casilla ocupada, sin escalar.
  static const radioDelPunto = celda * 0.2;

  /// Cuánto dura el parpadeo: tres veces, prendido y apagado.
  static const duracionDelParpadeo = Duration(milliseconds: 1200);

  @override
  State<TableroChico> createState() => _TableroChicoState();

  /// Las 49 casillas de cada mapa (dónde va cada una y de qué color), calculadas una
  /// sola vez por mapa.
  static final _cache = <int, List<_CeldaChica>>{};

  static List<_CeldaChica> _celdasDe(Mapa mapa) => _cache.putIfAbsent(
        mapa.nivel,
        () => [
          for (final celda in Tablero.desdeMapa(mapa).celdas)
            _CeldaChica(
              notacion: celda.posicion.notacion,
              fila: celda.posicion.fila,
              columna: celda.posicion.columna,
              color: coloresDeZona[celda.color]!,
            ),
        ],
      );
}

class _TableroChicoState extends State<TableroChico> with SingleTickerProviderStateMixin {
  late final _parpadeo = AnimationController(
    vsync: this,
    duration: TableroChico.duracionDelParpadeo,
    value: 1,
  );

  var _primeraVez = true;

  /// El primer parpadeo (si nace con una zona resaltada) arranca aquí y no en `initState`:
  /// saber si hay que quitar animaciones lee `MediaQuery`, y en `initState` no se puede.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_primeraVez) return;
    _primeraVez = false;
    if (widget.resaltadas.isNotEmpty) _parpadear();
  }

  @override
  void didUpdateWidget(TableroChico antes) {
    super.didUpdateWidget(antes);
    if (widget.resaltadas.isNotEmpty && widget.parpadeo != antes.parpadeo) _parpadear();
  }

  void _parpadear() {
    if (!mounted) return;
    // Con "Quitar animaciones", el aro queda fijo desde el principio.
    if (Cartoon.quieto(context)) {
      _parpadeo.value = 1;
    } else {
      _parpadeo.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _parpadeo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resaltadas = widget.resaltadas;
    return Semantics(
      label: 'Tablero de ${widget.usuario}: ${widget.ocupadas.length} de 49 casillas ocupadas',
      child: Opacity(
        opacity: widget.apagado ? 0.5 : 1,
        child: AnimatedBuilder(
          animation: _parpadeo,
          builder: (context, _) {
            final t = _parpadeo.value;
            // Tres veces prendido y apagado ("en dos", como los dibujos viejos); al final,
            // prendido.
            final prendido = t >= 1 || (t * 6).floor().isEven;
            return CustomPaint(
              size: Size.square(widget.lado),
              painter: _PintorDelTableroChico(
                celdas: TableroChico._celdasDe(widget.mapa),
                ocupadas: widget.ocupadas,
                ultima: widget.ultima,
                resaltadas: prendido ? resaltadas : const {},
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CeldaChica {
  final String notacion;
  final int fila;
  final int columna;
  final Color color;

  const _CeldaChica({
    required this.notacion,
    required this.fila,
    required this.columna,
    required this.color,
  });
}

class _PintorDelTableroChico extends CustomPainter {
  final List<_CeldaChica> celdas;
  final Set<String> ocupadas;
  final String? ultima;
  final Set<String> resaltadas;

  _PintorDelTableroChico({
    required this.celdas,
    required this.ocupadas,
    required this.ultima,
    required this.resaltadas,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const paso = TableroChico.celda + TableroChico.separacion;
    // Se dibuja en el tamaño natural y se escala al que tiene.
    canvas.scale(size.width / TableroChico.ladoNatural);
    const natural = Size.square(TableroChico.ladoNatural);

    // La base de tinta, como la del tablero grande.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & natural, const Radius.circular(4)),
      Paint()..color = Paleta.tinta,
    );

    Rect? marco;
    final zona = <Rect>[];
    for (final celda in celdas) {
      final rect = Rect.fromLTWH(
        TableroChico.borde + celda.columna * paso,
        TableroChico.borde + celda.fila * paso,
        TableroChico.celda,
        TableroChico.celda,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        Paint()
          ..color = TableroChico.colorDeCasilla(
            celda.color,
            ocupada: ocupadas.contains(celda.notacion),
          ),
      );
      if (ocupadas.contains(celda.notacion)) {
        // El punto de la ficha puesta: en tinta, que se ve sobre todos los colores.
        canvas.drawCircle(rect.center, TableroChico.radioDelPunto, Paint()..color = Paleta.tinta);
      }
      if (celda.notacion == ultima) marco = rect;
      if (resaltadas.contains(celda.notacion)) zona.add(rect);
    }

    // La zona que acaba de llenar, con un aro claro.
    for (final rect in zona) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(0.9), const Radius.circular(2)),
        Paint()
          ..color = Paleta.cartonClaro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    // El aro de la última, en el espacio de tinta alrededor de la casilla.
    if (marco != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(marco.inflate(1.2), const Radius.circular(2)),
        Paint()
          ..color = Paleta.ficha
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorDelTableroChico antes) =>
      !identical(celdas, antes.celdas) ||
      ultima != antes.ultima ||
      !setEquals(ocupadas, antes.ocupadas) ||
      !setEquals(resaltadas, antes.resaltadas);
}
