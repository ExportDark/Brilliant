import 'package:flutter/material.dart';

/// Las pestañas del inicio en línea, en el orden de la barra de abajo: la de jugar va al
/// centro.
enum PestanaDelInicio {
  clasificacion('Clasificación', 'Clasificación', Icons.leaderboard_rounded),
  ligas('Ligas', 'Ligas', Icons.military_tech_rounded),
  jugar('Jugar', 'Brilliant', Icons.casino_rounded),
  sala('Sala', 'Sala', Icons.meeting_room_rounded),
  amigos('Amigos', 'Amigos', Icons.group_rounded);

  /// El nombre en la barra.
  final String nombre;

  /// El título de la barra de arriba cuando está a la vista.
  final String titulo;
  final IconData icono;

  const PestanaDelInicio(this.nombre, this.titulo, this.icono);

  /// Si la pestaña arma su propia hoja (`HojaDePantalla`, sin desplazarse). Las que no, se
  /// siguen envolviendo en una bandeja que se desplaza.
  bool get conHojaPropia => this == jugar || this == sala || this == clasificacion || this == ligas;
}
