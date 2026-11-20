import 'package:brilliant/cuenta/buscador_de_servidores.dart';
import 'package:brilliant/cuenta/modo_de_juego.dart';
import 'package:brilliant/cuenta/reglas_de_cuenta.dart';
import 'package:brilliant/cuenta/servidor_cubit.dart';
import 'package:brilliant/cuenta/sesion_bloc.dart';
import 'package:brilliant/cuenta/sesion_event.dart';
import 'package:brilliant/cuenta/sesion_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_cuenta.dart';

/// Entrar sin conexión, solo con un nombre: no le habla al servidor, y nada queda
/// registrado en él.
void main() {
  late ServidorFalso servidor;
  late AlmacenEnMemoria almacen;
  late SesionBloc bloc;

  setUp(() {
    servidor = ServidorFalso();
    almacen = AlmacenEnMemoria();
  });
  tearDown(() => bloc.close());

  SesionBloc nuevoBloc() {
    final cuentas = servidor.cliente();
    return SesionBloc(cuentas, almacen, ServidorCubit(cuentas, almacen, buscador: const SinBuscar()));
  }

  test('Con un nombre válido entra, lo guarda con el modo, y no le pide nada al servidor',
      () async {
    bloc = nuevoBloc()
      ..add(const SesionRevisada())
      ..add(const EntradaSinConexion('  beto '));
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.sinConexion);
    expect(bloc.state.usuario, 'beto');
    expect(bloc.state.modo, ModoDeJuego.sinConexion);
    expect(almacen.nombreSinConexion, 'beto');
    expect(almacen.ultimoUsuario, 'beto');
    expect(almacen.ultimoModo, ModoDeJuego.sinConexion);
    expect(servidor.intentados.where((r) => r.startsWith('POST')), isEmpty);
  });

  test('Con un nombre inválido no entra: el error va bajo el campo', () async {
    bloc = nuevoBloc()
      ..add(const SesionRevisada())
      ..add(const EntradaSinConexion('b'));
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.sinSesion);
    expect(bloc.state.error!.de('username'), usuarioDeOtroLargo);
    expect(almacen.nombreSinConexion, isNull);
  });

  test('Al abrir con el nombre guardado, entra directo sin conexión, sin esperar al servidor',
      () async {
    almacen.nombreSinConexion = 'beto';
    servidor.apagado = true;
    bloc = nuevoBloc()..add(const SesionRevisada());
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.sinConexion);
    expect(bloc.state.usuario, 'beto');
  });

  test('Entrar con la cuenta deja de estar sin conexión', () async {
    servidor.cuentas['beto'] = contrasenaDePrueba;
    almacen.nombreSinConexion = 'viejo';
    bloc = nuevoBloc()
      ..add(const EntradaPedida(usuario: 'beto', contrasena: contrasenaDePrueba));
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.conSesion);
    expect(almacen.nombreSinConexion, isNull);
    expect(almacen.ultimoModo, ModoDeJuego.enLinea);
    expect(bloc.ultimoModo, ModoDeJuego.enLinea);
  });

  test('Con la cuenta, pasar a sin conexión cierra la sesión en el servidor y entra con el '
      'mismo nombre', () async {
    almacen.sesion = servidor.sesionIniciada('ana');
    bloc = nuevoBloc()
      ..add(const SesionRevisada())
      ..add(const PasoASinConexion());
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.sinConexion);
    expect(bloc.state.usuario, 'ana');
    expect(almacen.sesion, isNull);
    expect(servidor.sesiones, isEmpty);
  });

  test('Sin conexión, cambiar el nombre lo guarda; uno inválido no', () async {
    almacen.nombreSinConexion = 'beto';
    bloc = nuevoBloc()
      ..add(const SesionRevisada())
      ..add(const NombreCambiado('carla'));
    await pumpEventQueue();
    expect(bloc.state.usuario, 'carla');
    expect(almacen.nombreSinConexion, 'carla');

    bloc.add(const NombreCambiado('c a'));
    await pumpEventQueue();
    expect(bloc.state.usuario, 'carla');
    expect(bloc.state.error!.de('username'), usuarioConCaracteresRaros);
  });

  test('"Iniciar sesión" desde sin conexión olvida el nombre y vuelve a "Entrar", en la cara '
      'de la cuenta', () async {
    almacen.nombreSinConexion = 'beto';
    bloc = nuevoBloc()
      ..add(const SesionRevisada())
      ..add(const SalidaPedida());
    await pumpEventQueue();

    expect(bloc.state.etapa, EtapaDeSesion.sinSesion);
    expect(almacen.nombreSinConexion, isNull);
    expect(bloc.ultimoModo, ModoDeJuego.enLinea);
  });
}
