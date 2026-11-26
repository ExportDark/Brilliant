import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../multijugador/cola_cubit.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/piezas.dart';
import '../clasificacion/pantalla_clasificacion.dart';
import '../clasificacion/pantalla_ligas.dart';
import '../clasificacion/pantalla_perfil_de_jugador.dart';
import '../clasificacion/textos_clasificacion.dart';
import '../pantalla_inicio_sin_conexion.dart' show OpcionDeJuego;
import 'buscador_de_partida.dart';
import 'marcador.dart';
import 'sala_con_codigo.dart';

/// El inicio en línea, sin sala: tu rango, "Buscar partida", las salas con amigos, tu última
/// partida y el podio del servidor.
///
/// Lo de la clasificación se pide al entrar (y al volver de una sala, que empieza de nuevo);
/// cada tarjeta falla por su cuenta: si una no carga, dice "Intentar de nuevo" y lo demás
/// sigue funcionando.
class VistaInicioEnLinea extends StatefulWidget {
  const VistaInicioEnLinea({super.key});

  @override
  State<VistaInicioEnLinea> createState() => _VistaInicioEnLineaState();
}

class _VistaInicioEnLineaState extends State<VistaInicioEnLinea> {
  late String _usuario;
  late Future<PerfilDeJugador> _perfil;
  late Future<TablaDeClasificacion> _tabla;

  @override
  void initState() {
    super.initState();
    _usuario = context.read<SesionBloc>().state.usuario ?? '';
    _pedirPerfil();
    _pedirTabla();
  }

  void _pedirPerfil() {
    _perfil = context.read<ClienteClasificacion>().perfil(_usuario);
  }

  void _pedirTabla() {
    _tabla = context.read<ClienteClasificacion>().tabla();
  }

  @override
  Widget build(BuildContext context) {
    // Solo cuando entra o sale de la cola: no con cada segundo de la espera.
    final buscando = context.select((ColaCubit cola) => cola.state.enLaCola);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TuRango(
          perfil: _perfil,
          usuario: _usuario,
          alReintentar: () => setState(_pedirPerfil),
        ),
        const SizedBox(height: 18),
        // No se busca partida mientras se crea una sala o se entra a una.
        BlocSelector<SalaBloc, SalaState, bool>(
          selector: (sala) => !sala.ocupado,
          builder: (context, libre) => BuscadorDePartida(libre: libre),
        ),
        const SizedBox(height: 26),
        Text(
          'Con amigos',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          'Las salas con código no cuentan para tu rango.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Paleta.tintaSuave),
        ),
        const SizedBox(height: 12),
        SalaConCodigo(libre: !buscando),
        const SizedBox(height: 22),
        _UltimaPartida(perfil: _perfil),
        _Podio(tabla: _tabla, alReintentar: () => setState(_pedirTabla)),
        const SizedBox(height: 6),
        OpcionDeJuego(
          key: const ValueKey('opcion-clasificacion'),
          icono: Icons.leaderboard_rounded,
          titulo: 'Clasificación',
          detalle: 'Los rangos de todos los jugadores del servidor.',
          alTocar: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PantallaClasificacion()),
          ),
        ),
        const SizedBox(height: 10),
        OpcionDeJuego(
          key: const ValueKey('opcion-ligas'),
          icono: Icons.military_tech_rounded,
          titulo: 'Ligas',
          detalle: 'Cuántos hay en cada liga, de Bronce a Retador.',
          alTocar: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const PantallaLigas())),
        ),
      ],
    );
  }
}

/// Tu rango arriba: el emblema, la liga, la barra de LP (o cuántas de clasificación llevas) y
/// la temporada. Al tocarlo, tu perfil.
class _TuRango extends StatelessWidget {
  final Future<PerfilDeJugador> perfil;
  final String usuario;
  final VoidCallback alReintentar;

  const _TuRango({
    required this.perfil,
    required this.usuario,
    required this.alReintentar,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PerfilDeJugador>(
      future: perfil,
      builder: (context, foto) {
        if (foto.hasError) {
          return _Fallo(
            clave: 'tu-rango-fallo',
            mensaje: 'No se pudo cargar tu rango.',
            alReintentar: alReintentar,
          );
        }
        final datos = foto.data;
        if (datos == null) {
          return const _Cargando(
            clave: 'tu-rango-cargando',
            mensaje: 'Cargando tu rango…',
          );
        }
        return _TarjetaDeRango(perfil: datos);
      },
    );
  }
}

class _TarjetaDeRango extends StatelessWidget {
  final PerfilDeJugador perfil;

  const _TarjetaDeRango({required this.perfil});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final rango = perfil.rango;
    final temporada = perfil.temporada;
    final pasada = perfil.temporadasPasadas.firstOrNull;
    // Recién empezó la temporada: dice dónde quedaste en la anterior.
    final recienEmpezada =
        temporada != null &&
        !rango.clasificado &&
        perfil.estadisticas.partidas == 0 &&
        pasada != null &&
        pasada.temporada == temporada.numero - 1 &&
        pasada.rango.clasificado;

    return Material(
      color: Paleta.cartonClaro,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('tu-rango-inicio'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PantallaPerfilDeJugador(usuario: perfil.usuario),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  EmblemaDeRango(rango: rango, tamano: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // "En clasificación" es largo: se achica en vez de partirse a mitad de palabra.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            rango.nombre,
                            key: const ValueKey('nombre-de-mi-rango'),
                            style: textos.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (rango.clasificado)
                          _LpYBarra(rango: rango)
                        else
                          _MarcasDeClasificacion(rango: rango),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Paleta.tintaSuave,
                  ),
                ],
              ),
              if (temporada != null) ...[
                const SizedBox(height: 8),
                Text(
                  recienEmpezada
                      ? 'Temporada ${temporada.numero}: juega tus 5 de clasificación. '
                            'En la ${pasada.temporada} quedaste ${pasada.rango.nombre}.'
                      : 'Temporada ${temporada.numero}',
                  key: const ValueKey('temporada-del-inicio'),
                  style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LpYBarra extends StatelessWidget {
  final RangoDeJugador rango;

  const _LpYBarra({required this.rango});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lp = rango.lp ?? 0;
    // En Maestro y Retador los LP no tienen tope: no hay barra que llenar.
    if (rango.division == null) {
      return Text(
        '$lp LP',
        style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: const ValueKey('barra-de-lp-inicio'),
          height: 10,
          decoration: BoxDecoration(
            color: Paleta.baseTablero,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Paleta.tinta, width: 1.5),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: (lp / 100).clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Paleta.tinta,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '$lp / 100 LP',
          style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
        ),
      ],
    );
  }
}

/// Cinco marcas, una por cada partida de clasificación: llenas las que ya jugó.
class _MarcasDeClasificacion extends StatelessWidget {
  final RangoDeJugador rango;

  const _MarcasDeClasificacion({required this.rango});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          key: const ValueKey('marcas-de-clasificacion'),
          children: [
            for (var i = 0; i < rango.deClasificacion; i++)
              Container(
                margin: const EdgeInsets.only(right: 6),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < rango.jugadasDeClasificacion
                      ? Paleta.ficha
                      : Paleta.cartonClaro,
                  border: Border.all(color: Paleta.tinta, width: 2),
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '${rango.jugadasDeClasificacion} de ${rango.deClasificacion} partidas',
          style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
        ),
      ],
    );
  }
}

/// Tu última partida en línea y, si ganaste las últimas, la racha.
class _UltimaPartida extends StatelessWidget {
  final Future<PerfilDeJugador> perfil;

  const _UltimaPartida({required this.perfil});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PerfilDeJugador>(
      future: perfil,
      builder: (context, foto) {
        final recientes = foto.data?.partidasRecientes;
        if (recientes == null || recientes.isEmpty) {
          return const SizedBox.shrink();
        }
        final ultima = recientes.first;
        final racha = victoriasSeguidas(recientes);
        final textos = Theme.of(context).textTheme;
        final cambio = ultima.cambio;
        final color = ultima.anulada && ultima.estado == 'activo'
            ? Paleta.tintaSuave
            : cambio == null || cambio == 0
            ? Paleta.tintaSuave
            : cambio > 0
            ? Paleta.disponible
            : Paleta.peligro;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TarjetaDeSeccion(
            key: const ValueKey('ultima-partida'),
            titulo: 'Tu última partida',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${puestoDe(ultima.puesto, ultima.jugadores)} · Nivel ${ultima.nivel}',
                  style: textos.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${ultima.anulada && ultima.estado == 'activo' ? 'Anulada' : cambioDeLp(ultima)} · ${haceCuanto(ultima.terminada, DateTime.now())}',
                  key: const ValueKey('ultima-partida-detalle'),
                  style: textos.bodyMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (racha >= 2) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Llevas $racha victorias seguidas',
                    key: const ValueKey('racha'),
                    style: textos.bodyMedium?.copyWith(
                      color: Paleta.tintaSuave,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Los tres primeros del servidor, y el enlace a la clasificación entera.
class _Podio extends StatelessWidget {
  final Future<TablaDeClasificacion> tabla;
  final VoidCallback alReintentar;

  const _Podio({required this.tabla, required this.alReintentar});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TablaDeClasificacion>(
      future: tabla,
      builder: (context, foto) {
        if (foto.hasError) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _Fallo(
              clave: 'podio-fallo',
              mensaje: 'No se pudo cargar el podio.',
              alReintentar: alReintentar,
            ),
          );
        }
        final datos = foto.data;
        if (datos == null) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: _Cargando(
              clave: 'podio-cargando',
              mensaje: 'Cargando el podio…',
            ),
          );
        }
        final textos = Theme.of(context).textTheme;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TarjetaDeSeccion(
            key: const ValueKey('podio'),
            titulo: 'Los mejores del servidor',
            child: datos.jugadores.isEmpty
                ? Text(
                    'Todavía nadie terminó sus 5 partidas de clasificación.',
                    style: textos.bodyMedium?.copyWith(
                      color: Paleta.tintaSuave,
                    ),
                  )
                : Column(
                    children: [
                      for (final fila in datos.jugadores.take(3))
                        _FilaDelPodio(fila: fila),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _FilaDelPodio extends StatelessWidget {
  final FilaDeClasificacion fila;

  const _FilaDelPodio({required this.fila});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return InkWell(
      key: ValueKey('podio-${fila.usuario}'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '${fila.puesto}',
                textAlign: TextAlign.center,
                style: textos.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            EmblemaDeRango(rango: fila.rango, tamano: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fila.usuario,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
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
    );
  }
}

class _Cargando extends StatelessWidget {
  final String clave;
  final String mensaje;

  const _Cargando({required this.clave, required this.mensaje});

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey(clave),
    padding: const EdgeInsets.all(16),
    decoration: decoracionDePieza(color: Paleta.cartonClaro, radio: 16),
    child: Row(
      children: [
        // Quieto a propósito (ver `BuscadorDePartida`): sin animaciones sin fin.
        const Icon(
          Icons.hourglass_top_rounded,
          size: 20,
          color: Paleta.tintaSuave,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(mensaje)),
      ],
    ),
  );
}

class _Fallo extends StatelessWidget {
  final String clave;
  final String mensaje;
  final VoidCallback alReintentar;

  const _Fallo({
    required this.clave,
    required this.mensaje,
    required this.alReintentar,
  });

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey(clave),
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
    decoration: decoracionDePieza(color: Paleta.cartonClaro, radio: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(mensaje),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: alReintentar,
            child: const Text('Intentar de nuevo'),
          ),
        ),
      ],
    ),
  );
}
