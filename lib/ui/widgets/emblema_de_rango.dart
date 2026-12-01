import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../clasificacion/ligas.dart';
import '../../clasificacion/modelos.dart';
import '../tema.dart';

/// El emblema de un rango: un escudo del color de su liga, con el número de su división (de
/// la V a la I), una estrella en Maestro y un trofeo en Retador. Sin rango todavía (en las
/// partidas de clasificación), un escudo gris con "?". Está dibujado aquí: no son las
/// imágenes de nadie.
class EmblemaDeRango extends StatelessWidget {
  /// El rango, o `null` si todavía no tiene.
  final RangoDeJugador? rango;
  final double tamano;

  /// La liga del marco: un aro de su color alrededor del escudo. Es lo que se lleva quien se
  /// clasificó en la última temporada que cerró (su mejor liga), hasta que cierre la siguiente. El
  /// emblema mide lo mismo con marco que sin él: el escudo se achica un poco por dentro.
  final Liga? marco;

  const EmblemaDeRango({super.key, required this.rango, this.tamano = 44, this.marco});

  @override
  Widget build(BuildContext context) {
    final liga = rango?.liga;
    final division = rango?.division;
    final color = liga?.color ?? Paleta.baseTablero;
    final tinta = tintaSobre(color);
    final lado = tamano * 0.46;

    final Widget centro;
    if (liga == null) {
      centro = Text('?', style: _estilo(lado, Paleta.tintaSuave));
    } else if (liga == Liga.retador) {
      centro = Icon(Icons.emoji_events_rounded, size: lado * 1.3, color: tinta);
    } else if (division == null) {
      centro = Icon(Icons.star_rounded, size: lado * 1.35, color: tinta);
    } else {
      centro = Text(romano(division), style: _estilo(lado * (division == 3 || division == 4 ? 0.85 : 1), tinta));
    }

    final escudo = SizedBox(
      key: const ValueKey('emblema-de-rango'),
      width: tamano,
      height: tamano * 1.1,
      child: CustomPaint(
        painter: _PintorDelEscudo(color, liga == Liga.retador),
        child: Padding(
          padding: EdgeInsets.only(bottom: tamano * 0.1),
          child: Center(child: centro),
        ),
      ),
    );
    final marco = this.marco;
    return Semantics(
      label: marco == null
          ? rango?.nombre ?? 'En clasificación'
          : '${rango?.nombre ?? 'En clasificación'}, marco de ${marco.nombre}',
      excludeSemantics: true,
      child: marco == null
          ? escudo
          : SizedBox(
              key: ValueKey('marco-${marco.codigo}'),
              width: tamano,
              height: tamano * 1.1,
              child: CustomPaint(
                painter: _PintorDelMarco(marco.color, marco == Liga.retador),
                child: Center(child: Transform.scale(scale: 0.74, child: escudo)),
              ),
            ),
    );
  }

  static TextStyle _estilo(double tamano, Color color) =>
      TextStyle(fontFamily: familiaDeTitulos, fontSize: tamano, color: color, height: 1);
}

/// El aro de un marco: un anillo del color de la liga con su contorno de tinta; el de Retador lleva además
/// un hilo azul por dentro, para no confundirlo con el de Oro.
class _PintorDelMarco extends CustomPainter {
  final Color color;
  final bool conHiloAzul;

  _PintorDelMarco(this.color, this.conHiloAzul);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final radio = math.min(size.width, size.height) / 2;
    final grosor = math.max(2.5, size.width * 0.1);
    final aro = Rect.fromCircle(center: centro, radius: radio - grosor / 2);
    canvas.drawOval(aro, Paint()..color = Colors.transparent);
    canvas.drawOval(
      aro,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor,
    );
    final contorno = Paint()
      ..color = Paleta.tinta
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, size.width * 0.035);
    canvas.drawOval(Rect.fromCircle(center: centro, radius: radio - 0.6), contorno);
    canvas.drawOval(Rect.fromCircle(center: centro, radius: radio - grosor + 0.6), contorno);
    if (conHiloAzul) {
      canvas.drawOval(
        Rect.fromCircle(center: centro, radius: radio - grosor / 2),
        Paint()
          ..color = const Color(0xFF2D6CDF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor * 0.25,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorDelMarco antes) => antes.color != color || antes.conHiloAzul != conHiloAzul;
}

class _PintorDelEscudo extends CustomPainter {
  final Color color;
  final bool conBorde;

  _PintorDelEscudo(this.color, this.conBorde);

  @override
  void paint(Canvas canvas, Size size) {
    final ancho = size.width;
    final alto = size.height;
    final escudo = Path()
      ..moveTo(ancho * 0.5, 0)
      ..lineTo(ancho * 0.94, alto * 0.14)
      ..lineTo(ancho * 0.94, alto * 0.52)
      ..quadraticBezierTo(ancho * 0.94, alto * 0.82, ancho * 0.5, alto)
      ..quadraticBezierTo(ancho * 0.06, alto * 0.82, ancho * 0.06, alto * 0.52)
      ..lineTo(ancho * 0.06, alto * 0.14)
      ..close();
    final grosor = math.max(1.5, ancho * 0.06);

    canvas.drawPath(escudo, Paint()..color = color);
    // Un reflejo claro arriba a la izquierda, como una ficha de plástico.
    canvas.save();
    canvas.clipPath(escudo);
    canvas.drawCircle(
      Offset(ancho * 0.3, alto * 0.18),
      ancho * 0.42,
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.restore();
    canvas.drawPath(
      escudo,
      Paint()
        ..color = Paleta.tinta
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor
        ..strokeJoin = StrokeJoin.round,
    );
    if (conBorde) {
      // Retador: un segundo borde azul por dentro.
      canvas.drawPath(
        escudo,
        Paint()
          ..color = const Color(0xFF2D6CDF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor * 0.6
          ..maskFilter = null,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorDelEscudo antes) => antes.color != color || antes.conBorde != conBorde;
}
