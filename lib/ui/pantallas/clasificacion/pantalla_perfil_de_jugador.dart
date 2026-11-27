import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../modelo/mapa.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/piezas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../multijugador/marcador.dart';
import '../multijugador/textos_multijugador.dart';
import 'textos_clasificacion.dart';

/// El perfil de un jugador del servidor: su rango, sus estadísticas y sus últimas partidas
/// (el mapa, su puesto y cuántos LP ganó o perdió). Solo en línea.
class PantallaPerfilDeJugador extends StatefulWidget {
  final String usuario;

  const PantallaPerfilDeJugador({super.key, required this.usuario});

  @override
  State<PantallaPerfilDeJugador> createState() => _PantallaPerfilDeJugadorState();
}

class _PantallaPerfilDeJugadorState extends State<PantallaPerfilDeJugador> {
  PerfilDeJugador? _perfil;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final perfil = await context.read<ClienteClasificacion>().perfil(widget.usuario);
      if (!mounted) return;
      setState(() => _perfil = perfil);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final yo = context.read<SesionBloc>().state.usuario;
    final perfil = _perfil;
    final error = _error;

    return Scaffold(
      appBar: AppBar(title: Text(widget.usuario == yo ? 'Tu perfil' : 'Perfil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          child: Center(
            child: Bandeja(
              anchoMaximo: 480,
              child: error != null
                  ? Column(
                      children: [
                        RecuadroDeAviso(
                          error,
                          key: const ValueKey('error-del-perfil'),
                          icono: Icons.error_outline_rounded,
                        ),
                        const SizedBox(height: 8),
                        TextButton(onPressed: _cargar, child: const Text('Intentar de nuevo')),
                      ],
                    )
                  : perfil == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator(key: ValueKey('cargando-perfil'))),
                    )
                  : _Contenido(perfil: perfil),
            ),
          ),
        ),
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  final PerfilDeJugador perfil;

  const _Contenido({required this.perfil});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final rango = perfil.rango;
    final estadisticas = perfil.estadisticas;
    final lp = rango.lp;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // El emblema entra con su "¡ding!"; lo demás, una cosa tras otra.
        Center(child: EmblemaConDing(rango: rango, tamano: 96)),
        const SizedBox(height: 10),
        Text(
          perfil.usuario,
          key: const ValueKey('usuario-del-perfil'),
          textAlign: TextAlign.center,
          style: textos.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          rango.clasificado ? rango.nombre : 'En clasificación',
          key: const ValueKey('rango-del-perfil'),
          textAlign: TextAlign.center,
          style: textos.titleMedium?.copyWith(color: rango.liga?.color == null ? Paleta.tintaSuave : Paleta.tinta),
        ),
        if (rango.clasificado && lp != null && rango.division != null) ...[
          const SizedBox(height: 10),
          _BarraDeLp(lp: lp),
        ] else if (rango.clasificado && lp != null)
          NumeroQueCuenta(
            valor: lp,
            construir: (context, n) => Text('$n LP', textAlign: TextAlign.center, style: textos.bodyMedium),
          )
        else
          Text(
            '${rango.jugadasDeClasificacion} de ${rango.deClasificacion} partidas de clasificación',
            key: const ValueKey('progreso-de-clasificacion'),
            textAlign: TextAlign.center,
            style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            _Cifra(valor: estadisticas.partidas, nombre: 'Partidas'),
            _Cifra(valor: estadisticas.victorias, nombre: 'Victorias'),
            _Cifra(valor: estadisticas.porcentajeDeVictorias, sufijo: ' %', nombre: 'Ganadas'),
          ],
        ),
        if (perfil.temporada != null) ...[
          const SizedBox(height: 6),
          Text(
            'Temporada ${perfil.temporada!.numero}',
            key: const ValueKey('temporada-del-perfil'),
            textAlign: TextAlign.center,
            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
          ),
        ],
        if (perfil.mejorLiga != null) ...[
          const SizedBox(height: 10),
          Text(
            'Mejor liga: ${perfil.mejorLiga}',
            key: const ValueKey('mejor-liga'),
            textAlign: TextAlign.center,
            style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
          ),
        ],
        const SizedBox(height: 16),
        TarjetaDeSeccion(
          titulo: 'Últimas partidas',
          child: perfil.partidasRecientes.isEmpty
              ? Text(
                  'Todavía no jugó en línea.',
                  key: const ValueKey('sin-partidas'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                )
              : Column(
                  children: [
                    // Las partidas entran una tras otra.
                    for (final (i, partida) in perfil.partidasRecientes.indexed)
                      EntradaEscalonada(
                        key: ValueKey('entrada-${partida.codigo}'),
                        orden: i,
                        desliz: 10,
                        child: _FilaDePartida(partida: partida),
                      ),
                  ],
                ),
        ),
        if (perfil.temporadasPasadas.isNotEmpty) ...[
          const SizedBox(height: 16),
          TarjetaDeSeccion(
            key: const ValueKey('temporadas-pasadas'),
            titulo: 'Temporadas pasadas',
            child: Column(
              children: [
                for (final pasada in perfil.temporadasPasadas) _FilaDeTemporada(pasada: pasada),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Cifra extends StatelessWidget {
  final int valor;
  final String sufijo;
  final String nombre;

  const _Cifra({required this.valor, this.sufijo = '', required this.nombre});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          // Las cifras cuentan hasta su valor.
          NumeroQueCuenta(
            valor: valor,
            construir: (context, n) => Text('$n$sufijo', style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Text(nombre, style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
        ],
      ),
    );
  }
}

/// Los LP de la división, de 0 a 100.
class _BarraDeLp extends StatelessWidget {
  final int lp;

  const _BarraDeLp({required this.lp});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      children: [
        Container(
          key: const ValueKey('barra-de-lp'),
          height: 10,
          decoration: BoxDecoration(
            color: Paleta.baseTablero,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Paleta.tinta, width: 1.5),
          ),
          alignment: Alignment.centerLeft,
          child: FraccionQueSeLlena(
            fraccion: (lp / 100).clamp(0.0, 1.0),
            construir: (context, f) => FractionallySizedBox(
              widthFactor: f,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Paleta.tinta, borderRadius: BorderRadius.circular(4)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        NumeroQueCuenta(
          valor: lp,
          construir: (context, n) => Text('$n / 100 LP', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
        ),
      ],
    );
  }
}

class _FilaDePartida extends StatelessWidget {
  final PartidaDeJugador partida;

  const _FilaDePartida({required this.partida});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cambio = partida.cambio;
    final mapa = mapas.where((m) => m.nivel == partida.nivel).firstOrNull;
    final color = cambio == null || cambio == 0
        ? Paleta.tintaSuave
        : cambio > 0
        ? Paleta.disponible
        : Paleta.peligro;

    return Padding(
      key: ValueKey('partida-${partida.codigo}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(fechaCorta(partida.terminada), style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  puestoDe(partida.puesto, partida.jugadores),
                  style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  [
                    mapa?.nombre ?? 'Nivel ${partida.nivel}',
                    if (partida.anulada) 'Anulada',
                    if (partida.estado != 'activo') estadoDeSalida(partida.estado),
                  ].join(' · '),
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ),
          ),
          Text(
            cambioDeLp(partida),
            key: ValueKey('cambio-${partida.codigo}'),
            style: textos.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Cómo quedó el jugador en una temporada que ya terminó: su rango final y sus cifras.
class _FilaDeTemporada extends StatelessWidget {
  final TemporadaPasada pasada;

  const _FilaDeTemporada({required this.pasada});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final rango = pasada.rango;
    return Padding(
      key: ValueKey('temporada-${pasada.temporada}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text('T${pasada.temporada}', style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          EmblemaDeRango(rango: rango, tamano: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rango.clasificado ? rango.detalle : 'Sin clasificar',
                  style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  [
                    pasada.partidas == 1 ? '1 partida' : '${pasada.partidas} partidas',
                    '${pasada.victorias} ${pasada.victorias == 1 ? 'victoria' : 'victorias'}',
                    if (pasada.mejorLiga != null) 'mejor: ${pasada.mejorLiga}',
                  ].join(' · '),
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
