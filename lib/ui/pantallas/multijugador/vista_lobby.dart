import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../../modelo/mapa.dart';
import '../../tema.dart';
import '../../widgets/tarjeta_de_mapa.dart';
import 'confirmar_salida.dart';
import 'lista_de_jugadores.dart';
import 'salida_del_multijugador.dart';
import 'textos_multijugador.dart';
import '../../widgets/piezas.dart';

/// El lobby: el código para invitar, quiénes ya entraron, el mapa y "Empezar" (solo el
/// anfitrión, con 2 o más jugadores).
class VistaLobby extends StatelessWidget {
  final VistaDeSala sala;

  const VistaLobby({super.key, required this.sala});

  /// Cuántos jugadores hacen falta para empezar.
  static const minimo = 2;

  /// Salir del lobby: el invitado sale de una vez; el anfitrión confirma, porque cierra
  /// la sala para todos.
  static Future<void> _salir(BuildContext context, VistaDeSala sala) async {
    final bloc = context.read<SalaBloc>();
    if (sala.soyElAnfitrion && !await confirmarCerrarSala(context)) return;
    bloc.add(const Rendirse(desde: EstadoDeSala.esperando));
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final bloc = context.read<SalaBloc>();
    final suficientes = sala.jugadores.where((j) => j.activo).length >= minimo;

    return BlocBuilder<SalaBloc, SalaState>(
      builder: (context, state) {
        final libre = !state.ocupado;

        final enLaWifi = SalidaDelMultijugador.de(context)?.enLaWifi ?? false;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // En la WiFi no se dicta un código: los demás ven la sala en su lista.
            if (enLaWifi) ...[
              Text(
                'Sala de ${sala.anfitrion}',
                key: const ValueKey('nombre-de-la-sala'),
                textAlign: TextAlign.center,
                style: textos.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                sala.soyElAnfitrion
                    ? 'Los demás la encuentran en "En esta WiFi". Deja la app abierta '
                          'mientras juegan.'
                    : 'Pueden entrar hasta 6.',
                key: const ValueKey('como-se-encuentra'),
                textAlign: TextAlign.center,
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
            ] else ...[
            Text(
              'Código de la sala',
              textAlign: TextAlign.center,
              style: textos.titleMedium?.copyWith(color: Paleta.tintaSuave),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Cada letra en su ficha, como las letras de un juego de mesa: así se
                // dicta de a una sin perderse.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      label: 'Código de la sala: ${sala.codigo.split('').join(' ')}',
                      child: ExcludeSemantics(
                        child: Row(
                          key: const ValueKey('codigo-de-sala'),
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            for (final letra in sala.codigo.split(''))
                              _FichaDeLetra(letra),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _BotonDeCopiar(codigo: sala.codigo),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Dicta este código a quien quieras invitar. Pueden entrar hasta 6.',
              textAlign: TextAlign.center,
              style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
            ),
            ],
            const SizedBox(height: 24),
            Text(
              'Jugadores (${sala.jugadores.where((j) => j.activo).length}/6)',
              style: textos.titleMedium,
            ),
            if (sala.meta case final meta?)
              Text(
                '${ganaQuienLlegaA(meta)} Con más jugadores, la meta baja.',
                key: const ValueKey('meta-de-la-sala'),
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
            const SizedBox(height: 6),
            ListaDeJugadores(jugadores: sala.jugadores, yo: sala.yo.usuario),
            const SizedBox(height: 20),
            Text('Mapa', style: textos.titleMedium),
            const SizedBox(height: 6),
            if (sala.soyElAnfitrion)
              TarjetaDeMapa.rejilla(
                tarjeta: (mapa) => TarjetaDeMapa(
                  mapa: mapa,
                  seleccionada: sala.nivel == mapa.nivel,
                  // El que ya está elegido no manda nada.
                  alElegir: libre && sala.nivel != mapa.nivel
                      ? () => bloc.add(MapaElegido(mapa.nivel))
                      : null,
                ),
              )
            else ...[
              Text(
                'Lo elige el anfitrión.',
                key: const ValueKey('mapa-elegido'),
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: TarjetaDeMapa(
                    mapa: mapas.firstWhere((m) => m.nivel == sala.nivel),
                    seleccionada: true,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (sala.soyElAnfitrion) ...[
              PiezaPresionable(child: FilledButton(
                key: const ValueKey('boton-empezar'),
                onPressed: libre && suficientes
                    ? () => bloc.add(const PartidaEmpezada())
                    : null,
                child: const Text('Empezar'),
              )),
              if (!suficientes)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Hacen falta al menos $minimo jugadores.',
                    key: const ValueKey('faltan-jugadores'),
                    textAlign: TextAlign.center,
                    style: textos.bodyMedium?.copyWith(
                      color: Paleta.tintaSuave,
                    ),
                  ),
                ),
            ] else
              Text(
                'Esperando a que el anfitrión empiece…',
                key: const ValueKey('esperando-al-anfitrion'),
                textAlign: TextAlign.center,
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('boton-salir'),
              onPressed: libre ? () => _salir(context, sala) : null,
              child: Text(
                sala.soyElAnfitrion ? 'Cerrar la sala' : 'Salir de la sala',
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Una letra del código de la sala en su ficha de cartón.
class _FichaDeLetra extends StatelessWidget {
  final String letra;

  const _FichaDeLetra(this.letra);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 50,
      alignment: Alignment.center,
      margin: const EdgeInsets.only(bottom: 3),
      decoration: decoracionDePieza(color: Paleta.cartonClaro, radio: 8, alto: 3),
      child: Text(
        letra,
        style: const TextStyle(
          fontFamily: familiaDeTitulos,
          fontSize: 26,
          color: Paleta.tinta,
        ),
      ),
    );
  }
}

/// Copia el código de la sala, y lo dice: el ícono pasa a una palomita un momento.
class _BotonDeCopiar extends StatefulWidget {
  final String codigo;

  const _BotonDeCopiar({required this.codigo});

  @override
  State<_BotonDeCopiar> createState() => _BotonDeCopiarState();
}

class _BotonDeCopiarState extends State<_BotonDeCopiar> {
  var _copiado = false;
  Timer? _volver;

  @override
  void dispose() {
    _volver?.cancel();
    super.dispose();
  }

  Future<void> _copiar() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.codigo));
    } on Exception {
      return; // Si no se pudo copiar, no se dice que sí.
    }
    if (!mounted) return;
    setState(() => _copiado = true);
    _volver?.cancel();
    _volver = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('copiar-codigo'),
      tooltip: _copiado ? 'Copiado' : 'Copiar el código',
      icon: Icon(_copiado ? Icons.check_rounded : Icons.copy_rounded),
      onPressed: _copiar,
    );
  }
}
