import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../clasificacion/textos_clasificacion.dart';
import 'marcador.dart';

/// El resultado de una partida en línea para la clasificación: cuántos LP ganó o perdió quien
/// mira, su rango ahora, y si subió o bajó de división. En las partidas de clasificación dice
/// cuántas lleva. Si no se puede ver (el servidor no contesta), no estorba: no aparece.
///
/// El servidor guarda la partida al terminar, pero otro jugador puede ver el resultado un
/// instante antes de que esté lista: si todavía no está, se vuelve a pedir un par de veces.
class TarjetaClasificatoria extends StatefulWidget {
  final String codigo;
  final String usuario;

  /// Cuánto se espera entre un intento y el siguiente. Las pruebas lo acortan.
  final Duration espera;

  const TarjetaClasificatoria({
    super.key,
    required this.codigo,
    required this.usuario,
    this.espera = const Duration(seconds: 1),
  });

  /// Cuántas veces se pide, en total, si la partida todavía no está.
  static const intentos = 4;

  @override
  State<TarjetaClasificatoria> createState() => _TarjetaClasificatoriaState();
}

class _TarjetaClasificatoriaState extends State<TarjetaClasificatoria> {
  PartidaDeJugador? _partida;

  /// Cuántas partidas de clasificación lleva, si esta fue una de ellas.
  int? _deClasificacion;
  var _fallo = false;
  Timer? _reintento;

  @override
  void initState() {
    super.initState();
    _pedir(1);
  }

  @override
  void dispose() {
    _reintento?.cancel();
    super.dispose();
  }

  Future<void> _pedir(int intento) async {
    final cliente = context.read<ClienteClasificacion>();
    try {
      final partida = await cliente.partida(widget.codigo);
      int? jugadas;
      if (partida.cambio == null && partida.rangoDespues == null && !partida.anulada) {
        // Una de las 5 de clasificación: el perfil dice cuántas lleva (esta fue la última).
        final perfil = await cliente.perfil(widget.usuario);
        jugadas = perfil.rango.jugadasDeClasificacion;
      }
      if (!mounted) return;
      setState(() {
        _partida = partida;
        _deClasificacion = jugadas;
      });
    } on ErrorDeClasificacion catch (error) {
      if (!mounted) return;
      if (error.codigo == 'partida_no_encontrada' && intento < TarjetaClasificatoria.intentos) {
        _reintento = Timer(widget.espera, () => _pedir(intento + 1));
      } else {
        setState(() => _fallo = true);
      }
    } on Object {
      if (!mounted) return;
      setState(() => _fallo = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partida = _partida;
    if (_fallo) return const SizedBox.shrink();
    if (partida == null) {
      return const TarjetaDeSeccion(
        key: ValueKey('clasificatoria-cargando'),
        titulo: 'Clasificatoria',
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 12),
              Expanded(child: Text('Calculando tu rango…')),
            ],
          ),
        ),
      );
    }
    return _Contenido(partida: partida, deClasificacion: _deClasificacion);
  }
}

class _Contenido extends StatelessWidget {
  final PartidaDeJugador partida;
  final int? deClasificacion;

  const _Contenido({required this.partida, required this.deClasificacion});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final despues = partida.rangoDespues;
    final cambio = partida.cambio;

    final String titular;
    final String detalle;
    final Color color;
    if (partida.anulada) {
      // Terminó por abandono antes de la ronda 3: a quien se quedó no se le toca nada.
      final meFui = partida.estado != 'activo';
      titular = meFui && cambio != null && cambio != 0 ? cambioDeLp(partida) : meFui ? 'Clasificación' : 'Partida anulada';
      detalle = meFui
          ? 'Te fuiste al empezar la partida.'
          : cambio == null
          ? 'Alguien se fue al empezar: esta partida no cuenta para tu clasificación.'
          : 'Alguien se fue al empezar: no ganas ni pierdes LP.';
      color = meFui ? Paleta.peligro : Paleta.tintaSuave;
    } else if (cambio != null && despues != null) {
      titular = cambioDeLp(partida);
      detalle = partida.subio
          ? '¡Subiste a ${despues.nombre}!'
          : partida.bajo
          ? 'Bajaste a ${despues.nombre}.'
          : despues.detalle;
      color = cambio == 0
          ? Paleta.tintaSuave
          : cambio > 0
          ? Paleta.disponible
          : Paleta.peligro;
    } else if (partida.terminoLaClasificacion && despues != null) {
      titular = '¡Clasificado!';
      detalle = 'Terminaste tus 5 partidas de clasificación: quedaste en ${despues.nombre}.';
      color = Paleta.disponible;
    } else {
      titular = 'Clasificación';
      detalle = deClasificacion == null
          ? 'Esta partida cuenta para tu clasificación.'
          : 'Partida de clasificación $deClasificacion de 5.';
      color = Paleta.tinta;
    }

    return TarjetaDeSeccion(
      key: const ValueKey('tarjeta-clasificatoria'),
      titulo: 'Clasificatoria',
      child: Row(
        children: [
          EmblemaDeRango(rango: despues, tamano: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titular,
                  key: const ValueKey('cambio-de-lp'),
                  style: textos.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
                Text(
                  detalle,
                  key: const ValueKey('detalle-clasificatoria'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una sala con código del servidor: se juega igual, pero no toca el rango.
class TarjetaAmistosa extends StatelessWidget {
  const TarjetaAmistosa({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return TarjetaDeSeccion(
      key: const ValueKey('tarjeta-amistosa'),
      titulo: 'Partida amistosa',
      child: Text(
        'Las salas con código no cuentan para tu rango. Para subir de liga, usa "Buscar partida".',
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      ),
    );
  }
}
