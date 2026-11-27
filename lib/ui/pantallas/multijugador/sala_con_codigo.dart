import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';
import '../../animacion/entradas.dart';
import 'campo_de_codigo.dart';

/// Crear una sala, o unirse a una con el código que dictó quien la creó. Es lo mismo en el
/// multijugador sin conexión y en el inicio en línea (ahí son salas amistosas).
///
/// [libre] en falso apaga los botones (por ejemplo, mientras se busca partida).
class SalaConCodigo extends StatefulWidget {
  final bool libre;

  const SalaConCodigo({super.key, this.libre = true});

  @override
  State<SalaConCodigo> createState() => _SalaConCodigoState();
}

class _SalaConCodigoState extends State<SalaConCodigo> {
  final _codigo = TextEditingController();

  /// Si lo último que se pidió fue unirse: el círculo de espera va en "Unirme" solo
  /// entonces, no si se tocó "Crear sala".
  var _uniendose = false;

  /// Si se tocó "Unirme" sin código: se dice bajo el campo, y se va al escribir.
  var _faltaCodigo = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  void _unirse() {
    if (_codigo.text.trim().isEmpty) {
      setState(() => _faltaCodigo = true);
      return;
    }
    setState(() => _uniendose = true);
    context.read<SalaBloc>().add(UnirseConCodigo(_codigo.text));
  }

  void _crear() {
    setState(() => _uniendose = false);
    context.read<SalaBloc>().add(const SalaCreada());
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return BlocBuilder<SalaBloc, SalaState>(
      builder: (context, state) {
        final libre = !state.ocupado && widget.libre;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EntradaEscalonada(
              child: PiezaPresionable(
                child: FilledButton(
                  key: const ValueKey('boton-crear-sala'),
                  onPressed: libre ? _crear : null,
                  child: const Text('Crear sala'),
                ),
              ),
            ),
            const SizedBox(height: 22),
            EntradaEscalonada(
              orden: 1,
              child: Text(
                'O entra con el código de una sala',
                textAlign: TextAlign.center,
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
            ),
            const SizedBox(height: 8),
            EntradaEscalonada(
              orden: 2,
              child: CampoDeCodigo(
                controlador: _codigo,
                habilitado: libre,
                onEnviar: _unirse,
                onCambio: () {
                  if (_faltaCodigo) setState(() => _faltaCodigo = false);
                },
              ),
            ),
            if (_faltaCodigo)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Escribe el código',
                  textAlign: TextAlign.center,
                  style: textos.bodySmall?.copyWith(color: Paleta.peligro),
                ),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('boton-unirse'),
              onPressed: libre ? _unirse : null,
              child: state.ocupado && _uniendose
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Unirme'),
            ),
          ],
        );
      },
    );
  }
}
