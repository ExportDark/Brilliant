import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/cola.dart';
import '../../../multijugador/cola_cubit.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';

/// "Buscar partida": el botón para entrar a la cola, y mientras se busca, cuánto lleva y
/// "Cancelar". Dice por qué se salió de la cola si fue sin querer (no aceptó a tiempo, rechazó)
/// y si alguien no aceptó y se volvió a buscar. Necesita un [ColaCubit] más arriba.
///
/// **Mide lo mismo buscando que sin buscar** ([altoDeLaFila]): una fila de 58 dp (el botón, o la
/// píldora de la búsqueda con su "Cancelar") y una línea debajo. Así, al empezar a buscar, nada de
/// la hoja se mueve.
///
/// La partida que se encuentra se acepta en el diálogo que abre `PantallaInicioEnLinea`.
class BuscadorDePartida extends StatelessWidget {
  /// Si se puede empezar a buscar: no mientras se crea una sala o se entra a una.
  final bool libre;

  const BuscadorDePartida({super.key, this.libre = true});

  /// El alto de la fila de arriba: el botón (54 y 4 de sombra), o la píldora.
  static const altoDeLaFila = 58.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ColaCubit, ColaState>(
      builder: (context, estado) {
        final cola = context.read<ColaCubit>();
        final actual = estado.estado;
        final textos = Theme.of(context).textTheme;

        if (estado.enLaCola) {
          final buscando = actual is ColaBuscando ? actual : null;
          return Column(
            key: const ValueKey('buscando-partida'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: altoDeLaFila,
                padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
                decoration: decoracionDePieza(color: Paleta.aviso, radio: 14, alto: 0),
                child: Row(
                  children: [
                    // Quieto a propósito: una animación sin fin impide que las pruebas den la pantalla
                    // por asentada, y "Quitar animaciones" pide lo mismo.
                    const Icon(Icons.hourglass_top_rounded, size: 26, color: Paleta.tinta),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            buscando == null ? '¡Partida encontrada!' : 'Buscando partida',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textos.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            buscando == null
                                ? 'Acepta para jugar.'
                                : '${_tiempo(buscando.segundos)} · ${_cuantosBuscan(actual.buscando)}',
                            key: const ValueKey('tiempo-de-cola'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      key: const ValueKey('boton-cancelar-busqueda'),
                      onPressed: cola.cancelar,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Cancelar', style: TextStyle(fontSize: 15)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _Linea(
                texto: estado.error ?? ((buscando?.alguienNoAcepto ?? false) ? 'Alguien no aceptó. Sigues en la cola.' : null),
                clave: estado.error != null ? 'error-de-cola' : 'alguien-no-acepto',
                color: estado.error != null ? Paleta.peligro : Paleta.tintaSuave,
              ),
            ],
          );
        }

        final motivo = actual is ColaFuera ? actual.motivo : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PiezaPresionable(
              child: FilledButton(
                key: const ValueKey('boton-buscar-partida'),
                onPressed: libre && !estado.ocupado ? cola.buscar : null,
                child: estado.ocupado
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Paleta.tinta),
                      )
                    : const Text('Buscar partida'),
              ),
            ),
            const SizedBox(height: 6),
            if (estado.error != null)
              _Linea(texto: estado.error, clave: 'error-de-cola', color: Paleta.peligro)
            else
              _Linea(
                texto: motivo == null ? 'Clasificatoria · hasta 4 jugadores' : _textoDelMotivo(motivo),
                clave: motivo == null ? null : 'motivo-de-salida',
                color: motivo == null ? Paleta.tintaSuave : Paleta.peligro,
                unaLinea: motivo == null,
              ),
          ],
        );
      },
    );
  }

  static String _tiempo(int segundos) =>
      '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

  static String _cuantosBuscan(int n) => n == 1 ? '1 buscando' : '$n buscando';

  static String _textoDelMotivo(MotivoDeSalida motivo) => switch (motivo) {
    MotivoDeSalida.noAceptaste => 'No aceptaste a tiempo: saliste de la cola.',
    MotivoDeSalida.rechazaste => 'Rechazaste la partida: saliste de la cola.',
    MotivoDeSalida.sinRespuesta => 'Se perdió la conexión: saliste de la cola.',
  };
}

/// La línea de abajo: una pista, el motivo de por qué se salió, o un error. Con el alto de una línea
/// aunque no diga nada.
class _Linea extends StatelessWidget {
  final String? texto;
  final String? clave;
  final Color color;

  /// Si es la pista de siempre: va en una sola línea (con "…" si no cabe), para que el buscador mida
  /// lo mismo en cualquier pantalla. Los avisos y los errores sí se parten en las líneas que hagan falta.
  final bool unaLinea;

  const _Linea({required this.texto, required this.clave, required this.color, this.unaLinea = false});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    if (texto == null) return SizedBox(height: textos.bodyMedium!.fontSize! * textos.bodyMedium!.height!);
    return Text(
      texto!,
      // Con el tipo escrito: un `ValueKey<String?>` no es igual a un `ValueKey<String>`.
      key: clave == null ? null : ValueKey<String>(clave!),
      textAlign: TextAlign.center,
      maxLines: unaLinea ? 1 : null,
      overflow: unaLinea ? TextOverflow.ellipsis : null,
      style: textos.bodyMedium?.copyWith(color: color),
    );
  }
}
