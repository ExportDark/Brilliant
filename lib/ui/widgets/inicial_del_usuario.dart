import 'package:flutter/material.dart';

import '../tema.dart';

/// La inicial del usuario en un círculo de cartón con borde de tinta, como una ficha: en
/// "Mi cuenta" y en "Tu nombre".
class InicialDelUsuario extends StatelessWidget {
  final String usuario;

  const InicialDelUsuario(this.usuario, {super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 80,
        height: 80,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Paleta.ficha,
          shape: BoxShape.circle,
          border: Border.all(color: Paleta.tinta, width: grosorDeTinta),
          boxShadow: sombraDura(4),
        ),
        child: Text(
          usuario.isEmpty ? '?' : usuario.characters.first.toUpperCase(),
          style: const TextStyle(
            fontFamily: familiaDeTitulos,
            color: Paleta.tinta,
            fontSize: 34,
          ),
        ),
      ),
    );
  }
}

/// Un ícono y un texto, uno al lado del otro, para el contenido de un botón.
/// Si no cabe (un celular angosto con la letra agrandada), el texto se corta
/// con puntos suspensivos en vez de desbordarse.
class TextoConIcono extends StatelessWidget {
  final IconData icono;
  final String texto;

  const TextoConIcono(this.icono, this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 20),
        const SizedBox(width: 8),
        Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
