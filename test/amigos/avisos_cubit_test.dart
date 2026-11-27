import 'package:brilliant/amigos/avisos_cubit.dart';
import 'package:brilliant/amigos/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ayudantes_amigos.dart';

const _deBeto = InvitacionRecibida(de: 'beto', codigo: 'K7M4QX');
const _deCarla = InvitacionRecibida(de: 'carla', codigo: 'ZZZZZZ');

void main() {
  test('Sin nada no hay avisos', () async {
    final cubit = AvisosCubit(AmigosFalsos());

    await cubit.revisar();

    expect(cubit.state.total, 0);
    expect(cubit.state.porMostrar, isNull);
    await cubit.close();
  });

  test('El número suma las solicitudes y las invitaciones', () async {
    final cubit = AvisosCubit(AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto], solicitudes: 2)));

    await cubit.revisar();

    expect(cubit.state.total, 3);
    await cubit.close();
  });

  test('Una invitación nueva se entrega una sola vez', () async {
    final amigos = AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    final cubit = AvisosCubit(amigos);

    await cubit.revisar();
    expect(cubit.state.porMostrar, _deBeto);
    cubit.marcarMostrada(_deBeto);
    expect(cubit.state.porMostrar, isNull);

    await cubit.revisar();
    expect(cubit.state.porMostrar, isNull, reason: 'ya se mostró');
    expect(cubit.state.invitaciones, [_deBeto], reason: 'sigue contando como aviso');
    await cubit.close();
  });

  test('Si se acaba y llega otra igual, se vuelve a mostrar', () async {
    final amigos = AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    final cubit = AvisosCubit(amigos);
    await cubit.revisar();
    cubit.marcarMostrada(_deBeto);

    amigos.avisosActuales = const AvisosDeAmigos();
    await cubit.revisar();
    amigos.avisosActuales = const AvisosDeAmigos(invitaciones: [_deBeto]);
    await cubit.revisar();

    expect(cubit.state.porMostrar, _deBeto);
    await cubit.close();
  });

  test('Dos invitaciones se entregan de a una', () async {
    final cubit = AvisosCubit(AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto, _deCarla])));

    await cubit.revisar();
    cubit.marcarMostrada(cubit.state.porMostrar!);
    await cubit.revisar();

    expect(cubit.state.porMostrar, _deCarla);
    await cubit.close();
  });

  test('Rechazar la quita de los avisos y se lo dice al servidor', () async {
    final amigos = AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto]));
    final cubit = AvisosCubit(amigos);
    await cubit.revisar();

    await cubit.rechazar(_deBeto);

    expect(cubit.state.total, 0);
    expect(amigos.llamadas, contains('rechazar-invitacion beto'));
    await cubit.close();
  });

  test('Aceptada deja de contar como aviso', () async {
    final cubit = AvisosCubit(AmigosFalsos(avisos: const AvisosDeAmigos(invitaciones: [_deBeto], solicitudes: 1)));
    await cubit.revisar();

    cubit.aceptada(_deBeto);

    expect(cubit.state.total, 1);
    await cubit.close();
  });

  test('Si el servidor no contesta, no pasa nada: se conserva lo último', () async {
    final amigos = AmigosFalsos(avisos: const AvisosDeAmigos(solicitudes: 4));
    final cubit = AvisosCubit(amigos);
    await cubit.revisar();

    amigos.error = sinRed;
    await cubit.revisar();

    expect(cubit.state.total, 4);
    await cubit.close();
  });

  test('Si se cierra con una pregunta en camino, no rompe', () async {
    final cubit = AvisosCubit(AmigosFalsos());

    final pregunta = cubit.revisar();
    await cubit.close();
    await pregunta;
  });
}
