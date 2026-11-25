import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../cuenta/ayudantes_cuenta.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

TablaDeClasificacion _tabla(List<Map<String, dynamic>> filas, {int enClasificacion = 0}) =>
    TablaDeClasificacion.desdeJson(tablaJson(filas, enClasificacion: enClasificacion));

PerfilDeJugador _perfil(Map<String, dynamic> json) => PerfilDeJugador.desdeJson(json);

Future<ClasificacionFalsa> _abrirLaTabla(
  WidgetTester tester, {
  TablaDeClasificacion? tabla,
  Size tamano = const Size(1000, 1400),
}) async {
  final falsa = ClasificacionFalsa()..tablaDeLaClasificacion = tabla ?? _tabla([]);
  await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, tamano: tamano);
  await tocar(tester, find.byKey(const ValueKey('opcion-clasificacion')));
  return falsa;
}

void main() {
  testWidgets('En línea, el inicio ofrece "Clasificación"', (tester) async {
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: ClasificacionFalsa());

    expect(find.byKey(const ValueKey('opcion-clasificacion')), findsOneWidget);
  });

  testWidgets('Sin conexión no hay clasificación: nada de esto existe', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);

    expect(find.byKey(const ValueKey('opcion-clasificacion')), findsNothing);
    expect(find.text('Clasificación'), findsNothing);
  });

  testWidgets('La tabla muestra a todos en orden, con su rango, y mi fila va resaltada y '
      '"Tu rango" arriba', (tester) async {
    await _abrirLaTabla(
      tester,
      tabla: _tabla([
        filaJson(1, 'carla', rangoJson('retador', null, 340), partidas: 30, victorias: 21),
        filaJson(2, 'ana', rangoJson('oro', 2, 45), partidas: 12, victorias: 6),
        filaJson(3, 'beto', rangoJson('bronce', 5, 0), partidas: 1, victorias: 0),
      ], enClasificacion: 4),
    );

    expect(find.text('Clasificación'), findsWidgets);
    expect(find.text('carla'), findsOneWidget);
    expect(find.text('ana (tú)'), findsOneWidget);
    expect(find.text('Retador · 340 LP'), findsOneWidget);
    expect(find.text('Oro II · 45 LP'), findsNWidgets(2), reason: 'en mi fila y en "Tu rango"');
    expect(find.text('1 partida'), findsOneWidget);
    expect(find.text('70 %'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('mi-rango'))).data, 'Oro II · 45 LP');
    expect(find.text('4 jugadores siguen en sus partidas de clasificación.'), findsOneWidget);
    final orden = ['carla', 'ana', 'beto']
        .map((u) => tester.getTopLeft(find.byKey(ValueKey('jugador-$u'))).dy)
        .toList();
    expect(orden, [...orden]..sort());
  });

  testWidgets('Si todavía no estoy en la tabla, se me dice qué me falta', (tester) async {
    await _abrirLaTabla(tester, tabla: _tabla([filaJson(1, 'carla', rangoJson('oro', 3, 10))]));

    expect(find.textContaining('Juega 5 partidas en línea para clasificarte.'), findsOneWidget);
  });

  testWidgets('Sin nadie clasificado, lo dice', (tester) async {
    await _abrirLaTabla(tester);

    expect(find.byKey(const ValueKey('clasificacion-vacia')), findsOneWidget);
  });

  testWidgets('Tocar a un jugador abre su perfil, con su rango, sus cifras y sus partidas', (
    tester,
  ) async {
    final falsa = await _abrirLaTabla(
      tester,
      tabla: _tabla([filaJson(1, 'carla', rangoJson('platino', 4, 60))]),
    );
    falsa.perfiles['carla'] = _perfil(perfilJson(
      'carla',
      rangoJson('platino', 4, 60),
      mejorLiga: 'Diamante V',
      partidas: 20,
      victorias: 12,
      recientes: [
        partidaJson(codigo: 'AAAAAA', puesto: 1, jugadores: 4, cambio: 18, antes: rangoJson('platino', 4, 42), despues: rangoJson('platino', 4, 60)),
        partidaJson(codigo: 'BBBBBB', puesto: 4, jugadores: 4, cambio: -12, estado: 'se_rindio', antes: rangoJson('platino', 4, 54), despues: rangoJson('platino', 4, 42)),
        partidaJson(codigo: 'CCCCCC', puesto: 2, jugadores: 3),
      ],
    ));

    await tocar(tester, find.byKey(const ValueKey('jugador-carla')));

    expect(falsa.llamadas, contains('perfil carla'));
    expect(find.text('Perfil'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('rango-del-perfil'))).data, 'Platino IV');
    expect(find.byKey(const ValueKey('barra-de-lp')), findsOneWidget);
    expect(find.text('60 / 100 LP'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('60 %'), findsOneWidget);
    expect(find.text('Mejor liga: Diamante V'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('cambio-AAAAAA'))).data, '+18 LP');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cambio-BBBBBB'))).data, '−12 LP');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cambio-CCCCCC'))).data, 'Clasificación');
    expect(find.text('1.º de 4'), findsOneWidget);
    expect(find.text('Nivel 2 · se rindió'), findsOneWidget);
  });

  testWidgets('El perfil de alguien en clasificación dice cuántas lleva, y sin partidas lo '
      'avisa', (tester) async {
    final falsa = await _abrirLaTabla(
      tester,
      tabla: _tabla([filaJson(1, 'carla', rangoJson('oro', 3, 10))]),
    );
    falsa.perfiles['carla'] = _perfil(perfilJson('carla', rangoEnClasificacionJson(2), partidas: 0, victorias: 0));

    await tocar(tester, find.byKey(const ValueKey('jugador-carla')));

    expect(tester.widget<Text>(find.byKey(const ValueKey('rango-del-perfil'))).data, 'En clasificación');
    expect(find.byKey(const ValueKey('progreso-de-clasificacion')), findsOneWidget);
    expect(find.text('2 de 5 partidas de clasificación'), findsOneWidget);
    expect(find.byKey(const ValueKey('sin-partidas')), findsOneWidget);
    expect(find.byKey(const ValueKey('barra-de-lp')), findsNothing);
    expect(find.textContaining('Mejor liga'), findsNothing);
  });

  testWidgets('Sin conexión, la tabla lo dice y "Intentar de nuevo" la carga cuando vuelve', (
    tester,
  ) async {
    final falsa = ClasificacionFalsa()
      ..tablaDeLaClasificacion = _tabla([filaJson(1, 'carla', rangoJson('oro', 3, 10))])
      ..error = const SinConexion();
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa);
    await tocar(tester, find.byKey(const ValueKey('opcion-clasificacion')));

    expect(find.text('Sin conexión. Intenta de nuevo.'), findsOneWidget);
    expect(find.byKey(const ValueKey('jugador-carla')), findsNothing);

    falsa.error = null;
    await tocar(tester, find.byKey(const ValueKey('boton-reintentar-clasificacion')));

    expect(find.byKey(const ValueKey('jugador-carla')), findsOneWidget);
    expect(find.byKey(const ValueKey('error-de-la-clasificacion')), findsNothing);
  });

  testWidgets('Una respuesta que la app no entiende se avisa, sin romper', (tester) async {
    final falsa = ClasificacionFalsa()..error = const RespuestaRara(200);
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa);
    await tocar(tester, find.byKey(const ValueKey('opcion-clasificacion')));

    expect(find.text('La app no es compatible con este servidor. Actualízala.'), findsOneWidget);
  });

  testWidgets('El botón de actualizar vuelve a pedir la tabla', (tester) async {
    final falsa = await _abrirLaTabla(tester, tabla: _tabla([filaJson(1, 'carla', rangoJson('oro', 3, 10))]));
    falsa.tablaDeLaClasificacion = _tabla([
      filaJson(1, 'carla', rangoJson('oro', 3, 10)),
      filaJson(2, 'dani', rangoJson('plata', 1, 5)),
    ]);

    await tocar(tester, find.byKey(const ValueKey('boton-actualizar-clasificacion')));

    // Una al abrir el inicio (el podio), otra al abrir la tabla y otra al actualizar.
    expect(falsa.llamadas.where((l) => l == 'tabla'), hasLength(3));
    expect(find.byKey(const ValueKey('jugador-dani')), findsOneWidget);
  });

  testWidgets('"Mi cuenta" > "Ver mi perfil" abre mi perfil', (tester) async {
    final falsa = ClasificacionFalsa();
    falsa.perfiles['ana'] = _perfil(perfilJson('ana', rangoJson('plata', 2, 33), partidas: 7, victorias: 3));
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa);

    await tocar(tester, botonMiCuenta);
    await tocar(tester, find.byKey(const ValueKey('boton-ver-mi-perfil')));

    expect(falsa.llamadas, contains('perfil ana'));
    expect(find.text('Tu perfil'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('rango-del-perfil'))).data, 'Plata II');
  });

  group('La tabla y el perfil se abren sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre', (tester) async {
        final filas = [
          filaJson(1, 'un_nombre_bastante_largo_20', rangoJson('retador', null, 999), partidas: 1234, victorias: 999),
          for (final (i, liga) in ['maestro', 'diamante', 'platino', 'oro', 'plata', 'bronce'].indexed)
            filaJson(i + 2, 'jugador$i', rangoJson(liga, liga == 'maestro' ? null : 1, 99)),
        ];
        final falsa = await _abrirLaTabla(tester, tabla: _tabla(filas, enClasificacion: 12), tamano: tamano);
        expect(tester.takeException(), isNull, reason: 'la tabla');
        falsa.perfiles['un_nombre_bastante_largo_20'] = _perfil(perfilJson(
          'un_nombre_bastante_largo_20',
          rangoJson('retador', null, 999),
          mejorLiga: 'Maestro',
          partidas: 1234,
          victorias: 999,
          recientes: [for (var i = 0; i < 20; i++) partidaJson(codigo: 'P$i', cambio: i.isEven ? 18 : -12, estado: 'se_rindio')],
        ));

        await tocar(tester, find.byKey(const ValueKey('jugador-un_nombre_bastante_largo_20')));

        expect(tester.takeException(), isNull, reason: 'el perfil');
      });
    }
  });
}
