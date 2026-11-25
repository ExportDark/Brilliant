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
/// La partida que se encuentra se acepta en el diálogo que abre `PantallaInicioEnLinea`.
class BuscadorDePartida extends StatelessWidget {
  /// Si se puede empezar a buscar: no mientras se crea una sala o se entra a una.
  final bool libre;

  const BuscadorDePartida({super.key, this.libre = true});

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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: decoracionDePieza(color: Paleta.aviso, radio: 16),
                child: Row(
                  children: [
                    // Quieto a propósito: una animación sin fin impide que las pruebas den la pantalla
                    // por asentada, y "Quitar animaciones" pide lo mismo.
                    const Icon(Icons.hourglass_top_rounded, size: 28, color: Paleta.tinta),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            buscando == null ? '¡Partida encontrada!' : 'Buscando partida',
                            style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            buscando == null
                                ? 'Acepta para jugar.'
                                : '${_tiempo(buscando.segundos)} · ${_cuantosBuscan(actual.buscando)}',
                            key: const ValueKey('tiempo-de-cola'),
                            style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (buscando?.alguienNoAcepto ?? false) ...[
                const SizedBox(height: 8),
                Text(
                  'Alguien no aceptó. Sigues en la cola.',
                  key: const ValueKey('alguien-no-acepto'),
                  textAlign: TextAlign.center,
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('boton-cancelar-busqueda'),
                onPressed: cola.cancelar,
                child: const Text('Cancelar'),
              ),
              if (estado.error != null) _Error(estado.error!),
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
            Text(
              motivo == null
                  ? 'Clasificatoria · hasta 4 jugadores'
                  : _textoDelMotivo(motivo),
              key: motivo == null ? null : const ValueKey('motivo-de-salida'),
              textAlign: TextAlign.center,
              style: textos.bodyMedium?.copyWith(
                color: motivo == null ? Paleta.tintaSuave : Paleta.peligro,
              ),
            ),
            if (estado.error != null) _Error(estado.error!),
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

class _Error extends StatelessWidget {
  final String mensaje;

  const _Error(this.mensaje);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      mensaje,
      key: const ValueKey('error-de-cola'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Paleta.peligro),
    ),
  );
}
