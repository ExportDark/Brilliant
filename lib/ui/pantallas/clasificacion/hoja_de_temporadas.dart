import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../clasificacion/cliente_clasificacion.dart';
import '../../../clasificacion/modelos.dart';
import '../../tema.dart';
import '../../widgets/recuadro_de_aviso.dart';
import 'textos_clasificacion.dart';

/// Lo que se eligió en la hoja de temporadas: la actual (`numero` nulo) o una que ya terminó.
class TemporadaElegida {
  final int? numero;

  const TemporadaElegida.actual() : numero = null;
  const TemporadaElegida(int this.numero);
}

/// Abre la lista de temporadas (la actual y las que ya terminaron) y devuelve la que se eligió, o `null`
/// si se cerró sin elegir. [actual] es el número de la temporada en curso y [viendo] la que se está viendo.
Future<TemporadaElegida?> mostrarTemporadas(BuildContext context, {required int? actual, required int? viendo}) {
  return showModalBottomSheet<TemporadaElegida>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => HojaDeTemporadas(actual: actual, viendo: viendo),
  );
}

class HojaDeTemporadas extends StatefulWidget {
  final int? actual;
  final int? viendo;

  const HojaDeTemporadas({super.key, required this.actual, required this.viendo});

  @override
  State<HojaDeTemporadas> createState() => _HojaDeTemporadasState();
}

class _HojaDeTemporadasState extends State<HojaDeTemporadas> {
  ListaDeTemporadas? _lista;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final lista = await context.read<ClienteClasificacion>().temporadas();
      if (!mounted) return;
      setState(() => _lista = lista);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lista = _lista;
    final alto = MediaQuery.sizeOf(context).height * 0.7;

    return SafeArea(
      child: ConstrainedBox(
        key: const ValueKey('hoja-de-temporadas'),
        constraints: BoxConstraints(maxHeight: alto),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Temporadas', style: textos.titleLarge),
              const SizedBox(height: 8),
              if (_error != null) ...[
                RecuadroDeAviso(_error!, key: const ValueKey('error-de-temporadas'), icono: Icons.error_outline_rounded),
                TextButton(onPressed: _cargar, child: const Text('Intentar de nuevo')),
              ] else if (lista == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Icon(Icons.hourglass_top_rounded, key: ValueKey('cargando-temporadas'), size: 32, color: Paleta.tintaSuave),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      _Fila(
                        clave: 'temporada-actual',
                        titulo: widget.actual == null ? 'La actual' : 'Temporada ${widget.actual} · la actual',
                        detalle: lista.actual?.termina == null ? 'Sin fecha de fin' : textoDeTemporada(lista.actual!, DateTime.now()).split(' · ').last,
                        elegida: widget.viendo == null,
                        alTocar: () => Navigator.of(context).pop(const TemporadaElegida.actual()),
                      ),
                      for (final t in lista.temporadas)
                        _Fila(
                          clave: 'temporada-${t.numero}',
                          titulo: 'Temporada ${t.numero}',
                          detalle: t.clasificados == 1 ? 'Terminó · 1 clasificado' : 'Terminó · ${t.clasificados} clasificados',
                          elegida: widget.viendo == t.numero,
                          alTocar: () => Navigator.of(context).pop(TemporadaElegida(t.numero)),
                        ),
                      if (lista.temporadas.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Todavía no terminó ninguna temporada.',
                            key: const ValueKey('sin-temporadas'),
                            style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                          ),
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

class _Fila extends StatelessWidget {
  final String clave;
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback alTocar;

  const _Fila({required this.clave, required this.titulo, required this.detalle, required this.elegida, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Material(
      color: elegida ? Paleta.ficha.withValues(alpha: 0.25) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey(clave),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: textos.titleMedium),
                    Text(detalle, style: textos.bodySmall?.copyWith(color: Paleta.tintaSuave)),
                  ],
                ),
              ),
              if (elegida) const Icon(Icons.check_rounded, color: Paleta.tinta),
            ],
          ),
        ),
      ),
    );
  }
}
