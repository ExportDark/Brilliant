import 'package:flutter/material.dart';

import '../tema.dart';
import 'piezas.dart';

/// Una letra del código de una sala en su ficha de cartón, como las letras de un juego de
/// mesa: así se dicta de a una sin perderse. [resaltada] marca la siguiente por escribir.
class FichaDeLetra extends StatelessWidget {
  final String letra;
  final double ancho;
  final bool resaltada;

  const FichaDeLetra(this.letra, {super.key, this.ancho = 40, this.resaltada = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ancho,
      height: ancho * 1.25,
      alignment: Alignment.center,
      margin: const EdgeInsets.only(bottom: 3),
      decoration: decoracionDePieza(
        color: resaltada ? Paleta.aviso : Paleta.cartonClaro,
        radio: 8,
        alto: 3,
      ),
      child: Text(
        letra,
        style: TextStyle(
          fontFamily: familiaDeTitulos,
          fontSize: ancho * 0.65,
          color: Paleta.tinta,
        ),
      ),
    );
  }
}
