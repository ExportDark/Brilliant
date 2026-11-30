import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/ligas.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../inicio/barra_del_inicio.dart';
import 'hoja_de_liga.dart';
import 'hoja_de_rangos.dart';
import 'textos_clasificacion.dart';

/// Las ligas, de Retador a Bronce, como una **escalera** que cabe en la pantalla (una hoja sin
/// desplazar): una fila por liga con su emblema y cuántos jugadores tiene, y al final "En
/// clasificación". Tu liga lleva la marca "tú". Al tocar una liga se abre una hoja con sus
/// jugadores, por páginas. Solo en línea. Es el contenido de la pestaña "Ligas" del inicio.
class ContenidoDeLigas extends StatefulWidget {
  const ContenidoDeLigas({super.key});

  @override
  State<ContenidoDeLigas> createState() => _ContenidoDeLigasState();
}

class _ContenidoDeLigasState extends State<ContenidoDeLigas> {
  TablaDeClasificacion? _tabla;
  String? _error;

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
      setState(() => _tabla = tabla);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelError(error));
    }
  }

  /// Cuántos jugadores hay en [liga]: lo que dice el servidor, o (con uno de antes) los que se ven en
  /// las filas que mandó.
  int _cuantos(TablaDeClasificacion tabla, Liga liga) =>
      tabla.ligas.isNotEmpty ? tabla.ligas[liga] ?? 0 : tabla.jugadores.where((f) => f.rango.liga == liga).length;

  /// Mi liga, o `null` si todavía no estoy clasificado.
  Liga? _miLiga(TablaDeClasificacion tabla, String? usuario) {
    final fila = tabla.yo?.fila ?? tabla.jugadores.where((f) => f.usuario == usuario).firstOrNull;
    return fila?.rango.liga;
  }

  void _abrirLiga(TablaDeClasificacion tabla, Liga? liga, String? usuario) {
    final sinServidorNuevo = tabla.ligas.isEmpty;
    final total = liga == null ? tabla.enClasificacion : _cuantos(tabla, liga);
    mostrarJugadoresDeLiga(
      context,
      liga: liga,
      total: total,
      usuario: usuario,
      yo: tabla.yo,
      filasLocales: !sinServidorNuevo
          ? null
          : liga == null
          ? [
              for (final c in tabla.clasificandose)
                FilaDeClasificacion(
                  puesto: null,
                  usuario: c.usuario,
                  rango: RangoDeJugador(clasificado: false, jugadasDeClasificacion: c.jugadas, deClasificacion: 5),
                  estadisticas: const Estadisticas(partidas: 0, victorias: 0, porcentajeDeVictorias: 0),
                ),
            ]
          : [for (final f in tabla.jugadores) if (f.rango.liga == liga) f],
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<SesionBloc>().state.usuario;
    final tabla = _tabla;
    final error = _error;

    return HojaDePantalla(
      sobresaleLaBarra: BarraDelInicio.sobresale,
      cuerpo: [
        _Cabecera(tabla: tabla),
        const LineaDeTinta(),
        ParteFlexible(
          minimo: _Escalera.altoMinimo,
          child: error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RecuadroDeAviso(error, key: const ValueKey('error-de-las-ligas'), icono: Icons.error_outline_rounded),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const ValueKey('boton-reintentar-ligas'),
                      onPressed: _cargar,
                      child: const Text('Intentar de nuevo'),
                    ),
                  ],
                )
              : tabla == null
              ? const Center(
                  child: Icon(Icons.hourglass_top_rounded, key: ValueKey('cargando-ligas'), size: 32, color: Paleta.tintaSuave),
                )
              : _Escalera(
                  tabla: tabla,
                  cuantos: (liga) => _cuantos(tabla, liga),
                  miLiga: _miLiga(tabla, usuario),
                  soyDeClasificacion: tabla.yo?.rango.clasificado == false && (tabla.yo?.rango.jugadasDeClasificacion ?? 0) > 0,
                  alTocar: (liga) => _abrirLiga(tabla, liga, usuario),
                ),
        ),
      ],
    );
  }
}

/// El título (la temporada y cuántos clasificados hay) y el ícono de "¿Cómo funcionan los rangos?".
class _Cabecera extends StatelessWidget {
  final TablaDeClasificacion? tabla;

  const _Cabecera({required this.tabla});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final temporada = tabla?.temporada;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Se achica en vez de partirse en dos líneas.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    temporada == null ? 'Ligas' : 'Ligas · Temporada ${temporada.numero}',
                    key: const ValueKey('temporada-de-las-ligas'),
                    maxLines: 1,
                    style: textos.titleLarge,
                  ),
                ),
                if (tabla != null)
                  Text(
                    _cuantos(tabla!.clasificados),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('boton-como-funcionan'),
            tooltip: '¿Cómo funcionan los rangos?',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => mostrarHojaDeRangos(context),
          ),
        ],
      ),
    );
  }

  static String _cuantos(int n) => switch (n) {
    0 => 'Todavía nadie terminó sus partidas de clasificación.',
    1 => '1 jugador clasificado',
    _ => '$n jugadores clasificados',
  };
}

/// Las ocho filas: de Retador a Bronce y "En clasificación". Cada una mide lo que reparte el alto
/// que sobra, entre 40 y 56 dp.
class _Escalera extends StatelessWidget {
  final TablaDeClasificacion tabla;
  final int Function(Liga liga) cuantos;
  final Liga? miLiga;
  final bool soyDeClasificacion;
  final void Function(Liga? liga) alTocar;

  const _Escalera({
    required this.tabla,
    required this.cuantos,
    required this.miLiga,
    required this.soyDeClasificacion,
    required this.alTocar,
  });

  static const _filas = 8;
  static const _altoMinimoDeFila = 40.0;
  static const _altoMaximoDeFila = 56.0;

  /// Lo menos que necesita.
  static const altoMinimo = _filas * _altoMinimoDeFila;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final alto = (restricciones.maxHeight / _filas).clamp(_altoMinimoDeFila, _altoMaximoDeFila);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, liga) in Liga.values.reversed.indexed)
              EntradaEscalonada(
                key: ValueKey('entrada-${liga.codigo}'),
                orden: i,
                child: _FilaDeLiga(
                  alto: alto,
                  liga: liga,
                  cuantos: cuantos(liga),
                  esMia: miLiga == liga,
                  alTocar: () => alTocar(liga),
                ),
              ),
            EntradaEscalonada(
              orden: _filas,
              child: _FilaDeLiga(
                alto: alto,
                liga: null,
                cuantos: tabla.enClasificacion,
                esMia: soyDeClasificacion,
                alTocar: () => alTocar(null),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilaDeLiga extends StatelessWidget {
  final double alto;

  /// `null` es "En clasificación".
  final Liga? liga;
  final int cuantos;
  final bool esMia;
  final VoidCallback alTocar;

  const _FilaDeLiga({
    required this.alto,
    required this.liga,
    required this.cuantos,
    required this.esMia,
    required this.alTocar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final vacia = cuantos == 0;
    final codigo = liga?.codigo ?? 'en_clasificacion';
    final emblema = math.min(alto - 8, 34.0);

    return SizedBox(
      key: liga == null ? const ValueKey('en-clasificacion') : ValueKey('liga-$codigo'),
      height: alto,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: esMia ? Paleta.ficha.withValues(alpha: 0.22) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('abrir-liga-$codigo'),
            onTap: vacia ? null : alTocar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Opacity(
                    opacity: vacia ? 0.45 : 1,
                    child: liga == null
                        ? Icon(Icons.hourglass_top_rounded, size: emblema * 0.8, color: Paleta.tinta)
                        : EmblemaDeRango(rango: rangoDeLaLiga(liga!), tamano: emblema),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        liga?.nombre ?? 'En clasificación',
                        maxLines: 1,
                        style: textos.titleMedium?.copyWith(color: vacia ? Paleta.tintaSuave : Paleta.tinta),
                      ),
                    ),
                  ),
                  if (esMia)
                    Container(
                      key: ValueKey('tu-liga-$codigo'),
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Paleta.ficha,
                        border: Border.all(color: Paleta.tinta, width: 1.8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('tú', style: textos.bodySmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                  // Se achica antes que quitarle lugar al nombre de la liga.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        vacia ? 'Nadie todavía' : cuantos == 1 ? '1 jugador' : '$cuantos jugadores',
                        key: ValueKey('cuantos-$codigo'),
                        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    child: vacia ? null : const Icon(Icons.chevron_right_rounded, color: Paleta.tintaSuave),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
