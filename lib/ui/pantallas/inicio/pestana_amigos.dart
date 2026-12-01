import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../amigos/avisos_cubit.dart';
import '../../../amigos/cliente_amigos.dart';
import '../../../amigos/modelos.dart';
import '../../animacion/ambiente.dart';
import '../../tema.dart';
import '../../widgets/confirmacion.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/lista_por_paginas.dart';
import '../../widgets/piezas.dart';
import '../clasificacion/pantalla_perfil_de_jugador.dart';
import '../multijugador/salida_del_multijugador.dart';
import 'barra_del_inicio.dart';
import 'pestanas.dart';
import 'textos_de_amigos.dart';

/// La pestaña "Amigos": agregar por nombre de usuario, las solicitudes (aceptar o rechazar), tus
/// amigos con su rango y qué hacen (en línea, buscando, en una sala, jugando), y las solicitudes
/// que mandaste. Mientras está a la vista se vuelve a pedir cada [cadaCuanto].
class PestanaAmigos extends StatefulWidget {
  /// Cada cuánto se actualiza la lista mientras se ve.
  final Duration cadaCuanto;

  const PestanaAmigos({
    super.key,
    this.cadaCuanto = const Duration(seconds: 15),
  });

  @override
  State<PestanaAmigos> createState() => _PestanaAmigosState();
}

class _PestanaAmigosState extends State<PestanaAmigos> {
  final _nombre = TextEditingController();
  ListaDeAmigos? _lista;

  /// Por qué no se pudo leer la lista, si no hay ninguna que mostrar.
  String? _errorDeLista;

  /// Lo que dijo el último pedido: lo que salió mal (en rojo) o lo que salió bien.
  String? _mensaje;
  var _mensajeEsError = false;
  var _ocupado = false;

  Timer? _reloj;
  ValueNotifier<PestanaDelInicio>? _pestana;
  var _visible = true;

  @override
  void initState() {
    super.initState();
    _cargar();
    _reloj = Timer.periodic(widget.cadaCuanto, (_) {
      if (_visible && !_ocupado) _cargar(silencioso: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pestana = SalidaDelMultijugador.de(context)?.pestana;
    if (pestana != _pestana) {
      _pestana?.removeListener(_alCambiarLaPestana);
      _pestana = pestana?..addListener(_alCambiarLaPestana);
      _visible = pestana == null || pestana.value == PestanaDelInicio.amigos;
    }
  }

  void _alCambiarLaPestana() {
    final ahoraVisible = _pestana!.value == PestanaDelInicio.amigos;
    if (ahoraVisible && !_visible) _cargar(silencioso: true);
    _visible = ahoraVisible;
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _pestana?.removeListener(_alCambiarLaPestana);
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _cargar({bool silencioso = false}) async {
    try {
      final lista = await context.read<ClienteAmigos>().lista();
      if (!mounted) return;
      setState(() {
        _lista = lista;
        _errorDeLista = null;
      });
    } on Object catch (error) {
      if (!mounted || silencioso) return;
      setState(() => _errorDeLista = textoDelErrorDeAmigos(error));
    }
  }

  /// Hace un pedido que cambia algo y deja la lista que contesta el servidor. Si sale bien, dice
  /// [exito] (si lo hay).
  Future<void> _hacer(
    Future<ListaDeAmigos> Function(ClienteAmigos) pedido, {
    String? Function(ListaDeAmigos)? exito,
  }) async {
    if (_ocupado) return;
    final cliente = context.read<ClienteAmigos>();
    final avisos = context.read<AvisosCubit>();
    setState(() {
      _ocupado = true;
      _mensaje = null;
    });
    try {
      final lista = await pedido(cliente);
      if (!mounted) return;
      setState(() {
        _lista = lista;
        _mensaje = exito?.call(lista);
        _mensajeEsError = false;
      });
      unawaited(avisos.revisar());
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _mensaje = textoDelErrorDeAmigos(error);
        _mensajeEsError = _mensaje != null;
      });
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _mandar() {
    final nombre = _nombre.text.trim();
    if (nombre.isEmpty) {
      setState(() {
        _mensaje = 'Escribe el nombre de tu amigo.';
        _mensajeEsError = true;
      });
      return;
    }
    _hacer(
      (c) => c.solicitar(nombre),
      exito: (lista) {
        _nombre.clear();
        return lista.amigos.any(
              (a) => a.usuario.toLowerCase() == nombre.toLowerCase(),
            )
            ? 'Ahora son amigos.'
            : 'Solicitud enviada a $nombre.';
      },
    );
  }

  Future<void> _quitar(AmigoEnLista amigo) async {
    final seguro = await confirmar(
      context,
      titulo: '¿Quitar a ${amigo.usuario}?',
      texto: 'Dejarán de ser amigos. Pueden volver a agregarse cuando quieran.',
      si: 'Quitar',
      no: 'Cancelar',
      claveSi: const ValueKey('confirmar-quitar-amigo'),
    );
    if (seguro && mounted) {
      _hacer(
        (c) => c.quitar(amigo.usuario),
        exito: (_) => '${amigo.usuario} ya no es tu amigo.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lista = _lista;

    return HojaDePantalla(
      sobresaleLaBarra: BarraDelInicio.sobresale,
      cuerpo: [
        // Agregar a alguien: el nombre y el botón de mandar, en una sola fila.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('campo-amigo'),
                controller: _nombre,
                enabled: !_ocupado,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _mandar(),
                decoration: const InputDecoration(
                  labelText: 'Usuario de tu amigo',
                  prefixIcon: Icon(Icons.person_add_alt_1_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            PiezaPresionable(
              child: Tooltip(
                message: 'Mandar solicitud',
                child: FilledButton(
                  key: const ValueKey('boton-mandar-solicitud'),
                  onPressed: _ocupado ? null : _mandar,
                  style: FilledButton.styleFrom(minimumSize: const Size(56, 56), padding: EdgeInsets.zero),
                  child: const Icon(Icons.send_rounded),
                ),
              ),
            ),
          ],
        ),
        // Lo que dijo el último pedido, con su lugar reservado: al aparecer no mueve la lista.
        SizedBox(
          height: 24,
          child: _mensaje == null
              ? null
              : Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _mensaje!,
                      key: const ValueKey('mensaje-de-amigos'),
                      style: textos.bodyMedium?.copyWith(
                        color: _mensajeEsError ? Paleta.peligro : Paleta.disponible,
                      ),
                    ),
                  ),
                ),
        ),
        const LineaDeTinta(),
        ParteFlexible(
          minimo: 2 * _altoDeFila + ListaPorPaginas.altoDelPaginador,
          child: _cuerpo(textos, lista),
        ),
      ],
    );
  }

  Widget _cuerpo(TextTheme textos, ListaDeAmigos? lista) {
    if (lista == null && _errorDeLista == null) {
      return Text(
        'Cargando tus amigos…',
        key: const ValueKey('cargando-amigos'),
        textAlign: TextAlign.center,
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    if (lista == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _errorDeLista!,
            key: const ValueKey('error-de-amigos'),
            textAlign: TextAlign.center,
            style: textos.bodyMedium?.copyWith(color: Paleta.peligro),
          ),
          TextButton(
            key: const ValueKey('boton-reintentar-amigos'),
            onPressed: _cargar,
            child: const Text('Intentar de nuevo'),
          ),
        ],
      );
    }
    // Una sola lista: primero las solicitudes que te llegaron, después tus amigos y al final las
    // solicitudes que mandaste. Las solicitudes siempre están en la primera página.
    final filas = <_ItemDeAmigos>[
      for (final usuario in lista.recibidas) _Solicitud(usuario),
      for (final amigo in lista.amigos) _Amigo(amigo),
      for (final usuario in lista.enviadas) _Enviada(usuario),
    ];
    if (filas.isEmpty) {
      return Text(
        'Todavía no tienes amigos. Agrégalos por su nombre de usuario.',
        key: const ValueKey('sin-amigos'),
        textAlign: TextAlign.center,
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    return ListaPorPaginas<_ItemDeAmigos>(
      clave: 'amigos',
      total: filas.length,
      altoDeFila: _altoDeFila,
      elemento: (i) => filas[i],
      fila: (context, item, i) => switch (item) {
        _Solicitud(:final usuario) => _FilaDeSolicitud(
          usuario: usuario,
          ocupado: _ocupado,
          alAceptar: () => _hacer((c) => c.aceptar(usuario), exito: (_) => 'Ahora son amigos.'),
          alRechazar: () => _hacer((c) => c.rechazar(usuario)),
        ),
        _Amigo(:final amigo) => _FilaDeAmigo(
          amigo: amigo,
          indice: i,
          alQuitar: () => _quitar(amigo),
        ),
        _Enviada(:final usuario) => _FilaDeEnviada(
          usuario: usuario,
          ocupado: _ocupado,
          alCancelar: () => _hacer((c) => c.quitar(usuario)),
        ),
      },
    );
  }
}

/// El alto de cada fila de la lista.
const _altoDeFila = 52.0;

/// Lo que va en la lista: una solicitud recibida, un amigo o una solicitud enviada.
sealed class _ItemDeAmigos {
  const _ItemDeAmigos();
}

class _Solicitud extends _ItemDeAmigos {
  final String usuario;
  const _Solicitud(this.usuario);
}

class _Amigo extends _ItemDeAmigos {
  final AmigoEnLista amigo;
  const _Amigo(this.amigo);
}

class _Enviada extends _ItemDeAmigos {
  final String usuario;
  const _Enviada(this.usuario);
}

class _FilaDeSolicitud extends StatelessWidget {
  final String usuario;
  final bool ocupado;
  final VoidCallback alAceptar;
  final VoidCallback alRechazar;

  const _FilaDeSolicitud({
    required this.usuario,
    required this.ocupado,
    required this.alAceptar,
    required this.alRechazar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Container(
      key: ValueKey('solicitud-$usuario'),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(color: Paleta.aviso.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$usuario quiere ser tu amigo',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            key: ValueKey('aceptar-$usuario'),
            tooltip: 'Aceptar',
            onPressed: ocupado ? null : alAceptar,
            style: IconButton.styleFrom(foregroundColor: Paleta.disponible),
            icon: const Icon(Icons.check_circle_rounded, size: 30),
          ),
          IconButton(
            key: ValueKey('rechazar-$usuario'),
            tooltip: 'Rechazar',
            onPressed: ocupado ? null : alRechazar,
            style: IconButton.styleFrom(foregroundColor: Paleta.peligro),
            icon: const Icon(Icons.cancel_rounded, size: 30),
          ),
        ],
      ),
    );
  }
}

class _FilaDeEnviada extends StatelessWidget {
  final String usuario;
  final bool ocupado;
  final VoidCallback alCancelar;

  const _FilaDeEnviada({
    required this.usuario,
    required this.ocupado,
    required this.alCancelar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Padding(
      key: ValueKey('enviada-$usuario'),
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  usuario,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textos.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  'Esperando respuesta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ),
          ),
          TextButton(
            key: ValueKey('cancelar-$usuario'),
            onPressed: ocupado ? null : alCancelar,
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}

class _FilaDeAmigo extends StatelessWidget {
  final AmigoEnLista amigo;

  /// Su lugar en la lista: el punto de "en línea" late un poco después que el de arriba.
  final int indice;
  final VoidCallback alQuitar;

  const _FilaDeAmigo({
    required this.amigo,
    required this.indice,
    required this.alQuitar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = colorDelEstado(amigo.estado);

    return InkWell(
      key: ValueKey('amigo-${amigo.usuario}'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PantallaPerfilDeJugador(usuario: amigo.usuario),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Row(
          children: [
            EmblemaDeRango(rango: amigo.rango, tamano: 34, marco: amigo.marco),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    amigo.usuario,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    children: [
                      // El punto de "en línea" late de vez en cuando (cada ~4 s).
                      Ambiente(
                        cada: const Duration(seconds: 6),
                        duracion: const Duration(milliseconds: 500),
                        desfase: Duration(milliseconds: 600 * indice),
                        activa: amigo.estado == EstadoDeAmigo.enLinea,
                        builder: (context, t) => Transform.scale(
                          scale: 1 + 0.5 * math.sin(math.pi * t),
                          child: Container(
                            key: ValueKey('estado-${amigo.usuario}'),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Paleta.tinta,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${amigo.estado.texto} · ${amigo.rango.clasificado ? amigo.rango.detalle : 'En clasificación'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodySmall?.copyWith(
                            color: Paleta.tintaSuave,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<void>(
              key: ValueKey('menu-${amigo.usuario}'),
              tooltip: 'Más',
              icon: const Icon(
                Icons.more_vert_rounded,
                color: Paleta.tintaSuave,
              ),
              itemBuilder: (_) => [
                PopupMenuItem<void>(
                  key: ValueKey('quitar-${amigo.usuario}'),
                  onTap: alQuitar,
                  child: const Text('Quitar de mis amigos'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
