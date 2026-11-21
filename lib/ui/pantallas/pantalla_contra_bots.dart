import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/sesion_bloc.dart';
import '../../modelo/mapa.dart';
import '../../multijugador/bots/bot.dart';
import '../../multijugador/bots/conductor_de_bots.dart';
import '../../multijugador/motor/cliente_salas_local.dart';
import '../../multijugador/motor/motor_de_salas.dart';
import '../widgets/piezas.dart';
import '../widgets/tarjeta_de_mapa.dart';
import 'multijugador/pantalla_multijugador.dart';

/// "Contra bots" (sin conexión): el mapa, cuántos bots y qué tan bien juegan, y a jugar.
///
/// La partida es una sala dentro del celular ([MotorDeSalas]) sin reloj: los bots juegan
/// tras una pausa corta y esperan a que el jugador juegue. Se juega con las pantallas de
/// siempre del multijugador. Nada se le manda al servidor y nada queda registrado.
class PantallaContraBots extends StatefulWidget {
  /// Cuánto espera un bot antes de jugar. Sin él, entre 0,6 y 2 s; las pruebas lo cambian.
  final Duration Function()? pausaDeLosBots;

  const PantallaContraBots({super.key, this.pausaDeLosBots});

  @override
  State<PantallaContraBots> createState() => _PantallaContraBotsState();
}

class _PantallaContraBotsState extends State<PantallaContraBots> {
  Mapa _mapa = nivel1;
  int _bots = 2;
  Dificultad _dificultad = Dificultad.normal;

  /// Una partida nueva con lo elegido, ya en el reparto.
  Widget _partida() {
    final nombre = context.read<SesionBloc>().state.usuario ?? 'Tú';
    final motor = MotorDeSalas(tiempos: const TiemposDeSala.sinLimites());
    final codigo = motor.crear(nombre);
    final bots = {for (final bot in nombresDeBots(nombre, _bots)) bot: Bot(_dificultad)};
    for (final bot in bots.keys) {
      motor.unirse(codigo, bot, bot: true);
    }
    motor
      ..elegirMapa(codigo, nombre, _mapa.nivel)
      ..empezar(codigo, nombre);
    final conductor = ConductorDeBots(
      motor: motor,
      codigo: codigo,
      bots: bots,
      pausa: widget.pausaDeLosBots,
      pensar: context.read<PensamientoDeLosBots>().pensar,
    );
    return _PartidaContraBots(
      key: ValueKey(codigo),
      conductor: conductor,
      salas: ClienteSalasLocal(motor, nombre, bots: conductor),
      codigo: codigo,
      otraPartida: _partida,
    );
  }

  void _empezar() {
    // Se arma una vez: el `builder` de una ruta se puede volver a llamar.
    final partida = _partida();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => partida));
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    // Todo en una pantalla: el mapa (los 4 en una fila), cuántos bots y qué tan bien
    // juegan arriba, y "Empezar" fijo abajo, siempre a la vista. Lo de arriba solo se
    // desplaza si la pantalla es muy baja.
    return Scaffold(
      appBar: AppBar(title: const Text('Contra bots')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Center(
                  child: Bandeja(
                    anchoMaximo: 480,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Mapa', style: textos.titleMedium),
                        const SizedBox(height: 8),
                        TarjetaDeMapa.fila(
                          tarjeta: (mapa) => TarjetaDeMapa(
                            mapa: mapa,
                            compacta: true,
                            seleccionada: mapa.nivel == _mapa.nivel,
                            alElegir: () => setState(() => _mapa = mapa),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('Bots', style: textos.titleMedium),
                        const SizedBox(height: 8),
                        SegmentedButton<int>(
                          key: const ValueKey('cuantos-bots'),
                          showSelectedIcon: false,
                          segments: [
                            for (var n = 1; n <= 5; n++)
                              ButtonSegment(value: n, label: Text('$n'), tooltip: _cuantosBots(n)),
                          ],
                          selected: {_bots},
                          onSelectionChanged: (elegidos) => setState(() => _bots = elegidos.single),
                        ),
                        const SizedBox(height: 16),
                        Text('Dificultad', style: textos.titleMedium),
                        const SizedBox(height: 8),
                        SegmentedButton<Dificultad>(
                          key: const ValueKey('dificultad'),
                          showSelectedIcon: false,
                          segments: [
                            for (final dificultad in Dificultad.values)
                              ButtonSegment(value: dificultad, label: Text(dificultad.nombre)),
                          ],
                          selected: {_dificultad},
                          onSelectionChanged: (elegidas) =>
                              setState(() => _dificultad = elegidas.single),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: PiezaPresionable(
                    child: FilledButton(
                      key: const ValueKey('boton-empezar-contra-bots'),
                      onPressed: _empezar,
                      child: const Text('Empezar'),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _cuantosBots(int n) => n == 1 ? '1 bot' : '$n bots';
}

/// La partida contra bots: el multijugador de siempre sobre la sala del celular. Al salir,
/// los bots dejan de jugar; "Jugar otra vez" la cambia por una igual, nueva.
class _PartidaContraBots extends StatefulWidget {
  final ConductorDeBots conductor;
  final ClienteSalasLocal salas;
  final String codigo;
  final Widget Function() otraPartida;

  const _PartidaContraBots({
    super.key,
    required this.conductor,
    required this.salas,
    required this.codigo,
    required this.otraPartida,
  });

  @override
  State<_PartidaContraBots> createState() => _PartidaContraBotsState();
}

class _PartidaContraBotsState extends State<_PartidaContraBots> {
  @override
  void dispose() {
    widget.conductor.cerrar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PantallaMultijugador(
      salas: widget.salas,
      codigoInicial: widget.codigo,
      alJugarOtraVez: () {
        final otra = widget.otraPartida();
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => otra));
      },
    );
  }
}
