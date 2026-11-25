import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/cola_cubit.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import '../../widgets/piezas.dart';
import '../clasificacion/pantalla_clasificacion.dart';
import '../pantalla_inicio_sin_conexion.dart' show OpcionDeJuego;
import 'buscador_de_partida.dart';

/// Antes de estar en una sala: crear una, o unirse con el código que dictó quien la creó.
class VistaSinSala extends StatefulWidget {
  /// Si lleva "Buscar partida" (solo el inicio en línea: pide un `ColaCubit` más arriba).
  final bool conCola;

  const VistaSinSala({super.key, this.conCola = false});

  @override
  State<VistaSinSala> createState() => _VistaSinSalaState();
}

class _VistaSinSalaState extends State<VistaSinSala> {
  final _codigo = TextEditingController();

  /// Si lo último que se pidió fue unirse: el círculo de espera va en "Unirme" solo
  /// entonces, no si se tocó "Crear sala".
  var _uniendose = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  /// Si se tocó "Unirme" sin código: se dice bajo el campo, y se va al escribir.
  var _faltaCodigo = false;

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
        // Buscando partida no se crea ni se entra a una sala: el servidor tampoco lo deja.
        final buscando = widget.conCola && context.watch<ColaCubit>().state.enLaCola;
        final libre = !state.ocupado && !buscando;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Jugar con otros',
              textAlign: TextAlign.center,
              style: textos.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Crea una sala y dicta el código, o entra a la de otro jugador. '
              'Pueden jugar de 2 a 6.',
              textAlign: TextAlign.center,
              style: textos.bodyLarge?.copyWith(color: Paleta.tintaSuave),
            ),
            const SizedBox(height: 24),
            if (widget.conCola) ...[
              BuscadorDePartida(libre: !state.ocupado),
              const SizedBox(height: 28),
              Text(
                'Con amigos',
                textAlign: TextAlign.center,
                style: textos.titleMedium,
              ),
              Text(
                'Las salas con código no cuentan para tu rango.',
                textAlign: TextAlign.center,
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
              const SizedBox(height: 12),
            ],
            PiezaPresionable(child: FilledButton(
              key: const ValueKey('boton-crear-sala'),
              onPressed: libre ? _crear : null,
              child: const Text('Crear sala'),
            )),
            const SizedBox(height: 28),
            TextField(
              key: const ValueKey('campo-codigo'),
              controller: _codigo,
              enabled: libre,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.go,
              maxLength: 6,
              inputFormatters: [
                // El código solo tiene letras y números.
                FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                TextInputFormatter.withFunction(
                  (anterior, nuevo) =>
                      nuevo.copyWith(text: nuevo.text.toUpperCase()),
                ),
              ],
              onSubmitted: (_) => _unirse(),
              onChanged: (_) {
                if (_faltaCodigo) setState(() => _faltaCodigo = false);
              },
              decoration: InputDecoration(
                labelText: 'Código de la sala',
                prefixIcon: const Icon(Icons.key_outlined),
                errorText: _faltaCodigo ? 'Escribe el código' : null,
              ),
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 24),
            OpcionDeJuego(
              key: const ValueKey('opcion-clasificacion'),
              icono: Icons.leaderboard_rounded,
              titulo: 'Clasificación',
              detalle: 'Los rangos de todos los jugadores del servidor.',
              alTocar: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PantallaClasificacion()),
              ),
            ),
          ],
        );
      },
    );
  }
}
