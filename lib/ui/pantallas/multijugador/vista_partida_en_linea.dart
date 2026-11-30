import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../animacion/cartoon.dart';
import '../../../juego/validacion_jugada.dart';
import '../../../modelo/mapa.dart';
import '../../../modelo/posicion.dart';
import '../../../modelo/tablero.dart';
import '../../../multijugador/modelos.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_event.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import '../../widgets/celda_widget.dart';
import '../../widgets/dado_widget.dart';
import '../../widgets/explicacion_de_jugada.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../../widgets/tablero_widget.dart';
import 'avisos_de_sala.dart';
import 'avisos_de_zona.dart';
import 'tableros_de_los_demas.dart';
import 'salida_del_multijugador.dart';
import 'textos_multijugador.dart';

/// La partida, de arriba abajo: la ronda, la cuenta regresiva y mis puntos; los tableros
/// chicos de los demás (al tocar uno se ve en grande); **mi** tablero; y abajo, los dos
/// dados de la ronda (iguales para todos). El marcador y las zonas están en "Cómo va", en
/// la barra de arriba.
///
/// La sala dice dónde se puede anotar con cada dado ancla; aquí solo se ilumina eso. Para
/// explicar por qué no se puede en otra casilla se usan las reglas de la app, que son las
/// mismas del servidor (una prueba de cada lado lo exige).
class VistaPartidaEnLinea extends StatefulWidget {
  final VistaDeSala sala;

  const VistaPartidaEnLinea({super.key, required this.sala});

  @override
  State<VistaPartidaEnLinea> createState() => _VistaPartidaEnLineaState();
}

class _VistaPartidaEnLineaState extends State<VistaPartidaEnLinea>
    with ExplicacionPasajera {
  /// El número del dado ancla que eligió el jugador, o `null` si no ha elegido.
  int? _ancla;

  /// La ronda de la que es [_ancla]: al cambiar de ronda se olvida la elección.
  int _rondaDelAncla = 0;

  VistaDeSala get _sala => widget.sala;

  /// Los números que se pueden usar de ancla ahora: los que tienen dónde anotar.
  List<JugadaLegal> get _opciones => [
    for (final jugada in _sala.yo.jugadas)
      if (jugada.casillas.isNotEmpty) jugada,
  ];

  /// El ancla que vale: la elegida si sigue siendo posible; si solo hay una opción, esa.
  JugadaLegal? get _jugada {
    if (_rondaDelAncla != _sala.ronda) {
      return _opciones.length == 1 ? _opciones.single : null;
    }
    final elegida = _opciones.where((j) => j.ancla == _ancla).firstOrNull;
    if (elegida != null) return elegida;
    return _opciones.length == 1 ? _opciones.single : null;
  }

  /// Mi tablero, armado una vez por cada tablero que manda la sala (no con cada redibujo).
  Tablero? _tablero;
  Map<String, int>? _numerosDelTablero;

  Tablero _tableroDe(Mapa mapa, Map<String, int> numeros) {
    final guardado = _tablero;
    if (guardado != null && identical(numeros, _numerosDelTablero)) return guardado;
    _numerosDelTablero = numeros;
    return _tablero = Tablero.desdeMapa(mapa).conValores({
      for (final MapEntry(:key, :value) in numeros.entries) Posicion.desdeNotacion(key): value,
    });
  }

  @override
  void didUpdateWidget(VistaPartidaEnLinea anterior) {
    super.didUpdateWidget(anterior);
    // Con la ronda nueva, la explicación de la anterior ya no aplica.
    if (anterior.sala.ronda != widget.sala.ronda) olvidarExplicacion();
  }

  void _elegirAncla(int numero) {
    olvidarExplicacion();
    setState(() {
      _ancla = numero;
      _rondaDelAncla = _sala.ronda;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final sala = _sala;
    final yo = sala.yo;
    final ocupado = context.select((SalaBloc bloc) => bloc.state.ocupado);
    final mapa = mapas.firstWhere((m) => m.nivel == sala.nivel);
    final tablero = _tableroDe(mapa, yo.tablero);

    final jugada = _jugada;
    final puedeJugar = yo.puedeJugar;
    final legales = puedeJugar && jugada != null
        ? jugada.casillas.toSet()
        : const <String>{};
    final dados = sala.dados ?? const <int>[];
    final otros = [
      for (final jugador in sala.jugadores)
        if (jugador.usuario != yo.usuario) jugador,
    ];
    return HojaDePantalla(
      cuerpo: [
        const AvisosDeSala(),
        _RondaYTiempo(
          ronda: sala.ronda,
          misPuntos: sala.jugadores.where((j) => j.usuario == yo.usuario).firstOrNull?.puntos,
          meta: sala.meta,
        ),
        const SizedBox(height: 8),
        if (otros.isNotEmpty) ...[
          TablerosDeLosDemas(jugadores: otros, mapa: mapa),
          const SizedBox(height: 8),
        ],
        // El aviso de zona, un popup rápido encima de la indicación: no tapa los puntos,
        // el reloj, los tableros de los demás ni el mío. La indicación mide siempre lo mismo
        // (dos líneas), así el tablero no se mueve con cada mensaje.
        SizedBox(
          height: 42,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Center(
                child: LineaDeIndicacion(
                  indicacion: _indicacion(yo, jugada, puedeJugar),
                  explicacion: explicacion,
                  estilo: textos.bodyMedium,
                ),
              ),
              Positioned.fill(
                child: OverflowBox(
                  maxHeight: double.infinity,
                  child: Center(child: PildoraDeAviso(yo: yo.usuario)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // El tablero se queda con el alto que sobra: sus fichas se achican hasta que quepa.
        ParteFlexible(
          minimo: _alturaMinimaDelTablero,
          child: Center(
            child: TableroWidget(
              tablero: tablero,
              cabeEnElAlto: true,
              // Con un ancla elegida, se puede tocar cualquier casilla vacía: las legales
              // anotan; las demás explican por qué no. Mientras va un pedido, ninguna: así
              // un doble toque no manda dos jugadas.
              esTocable: (posicion) =>
                  puedeJugar &&
                  !ocupado &&
                  jugada != null &&
                  tablero.celdaEn(posicion)!.estaVacia,
              // Se ilumina donde se puede anotar, y nada más: ni a medias.
              iluminacionDe: (posicion) => legales.contains(posicion.notacion)
                  ? Iluminacion.posible
                  : Iluminacion.normal,
              numeroResaltadoEn: (posicion) =>
                  jugada != null &&
                  tablero.celdaEn(posicion)?.valor == jugada.ancla,
              marcada: explicada,
              alTocar: (posicion) {
                final elegida = jugada;
                if (elegida == null) return;
                if (legales.contains(posicion.notacion)) {
                  borrarExplicacion();
                  context.read<SalaBloc>().add(
                    JugadaEnviada(
                      ronda: sala.ronda,
                      dadoAncla: elegida.ancla,
                      casilla: posicion.notacion,
                    ),
                  );
                  return;
                }
                // El servidor dice que ahí no: se explica por qué con las reglas de la app.
                final porQue = explicarJugada(
                  evaluarJugada(
                    tablero,
                    posicion,
                    ancla: elegida.ancla,
                    valor: elegida.valor,
                  ),
                  valor: elegida.valor,
                );
                if (porQue != null) explicar(porQue, posicion);
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Los dados, y "Pasar turno" al lado si hace falta (en una pantalla angosta pasa abajo).
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (indice, valor) in dados.indexed) ...[
                  if (indice > 0) const SizedBox(width: 16),
                  // Un dado sin jugadas se ve apagado: tocarlo no hace nada. Siempre dentro
                  // del mismo Opacity, para que el dado no pierda su salto al cambiar.
                  Opacity(
                    opacity: puedeJugar && !_opciones.any((o) => o.ancla == valor)
                        ? 0.45
                        : 1,
                    child: DadoWidget(
                      key: ValueKey('dado-$indice'),
                      valor: valor,
                      // Con cada ronda, los dados saltan; el segundo, un poquito después.
                      tirada: sala.ronda,
                      saltaAlAparecer: true,
                      demora: indice == 0
                          ? Duration.zero
                          : Cartoon.desfaseDelSegundoDado,
                      anclado: jugada != null && jugada.ancla == valor,
                      alTocar: puedeJugar && _opciones.any((o) => o.ancla == valor)
                          ? () => _elegirAncla(valor)
                          : null,
                    ),
                  ),
                ],
              ],
            ),
            if (yo.puedePasar && yo.activo && yo.accion == 'pendiente')
              OutlinedButton(
                key: const ValueKey('boton-pasar'),
                onPressed: ocupado
                    ? null
                    : () => context.read<SalaBloc>().add(RondaPasada(ronda: sala.ronda)),
                child: const Text('Pasar turno'),
              ),
          ],
        ),
      ],
      // "Rendirme" está en la barra de arriba. Quien quedó fuera sale sin más (la flecha también).
      pie: yo.activo
          ? null
          : TextButton(
              key: const ValueKey('boton-salir-de-la-partida'),
              onPressed: () => irseDelMultijugador(context),
              child: const Text('Salir'),
            ),
    );
  }

  /// Lo menos que mide el tablero: fichas de 24 dp (si no cabe, la hoja se desliza por dentro).
  static const _alturaMinimaDelTablero = 7 * (24.0 + TableroWidget.separacion) + 2 * TableroWidget.relleno + 5;

  String _indicacion(MiVista yo, JugadaLegal? jugada, bool puedeJugar) {
    if (!yo.activo) return textoDeFuera(yo);
    if (yo.accion == 'coloco') return 'Anotaste. Esperando a los demás…';
    if (yo.accion == 'paso') {
      return 'No tenías dónde anotar: pasaste esta ronda.';
    }
    if (!puedeJugar) return 'Esperando…';
    if (jugada == null) {
      return 'Toca un dado: es el ancla.';
    }
    return 'Anota el ${jugada.valor} en una casilla iluminada.';
  }
}

/// "Ronda 4", mis puntos ("Tú: 12 de 26") y una ficha con los segundos que le quedan; en
/// los últimos 10 se pone roja. Escucha los segundos por su cuenta: con cada uno se
/// redibuja solo esta fila, no la partida.
class _RondaYTiempo extends StatelessWidget {
  final int ronda;
  final int? misPuntos;
  final int? meta;

  const _RondaYTiempo({
    required this.ronda,
    required this.misPuntos,
    required this.meta,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SalaBloc, SalaState, int?>(
      selector: (state) => state.segundosQueQuedan?.ceil(),
      builder: _conSegundos,
    );
  }

  Widget _conSegundos(BuildContext context, int? segundos) {
    final textos = Theme.of(context).textTheme;
    final misPuntos = this.misPuntos;
    final meta = this.meta;
    final apurado = segundos != null && segundos <= 10;

    // Si falta lugar, se achican los dos: la ronda y el reloj llevan más ancho que mis
    // puntos (con mitades, "Ronda 1" quedaba muy chico al lado del reloj).
    final misPuntosTexto = misPuntos == null
        ? null
        : Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                meta == null ? 'Tú: $misPuntos pts' : 'Tú: $misPuntos de $meta',
                key: const ValueKey('mis-puntos'),
                style: textos.titleSmall?.copyWith(
                  color: Paleta.tinta,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(flex: 3, child: _rondaYTiempo(textos, segundos, apurado)),
        if (misPuntosTexto != null) ...[const SizedBox(width: 14), misPuntosTexto],
      ],
    );
  }

  Widget _rondaYTiempo(TextTheme textos, int? segundos, bool apurado) {
    return Row(
      key: const ValueKey('ronda-y-tiempo'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // En un celular angosto, el número de ronda se achica antes que desbordarse.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Ronda $ronda',
              key: const ValueKey('numero-de-ronda'),
              style: textos.titleLarge,
            ),
          ),
        ),
        if (segundos != null) ...[
          const SizedBox(width: 12),
          // En los últimos 10 s, la ficha tiembla un instante con cada segundo.
          Sacudida(
            disparador: segundos,
            activa: apurado,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: apurado ? Paleta.peligro : Paleta.cartonClaro,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Paleta.tinta, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: apurado ? Paleta.carton : Paleta.tinta,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$segundos s',
                    key: const ValueKey('tiempo-de-la-ronda'),
                    style: textos.titleSmall?.copyWith(
                      color: apurado ? Paleta.carton : Paleta.tinta,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
