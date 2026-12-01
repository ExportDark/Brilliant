import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/ligas.dart';
import '../../../clasificacion/modelos.dart';
import '../../../clasificacion/tabla_por_trozos.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../../widgets/lista_por_paginas.dart';
import 'pantalla_perfil_de_jugador.dart';
import 'textos_clasificacion.dart';

/// El emblema de una liga: su división más alta (I), o la estrella o el trofeo.
RangoDeJugador rangoDeLaLiga(Liga liga) => RangoDeJugador(
  clasificado: true,
  jugadasDeClasificacion: 5,
  deClasificacion: 5,
  liga: liga,
  division: liga.tieneDivisiones ? 1 : null,
  lp: 0,
);

/// Abre una hoja con los jugadores de [liga] (o, con `null`, los que siguen en sus partidas de
/// clasificación), por páginas. [total] es cuántos son. [filasLocales] son las filas ya conocidas
/// (con un servidor de antes, que no filtra por liga); si no, se piden al servidor por trozos.
/// [yo] es mi lugar, para dejar mi fila fija abajo si estoy en esta liga.
Future<void> mostrarJugadoresDeLiga(
  BuildContext context, {
  required Liga? liga,
  required int total,
  required String? usuario,
  MiPuestoEnLaTabla? yo,
  List<FilaDeClasificacion>? filasLocales,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => HojaDeLiga(liga: liga, total: total, usuario: usuario, yo: yo, filasLocales: filasLocales),
  );
}

class HojaDeLiga extends StatefulWidget {
  final Liga? liga;
  final int total;
  final String? usuario;
  final MiPuestoEnLaTabla? yo;
  final List<FilaDeClasificacion>? filasLocales;

  const HojaDeLiga({
    super.key,
    required this.liga,
    required this.total,
    required this.usuario,
    required this.yo,
    required this.filasLocales,
  });

  @override
  State<HojaDeLiga> createState() => _HojaDeLigaState();
}

class _HojaDeLigaState extends State<HojaDeLiga> {
  TablaPorTrozos<FilaDeClasificacion>? _trozos;

  /// El código con que se pide al servidor.
  String get _codigo => widget.liga?.codigo ?? 'en_clasificacion';

  @override
  void initState() {
    super.initState();
    if (widget.filasLocales == null) {
      _trozos = TablaPorTrozos<FilaDeClasificacion>(pedir: _pedir)..addListener(_alCambiar);
      _trozos!.necesita(0, 1);
    }
  }

  @override
  void dispose() {
    _trozos?.dispose();
    super.dispose();
  }

  void _alCambiar() {
    if (mounted) setState(() {});
  }

  Future<({int total, List<FilaDeClasificacion> filas})> _pedir(int desde, int cuantos) async {
    final tabla = await context.read<ClienteClasificacion>().tabla(desde: desde, cuantos: cuantos, liga: _codigo);
    return (total: tabla.total, filas: tabla.jugadores);
  }

  FilaDeClasificacion? _elemento(int i) {
    final locales = widget.filasLocales;
    if (locales != null) return i < locales.length ? locales[i] : null;
    return _trozos![i];
  }

  /// Mi fila, si estoy en esta liga: se deja fija abajo.
  Widget? _miFila(BuildContext context) {
    final fila = widget.yo?.fila;
    if (widget.liga == null) {
      final rango = widget.yo?.rango;
      if (rango == null || rango.clasificado || rango.jugadasDeClasificacion == 0) return null;
      return _FilaEnClasificacion(usuario: widget.usuario ?? '', jugadas: rango.jugadasDeClasificacion, esMia: true, clave: 'mia');
    }
    if (fila == null || fila.rango.liga != widget.liga) return null;
    return _FilaDeLiga(fila: fila, esMia: true, clave: 'mia');
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final liga = widget.liga;
    final alto = math.min(MediaQuery.sizeOf(context).height * 0.8, 620.0);
    final error = _trozos?.error;
    final total = _trozos?.total ?? widget.total;
    final lista = widget.filasLocales != null || _trozos?.total != null;
    final mia = _miFila(context);

    return SafeArea(
      child: SizedBox(
        key: const ValueKey('hoja-de-liga'),
        height: alto,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (liga != null)
                    EmblemaDeRango(rango: rangoDeLaLiga(liga), tamano: 40)
                  else
                    const Icon(Icons.hourglass_top_rounded, size: 32, color: Paleta.tinta),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(liga?.nombre ?? 'En clasificación', style: textos.titleLarge),
                        Text(
                          total == 1 ? '1 jugador' : '$total jugadores',
                          key: const ValueKey('total-de-la-liga'),
                          style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1.5, thickness: 1.5, color: Paleta.tinta),
              const SizedBox(height: 8),
              Expanded(
                child: error != null && !lista
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RecuadroDeAviso(
                            textoDelError(error) ?? 'No se pudo leer la liga. Intenta de nuevo.',
                            key: const ValueKey('error-de-la-liga'),
                            icono: Icons.error_outline_rounded,
                          ),
                          TextButton(
                            key: const ValueKey('boton-reintentar-liga'),
                            onPressed: () {
                              _trozos!.reintentar();
                              _trozos!.necesita(0, 1);
                            },
                            child: const Text('Intentar de nuevo'),
                          ),
                        ],
                      )
                    : !lista
                    ? const Center(
                        child: Icon(Icons.hourglass_top_rounded, key: ValueKey('cargando-la-liga'), size: 32, color: Paleta.tintaSuave),
                      )
                    : ListaPorPaginas<FilaDeClasificacion>(
                        clave: 'liga',
                        total: total,
                        altoDeFila: 52,
                        elemento: _elemento,
                        necesita: _trozos?.necesita,
                        alReintentar: error != null ? _trozos?.reintentar : null,
                        fila: (context, fila, _) => liga == null
                            ? _FilaEnClasificacion(usuario: fila.usuario, jugadas: fila.rango.jugadasDeClasificacion, esMia: fila.usuario == widget.usuario)
                            : _FilaDeLiga(fila: fila, esMia: fila.usuario == widget.usuario),
                        fijaAbajo: mia,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un jugador de una liga: su nombre y su división con sus LP. Al tocarlo, su perfil.
class _FilaDeLiga extends StatelessWidget {
  final FilaDeClasificacion fila;
  final bool esMia;
  final String? clave;

  const _FilaDeLiga({required this.fila, required this.esMia, this.clave});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Material(
      color: esMia ? Paleta.ficha.withValues(alpha: 0.22) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey(clave == null ? 'jugador-de-liga-${fila.usuario}' : 'jugador-de-liga-$clave'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  esMia ? '${fila.usuario} (tú)' : fila.usuario,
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
    );
  }
}

/// Uno que sigue en sus partidas de clasificación: su nombre y sus cinco marcas.
class _FilaEnClasificacion extends StatelessWidget {
  final String usuario;
  final int jugadas;
  final bool esMia;
  final String? clave;

  const _FilaEnClasificacion({required this.usuario, required this.jugadas, required this.esMia, this.clave});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Material(
      color: esMia ? Paleta.ficha.withValues(alpha: 0.22) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey(clave == null ? 'clasificandose-$usuario' : 'clasificandose-$clave'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: usuario)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  esMia ? '$usuario (tú)' : usuario,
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
                    color: i < jugadas ? Paleta.ficha : Paleta.cartonClaro,
                    border: Border.all(color: Paleta.tinta, width: 1.8),
                  ),
                ),
              const SizedBox(width: 8),
              Text('$jugadas de 5', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
            ],
          ),
        ),
      ),
    );
  }
}
