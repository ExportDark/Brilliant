import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../../modelo/mapa.dart';
import '../../animacion/cartoon.dart';
import '../../tema.dart';
import '../../widgets/tarjeta_de_mapa.dart';
import 'confirmar_salida.dart';
import 'lista_de_jugadores.dart';
import 'salida_del_multijugador.dart';
import 'textos_multijugador.dart';
import '../../widgets/ficha_de_letra.dart';
import '../inicio/hoja_de_invitar.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/piezas.dart';
import 'avisos_de_sala.dart';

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

        final activos = sala.jugadores.where((j) => j.activo).length;

        return HojaDePantalla(
          cuerpo: [
            const AvisosDeSala(),
            // En la WiFi no se dicta un código: los demás ven la sala en su lista.
            if (enLaWifi) ...[
              Text(
                'Sala de ${sala.anfitrion}',
                key: const ValueKey('nombre-de-la-sala'),
                textAlign: TextAlign.center,
                style: textos.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                sala.soyElAnfitrion
                    ? 'Los demás la encuentran en "En esta WiFi". Deja la app abierta '
                          'mientras juegan.'
                    : 'Pueden entrar hasta 6.',
                key: const ValueKey('como-se-encuentra'),
                textAlign: TextAlign.center,
                style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
              ),
            ] else ...[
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
                                FichaDeLetra(letra),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _BotonDeCopiar(codigo: sala.codigo),
                ],
              ),
              Text(
                'Dicta este código a quien quieras invitar.',
                textAlign: TextAlign.center,
                style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
              ),
            ],
            const LineaDeTinta(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Jugadores ($activos/6)',
                    style: textos.titleMedium,
                  ),
                ),
                // En el inicio en línea, los amigos se invitan desde aquí.
                if (SalidaDelMultijugador.de(context)?.esInicio ?? false)
                  TextButton.icon(
                    key: const ValueKey('boton-invitar-amigos'),
                    onPressed: () => mostrarHojaDeInvitar(context, sala.codigo),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: const Text('Invitar amigos'),
                  ),
              ],
            ),
            if (sala.meta case final meta?)
              Text(
                '${ganaQuienLlegaA(meta)} Con más jugadores, la meta baja.',
                key: const ValueKey('meta-de-la-sala'),
                style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
              ),
            const SizedBox(height: 4),
            ListaDeJugadores(jugadores: sala.jugadores, yo: sala.yo.usuario, columnas: 2),
            const LineaDeTinta(),
            Text('Mapa', style: textos.titleMedium),
            const SizedBox(height: 8),
            if (sala.soyElAnfitrion)
              // Los cuatro, en una fila.
              TarjetaDeMapa.fila(
                tarjeta: (mapa) => TarjetaDeMapa(
                  mapa: mapa,
                  compacta: true,
                  seleccionada: sala.nivel == mapa.nivel,
                  // El que ya está elegido no manda nada.
                  alElegir: libre && sala.nivel != mapa.nivel
                      ? () => bloc.add(MapaElegido(mapa.nivel))
                      : null,
                ),
              )
            else
              Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: TarjetaDeMapa(
                      mapa: mapas.firstWhere((m) => m.nivel == sala.nivel),
                      seleccionada: true,
                      compacta: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Lo elige el anfitrión.',
                      key: const ValueKey('mapa-elegido'),
                      style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ),
                ],
              ),
            if (sala.soyElAnfitrion && !suficientes)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Hacen falta al menos $minimo jugadores.',
                  key: const ValueKey('faltan-jugadores'),
                  textAlign: TextAlign.center,
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                ),
              ),
          ],
          // Siempre a la vista, abajo: empezar (o esperar) y salir.
          pie: Row(
            children: [
              Expanded(
                child: sala.soyElAnfitrion
                    ? PiezaPresionable(
                        child: FilledButton(
                          key: const ValueKey('boton-empezar'),
                          onPressed: libre && suficientes ? () => bloc.add(const PartidaEmpezada()) : null,
                          child: const Text('Empezar'),
                        ),
                      )
                    : Text(
                        'Esperando a que el anfitrión empiece…',
                        key: const ValueKey('esperando-al-anfitrion'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                      ),
              ),
              const SizedBox(width: 8),
              TextButton(
                key: const ValueKey('boton-salir'),
                onPressed: libre ? () => _salir(context, sala) : null,
                child: Text(sala.soyElAnfitrion ? 'Cerrar la sala' : 'Salir de la sala'),
              ),
            ],
          ),
        );
      },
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
      // El ícono pasa a la palomita con un rebote de goma.
      icon: AnimatedSwitcher(
        duration: Cartoon.duracion(context, Cartoon.toque),
        transitionBuilder: (hijo, animacion) => ScaleTransition(
          scale: CurvedAnimation(parent: animacion, curve: curvaDeGoma),
          child: hijo,
        ),
        child: Icon(_copiado ? Icons.check_rounded : Icons.copy_rounded, key: ValueKey(_copiado)),
      ),
      onPressed: _copiar,
    );
  }
}
