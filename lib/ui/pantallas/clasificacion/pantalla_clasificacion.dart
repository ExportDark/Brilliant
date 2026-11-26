import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/piezas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import 'pantalla_ligas.dart';
import 'pantalla_perfil_de_jugador.dart';
import 'textos_clasificacion.dart';

/// La clasificación del servidor: todos los que ya terminaron sus partidas de clasificación,
/// del rango más alto al más bajo. Al tocar a uno se ve su perfil. Solo en línea.
class PantallaClasificacion extends StatefulWidget {
  const PantallaClasificacion({super.key});

  @override
  State<PantallaClasificacion> createState() => _PantallaClasificacionState();
}

class _PantallaClasificacionState extends State<PantallaClasificacion> {
  TablaDeClasificacion? _tabla;
  String? _error;
  var _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final tabla = await context.read<ClienteClasificacion>().tabla();
      if (!mounted) return;
      setState(() {
        _tabla = tabla;
        _cargando = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = textoDelError(error);
        _cargando = false;
      });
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
        title: const Text('Clasificación'),
        actions: [
          IconButton(
            key: const ValueKey('boton-ver-ligas'),
            tooltip: 'Ver las ligas',
            icon: const Icon(Icons.military_tech_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PantallaLigas()),
            ),
          ),
          IconButton(
            key: const ValueKey('boton-actualizar-clasificacion'),
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _cargando ? null : _cargar,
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
                    RecuadroDeAviso(
                      error,
                      key: const ValueKey('error-de-la-clasificacion'),
                      icono: Icons.error_outline_rounded,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const ValueKey('boton-reintentar-clasificacion'),
                      onPressed: _cargar,
                      child: const Text('Intentar de nuevo'),
                    ),
                  ] else if (tabla == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: CircularProgressIndicator(key: ValueKey('cargando-clasificacion')),
                      ),
                    )
                  else ...[
                    _TuRango(tabla: tabla, yo: yo),
                    const SizedBox(height: 12),
                    if (tabla.jugadores.isEmpty)
                      Text(
                        'Todavía nadie terminó sus partidas de clasificación.',
                        key: const ValueKey('clasificacion-vacia'),
                        textAlign: TextAlign.center,
                        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                      )
                    else
                      for (final fila in tabla.jugadores) ...[
                        _Fila(fila: fila, esMia: fila.usuario == yo),
                        const SizedBox(height: 8),
                      ],
                    if (tabla.enClasificacion > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          tabla.enClasificacion == 1
                              ? '1 jugador sigue en sus partidas de clasificación.'
                              : '${tabla.enClasificacion} jugadores siguen en sus partidas de clasificación.',
                          key: const ValueKey('en-clasificacion'),
                          textAlign: TextAlign.center,
                          style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El amarillo de ficha suave, pero opaco: la sombra de la pieza no debe verse a través.
final Color _fichaClara = Color.alphaBlend(Paleta.ficha.withValues(alpha: 0.35), Paleta.cartonClaro);

/// Mi lugar: mi fila si ya estoy en la tabla, o qué me falta para entrar.
class _TuRango extends StatelessWidget {
  final TablaDeClasificacion tabla;
  final String? yo;

  const _TuRango({required this.tabla, required this.yo});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final mia = tabla.jugadores.where((f) => f.usuario == yo).firstOrNull;

    return Container(
      key: const ValueKey('tu-rango'),
      padding: const EdgeInsets.all(14),
      decoration: decoracionDePieza(color: _fichaClara, radio: 16),
      child: mia == null
          ? Text(
              'Todavía no tienes rango. Juega 5 partidas en línea para clasificarte.',
              style: textos.bodyMedium?.copyWith(color: Paleta.tinta),
            )
          : Row(
              children: [
                EmblemaDeRango(rango: mia.rango, tamano: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tu rango', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
                      Text(
                        mia.rango.detalle,
                        key: const ValueKey('mi-rango'),
                        style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                Text('${mia.puesto}.º', style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
    );
  }
}

class _Fila extends StatelessWidget {
  final FilaDeClasificacion fila;
  final bool esMia;

  const _Fila({required this.fila, required this.esMia});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
    );
    final estadisticas = fila.estadisticas;

    return Material(
      color: esMia ? _fichaClara : Paleta.cartonClaro,
      shape: forma,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('jugador-${fila.usuario}'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  '${fila.puesto}',
                  textAlign: TextAlign.center,
                  style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 6),
              EmblemaDeRango(rango: fila.rango, tamano: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      esMia ? '${fila.usuario} (tú)' : fila.usuario,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      fila.rango.detalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Las cifras se achican antes que quitarle lugar al nombre.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 76),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${estadisticas.porcentajeDeVictorias} %',
                        style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        estadisticas.partidas == 1 ? '1 partida' : '${estadisticas.partidas} partidas',
                        style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
