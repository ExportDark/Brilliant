import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../amigos/cliente_amigos.dart';
import '../../../amigos/modelos.dart';
import '../../tema.dart';
import '../../widgets/emblema_de_rango.dart';
import 'textos_de_amigos.dart';

/// Abre "Invitar amigos" en una hoja que sube desde abajo: tus amigos, con quién está en línea, y
/// "Invitar" para mandarle la sala [codigo].
Future<void> mostrarHojaDeInvitar(BuildContext context, String codigo) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Paleta.carton,
    builder: (_) => HojaDeInvitar(codigo: codigo),
  );
}

class HojaDeInvitar extends StatefulWidget {
  final String codigo;

  const HojaDeInvitar({super.key, required this.codigo});

  @override
  State<HojaDeInvitar> createState() => _HojaDeInvitarState();
}

class _HojaDeInvitarState extends State<HojaDeInvitar> {
  ListaDeAmigos? _lista;
  String? _error;

  /// A quiénes ya se invitó (en esta hoja).
  final _invitados = <String>{};
  final _ocupados = <String>{};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final lista = await context.read<ClienteAmigos>().lista();
      if (!mounted) return;
      setState(() => _lista = lista);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelErrorDeAmigos(error));
    }
  }

  Future<void> _invitar(String usuario) async {
    setState(() {
      _ocupados.add(usuario);
      _error = null;
    });
    try {
      await context.read<ClienteAmigos>().invitar(usuario, widget.codigo);
      if (!mounted) return;
      setState(() => _invitados.add(usuario));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = textoDelErrorDeAmigos(error));
    } finally {
      if (mounted) setState(() => _ocupados.remove(usuario));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final alto = MediaQuery.sizeOf(context).height;
    final lista = _lista;

    return ConstrainedBox(
      key: const ValueKey('hoja-de-invitar'),
      constraints: BoxConstraints(maxHeight: alto * 0.8),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Invitar amigos',
                style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Les llega un aviso con "Unirme". Solo se puede invitar a quien está en línea.',
                style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Text(
                  _error!,
                  key: const ValueKey('error-de-invitar'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.peligro),
                ),
                const SizedBox(height: 8),
              ],
              if (lista == null && _error == null)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Cargando tus amigos…'),
                  ),
                )
              else if (lista == null)
                TextButton(
                  onPressed: _cargar,
                  child: const Text('Intentar de nuevo'),
                )
              else if (lista.amigos.isEmpty)
                Text(
                  'Todavía no tienes amigos. Agrégalos en la pestaña Amigos.',
                  key: const ValueKey('invitar-sin-amigos'),
                  style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                )
              else
                for (final amigo in lista.amigos)
                  _FilaParaInvitar(
                    amigo: amigo,
                    invitado: _invitados.contains(amigo.usuario),
                    ocupado: _ocupados.contains(amigo.usuario),
                    alInvitar: () => _invitar(amigo.usuario),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaParaInvitar extends StatelessWidget {
  final AmigoEnLista amigo;
  final bool invitado;
  final bool ocupado;
  final VoidCallback alInvitar;

  const _FilaParaInvitar({
    required this.amigo,
    required this.invitado,
    required this.ocupado,
    required this.alInvitar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final puede = amigo.estado.seLePuedeInvitar && !invitado && !ocupado;

    return Padding(
      key: ValueKey('invitar-${amigo.usuario}'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          EmblemaDeRango(rango: amigo.rango, tamano: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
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
                Text(
                  amigo.estado.texto,
                  style: textos.bodySmall?.copyWith(
                    color: colorDelEstado(amigo.estado),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: ValueKey('boton-invitar-${amigo.usuario}'),
            onPressed: puede ? alInvitar : null,
            child: Text(invitado ? 'Invitado' : 'Invitar'),
          ),
        ],
      ),
    );
  }
}
