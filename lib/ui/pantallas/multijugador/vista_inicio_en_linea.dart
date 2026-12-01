import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../../cuenta/sesion_bloc.dart';
import '../../../multijugador/sala_bloc.dart';
import '../../../multijugador/sala_state.dart';
import '../../animacion/entradas.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import '../../widgets/hoja_de_pantalla.dart';
import '../clasificacion/pantalla_perfil_de_jugador.dart';
import '../clasificacion/textos_clasificacion.dart';
import '../inicio/barra_del_inicio.dart';
import '../inicio/pestanas.dart';
import 'buscador_de_partida.dart';
import 'salida_del_multijugador.dart';

/// El inicio en línea, sin sala: tu rango, "Buscar partida", tu última partida y el podio del
/// servidor, en **una sola hoja que no se desplaza**. El podio se queda con el alto que sobra: muestra
/// los tres primeros si caben, y si no, los que quepan.
///
/// Lo de la clasificación se pide al entrar (y al volver de una sala, que empieza de nuevo);
/// cada sección falla por su cuenta: si una no carga, dice "Intentar de nuevo" y lo demás
/// sigue funcionando.
class VistaInicioEnLinea extends StatefulWidget {
  /// Lo que va fijo al pie de la hoja (el enlace a jugar sin conexión, si hace falta).
  final Widget? pie;

  const VistaInicioEnLinea({super.key, this.pie});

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
    return HojaDePantalla(
      sobresaleLaBarra: BarraDelInicio.sobresale,
      pie: widget.pie,
      cuerpo: [
        // Cada sección entra una tras otra, con el rebote de goma.
        EntradaEscalonada(
          child: _TuRango(
            perfil: _perfil,
            usuario: _usuario,
            alReintentar: () => setState(_pedirPerfil),
          ),
        ),
        const LineaDeTinta(),
        // No se busca partida mientras se crea una sala o se entra a una.
        EntradaEscalonada(
          orden: 1,
          child: BlocSelector<SalaBloc, SalaState, bool>(
            selector: (sala) => !sala.ocupado,
            builder: (context, libre) => BuscadorDePartida(libre: libre),
          ),
        ),
        EntradaEscalonada(orden: 2, child: _UltimaPartida(perfil: _perfil)),
        const LineaDeTinta(),
        ParteFlexible(
          minimo: _Podio.minimo,
          child: EntradaEscalonada(
            orden: 3,
            child: _Podio(tabla: _tabla, alReintentar: () => setState(_pedirTabla)),
          ),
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
        return _FilaDeRango(perfil: datos);
      },
    );
  }
}

class _FilaDeRango extends StatelessWidget {
  final PerfilDeJugador perfil;

  const _FilaDeRango({required this.perfil});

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

    return InkWell(
      key: const ValueKey('tu-rango-inicio'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PantallaPerfilDeJugador(usuario: perfil.usuario),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Entra con su "¡ding!" y de vez en cuando brilla.
              EmblemaConDing(
                rango: rango,
                tamano: 56,
                brilloCada: const Duration(seconds: 20),
                marco: perfil.marco,
              ),
              const SizedBox(width: 12),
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
                        style: textos.titleLarge,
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
              const Icon(Icons.chevron_right_rounded, color: Paleta.tintaSuave),
            ],
          ),
          if (temporada != null) ...[
            const SizedBox(height: 6),
            Text(
              recienEmpezada
                  ? 'Temporada ${temporada.numero}: juega tus 5 de clasificación. '
                        'En la ${pasada.temporada} quedaste ${pasada.rango.nombre}.'
                  : textoDeTemporada(temporada, DateTime.now()),
              key: const ValueKey('temporada-del-inicio'),
              style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
            ),
          ],
        ],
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
      return NumeroQueCuenta(
        valor: lp,
        construir: (context, n) => Text(
          '$n LP',
          style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
        ),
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
          // La barra se llena desde 0 y los LP cuentan a la vez.
          child: FraccionQueSeLlena(
            fraccion: (lp / 100).clamp(0.0, 1.0),
            construir: (context, f) => FractionallySizedBox(
              widthFactor: f,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Paleta.tinta,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        NumeroQueCuenta(
          valor: lp,
          construir: (context, n) => Text(
            '$n / 100 LP',
            style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave),
          ),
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
            // Las marcas aparecen una a una.
            for (var i = 0; i < rango.deClasificacion; i++)
              EntradaEscalonada(
                orden: i + 2,
                desliz: 6,
                child: Container(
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

/// Tu última partida en línea en una fila y, si ganaste las últimas, la racha. Si no hay ninguna, no
/// ocupa nada (ni su línea de arriba).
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

        return Column(
          key: const ValueKey('ultima-partida'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LineaDeTinta(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${puestoDe(ultima.puesto, ultima.jugadores)} · Nivel ${ultima.nivel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textos.titleMedium,
                      ),
                      Text(
                        '${ultima.anulada && ultima.estado == 'activo' ? 'Anulada' : cambioDeLp(ultima)} · ${haceCuanto(ultima.terminada, DateTime.now())}',
                        key: const ValueKey('ultima-partida-detalle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textos.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (racha >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Llevas $racha victorias seguidas',
                  key: const ValueKey('racha'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Los primeros del servidor (hasta cinco, los que quepan) y el enlace a la clasificación entera.
/// Ocupa el alto que sobra en la hoja.
class _Podio extends StatelessWidget {
  final Future<TablaDeClasificacion> tabla;
  final VoidCallback alReintentar;

  const _Podio({required this.tabla, required this.alReintentar});

  static const _altoDeFila = 46.0;
  static const _altoDeLaCabecera = 40.0;

  /// Lo menos que necesita: la cabecera y una fila (el aviso de que no cargó también cabe).
  static const minimo = _altoDeLaCabecera + _altoDeFila;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TablaDeClasificacion>(
      future: tabla,
      builder: (context, foto) {
        if (foto.hasError) {
          return _Fallo(
            clave: 'podio-fallo',
            mensaje: 'No se pudo cargar el podio.',
            alReintentar: alReintentar,
          );
        }
        final datos = foto.data;
        if (datos == null) {
          return const _Cargando(
            clave: 'podio-cargando',
            mensaje: 'Cargando el podio…',
          );
        }
        final textos = Theme.of(context).textTheme;
        return LayoutBuilder(
          key: const ValueKey('podio'),
          builder: (context, restricciones) {
            final caben = ((restricciones.maxHeight - _altoDeLaCabecera) / _altoDeFila).floor();
            final filas = datos.jugadores.take(5.clamp(0, caben < 0 ? 0 : caben)).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _altoDeLaCabecera,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Los mejores',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.titleMedium,
                        ),
                      ),
                      if (datos.jugadores.isNotEmpty)
                        TextButton(
                          key: const ValueKey('ver-clasificacion'),
                          onPressed: () => SalidaDelMultijugador.de(context)
                              ?.pestana
                              ?.value = PestanaDelInicio.clasificacion,
                          child: const Text('Ver todos'),
                        ),
                    ],
                  ),
                ),
                if (datos.jugadores.isEmpty)
                  Text(
                    'Aún nadie se clasificó.',
                    style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                  )
                else
                  for (final fila in filas) _FilaDelPodio(fila: fila),
              ],
            );
          },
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
    return SizedBox(
      height: _Podio._altoDeFila,
      child: InkWell(
        key: ValueKey('podio-${fila.usuario}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PantallaPerfilDeJugador(usuario: fila.usuario),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '${fila.puesto}',
                textAlign: TextAlign.center,
                style: textos.titleMedium,
              ),
            ),
            const SizedBox(width: 8),
            EmblemaDeRango(rango: fila.rango, tamano: 32, marco: fila.marco),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fila.usuario,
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
    );
  }
}

/// Mientras algo carga: un reloj de arena y el aviso, sin marco (la hoja ya es el marco).
class _Cargando extends StatelessWidget {
  final String clave;
  final String mensaje;

  const _Cargando({required this.clave, required this.mensaje});

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey(clave),
    padding: const EdgeInsets.symmetric(vertical: 8),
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

/// Cuando algo no cargó: el aviso y "Intentar de nuevo", sin marco y bien compacto (cabe en lo
/// poco que le toca).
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
  Widget build(BuildContext context) => Column(
    key: ValueKey(clave),
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(mensaje),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: alReintentar,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Intentar de nuevo'),
        ),
      ),
    ],
  );
}
