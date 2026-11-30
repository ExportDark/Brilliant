import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../modelo/mapa.dart';
import '../../tema.dart';
import '../../widgets/lista_por_paginas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../multijugador/textos_multijugador.dart';
import 'pantalla_perfil_de_jugador.dart';
import 'textos_clasificacion.dart';

/// Abre el detalle de una partida guardada: quién jugó, en qué puesto quedó cada uno, sus puntos y
/// cuántos LP ganó o perdió. Al tocar a uno se abre su perfil. [partida] es la fila del historial
/// desde donde se abrió (para mostrar algo mientras llega).
Future<void> mostrarHojaDeLaPartida(BuildContext context, {required int id, PartidaDeJugador? partida}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => HojaDeLaPartida(id: id, partida: partida),
  );
}

class HojaDeLaPartida extends StatefulWidget {
  final int id;
  final PartidaDeJugador? partida;

  const HojaDeLaPartida({super.key, required this.id, this.partida});

  @override
  State<HojaDeLaPartida> createState() => _HojaDeLaPartidaState();
}

class _HojaDeLaPartidaState extends State<HojaDeLaPartida> {
  DetalleDePartida? _detalle;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final detalle = await context.read<ClienteClasificacion>().detalle(widget.id);
      if (!mounted) return;
      setState(() => _detalle = detalle);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final detalle = _detalle;
    final alto = math.min(MediaQuery.sizeOf(context).height * 0.8, 560.0);
    final yo = context.read<SesionBloc>().state.usuario;
    final mapa = detalle == null ? null : mapas.where((m) => m.nivel == detalle.nivel).firstOrNull;

    return SafeArea(
      child: SizedBox(
        key: const ValueKey('detalle-de-partida'),
        height: alto,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (detalle != null) ...[
                Text(mapa?.nombre ?? 'Nivel ${detalle.nivel}', style: textos.titleLarge),
                Text(
                  [
                    fechaCorta(detalle.terminada),
                    detalle.jugadores == 1 ? '1 jugador' : '${detalle.jugadores} jugadores',
                    if (detalle.anulada) 'Anulada',
                  ].join(' · '),
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
                const SizedBox(height: 8),
                const Divider(height: 1.5, thickness: 1.5, color: Paleta.tinta),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: _error != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RecuadroDeAviso(_error!, key: const ValueKey('error-del-detalle'), icono: Icons.error_outline_rounded),
                          TextButton(onPressed: _cargar, child: const Text('Intentar de nuevo')),
                        ],
                      )
                    : detalle == null
                    ? const Center(
                        child: Icon(Icons.hourglass_top_rounded, key: ValueKey('cargando-detalle'), size: 32, color: Paleta.tintaSuave),
                      )
                    : ListaPorPaginas<ParticipanteDePartida>(
                        clave: 'participantes',
                        total: detalle.participantes.length,
                        altoDeFila: 56,
                        elemento: (i) => detalle.participantes[i],
                        fila: (context, p, i) => _FilaDeParticipante(participante: p, esMia: p.usuario != null && p.usuario == yo),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaDeParticipante extends StatelessWidget {
  final ParticipanteDePartida participante;
  final bool esMia;

  const _FilaDeParticipante({required this.participante, required this.esMia});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final p = participante;
    final usuario = p.usuario;
    final cambio = p.cambio;
    final color = cambio == null || cambio == 0
        ? Paleta.tintaSuave
        : cambio > 0
        ? Paleta.disponible
        : Paleta.peligro;
    final nota = switch (p.proteccion) {
      'colchon' => 'Colchón: no bajó de división',
      'suelo' => 'No se baja de Bronce V',
      _ => p.movimiento == 'sube'
          ? 'Subió de división'
          : p.movimiento == 'baja'
          ? 'Bajó de división'
          : null,
    };

    return Material(
      color: esMia ? Paleta.ficha.withValues(alpha: 0.22) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('participante-${usuario ?? 'borrada-${p.puesto}'}'),
        onTap: usuario == null
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: usuario)),
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              SizedBox(width: 28, child: Text('${p.puesto}', textAlign: TextAlign.center, style: textos.titleMedium)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      usuario == null ? 'Cuenta borrada' : (esMia ? '$usuario (tú)' : usuario),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: usuario == null ? Paleta.tintaSuave : Paleta.tinta),
                    ),
                    Text(
                      [
                        '${p.puntos} pts',
                        if (p.seFue) estadoDeSalida(p.estado),
                        ?nota,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ],
                ),
              ),
              if (cambio != null)
                Text(
                  cambio == 0 ? '0 LP' : (cambio > 0 ? '+$cambio LP' : '−${-cambio} LP'),
                  key: ValueKey('cambio-de-${usuario ?? p.puesto}'),
                  style: textos.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
