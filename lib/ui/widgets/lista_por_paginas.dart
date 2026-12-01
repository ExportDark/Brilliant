import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../animacion/cartoon.dart';
import '../tema.dart';
import 'hoja_de_pantalla.dart';

/// Pide a una [ListaPorPaginas] que vaya a la página donde está una fila ("ir a mi página").
class ControladorDePaginas extends ChangeNotifier {
  int? _pedido;

  /// Va a la página que tiene la fila [indice] (desde 0).
  void irAlIndice(int indice) {
    _pedido = indice;
    notifyListeners();
  }
}

/// Una lista **por páginas que caben**: muestra tantas filas como entren en el alto que le toca
/// (todas del mismo alto), con "◀ 2 de 5 ▶" abajo para cambiar de página, y no se desplaza. Si todo
/// entra en una página, no hay flechas. Para ponerla donde sobra el alto, va en una
/// [ParteFlexible] de una [HojaDePantalla].
///
/// Las filas pueden no estar todas cargadas (una tabla del servidor): [elemento] devuelve `null`
/// para las que faltan (se ve una fila vacía del mismo alto) y [necesita] pide el rango de la
/// página que se está viendo. Si no se pudieron traer, con [alReintentar] la primera que falta dice
/// "No se pudo cargar" con un botón para intentar de nuevo. [fijaAbajo] es una fila que queda fija
/// al pie (la tuya), separada por una línea de tinta.
///
/// Claves, con [clave]: `'$clave-anterior'`, `'$clave-siguiente'`, `'$clave-pagina'` (el texto
/// "2 de 5") y `'$clave-reintentar'`.
class ListaPorPaginas<T> extends StatefulWidget {
  final int total;
  final T? Function(int indice) elemento;
  final Widget Function(BuildContext context, T elemento, int indice) fila;

  /// Pide las filas de [desde] a [hasta] (sin incluir [hasta]) que se van a ver y no están.
  final void Function(int desde, int hasta)? necesita;

  /// El alto de cada fila, con el texto en su tamaño normal (crece con el texto grande).
  final double altoDeFila;
  final Widget? fijaAbajo;
  final String clave;

  /// Lo que se ve si no hay ninguna fila.
  final Widget? vacia;

  /// Un botón al lado de las flechas (por ejemplo, "ir a mi página").
  final Widget? accionDelPaginador;
  final ControladorDePaginas? controlador;

  /// Si las filas que faltan no se pudieron traer: vuelve a intentarlo (`null` si no hubo error).
  final VoidCallback? alReintentar;

  const ListaPorPaginas({
    super.key,
    required this.total,
    required this.elemento,
    required this.fila,
    required this.clave,
    this.necesita,
    this.altoDeFila = 52,
    this.fijaAbajo,
    this.vacia,
    this.accionDelPaginador,
    this.controlador,
    this.alReintentar,
  });

  /// Lo que ocupan las flechas de abajo.
  static const altoDelPaginador = 44.0;

  @override
  State<ListaPorPaginas<T>> createState() => _ListaPorPaginasState<T>();
}

class _ListaPorPaginasState<T> extends State<ListaPorPaginas<T>> with SingleTickerProviderStateMixin {
  /// La primera fila que se ve. Si cambia el alto (el teclado), se conserva y la página se recalcula.
  var _primero = 0;
  var _porPagina = 1;
  var _paginas = 1;
  var _direccion = 1.0;

  late final _controladorDeTurno = AnimationController(vsync: this, duration: Cartoon.encender, value: 1);
  late final _curva = CurvedAnimation(parent: _controladorDeTurno, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    widget.controlador?.addListener(_alPedirUnaPagina);
  }

  @override
  void didUpdateWidget(ListaPorPaginas<T> antes) {
    super.didUpdateWidget(antes);
    if (antes.controlador != widget.controlador) {
      antes.controlador?.removeListener(_alPedirUnaPagina);
      widget.controlador?.addListener(_alPedirUnaPagina);
    }
  }

  @override
  void dispose() {
    widget.controlador?.removeListener(_alPedirUnaPagina);
    _controladorDeTurno.dispose();
    super.dispose();
  }

  void _alPedirUnaPagina() {
    final indice = widget.controlador?._pedido;
    if (indice == null) return;
    _irA((indice ~/ _porPagina) * _porPagina);
  }

  void _irA(int primero) {
    final maximo = math.max(0, widget.total - 1);
    final nuevo = primero.clamp(0, maximo);
    if (nuevo == _primero) return;
    setState(() {
      _direccion = nuevo > _primero ? 1 : -1;
      _primero = nuevo;
    });
    if (!Cartoon.quieto(context)) _controladorDeTurno.forward(from: 0);
  }

  /// Pasa [paginas] páginas (para atrás si es negativo). Más allá de la primera o la última no hace nada:
  /// ni siquiera la animación de cambiar de página.
  void _pasar(int paginas) {
    final destino = (_primero ~/ _porPagina) + paginas;
    if (destino < 0 || destino >= _paginas) return;
    _irA(destino * _porPagina);
  }

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final alto = widget.altoDeFila * escala;
    final altoDelPie = widget.fijaAbajo == null ? 0.0 : alto + LineaDeTinta.alto;
    return LayoutBuilder(
      builder: (context, restricciones) {
        final disponible = restricciones.hasBoundedHeight ? restricciones.maxHeight : double.infinity;
        final total = widget.total;
        final sinPaginador = ((disponible - altoDelPie) / alto).floor();
        final conPaginador = ((disponible - altoDelPie - ListaPorPaginas.altoDelPaginador) / alto).floor();
        final cabeTodo = total <= sinPaginador;
        _porPagina = math.max(1, cabeTodo ? math.max(total, 1) : conPaginador);
        final paginas = cabeTodo ? 1 : (total / _porPagina).ceil();
        _paginas = paginas;
        // La página que se ve: la que tiene la primera fila de antes (el alto pudo cambiar).
        final pagina = math.min(_primero ~/ _porPagina, paginas - 1);
        final desde = pagina * _porPagina;
        final hasta = math.min(total, desde + _porPagina);
        _primero = desde;
        _pedirLoQueFalta(desde, hasta);

        // Si sobra un poco de alto, las filas lo reparten (hasta un 30 % más altas): así la lista llena
        // su lugar en vez de dejar un hueco.
        var altoDeCadaFila = alto;
        if (disponible.isFinite && hasta > desde) {
          final sobra = disponible - altoDelPie - (paginas > 1 ? ListaPorPaginas.altoDelPaginador : 0);
          altoDeCadaFila = (sobra / _porPagina).clamp(alto, alto * 1.3);
          if (hasta - desde < _porPagina) altoDeCadaFila = alto;
        }
        // Si no se pudieron traer, la primera fila que falta lo dice (las demás quedan con "…").
        int? conElAviso;
        if (widget.alReintentar != null) {
          for (var i = desde; i < hasta && conElAviso == null; i++) {
            if (widget.elemento(i) == null) conElAviso = i;
          }
        }
        final filas = <Widget>[
          for (var i = desde; i < hasta; i++)
            SizedBox(
              height: altoDeCadaFila,
              child: i == conElAviso ? _noSePudoCargar(context) : _construirFila(context, i),
            ),
        ];
        final Widget cuerpo = total == 0
            ? (widget.vacia ?? const SizedBox.shrink())
            : GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: paginas > 1
                    ? (detalles) {
                        final velocidad = detalles.primaryVelocity ?? 0;
                        if (velocidad < -300) _pasar(1);
                        if (velocidad > 300) _pasar(-1);
                      }
                    : null,
                child: AnimatedBuilder(
                  animation: _curva,
                  builder: (context, hijo) => Opacity(
                    opacity: _curva.value,
                    child: Transform.translate(offset: Offset(_direccion * 24 * (1 - _curva.value), 0), child: hijo),
                  ),
                  child: Column(key: ValueKey('${widget.clave}-lista'), mainAxisSize: MainAxisSize.min, children: filas),
                ),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cuerpo,
            if (paginas > 1) _Paginador(
              clave: widget.clave,
              pagina: pagina,
              paginas: paginas,
              alAnterior: pagina > 0 ? () => _pasar(-1) : null,
              alSiguiente: pagina < paginas - 1 ? () => _pasar(1) : null,
              accion: widget.accionDelPaginador,
            ),
            const Spacer(),
            if (widget.fijaAbajo != null) ...[
              const LineaDeTinta(),
              SizedBox(height: alto, child: widget.fijaAbajo),
            ],
          ],
        );
      },
    );
  }

  Widget _construirFila(BuildContext context, int indice) {
    final elemento = widget.elemento(indice);
    if (elemento == null) {
      return Center(
        child: Text('…', style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: Paleta.tintaSuave)),
      );
    }
    return widget.fila(context, elemento, indice);
  }

  /// La fila que dice que la página no llegó, con "Intentar de nuevo".
  Widget _noSePudoCargar(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Row(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 20, color: Paleta.tintaSuave),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'No se pudo cargar.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textos.bodyMedium!.copyWith(color: Paleta.tintaSuave),
          ),
        ),
        // Con el texto grande o un celular angosto, el botón se achica en vez de desbordar la fila.
        Flexible(
          child: TextButton(
            key: ValueKey('${widget.clave}-reintentar'),
            onPressed: widget.alReintentar,
            child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Intentar de nuevo')),
          ),
        ),
      ],
    );
  }

  /// Pide las filas de la página que faltan. Se puede pedir en cada armado: quien las trae
  /// (`TablaPorTrozos`) no vuelve a pedir lo que ya tiene, lo que está en camino ni lo que falló (hasta
  /// que se reintente).
  void _pedirLoQueFalta(int desde, int hasta) {
    final pide = widget.necesita;
    if (pide == null) return;
    var falta = false;
    for (var i = desde; i < hasta; i++) {
      if (widget.elemento(i) == null) {
        falta = true;
        break;
      }
    }
    if (!falta) return;
    // Después de construir: pedir puede cambiar el estado de quien la usa.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) pide(desde, hasta);
    });
  }
}

class _Paginador extends StatelessWidget {
  final String clave;
  final int pagina;
  final int paginas;
  final VoidCallback? alAnterior;
  final VoidCallback? alSiguiente;
  final Widget? accion;

  const _Paginador({
    required this.clave,
    required this.pagina,
    required this.paginas,
    required this.alAnterior,
    required this.alSiguiente,
    required this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return SizedBox(
      height: ListaPorPaginas.altoDelPaginador,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            key: ValueKey('$clave-anterior'),
            tooltip: 'Página anterior',
            onPressed: alAnterior,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            '${pagina + 1} de $paginas',
            key: ValueKey('$clave-pagina'),
            style: textos.bodyMedium!.copyWith(fontWeight: FontWeight.w800),
          ),
          IconButton(
            key: ValueKey('$clave-siguiente'),
            tooltip: 'Página siguiente',
            onPressed: alSiguiente,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          if (accion != null) ...[const SizedBox(width: 4), accion!],
        ],
      ),
    );
  }
}
