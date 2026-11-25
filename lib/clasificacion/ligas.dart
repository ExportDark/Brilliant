import 'package:flutter/material.dart';

/// Las ligas del League of Legends de 2013 a 2018. Retador son los 3 de Maestro con más LP;
/// el servidor lo dice, la app solo lo muestra.
enum Liga {
  bronce('bronce', 'Bronce', Color(0xFFB87333)),
  plata('plata', 'Plata', Color(0xFF9FAEBD)),
  oro('oro', 'Oro', Color(0xFFF2B705)),
  platino('platino', 'Platino', Color(0xFF3FB8AF)),
  diamante('diamante', 'Diamante', Color(0xFF5BB6F0)),
  maestro('maestro', 'Maestro', Color(0xFF8E5FD1)),
  retador('retador', 'Retador', Color(0xFFFFC83D));

  /// Como lo manda el servidor.
  final String codigo;
  final String nombre;
  final Color color;

  const Liga(this.codigo, this.nombre, this.color);

  /// La liga de un código del servidor, o `null` si la app no la conoce (un servidor más
  /// nuevo): quien lo lee la trata como una respuesta rara.
  static Liga? desdeCodigo(String codigo) =>
      Liga.values.where((l) => l.codigo == codigo).firstOrNull;

  /// Las que tienen divisiones de la V a la I; Maestro y Retador no.
  bool get tieneDivisiones => index <= Liga.diamante.index;
}

/// "V", "IV"… para la división 5 a 1.
String romano(int division) => switch (division) {
  1 => 'I',
  2 => 'II',
  3 => 'III',
  4 => 'IV',
  5 => 'V',
  _ => '$division',
};
