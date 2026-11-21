import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../modelo/mapa.dart';
import '../../modelo/tablero.dart';
import '../tema.dart';

/// Un mapa para elegir: su tablero vacío en miniatura ([MiniaturaDeMapa]), con las
/// casillas iniciales marcadas con su estrellita, su nombre y cuántas zonas tiene. La usan "Contra bots" y el lobby del
/// multijugador.
///
/// Con [alElegir] `null` no responde al toque (cuando solo se muestra cuál se eligió).
/// [seleccionada] la pinta del amarillo de ficha.
class TarjetaDeMapa extends StatelessWidget {
  final Mapa mapa;
  final VoidCallback? alElegir;
  final bool seleccionada;

  /// Más chica, para que las 4 quepan en una fila: la miniatura y "Nivel N", sin cuántas
  /// zonas tiene ("Contra bots").
  final bool compacta;

  const TarjetaDeMapa({
    super.key,
    required this.mapa,
    this.alElegir,
    this.seleccionada = false,
    this.compacta = false,
  });

  /// Las 4 tarjetas en una sola fila, compactas: así, en "Contra bots", todo cabe sin bajar.
  static Widget fila({
    required Widget Function(Mapa mapa) tarjeta,
    double separacion = 8,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, mapa) in mapas.indexed) ...[
          if (i > 0) SizedBox(width: separacion),
          Expanded(child: tarjeta(mapa)),
        ],
      ],
    );
  }

  /// La rejilla de dos columnas con que se muestran los mapas: en un celular angosto las
  /// miniaturas se achican, igual que el tablero de la partida.
  static Widget rejilla({
    required Widget Function(Mapa mapa) tarjeta,
    double separacion = 12,
  }) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final ancho = (restricciones.maxWidth - separacion) / 2;
        return Wrap(
          spacing: separacion,
          runSpacing: separacion,
          children: [
            for (final mapa in mapas)
              SizedBox(width: ancho, child: tarjeta(mapa)),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final radio = compacta ? 14.0 : 20.0;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radio),
      side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio),
        boxShadow: sombraDura(compacta ? 3 : 4),
      ),
      child: Material(
        color: seleccionada ? Paleta.ficha : Paleta.cartonClaro,
        shape: forma,
        child: InkWell(
          key: ValueKey('mapa-${mapa.nivel}'),
          customBorder: forma,
          onTap: alElegir,
          child: Padding(
            padding: compacta
                ? const EdgeInsets.fromLTRB(6, 6, 6, 7)
                : const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              children: [
                MiniaturaDeMapa(mapa: mapa),
                SizedBox(height: compacta ? 5 : 10),
                // En una fila de 4 a 320 px, "Nivel N" se achica antes que cortarse.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mapa.nombre,
                    maxLines: 1,
                    style: (compacta ? textos.titleSmall : textos.titleMedium)?.copyWith(
                      color: Paleta.tinta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!compacta)
                  Text(
                    '${mapa.zonas.length} zonas',
                    style: textos.bodySmall?.copyWith(
                      color: seleccionada ? Paleta.tinta : Paleta.tintaSuave,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La miniatura de un mapa: sus 49 casillas del color de su zona, sobre la base de tinta,
/// y las iniciales con su aro y su estrellita, como en la tarjeta de verdad.
///
/// Es un solo `CustomPainter` y no 49 casillas animadas: en el lobby las 4 tarjetas se
/// vuelven a dibujar con cada pregunta a la sala, y así no cuesta nada.
class MiniaturaDeMapa extends StatelessWidget {
  final Mapa mapa;

  const MiniaturaDeMapa({super.key, required this.mapa});

  /// Las casillas que llevan estrella (las iniciales del mapa).
  Set<String> get conEstrella => mapa.casillasIniciales.toSet();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: _PintorDeMiniatura(mapa)),
    );
  }
}

class _PintorDeMiniatura extends CustomPainter {
  final Mapa mapa;

  _PintorDeMiniatura(this.mapa);

  @override
  void paint(Canvas canvas, Size size) {
    final lado = size.shortestSide;
    final relleno = lado * 0.035;
    final separacion = lado * 0.018;
    final celda = (lado - 2 * relleno - 6 * separacion) / 7;

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size.square(lado), Radius.circular(lado * 0.06)),
      Paint()..color = Paleta.tinta,
    );
    final iniciales = mapa.casillasIniciales.toSet();
    for (final casilla in Tablero.desdeMapa(mapa).celdas) {
      final color = coloresDeZona[casilla.color]!;
      final rect = Rect.fromLTWH(
        relleno + casilla.posicion.columna * (celda + separacion),
        relleno + casilla.posicion.fila * (celda + separacion),
        celda,
        celda,
      );
      final forma = RRect.fromRectAndRadius(rect, Radius.circular(celda * 0.18));
      canvas.drawRRect(forma, Paint()..color = color);
      if (!iniciales.contains(casilla.posicion.notacion)) continue;
      // El aro de la inicial, en un tono más oscuro de su zona, y la estrellita arriba a
      // la derecha, como en el tablero de la partida.
      canvas.drawRRect(
        forma.deflate(celda * 0.04),
        Paint()
          ..color = Color.lerp(color, Colors.black, 0.3)!
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, celda * 0.08),
      );
      final radio = celda * 0.17;
      _estrella(
        canvas,
        Offset(rect.right - radio * 1.25, rect.top + radio * 1.25),
        radio,
        Paint()..color = tintaSobre(color),
      );
    }
  }

  /// Una estrella de 5 puntas con centro en [centro].
  static void _estrella(Canvas canvas, Offset centro, double radio, Paint pintura) {
    final camino = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radio : radio * 0.45;
      final angulo = -math.pi / 2 + i * math.pi / 5;
      final punto = centro + Offset(math.cos(angulo) * r, math.sin(angulo) * r);
      i == 0 ? camino.moveTo(punto.dx, punto.dy) : camino.lineTo(punto.dx, punto.dy);
    }
    canvas.drawPath(camino..close(), pintura);
  }

  @override
  bool shouldRepaint(_PintorDeMiniatura antes) => !identical(mapa, antes.mapa);
}
