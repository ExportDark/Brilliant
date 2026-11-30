import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../modelo/mapa.dart';
import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../pantalla_preparacion.dart';
import 'avisos_de_sala.dart';
import 'lista_de_jugadores.dart';
import 'salida_del_multijugador.dart';
import 'textos_multijugador.dart';

/// La preparación en línea, cuando todavía no repartí mis números: la pantalla de
/// preparación de siempre, entera, que al confirmar manda el reparto al servidor. Si
/// pasan 60 segundos, el servidor reparte al azar.
class PreparacionEnLinea extends StatelessWidget {
  final VistaDeSala sala;

  const PreparacionEnLinea({super.key, required this.sala});

  @override
  Widget build(BuildContext context) {
    final enviando = context.select((SalaBloc bloc) => bloc.state.ocupado);
    final mapa = mapas.firstWhere((m) => m.nivel == sala.nivel);

    return PantallaPreparacion(
      enviando: enviando,
      avisos: const AvisosDeSala(),
      mapa: mapa,
      // Corto, para que quepa en la barra de arriba con la flecha y las reglas: la cuenta
      // regresiva, o sin reloj (contra bots) el nombre del mapa. Solo el título escucha
      // los segundos: el reparto no se redibuja con cada uno.
      titulo: BlocSelector<SalaBloc, SalaState, int?>(
        selector: (state) => state.segundosQueQuedan?.ceil(),
        builder: (context, segundos) =>
            Text(segundos == null ? mapa.nombre : 'Quedan $segundos s'),
      ),
      meta: sala.meta,
      alConfirmar: (valores) => context.read<SalaBloc>().add(
        PreparacionEnviada({
          for (final MapEntry(:key, :value) in valores.entries)
            key.notacion: value,
        }),
      ),
    );
  }
}

/// La preparación en línea, cuando ya repartí: espero a los demás.
class VistaPreparacionEnLinea extends StatelessWidget {
  final VistaDeSala sala;

  const VistaPreparacionEnLinea({super.key, required this.sala});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final segundos = context.select((SalaBloc bloc) => bloc.state.segundosQueQuedan?.ceil());
    final cuenta = segundos == null ? '' : ' ($segundos s)';

    return HojaDePantalla(
      cuerpo: [
        const AvisosDeSala(),
        Text(
          sala.yo.activo
              ? 'Listo. Esperando a los demás$cuenta.'
              : textoDeFuera(sala.yo),
          key: const ValueKey('esperando-la-preparacion'),
          textAlign: TextAlign.center,
          style: textos.titleMedium,
        ),
        const SizedBox(height: 16),
        ListaDeJugadores(
          jugadores: sala.jugadores,
          yo: sala.yo.usuario,
          conListo: true,
          conAnfitrion: !SalidaDelMultijugador.deLaCola(context, sala.codigo),
        ),
      ],
      // Quien quedó fuera sale sin más (la flecha también).
      pie: sala.yo.activo
          ? null
          : TextButton(
              key: const ValueKey('boton-salir-de-la-partida'),
              onPressed: () => irseDelMultijugador(context),
              child: const Text('Salir'),
            ),
    );
  }
}
