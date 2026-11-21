import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/buscador_de_servidores.dart';
import '../../cuenta/cliente_cuentas.dart';
import '../../cuenta/sesion_bloc.dart';
import '../../multijugador/lan/anfitrion_lan.dart';
import '../../multijugador/lan/cliente_lan.dart';
import '../../multijugador/lan/sala_lan.dart';
import '../../multijugador/modelos.dart';
import '../../multijugador/motor/cliente_salas_local.dart';
import '../tema.dart';
import '../widgets/piezas.dart';
import '../widgets/recuadro_de_aviso.dart';
import 'multijugador/pantalla_multijugador.dart';
import 'pantalla_inicio_sin_conexion.dart';

/// "En esta WiFi" (sin conexión): un celular crea la sala y los demás de la misma WiFi (o
/// del hotspot de uno de ellos) la ven en la lista y se unen con su nombre. Sin PC, sin
/// servidor y sin cuentas; nada queda registrado.
///
/// El anfitrión atiende la sala desde su celular ([SalaLan]); los invitados juegan con el
/// cliente de salas de siempre, por HTTP. Las pantallas de la partida son las del
/// multijugador.
class PantallaEnEstaWifi extends StatefulWidget {
  /// Con qué se buscan las salas. Sin él, el de esta plataforma; las pruebas pasan uno
  /// falso.
  final BuscadorDeServidores? buscador;

  /// Con qué se les habla a las salas. Las pruebas pasan uno con un cliente HTTP falso.
  final ClienteLan? cliente;

  /// Cómo se abre la sala para los demás. Las pruebas pasan uno que no abre nada.
  final Future<AnfitrionLan> Function(SalaLan sala)? abrir;

  /// Cuánto sigue atendiendo el anfitrión después de salir de la sala, para que los demás
  /// alcancen a ver cómo terminó.
  final Duration esperaAlCerrar;

  const PantallaEnEstaWifi({
    super.key,
    this.buscador,
    this.cliente,
    this.abrir,
    this.esperaAlCerrar = const Duration(seconds: 15),
  });

  @override
  State<PantallaEnEstaWifi> createState() => _PantallaEnEstaWifiState();
}

class _PantallaEnEstaWifiState extends State<PantallaEnEstaWifi> {
  late final BuscadorDeServidores _buscador = widget.buscador ?? crearBuscadorDeSalasLan();
  late final ClienteLan _cliente = widget.cliente ?? ClienteLan();

  List<SalaEncontrada>? _salas;
  var _buscando = false;
  var _ocupado = false;
  String? _error;

  String get _nombre => context.read<SesionBloc>().state.usuario ?? 'Tú';

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  Future<void> _buscar() async {
    if (_buscando) return;
    setState(() {
      _buscando = true;
      _error = null;
    });
    final salas = await _cliente.buscar(_buscador);
    if (!mounted) return;
    setState(() {
      _salas = salas;
      _buscando = false;
    });
  }

  Future<void> _crear() async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final sala = SalaLan(_nombre);
    try {
      final anfitrion = await (widget.abrir ?? abrirAnfitrionLan)(sala);
      if (!mounted) {
        await anfitrion.cerrar();
        return;
      }
      setState(() => _ocupado = false);
      // Se arma una vez: el `builder` de una ruta se puede volver a llamar.
      final partida = _SalaDelAnfitrion(
        sala: sala,
        anfitrion: anfitrion,
        esperaAlCerrar: widget.esperaAlCerrar,
      );
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => partida));
    } on Exception {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _error = 'No se pudo crear la sala. Intenta de nuevo.';
      });
    }
  }

  Future<void> _unirse(SalaEncontrada encontrada) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      final union = await _cliente.unirse(encontrada.direccion, _nombre);
      if (!mounted) return;
      setState(() => _ocupado = false);
      final partida = PantallaMultijugador(
        salas: _cliente.salas(encontrada.direccion, union.token),
        codigoInicial: union.codigo,
        enLaWifi: true,
      );
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => partida));
    } on ErrorDeSala catch (error) {
      _fallo(error.mensaje);
    } on SinConexion {
      _fallo('Sin conexión. Intenta de nuevo.');
    }
  }

  void _fallo(String mensaje) {
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _error = mensaje;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final salas = _salas;
    final error = _error;

    return Scaffold(
      appBar: AppBar(title: const Text('En esta WiFi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          child: Center(
            child: Bandeja(
              anchoMaximo: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Un celular crea la sala; los demás la ven aquí y se unen.',
                    textAlign: TextAlign.center,
                    style: textos.bodyLarge?.copyWith(color: Paleta.tintaSuave),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    RecuadroDeAviso(
                      error,
                      key: const ValueKey('error-de-la-wifi'),
                      icono: Icons.error_outline_rounded,
                    ),
                  ],
                  const SizedBox(height: 20),
                  PiezaPresionable(
                    child: FilledButton(
                      key: const ValueKey('boton-crear-sala-wifi'),
                      onPressed: _ocupado ? null : _crear,
                      child: const Text('Crear sala'),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text('Salas en esta WiFi', style: textos.titleMedium),
                  const SizedBox(height: 10),
                  if (_buscando || salas == null)
                    Row(
                      key: const ValueKey('buscando-salas'),
                      children: [
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 12),
                        Text('Buscando salas…', style: textos.bodyMedium),
                      ],
                    )
                  else if (salas.isEmpty)
                    Text(
                      'No se encontró ninguna. Revisa que estén en la misma WiFi.',
                      key: const ValueKey('sin-salas'),
                      style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                    )
                  else
                    for (final encontrada in salas) ...[
                      OpcionDeJuego(
                        key: ValueKey('sala-${encontrada.direccion.host}'),
                        icono: Icons.wifi_rounded,
                        titulo: encontrada.info.nombre,
                        detalle: _detalle(encontrada.info),
                        alTocar: encontrada.info.abierta && !_ocupado
                            ? () => _unirse(encontrada)
                            : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                  const SizedBox(height: 6),
                  TextButton(
                    key: const ValueKey('boton-buscar-salas'),
                    onPressed: _buscando ? null : _buscar,
                    child: const Text('Buscar de nuevo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Lo que se dice de una sala en la lista: cuántos hay, o por qué no se puede entrar.
  static String _detalle(InfoDeSalaLan info) {
    if (!info.deEstaVersion) return 'Es de otra versión de la app.';
    if (info.estado != 'esperando') return 'Ya empezó.';
    if (!info.abierta) return 'Está llena.';
    return '${info.jugadores} de 6';
  }
}

/// La sala del anfitrión: el multijugador de siempre sobre la sala de su celular. Al
/// salir, sigue atendiendo un rato (para que los demás vean cómo terminó) y se cierra.
class _SalaDelAnfitrion extends StatefulWidget {
  final SalaLan sala;
  final AnfitrionLan anfitrion;
  final Duration esperaAlCerrar;

  const _SalaDelAnfitrion({
    required this.sala,
    required this.anfitrion,
    required this.esperaAlCerrar,
  });

  @override
  State<_SalaDelAnfitrion> createState() => _SalaDelAnfitrionState();
}

class _SalaDelAnfitrionState extends State<_SalaDelAnfitrion> {
  @override
  void dispose() {
    final anfitrion = widget.anfitrion;
    if (widget.esperaAlCerrar == Duration.zero) {
      anfitrion.cerrar();
    } else {
      Future<void>.delayed(widget.esperaAlCerrar, anfitrion.cerrar);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PantallaMultijugador(
      salas: ClienteSalasLocal(widget.sala.motor, widget.sala.anfitrion),
      codigoInicial: widget.sala.codigo,
      enLaWifi: true,
    );
  }
}
