import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../clasificacion/tabla_por_trozos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../modelo/mapa.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/insignia_de_temporada.dart';
import '../../widgets/lista_por_paginas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../multijugador/textos_multijugador.dart';
import 'hoja_de_la_partida.dart';
import 'textos_clasificacion.dart';

/// El perfil de un jugador del servidor, en una hoja que no se desplaza: su rango y sus cifras
/// arriba, y debajo, por páginas que caben, sus partidas (al tocar una se ve quién jugó y cuántos LP
/// ganó o perdió cada uno) o sus temporadas pasadas. Solo en línea.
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
      body: perfil != null
          ? _Contenido(perfil: perfil)
          : HojaDePantalla(
              cuerpo: [
                if (error != null) ...[
                  RecuadroDeAviso(error, key: const ValueKey('error-del-perfil'), icono: Icons.error_outline_rounded),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _cargar, child: const Text('Intentar de nuevo')),
                ] else
                  // Quieto a propósito: sin animaciones sin fin.
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Icon(
                        Icons.hourglass_top_rounded,
                        key: ValueKey('cargando-perfil'),
                        size: 32,
                        color: Paleta.tintaSuave,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

enum _Vista { partidas, temporadas }

class _Contenido extends StatefulWidget {
  final PerfilDeJugador perfil;

  const _Contenido({required this.perfil});

  @override
  State<_Contenido> createState() => _ContenidoState();
}

class _ContenidoState extends State<_Contenido> {
  /// Las partidas de la 21.ª en adelante, que no vienen con el perfil (trae las últimas 20).
  late final TablaPorTrozos<PartidaDeJugador> _masPartidas;
  var _vista = _Vista.partidas;

  static const _delPerfil = 20;

  List<PartidaDeJugador> get _recientes => widget.perfil.partidasRecientes;

  @override
  void initState() {
    super.initState();
    _masPartidas = TablaPorTrozos<PartidaDeJugador>(pedir: _pedir, tamanoDelTrozo: _delPerfil)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    // Con 20 ya se sabe que puede haber más: se pide la segunda tanda para saber cuántas son.
    if (_recientes.length >= _delPerfil) _masPartidas.necesita(_delPerfil, _delPerfil + 1);
  }

  @override
  void dispose() {
    _masPartidas.dispose();
    super.dispose();
  }

  Future<({int total, List<PartidaDeJugador> filas})> _pedir(int desde, int cuantos) async {
    final pagina = await context.read<ClienteClasificacion>().partidasDe(
      widget.perfil.usuario,
      desde: desde,
      cuantos: cuantos,
    );
    return (total: pagina.total, filas: pagina.partidas);
  }

  /// Cuántas partidas hay. Mientras no se sabe (o si la segunda tanda no llegó) son las que vinieron con el
  /// perfil, y si falló, una más: esa fila dice que no se pudo cargar, con "Intentar de nuevo".
  int get _total =>
      _masPartidas.total ?? (_masPartidas.error != null ? _recientes.length + 1 : _recientes.length);

  PartidaDeJugador? _partida(int i) => i < _recientes.length ? _recientes[i] : _masPartidas[i];

  void _pedirPartidas(int desde, int hasta) {
    if (hasta > _delPerfil) _masPartidas.necesita(desde < _delPerfil ? _delPerfil : desde, hasta);
  }

  /// Vuelve a pedir lo que falló. Si era la segunda tanda (la que dice cuántas hay), se pide de nuevo
  /// aunque al limpiar el error la lista vuelva a tener 20 y ya no la pida sola.
  void _reintentar() {
    _masPartidas.reintentar();
    if (_masPartidas.total == null) _masPartidas.necesita(_delPerfil, _delPerfil + 1);
  }

  @override
  Widget build(BuildContext context) {
    final perfil = widget.perfil;
    final textos = Theme.of(context).textTheme;
    final hayPasadas = perfil.temporadasPasadas.isNotEmpty;
    final vista = hayPasadas ? _vista : _Vista.partidas;

    return HojaDePantalla(
      cuerpo: [
        _Cabecera(perfil: perfil),
        const SizedBox(height: 10),
        Row(
          children: [
            _Cifra(valor: perfil.estadisticas.partidas, nombre: 'Partidas'),
            _Cifra(valor: perfil.estadisticas.victorias, nombre: 'Victorias'),
            _Cifra(valor: perfil.estadisticas.porcentajeDeVictorias, sufijo: ' %', nombre: 'Ganadas'),
          ],
        ),
        if (perfil.temporada != null || perfil.mejorLiga != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              if (perfil.temporada != null)
                Expanded(
                  child: Text(
                    'Temporada ${perfil.temporada!.numero}',
                    key: const ValueKey('temporada-del-perfil'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
                )
              else
                const Spacer(),
              if (perfil.mejorLiga != null)
                Flexible(
                  child: Text(
                    'Mejor liga: ${perfil.mejorLiga}',
                    key: const ValueKey('mejor-liga'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
                ),
            ],
          ),
        ],
        if (perfil.insignias.isNotEmpty) ...[
          const SizedBox(height: 8),
          FilaDeInsignias(insignias: perfil.insignias),
        ],
        const LineaDeTinta(),
        if (hayPasadas) ...[
          Row(
            children: [
              _Ficha(
                clave: 'ver-partidas',
                texto: 'Partidas',
                elegida: vista == _Vista.partidas,
                alTocar: () => setState(() => _vista = _Vista.partidas),
              ),
              const SizedBox(width: 8),
              _Ficha(
                clave: 'ver-temporadas',
                texto: 'Temporadas',
                elegida: vista == _Vista.temporadas,
                alTocar: () => setState(() => _vista = _Vista.temporadas),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        ParteFlexible(
          minimo: 2 * _altoDeFila + ListaPorPaginas.altoDelPaginador,
          child: vista == _Vista.temporadas
              ? KeyedSubtree(
                  key: const ValueKey('temporadas-pasadas'),
                  child: ListaPorPaginas<TemporadaPasada>(
                    clave: 'temporadas',
                    total: perfil.temporadasPasadas.length,
                    altoDeFila: _altoDeFila,
                    elemento: (i) => perfil.temporadasPasadas[i],
                    fila: (context, pasada, _) => _FilaDeTemporada(pasada: pasada),
                  ),
                )
              : _total == 0
              ? Text(
                  'Todavía no jugó en línea.',
                  key: const ValueKey('sin-partidas'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                )
              : ListaPorPaginas<PartidaDeJugador>(
                  clave: 'partidas',
                  total: _total,
                  altoDeFila: _altoDeFila,
                  elemento: _partida,
                  necesita: _pedirPartidas,
                  alReintentar: _masPartidas.error != null ? _reintentar : null,
                  fila: (context, partida, _) => _FilaDePartida(partida: partida),
                ),
        ),
      ],
    );
  }
}

/// El alto de cada fila de las listas.
const _altoDeFila = 52.0;

/// Arriba: el emblema, el nombre, el rango, la barra de LP y el puesto en la tabla.
class _Cabecera extends StatelessWidget {
  final PerfilDeJugador perfil;

  const _Cabecera({required this.perfil});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final rango = perfil.rango;
    final lp = rango.lp;

    return Row(
      children: [
        // El emblema entra con su "¡ding!"; lo demás, una cosa tras otra.
        EmblemaConDing(rango: rango, tamano: 72, marco: perfil.marco),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(perfil.usuario, key: const ValueKey('usuario-del-perfil'), style: textos.titleLarge),
              ),
              Text(
                rango.clasificado ? rango.nombre : 'En clasificación',
                key: const ValueKey('rango-del-perfil'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textos.titleMedium,
              ),
              const SizedBox(height: 4),
              if (rango.clasificado && lp != null && rango.division != null)
                _BarraDeLp(lp: lp)
              else if (rango.clasificado && lp != null)
                NumeroQueCuenta(
                  valor: lp,
                  construir: (context, n) => Text('$n LP', style: textos.bodyMedium),
                )
              else
                Text(
                  '${rango.jugadasDeClasificacion} de ${rango.deClasificacion} partidas de clasificación',
                  key: const ValueKey('progreso-de-clasificacion'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              if (perfil.puesto != null)
                Text(
                  '${perfil.puesto}.º en la tabla',
                  key: const ValueKey('puesto-del-perfil'),
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
            ],
          ),
        ),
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
            construir: (context, n) => Text('$n$sufijo', style: textos.titleLarge),
          ),
          Text(nombre, style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
        ],
      ),
    );
  }
}

/// Un botón de elegir entre dos vistas.
class _Ficha extends StatelessWidget {
  final String clave;
  final String texto;
  final bool elegida;
  final VoidCallback alTocar;

  const _Ficha({required this.clave, required this.texto, required this.elegida, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Expanded(
      child: Material(
        color: elegida ? Paleta.ficha : Paleta.cartonClaro,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Paleta.tinta, width: 2),
        ),
        child: InkWell(
          key: ValueKey(clave),
          borderRadius: BorderRadius.circular(12),
          onTap: alTocar,
          child: SizedBox(
            height: 38,
            child: Center(child: Text(texto, style: textos.labelLarge)),
          ),
        ),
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
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(height: 2),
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
    final id = partida.id;

    return InkWell(
      key: ValueKey('partida-${partida.codigo}'),
      borderRadius: BorderRadius.circular(10),
      // El detalle solo está si el servidor le dio un número a la partida.
      onTap: id == null ? null : () => mostrarHojaDeLaPartida(context, id: id, partida: partida),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(fechaCorta(partida.terminada), style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  puestoDe(partida.puesto, partida.jugadores),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  [
                    mapa?.nombre ?? 'Nivel ${partida.nivel}',
                    if (partida.anulada) 'Anulada',
                    if (partida.estado != 'activo') estadoDeSalida(partida.estado),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            cambioDeLp(partida),
            key: ValueKey('cambio-${partida.codigo}'),
            style: textos.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
          if (id != null) const Icon(Icons.chevron_right_rounded, color: Paleta.tintaSuave, size: 20),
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
    return Row(
      key: ValueKey('temporada-${pasada.temporada}'),
      children: [
        SizedBox(
          width: 34,
          child: Text('T${pasada.temporada}', style: textos.titleMedium),
        ),
        EmblemaDeRango(rango: rango, tamano: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rango.clasificado ? rango.detalle : 'Sin clasificar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                [
                  pasada.partidas == 1 ? '1 partida' : '${pasada.partidas} partidas',
                  '${pasada.victorias} ${pasada.victorias == 1 ? 'victoria' : 'victorias'}',
                  if (pasada.mejorLiga != null) 'mejor: ${pasada.mejorLiga}',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
