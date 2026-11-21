import 'package:flutter/material.dart';

import '../../multijugador/lan/anfitrion_lan.dart';
import '../tema.dart';
import '../widgets/piezas.dart';
import 'pantalla_contra_bots.dart';
import 'pantalla_en_esta_wifi.dart';
import 'pantalla_tu_nombre.dart';

/// El inicio sin conexión: jugar contra bots, o con otros celulares de la misma WiFi (en
/// la web no: el navegador no deja atender una sala). Arriba, "Tu nombre".
class PantallaInicioSinConexion extends StatelessWidget {
  const PantallaInicioSinConexion({super.key});

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Brilliant'),
        actions: [
          IconButton(
            key: const ValueKey('boton-mi-cuenta'),
            tooltip: 'Tu nombre',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PantallaTuNombre()),
            ),
          ),
        ],
      ),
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
                    '¿Cómo quieres jugar?',
                    textAlign: TextAlign.center,
                    style: textos.headlineSmall?.copyWith(
                      color: Paleta.tinta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OpcionDeJuego(
                    key: const ValueKey('opcion-contra-bots'),
                    icono: Icons.smart_toy_outlined,
                    titulo: 'Contra bots',
                    detalle: 'De 1 a 5, en fácil, normal o difícil.',
                    alTocar: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PantallaContraBots()),
                    ),
                  ),
                  if (sePuedeSerAnfitrion) ...[
                    const SizedBox(height: 12),
                    OpcionDeJuego(
                      key: const ValueKey('opcion-en-esta-wifi'),
                      icono: Icons.wifi_rounded,
                      titulo: 'En esta WiFi',
                      detalle: 'Un celular crea la sala; los demás se unen.',
                      alTocar: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PantallaEnEstaWifi()),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Las partidas sin conexión no se guardan.',
                    textAlign: TextAlign.center,
                    style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una opción para elegir cómo jugar: un ícono, qué es y una línea de detalle, en una
/// ficha de cartón con borde de tinta que se toca.
class OpcionDeJuego extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback? alTocar;

  const OpcionDeJuego({
    super.key,
    required this.icono,
    required this.titulo,
    required this.detalle,
    this.alTocar,
  });

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Material(
      color: Paleta.cartonClaro,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Paleta.tinta, width: grosorDeTinta),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          child: Row(
            children: [
              Icon(icono, size: 32, color: Paleta.tinta),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: textos.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Paleta.tintaSuave),
            ],
          ),
        ),
      ),
    );
  }
}
