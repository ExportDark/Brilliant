import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cuenta/servidor_cubit.dart';
import '../../cuenta/sesion_bloc.dart';
import '../../cuenta/sesion_event.dart';
import '../../cuenta/sesion_state.dart';
import '../tema.dart';
import '../widgets/indicador_del_servidor.dart';
import '../widgets/inicial_del_usuario.dart';
import '../widgets/piezas.dart';
import 'dialogo_del_servidor.dart';
import '../widgets/dialogo_de_carton.dart';

/// "Tu nombre": sin conexión, el nombre con que se juega, para cambiarlo, y la puerta a
/// jugar en línea ("Iniciar sesión"). Se abre desde el ícono de persona de "Elige un
/// mapa". Las partidas sin conexión no se guardan: aquí se dice una vez.
class PantallaTuNombre extends StatefulWidget {
  const PantallaTuNombre({super.key});

  @override
  State<PantallaTuNombre> createState() => _PantallaTuNombreState();
}

class _PantallaTuNombreState extends State<PantallaTuNombre> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _nombre;

  // Se leen al empezar: en `dispose` el contexto ya no sirve para buscarlos.
  late final SesionBloc _sesion;
  late final ServidorCubit _servidor;

  @override
  void initState() {
    super.initState();
    _sesion = context.read<SesionBloc>();
    _servidor = context.read<ServidorCubit>();
    _nombre = TextEditingController(text: _sesion.state.usuario ?? '');
    // Sin conexión el servidor no se busca solo: aquí sí, para saber si se puede entrar.
    _servidor
      ..reintentosAutomaticos = true
      ..revisar();
  }

  @override
  void dispose() {
    // Al salir sin haber cambiado de modo, se vuelven a apagar.
    if (_sesion.state.etapa == EtapaDeSesion.sinConexion) {
      _servidor.reintentosAutomaticos = false;
    }
    _nombre.dispose();
    super.dispose();
  }

  void _guardar() {
    if (!_formulario.currentState!.validate()) return;
    _sesion.add(NombreCambiado(_nombre.text));
  }

  void _alCambiar(String _) {
    if (_sesion.state.error != null) _sesion.add(const AvisosDescartados());
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return BlocBuilder<SesionBloc, SesionState>(
      builder: (context, state) {
        final nombre = state.usuario ?? '';
        final cambiado = _nombre.text.trim() != nombre;

        return Scaffold(
          appBar: AppBar(title: const Text('Tu nombre')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Center(
                child: Bandeja(
                  anchoMaximo: 420,
                  child: Form(
                    key: _formulario,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InicialDelUsuario(nombre),
                        const SizedBox(height: 14),
                        Text(
                          nombre,
                          key: const ValueKey('usuario-de-la-sesion'),
                          textAlign: TextAlign.center,
                          style: textos.headlineSmall?.copyWith(color: Paleta.tinta),
                        ),
                        Text(
                          'Juegas sin conexión. Tus partidas no se guardan.',
                          textAlign: TextAlign.center,
                          style: textos.bodyMedium?.copyWith(color: Paleta.tintaSuave),
                        ),
                        const SizedBox(height: 28),
                        TextFormField(
                          key: const ValueKey('campo-nombre'),
                          controller: _nombre,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onChanged: _alCambiar,
                          onFieldSubmitted: (_) {
                            if (cambiado) _guardar();
                          },
                          validator: (texto) =>
                              (texto ?? '').trim().isEmpty ? 'Escribe tu nombre' : null,
                          decoration: InputDecoration(
                            labelText: 'Nombre',
                            prefixIcon: const Icon(Icons.person_outline_rounded),
                            errorText: state.error?.de('username'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const ValueKey('boton-guardar-nombre'),
                          onPressed: cambiado ? _guardar : null,
                          child: const Text('Guardar'),
                        ),
                        const SizedBox(height: 28),
                        PiezaPresionable(
                          child: FilledButton.tonal(
                            key: const ValueKey('boton-iniciar-sesion'),
                            onPressed: () => _sesion.add(const SalidaPedida()),
                            child: const TextoConIcono(Icons.login_rounded, 'Iniciar sesión'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        IndicadorDelServidor(
                          alTocar: () => mostrarDialogoDeCarton<void>(
                            context: context,
                            builder: (_) => const DialogoDelServidor(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
