import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../clasificacion/tabla_por_trozos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/lista_por_paginas.dart';
import '../../widgets/recuadro_de_aviso.dart';
import '../inicio/barra_del_inicio.dart';
import 'hoja_de_temporadas.dart';
import 'pantalla_perfil_de_jugador.dart';
import 'textos_clasificacion.dart';

/// La clasificación del servidor, en una hoja que no se desplaza: todos los que ya terminaron sus
/// partidas de clasificación, del rango más alto al más bajo, **por páginas que caben**, y al final
/// los que siguen clasificándose. Tu puesto queda fijo abajo (aunque estés lejos, en otra página),
/// con un botón para ir a tu página. Se puede buscar a alguien por su nombre. Al tocar a uno se ve
/// su perfil. Solo en línea. Es el contenido de la pestaña "Clasificación" del inicio.
///
/// La tabla se pide por trozos de 50: solo se trae lo que se va a ver.
class ContenidoDeClasificacion extends StatefulWidget {
  const ContenidoDeClasificacion({super.key});

  @override
  State<ContenidoDeClasificacion> createState() => _ContenidoDeClasificacionState();
}

class _ContenidoDeClasificacionState extends State<ContenidoDeClasificacion> {
  /// Lo más corto que puede ser la lista: dos filas, las flechas y mi fila fija.
  static const _altoMinimoDeLaLista = 2 * _altoDeFila + ListaPorPaginas.altoDelPaginador + _altoDeFila + LineaDeTinta.alto;

  late final TablaPorTrozos<FilaDeClasificacion> _trozos;
  final _controlador = ControladorDePaginas();
  final _campo = TextEditingController();
  Timer? _espera;
  TemporadaActual? _temporada;
  MiPuestoEnLaTabla? _yo;

  /// La temporada ya terminada cuya tabla final se está viendo (`null`: la actual).
  int? _vista;
  TablaPorTrozos<FilaDeTemporada>? _final;
  FilaDeTemporada? _miFilaFinal;

  /// Si se está buscando a alguien por su nombre, y lo que se encontró.
  var _buscando = false;
  List<FilaDeClasificacion>? _encontrados;
  var _pedidoDeBusqueda = 0;
  String? _errorDeBusqueda;

  @override
  void initState() {
    super.initState();
    _trozos = TablaPorTrozos<FilaDeClasificacion>(pedir: _pedirTrozo)..addListener(_alCambiar);
    _trozos.necesita(0, 1);
  }

  @override
  void dispose() {
    _espera?.cancel();
    _campo.dispose();
    _controlador.dispose();
    _trozos.dispose();
    _final?.dispose();
    super.dispose();
  }

  Future<void> _elegirTemporada() async {
    final elegida = await mostrarTemporadas(context, actual: _temporada?.numero, viendo: _vista);
    if (elegida == null || !mounted) return;
    if (elegida.numero == null) {
      _volverALaActual();
    } else if (elegida.numero != _vista) {
      _verLaFinal(elegida.numero!);
    }
  }

  /// Muestra la tabla final de la temporada [numero] (ya terminada).
  void _verLaFinal(int numero) {
    final cliente = context.read<ClienteClasificacion>();
    _final?.dispose();
    _miFilaFinal = null;
    _final = TablaPorTrozos<FilaDeTemporada>(
      pedir: (desde, cuantos) async {
        final tabla = await cliente.tablaDeTemporada(numero, desde: desde, cuantos: cuantos);
        _miFilaFinal = tabla.yo;
        return (total: tabla.total, filas: tabla.jugadores);
      },
    )..addListener(_alCambiar);
    _final!.necesita(0, 1);
    _espera?.cancel();
    setState(() {
      _vista = numero;
      _buscando = false;
      _encontrados = null;
    });
  }

  void _volverALaActual() {
    _final?.dispose();
    _final = null;
    setState(() => _vista = null);
  }

  void _alCambiar() {
    if (mounted) setState(() {});
  }

  Future<({int total, List<FilaDeClasificacion> filas})> _pedirTrozo(int desde, int cuantos) async {
    final tabla = await context.read<ClienteClasificacion>().tabla(
      desde: desde,
      cuantos: cuantos,
      conClasificandose: true,
    );
    // Lo de la cabecera y mi puesto llegan con cada trozo: el más nuevo manda. (El aviso de que
    // llegó algo lo da `_trozos`, después de esto.)
    _temporada = tabla.temporada;
    _yo = tabla.yo;
    return (total: tabla.total, filas: tabla.jugadores);
  }

  void _actualizar() {
    _trozos.reiniciar();
    _trozos.necesita(0, 1);
  }

  void _reintentar() {
    _trozos.reintentar();
    _trozos.necesita(0, 1);
  }

  void _abrirLaBusqueda() => setState(() => _buscando = true);

  void _cerrarLaBusqueda() {
    _espera?.cancel();
    _campo.clear();
    _pedidoDeBusqueda++;
    setState(() {
      _buscando = false;
      _encontrados = null;
      _errorDeBusqueda = null;
    });
  }

  void _alEscribir(String texto) {
    _espera?.cancel();
    final buscado = texto.trim();
    if (buscado.isEmpty) {
      _pedidoDeBusqueda++;
      setState(() {
        _encontrados = null;
        _errorDeBusqueda = null;
      });
      return;
    }
    // Se espera a que deje de escribir: no se pide con cada letra.
    _espera = Timer(const Duration(milliseconds: 350), () => _buscar(buscado));
  }

  Future<void> _buscar(String buscado) async {
    final pedido = ++_pedidoDeBusqueda;
    setState(() => _errorDeBusqueda = null);
    try {
      final tabla = await context.read<ClienteClasificacion>().tabla(cuantos: 50, buscar: buscado);
      if (!mounted || pedido != _pedidoDeBusqueda) return;
      setState(() {
        // Los que ya se clasificaron, y después los que siguen en sus partidas de clasificación.
        _encontrados = [
          ...tabla.jugadores,
          for (final c in tabla.clasificandose) _filaEnClasificacion(c),
        ];
      });
    } on Object catch (error) {
      if (!mounted || pedido != _pedidoDeBusqueda) return;
      setState(() {
        _encontrados = null;
        _errorDeBusqueda = textoDelError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<SesionBloc>().state.usuario;
    return HojaDePantalla(
      sobresaleLaBarra: BarraDelInicio.sobresale,
      cuerpo: [
        if (_vista != null)
          _CabeceraFinal(numero: _vista!, alElegir: _elegirTemporada, alVolver: _volverALaActual)
        else if (_buscando)
          _CampoDeBusqueda(controlador: _campo, alEscribir: _alEscribir, alCerrar: _cerrarLaBusqueda)
        else
          _Cabecera(
            temporada: _temporada,
            alElegirTemporada: _elegirTemporada,
            alBuscar: _trozos.total == null ? null : _abrirLaBusqueda,
            alActualizar: _trozos.cargando ? null : _actualizar,
          ),
        const LineaDeTinta(),
        ParteFlexible(minimo: _altoMinimoDeLaLista, child: _vista != null ? _cuerpoFinal(usuario) : _cuerpo(usuario)),
      ],
    );
  }

  /// Dónde estoy: lo que dijo el servidor, o (con un servidor de antes, que no lo dice) mi fila entre
  /// las que ya se trajeron.
  MiPuestoEnLaTabla? _miLugar(String? usuario) {
    final dicho = _yo;
    if (dicho != null) return dicho;
    for (var i = 0; i < (_trozos.total ?? 0); i++) {
      final fila = _trozos[i];
      if (fila != null && fila.usuario == usuario && fila.puesto != null) {
        return MiPuestoEnLaTabla(puesto: fila.puesto, fila: fila, rango: fila.rango);
      }
    }
    return null;
  }

  /// La tabla final de una temporada que ya terminó.
  Widget _cuerpoFinal(String? usuario) {
    final textos = Theme.of(context).textTheme;
    final tabla = _final!;
    final error = tabla.error;
    if (tabla.total == null) {
      if (error != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RecuadroDeAviso(
              textoDelError(error) ?? 'No se pudo leer la tabla. Intenta de nuevo.',
              key: const ValueKey('error-de-la-tabla-final'),
              icono: Icons.error_outline_rounded,
            ),
            TextButton(
              onPressed: () {
                tabla.reintentar();
                tabla.necesita(0, 1);
              },
              child: const Text('Intentar de nuevo'),
            ),
          ],
        );
      }
      return const Center(
        child: Icon(Icons.hourglass_top_rounded, key: ValueKey('cargando-la-tabla-final'), size: 32, color: Paleta.tintaSuave),
      );
    }
    if (tabla.total == 0) {
      return Text(
        'Nadie terminó su clasificación en esa temporada.',
        key: const ValueKey('tabla-final-vacia'),
        textAlign: TextAlign.center,
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    final mia = _miFilaFinal;
    return ListaPorPaginas<FilaDeTemporada>(
      clave: 'tabla-final',
      total: tabla.total!,
      altoDeFila: _altoDeFila,
      elemento: (i) => tabla[i],
      necesita: tabla.necesita,
      alReintentar: error != null ? tabla.reintentar : null,
      fila: (context, fila, _) => _FilaFinal(fila: fila, esMia: fila.usuario == usuario),
      fijaAbajo: mia == null
          ? null
          : Container(
              key: const ValueKey('tu-lugar-final'),
              decoration: BoxDecoration(color: _fichaClara, borderRadius: BorderRadius.circular(12)),
              child: _FilaFinal(fila: mia, esMia: true, conPuesto: true),
            ),
    );
  }

  Widget _cuerpo(String? usuario) {
    final textos = Theme.of(context).textTheme;
    if (_buscando && (_encontrados != null || _errorDeBusqueda != null || _campo.text.trim().isNotEmpty)) {
      return _Resultados(
        encontrados: _encontrados,
        error: _errorDeBusqueda,
        usuario: usuario,
      );
    }
    if (_buscando) {
      return Text(
        'Escribe un nombre para buscar.',
        textAlign: TextAlign.center,
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    final error = _trozos.error;
    if (_trozos.total == null) {
      if (error != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RecuadroDeAviso(
              textoDelError(error) ?? 'No se pudo leer la clasificación. Intenta de nuevo.',
              key: const ValueKey('error-de-la-clasificacion'),
              icono: Icons.error_outline_rounded,
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('boton-reintentar-clasificacion'),
              onPressed: _reintentar,
              child: const Text('Intentar de nuevo'),
            ),
          ],
        );
      }
      // Quieto a propósito: sin animaciones sin fin.
      return const Center(
        child: Icon(
          Icons.hourglass_top_rounded,
          key: ValueKey('cargando-clasificacion'),
          size: 32,
          color: Paleta.tintaSuave,
        ),
      );
    }
    final total = _trozos.total!;
    if (total == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Todavía nadie terminó sus partidas de clasificación.',
            key: const ValueKey('clasificacion-vacia'),
            textAlign: TextAlign.center,
            style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
          ),
          const Spacer(),
          const LineaDeTinta(),
          SizedBox(height: _altoDeFila, child: _MiFila(yo: _miLugar(usuario))),
        ],
      );
    }
    final lugar = _miLugar(usuario);
    final mio = lugar?.puesto;
    return ListaPorPaginas<FilaDeClasificacion>(
      clave: 'clasificacion',
      total: total,
      altoDeFila: _altoDeFila,
      controlador: _controlador,
      elemento: (i) => _trozos[i],
      necesita: _trozos.necesita,
      // Una página que no llegó (sin red al pasar de página) dice que no se pudo y deja intentar de nuevo.
      alReintentar: error != null ? _trozos.reintentar : null,
      fila: (context, fila, _) => _Fila(fila: fila, esMia: fila.usuario == usuario),
      fijaAbajo: _MiFila(yo: lugar),
      accionDelPaginador: mio == null
          ? null
          : IconButton(
              key: const ValueKey('ir-a-mi-pagina'),
              tooltip: 'Ir a mi página',
              icon: const Icon(Icons.my_location_rounded),
              onPressed: () => _controlador.irAlIndice(mio - 1),
            ),
    );
  }
}

/// Alto de cada fila de la tabla.
const _altoDeFila = 52.0;

FilaDeClasificacion _filaEnClasificacion(JugadorEnClasificacion c) => FilaDeClasificacion(
  puesto: null,
  usuario: c.usuario,
  rango: RangoDeJugador(clasificado: false, jugadasDeClasificacion: c.jugadas, deClasificacion: 5),
  estadisticas: const Estadisticas(partidas: 0, victorias: 0, porcentajeDeVictorias: 0),
  marco: c.marco,
);

/// Lo de arriba: la temporada (y cuándo termina), buscar y actualizar.
class _Cabecera extends StatelessWidget {
  final TemporadaActual? temporada;
  final VoidCallback alElegirTemporada;
  final VoidCallback? alBuscar;
  final VoidCallback? alActualizar;

  const _Cabecera({
    required this.temporada,
    required this.alElegirTemporada,
    required this.alBuscar,
    required this.alActualizar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final dias = temporada?.diasQueFaltan(DateTime.now());
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            // Al tocar el título se elige otra temporada (para ver una tabla final).
            child: InkWell(
              key: const ValueKey('boton-temporadas'),
              borderRadius: BorderRadius.circular(10),
              onTap: alElegirTemporada,
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Se achica en vez de partirse en dos líneas.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        temporada == null ? 'Clasificación' : 'Temporada ${temporada!.numero}',
                        key: const ValueKey('titulo-de-la-clasificacion'),
                        maxLines: 1,
                        style: textos.titleLarge,
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
                if (dias != null)
                  Text(
                    switch (dias) {
                      0 => 'Termina hoy',
                      1 => 'Termina mañana',
                      _ => 'Termina en $dias días',
                    },
                    key: const ValueKey('termina-la-temporada'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                  ),
              ],
            ),
            ),
          ),
          IconButton(
            key: const ValueKey('boton-buscar-jugador'),
            tooltip: 'Buscar jugador',
            icon: const Icon(Icons.search_rounded),
            onPressed: alBuscar,
          ),
          IconButton(
            key: const ValueKey('boton-actualizar-clasificacion'),
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: alActualizar,
          ),
        ],
      ),
    );
  }
}

/// La cabecera mientras se ve la tabla final de una temporada que ya terminó: cuál es y cómo volver a la
/// actual.
class _CabeceraFinal extends StatelessWidget {
  final int numero;
  final VoidCallback alElegir;
  final VoidCallback alVolver;

  const _CabeceraFinal({required this.numero, required this.alElegir, required this.alVolver});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('boton-temporadas'),
              borderRadius: BorderRadius.circular(10),
              onTap: alElegir,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Temporada $numero', key: const ValueKey('titulo-de-la-clasificacion'), maxLines: 1, style: textos.titleLarge),
                        const Icon(Icons.arrow_drop_down_rounded),
                      ],
                    ),
                  ),
                  Text('Tabla final', key: const ValueKey('tabla-final'), style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave, height: 1.1)),
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('volver-a-la-actual'),
            onPressed: alVolver,
            child: const Text('La actual'),
          ),
        ],
      ),
    );
  }
}

/// Una fila de la tabla final de una temporada: el puesto con que terminó, su emblema con el marco de su
/// insignia, su nombre y su rango final.
class _FilaFinal extends StatelessWidget {
  final FilaDeTemporada fila;
  final bool esMia;
  final bool conPuesto;

  const _FilaFinal({required this.fila, required this.esMia, this.conPuesto = false});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Material(
      color: esMia && !conPuesto ? _fichaClara : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey(conPuesto ? 'final-mia' : 'final-${fila.usuario}'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Text('${fila.puesto}', textAlign: TextAlign.center, style: textos.titleMedium),
              ),
              const SizedBox(width: 4),
              EmblemaDeRango(rango: fila.rango, tamano: 34, marco: fila.insignia),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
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
            ],
          ),
        ),
      ),
    );
  }
}

/// El campo para buscar a alguien por su nombre, en lugar de la cabecera.
class _CampoDeBusqueda extends StatelessWidget {
  final TextEditingController controlador;
  final ValueChanged<String> alEscribir;
  final VoidCallback alCerrar;

  const _CampoDeBusqueda({required this.controlador, required this.alEscribir, required this.alCerrar});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        key: const ValueKey('campo-buscar-jugador'),
        controller: controlador,
        autofocus: true,
        onChanged: alEscribir,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Buscar jugador',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            key: const ValueKey('boton-cerrar-busqueda'),
            tooltip: 'Cerrar la búsqueda',
            icon: const Icon(Icons.close_rounded),
            onPressed: alCerrar,
          ),
        ),
      ),
    );
  }
}

/// Lo que se encontró al buscar: por páginas, sin mi fila fija (la búsqueda es de otros también).
class _Resultados extends StatelessWidget {
  final List<FilaDeClasificacion>? encontrados;
  final String? error;
  final String? usuario;

  const _Resultados({required this.encontrados, required this.error, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lista = encontrados;
    if (error != null) {
      return RecuadroDeAviso(error!, key: const ValueKey('error-de-la-busqueda'), icono: Icons.error_outline_rounded);
    }
    if (lista == null) {
      return const Center(
        child: Icon(Icons.hourglass_top_rounded, key: ValueKey('buscando-jugador'), size: 32, color: Paleta.tintaSuave),
      );
    }
    if (lista.isEmpty) {
      return Text(
        'No hay nadie con ese nombre.',
        key: const ValueKey('sin-resultados'),
        textAlign: TextAlign.center,
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    return ListaPorPaginas<FilaDeClasificacion>(
      clave: 'resultados',
      total: lista.length,
      altoDeFila: _altoDeFila,
      elemento: (i) => lista[i],
      fila: (context, fila, _) => _Fila(fila: fila, esMia: fila.usuario == usuario),
    );
  }
}

/// El amarillo de ficha suave, pero opaco: la sombra de la pieza no debe verse a través.
final Color _fichaClara = Color.alphaBlend(Paleta.ficha.withValues(alpha: 0.35), Paleta.cartonClaro);

/// Mi lugar, fijo abajo: mi puesto y mi rango, cuántas de clasificación llevo, o qué me falta.
class _MiFila extends StatelessWidget {
  final MiPuestoEnLaTabla? yo;

  const _MiFila({required this.yo});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final rango = yo?.rango;
    final fila = yo?.fila;
    return Container(
      key: const ValueKey('tu-rango'),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: _fichaClara, borderRadius: BorderRadius.circular(12)),
      child: switch ((fila, rango)) {
        (final fila?, _) => Row(
          children: [
            EmblemaDeRango(rango: fila.rango, tamano: 34, marco: fila.marco),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu rango', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
                  Text(
                    fila.rango.detalle,
                    key: const ValueKey('mi-rango'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Text('${fila.puesto}.º', key: const ValueKey('mi-puesto'), style: textos.titleLarge),
          ],
        ),
        (_, final rango?) when rango.jugadasDeClasificacion > 0 => Row(
          children: [
            const Icon(Icons.hourglass_top_rounded, size: 26, color: Paleta.tinta),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu rango', style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
                  Text(
                    'En clasificación · ${rango.jugadasDeClasificacion} de ${rango.deClasificacion}',
                    key: const ValueKey('mi-rango'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
        _ => Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Todavía no tienes rango. Juega 5 partidas en línea para clasificarte.',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: textos.bodySmall?.copyWith(color: Paleta.tinta),
          ),
        ),
      },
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
    final estadisticas = fila.estadisticas;
    final clasificado = fila.rango.clasificado;

    return Material(
      color: esMia ? _fichaClara : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('jugador-${fila.usuario}'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  fila.puesto == null ? '–' : '${fila.puesto}',
                  textAlign: TextAlign.center,
                  style: textos.titleMedium,
                ),
              ),
              const SizedBox(width: 6),
              EmblemaDeRango(rango: fila.rango, tamano: 34, marco: fila.marco),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      esMia ? '${fila.usuario} (tú)' : fila.usuario,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      clasificado
                          ? fila.rango.detalle
                          : 'En clasificación · ${fila.rango.jugadasDeClasificacion} de ${fila.rango.deClasificacion}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ],
                ),
              ),
              if (clasificado) ...[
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
            ],
          ),
        ),
      ),
    );
  }
}
