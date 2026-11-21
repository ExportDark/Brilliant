import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/sesion_bloc.dart';
import '../../cuenta/sesion_state.dart';
import '../widgets/logo_brilliant.dart';
import 'multijugador/pantalla_multijugador.dart';
import 'pantalla_entrar.dart';
import 'pantalla_inicio_sin_conexion.dart';

/// La raíz de la app: sin sesión muestra "Entrar"; con la cuenta, el inicio en línea
/// (las salas del servidor); y sin conexión, contra bots o en la WiFi. Mientras revisa la
/// sesión guardada, el logo.
class PuertaDeSesion extends StatelessWidget {
  const PuertaDeSesion({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SesionBloc, SesionState>(
      buildWhen: (antes, ahora) => antes.etapa != ahora.etapa,
      builder: (context, state) => switch (state.etapa) {
        EtapaDeSesion.revisando => const _Revisando(),
        EtapaDeSesion.sinSesion => const PantallaEntrar(),
        EtapaDeSesion.conSesion => const PantallaInicioEnLinea(),
        EtapaDeSesion.sinConexion => const PantallaInicioSinConexion(),
      },
    );
  }
}

class _Revisando extends StatelessWidget {
  const _Revisando();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LogoBrilliant(),
            SizedBox(height: 24),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
