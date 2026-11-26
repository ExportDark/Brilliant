import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/ligas.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/piezas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import 'hoja_de_rangos.dart';
import 'pantalla_perfil_de_jugador.dart';
import 'textos_clasificacion.dart';

/// Las ligas, de Retador a Bronce: cuántos jugadores hay en cada una y, al abrirla, quiénes son
/// con su división y sus LP (al tocar a uno, su perfil). Al final, los que todavía están en sus
/// partidas de clasificación. Solo en línea.
class PantallaLigas extends StatefulWidget {
  const PantallaLigas({super.key});

  @override
  State<PantallaLigas> createState() => _PantallaLigasState();
}

class _PantallaLigasState extends State<PantallaLigas> {
  TablaDeClasificacion? _tabla;
  String? _error;

  /// Las ligas abiertas. Al cargar se abre la mía, o la más alta que tenga a alguien.
  final _abiertas = <Liga>{};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final tabla = await context.read<ClienteClasificacion>().tabla();
      if (!mounted) return;
      final yo = context.read<SesionBloc>().state.usuario;
      final miLiga = tabla.jugadores.where((f) => f.usuario == yo).firstOrNull?.rango.liga;
      final masAlta = Liga.values.reversed.where((l) => tabla.jugadores.any((f) => f.rango.liga == l)).firstOrNull;
      setState(() {
        _tabla = tabla;
        _abiertas
          ..clear()
          ..addAll([?(miLiga ?? masAlta)]);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final yo = context.read<SesionBloc>().state.usuario;
    final tabla = _tabla;
    final error = _error;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ligas'),
        actions: [
          IconButton(
            key: const ValueKey('boton-como-funcionan-arriba'),
            tooltip: '¿Cómo funcionan los rangos?',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => mostrarHojaDeRangos(context),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          child: Center(
            child: Bandeja(
              anchoMaximo: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null) ...[
                    RecuadroDeAviso(error, key: const ValueKey('error-de-las-ligas'), icono: Icons.error_outline_rounded),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const ValueKey('boton-reintentar-ligas'),
                      onPressed: _cargar,
                      child: const Text('Intentar de nuevo'),
                    ),
                  ] else if (tabla == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator(key: ValueKey('cargando-ligas'))),
                    )
                  else ...[
                    Text(
                      tabla.temporada == null ? 'Ligas' : 'Temporada ${tabla.temporada!.numero}',
                      key: const ValueKey('temporada-de-las-ligas'),
                      textAlign: TextAlign.center,
                      style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _cuantos(tabla.jugadores.length),
                      textAlign: TextAlign.center,
                      style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                    ),
                    TextButton(
                      key: const ValueKey('boton-como-funcionan'),
                      onPressed: () => mostrarHojaDeRangos(context),
                      child: const Text('¿Cómo funcionan los rangos?'),
                    ),
                    const SizedBox(height: 4),
                    for (final liga in Liga.values.reversed) ...[
                      _SeccionDeLiga(
                        liga: liga,
                        filas: [for (final f in tabla.jugadores) if (f.rango.liga == liga) f],
                        yo: yo,
                        abierta: _abiertas.contains(liga),
                        alTocar: () => setState(() {
                          if (!_abiertas.remove(liga)) _abiertas.add(liga);
                        }),
                      ),
                      const SizedBox(height: 8),
                    ],
                    _EnClasificacion(tabla: tabla, yo: yo),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _cuantos(int n) => switch (n) {
    0 => 'Todavía nadie terminó sus partidas de clasificación.',
    1 => '1 jugador clasificado',
    _ => '$n jugadores clasificados',
  };
}

class _SeccionDeLiga extends StatelessWidget {
  final Liga liga;
  final List<FilaDeClasificacion> filas;
  final String? yo;
  final bool abierta;
  final VoidCallback alTocar;

  const _SeccionDeLiga({
    required this.liga,
    required this.filas,
    required this.yo,
    required this.abierta,
    required this.alTocar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final vacia = filas.isEmpty;
    // El emblema de la liga: su división más alta (I), o la estrella o el trofeo.
    final emblema = RangoDeJugador(
      clasificado: true,
      jugadasDeClasificacion: 5,
      deClasificacion: 5,
      liga: liga,
      division: liga.tieneDivisiones ? 1 : null,
      lp: 0,
    );

    return Material(
      key: ValueKey('liga-${liga.codigo}'),
      color: vacia ? Paleta.cartonClaro.withValues(alpha: 0.7) : Paleta.cartonClaro,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('abrir-liga-${liga.codigo}'),
            onTap: vacia ? null : alTocar,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  Opacity(opacity: vacia ? 0.45 : 1, child: EmblemaDeRango(rango: emblema, tamano: 40)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(liga.nombre, style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        Text(
                          vacia ? 'Nadie todavía' : filas.length == 1 ? '1 jugador' : '${filas.length} jugadores',
                          key: ValueKey('cuantos-${liga.codigo}'),
                          style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                        ),
                      ],
                    ),
                  ),
                  if (!vacia)
                    Icon(abierta ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Paleta.tintaSuave),
                ],
              ),
            ),
          ),
          if (abierta && !vacia)
            for (final fila in filas)
              InkWell(
                key: ValueKey('jugador-de-liga-${fila.usuario}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario)),
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  decoration: BoxDecoration(
                    color: fila.usuario == yo ? Paleta.ficha.withValues(alpha: 0.22) : null,
                    border: const Border(top: BorderSide(color: Paleta.baseTablero, width: 1.5)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          fila.usuario == yo ? '${fila.usuario} (tú)' : fila.usuario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Se achica antes que quitarle lugar al nombre.
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(fila.rango.detalle, style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Los que todavía están en sus partidas de clasificación, con cuántas llevan.
class _EnClasificacion extends StatelessWidget {
  final TablaDeClasificacion tabla;
  final String? yo;

  const _EnClasificacion({required this.tabla, required this.yo});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return TarjetaDeSeccionLigas(
      child: tabla.clasificandose.isEmpty
          ? Text(
              tabla.enClasificacion == 0 ? 'Nadie.' : '${tabla.enClasificacion} jugadores.',
              key: const ValueKey('nadie-en-clasificacion'),
              style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
            )
          : Column(
              children: [
                for (final c in tabla.clasificandose)
                  InkWell(
                    key: ValueKey('clasificandose-${c.usuario}'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: c.usuario)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.usuario == yo ? '${c.usuario} (tú)' : c.usuario,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < 5; i++)
                            Container(
                              margin: const EdgeInsets.only(left: 4),
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < c.jugadas ? Paleta.ficha : Paleta.cartonClaro,
                                border: Border.all(color: Paleta.tinta, width: 1.8),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Text('${c.jugadas} de 5', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// La tarjeta "En clasificación".
class TarjetaDeSeccionLigas extends StatelessWidget {
  final Widget child;

  const TarjetaDeSeccionLigas({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('en-clasificacion'),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: decoracionDePieza(color: Paleta.cartonClaro, radio: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('En clasificación', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}
