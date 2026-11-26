import 'package:brilliant/clasificacion/modelos.dart';
import 'package:brilliant/cuenta/cliente_cuentas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../clasificacion/ayudantes_clasificacion.dart';
import '../../../cuenta/ayudantes_cuenta.dart';
import '../../../multijugador/ayudantes_cola.dart';
import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

TablaDeClasificacion _tabla(
  List<Map<String, dynamic>> filas, {
  int enClasificacion = 0,
  int? temporada,
  List<Map<String, dynamic>> clasificandose = const [],
}) => TablaDeClasificacion.desdeJson(
  tablaJson(filas, enClasificacion: enClasificacion, temporada: temporada, clasificandose: clasificandose),
);

PerfilDeJugador _perfil(Map<String, dynamic> json) => PerfilDeJugador.desdeJson(json);

Finder _liga(String codigo) => find.byKey(ValueKey('liga-$codigo'));
Finder _abrir(String codigo) => find.byKey(ValueKey('abrir-liga-$codigo'));

Future<ClasificacionFalsa> _abrirLigas(
  WidgetTester tester, {
  TablaDeClasificacion? tabla,
  Size tamano = const Size(1000, 1400),
}) async {
  final falsa = ClasificacionFalsa()..tablaDeLaClasificacion = tabla ?? _tabla([]);
  await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa(), tamano: tamano);
  await tocar(tester, find.byKey(const ValueKey('opcion-ligas')));
  return falsa;
}

final _jugadores = [
  filaJson(1, 'carla', rangoJson('retador', null, 340)),
  filaJson(2, 'dani', rangoJson('maestro', null, 120)),
  filaJson(3, 'eli', rangoJson('diamante', 1, 80)),
  filaJson(4, 'ana', rangoJson('oro', 2, 45)),
  filaJson(5, 'fer', rangoJson('oro', 5, 5)),
  filaJson(6, 'gus', rangoJson('bronce', 5, 0)),
];

void main() {
  testWidgets('El inicio en línea ofrece "Ligas"', (tester) async {
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: ClasificacionFalsa(), cola: ColaFalsa());

    expect(find.byKey(const ValueKey('opcion-ligas')), findsOneWidget);
  });

  testWidgets('Sin conexión no hay ligas: nada de esto existe', (tester) async {
    await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);

    expect(find.byKey(const ValueKey('opcion-ligas')), findsNothing);
  });

  testWidgets('Las ligas van de Retador a Bronce, con cuántos hay en cada una', (tester) async {
    await _abrirLigas(tester, tabla: _tabla(_jugadores, enClasificacion: 2, temporada: 3));

    expect(find.text('Temporada 3'), findsOneWidget);
    expect(find.text('6 jugadores clasificados'), findsOneWidget);
    final orden = ['retador', 'maestro', 'diamante', 'platino', 'oro', 'plata', 'bronce'];
    final alturas = [for (final l in orden) tester.getTopLeft(_liga(l)).dy];
    expect(alturas, [...alturas]..sort(), reason: 'de arriba abajo, de la más alta a la más baja');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-oro'))).data, '2 jugadores');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-retador'))).data, '1 jugador');
    expect(tester.widget<Text>(find.byKey(const ValueKey('cuantos-platino'))).data, 'Nadie todavía');
  });

  testWidgets('Se abre mi liga: ahí están mis compañeros, con su división y sus LP, y yo resaltado', (tester) async {
    await _abrirLigas(tester, tabla: _tabla(_jugadores));

    expect(find.text('ana (tú)'), findsOneWidget);
    expect(find.text('Oro II · 45 LP'), findsOneWidget);
    expect(find.text('fer'), findsOneWidget);
    expect(find.text('Oro V · 5 LP'), findsOneWidget);
    expect(find.text('carla'), findsNothing, reason: 'las otras ligas están cerradas');
  });

  testWidgets('Tocar una liga la abre y la cierra; una vacía no se abre', (tester) async {
    await _abrirLigas(tester, tabla: _tabla(_jugadores));

    await tocar(tester, _abrir('retador'));
    expect(find.text('carla'), findsOneWidget);
    expect(find.text('Retador · 340 LP'), findsOneWidget);
    await tocar(tester, _abrir('retador'));
    expect(find.text('carla'), findsNothing);

    await tocar(tester, _abrir('platino'));
    expect(find.byIcon(Icons.expand_more_rounded), findsWidgets);
    expect(find.text('Nadie todavía'), findsWidgets);
  });

  testWidgets('Sin mí en la tabla se abre la liga más alta', (tester) async {
    final sinMi = [for (final f in _jugadores) if (f['usuario'] != 'ana') f];
    await _abrirLigas(tester, tabla: _tabla(sinMi));

    expect(find.text('carla'), findsOneWidget);
    expect(find.text('fer'), findsNothing);
  });

  testWidgets('Tocar a un jugador abre su perfil', (tester) async {
    final falsa = await _abrirLigas(tester, tabla: _tabla(_jugadores));
    falsa.perfiles['fer'] = _perfil(perfilJson('fer', rangoJson('oro', 5, 5)));

    await tocar(tester, find.byKey(const ValueKey('jugador-de-liga-fer')));

    expect(falsa.llamadas, contains('perfil fer'));
    expect(find.text('Perfil'), findsOneWidget);
  });

  group('En clasificación', () {
    testWidgets('quiénes son y cuántas de 5 llevan', (tester) async {
      await _abrirLigas(
        tester,
        tabla: _tabla(
          _jugadores,
          enClasificacion: 2,
          clasificandose: [clasificandoseJson('hugo', 4), clasificandoseJson('ana', 1)],
        ),
      );
      await tester.ensureVisible(find.byKey(const ValueKey('en-clasificacion')));
      await tester.pumpAndSettle();

      expect(find.text('hugo'), findsOneWidget);
      expect(find.text('4 de 5'), findsOneWidget);
      expect(find.text('ana (tú)'), findsWidgets);
      expect(find.text('1 de 5'), findsOneWidget);
    });

    testWidgets('si el servidor no dice quiénes, dice cuántos', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores, enClasificacion: 3));

      expect(find.text('3 jugadores.'), findsOneWidget);
    });

    testWidgets('si no hay nadie, lo dice', (tester) async {
      await _abrirLigas(tester, tabla: _tabla([]));

      expect(find.text('Todavía nadie terminó sus partidas de clasificación.'), findsOneWidget);
      expect(find.byKey(const ValueKey('nadie-en-clasificacion')), findsOneWidget);
    });
  });

  testWidgets('Si no se puede leer, lo dice y se puede intentar de nuevo', (tester) async {
    final falsa = ClasificacionFalsa()..error = const SinConexion();
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
    await tocar(tester, find.byKey(const ValueKey('opcion-ligas')));
    expect(find.byKey(const ValueKey('error-de-las-ligas')), findsOneWidget);
    falsa.error = null;
    falsa.tablaDeLaClasificacion = _tabla(_jugadores);

    await tocar(tester, find.byKey(const ValueKey('boton-reintentar-ligas')));

    expect(find.byKey(const ValueKey('error-de-las-ligas')), findsNothing);
    expect(_liga('oro'), findsOneWidget);
  });

  group('"¿Cómo funcionan los rangos?"', () {
    testWidgets('el botón de la pantalla abre la hoja con lo esencial', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores));

      await tocar(tester, find.byKey(const ValueKey('boton-como-funcionan')));

      expect(find.byKey(const ValueKey('hoja-de-rangos')), findsOneWidget);
      for (final titulo in ['Ligas y divisiones', 'Puntos de liga (LP)', 'Clasificación', 'Temporadas', 'Qué partidas cuentan']) {
        expect(find.text(titulo), findsOneWidget);
      }
    });

    testWidgets('el ícono de arriba abre la misma hoja', (tester) async {
      await _abrirLigas(tester, tabla: _tabla(_jugadores));

      await tocar(tester, find.byKey(const ValueKey('boton-como-funcionan-arriba')));

      expect(find.byKey(const ValueKey('hoja-de-rangos')), findsOneWidget);
    });
  });

  testWidgets('Desde la clasificación también se llega a las ligas', (tester) async {
    final falsa = ClasificacionFalsa()..tablaDeLaClasificacion = _tabla(_jugadores);
    await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
    await tocar(tester, find.byKey(const ValueKey('opcion-clasificacion')));

    await tocar(tester, find.byKey(const ValueKey('boton-ver-ligas')));

    expect(find.byKey(const ValueKey('boton-como-funcionan')), findsOneWidget);
    expect(_liga('oro'), findsOneWidget);
  });

  group('Se ve sin desbordarse', () {
    for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
      testWidgets('en $nombre, con las ligas abiertas y la hoja', (tester) async {
        await _abrirLigas(
          tester,
          tamano: tamano,
          tabla: _tabla(
            [
              filaJson(1, 'un_nombre_de_usuario_muy_largo_de_verdad', rangoJson('retador', null, 340)),
              filaJson(2, 'ana', rangoJson('diamante', 1, 80)),
            ],
            temporada: 12,
            clasificandose: [clasificandoseJson('otro_nombre_bastante_largo', 3)],
          ),
        );
        await tocar(tester, _abrir('retador'));
        expect(tester.takeException(), isNull);

        await tocar(tester, find.byKey(const ValueKey('boton-como-funcionan')));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('El perfil, con temporadas', () {
    Future<void> abrirPerfil(WidgetTester tester, Map<String, dynamic> json) async {
      final falsa = ClasificacionFalsa()..perfiles['ana'] = _perfil(json);
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa());
      await tocar(tester, find.byKey(const ValueKey('tu-rango-inicio')));
    }

    testWidgets('dice la temporada y trae las pasadas, con su rango final', (tester) async {
      await abrirPerfil(
        tester,
        perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          temporada: 3,
          pasadas: [
            pasadaJson(2, rangoJson('plata', 1, 10), mejorLiga: 'Oro V'),
            pasadaJson(1, rangoEnClasificacionJson(3)),
          ],
        ),
      );

      expect(find.text('Temporada 3'), findsWidgets);
      expect(find.byKey(const ValueKey('temporadas-pasadas')), findsOneWidget);
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('Plata I · 10 LP'), findsOneWidget);
      expect(find.text('20 partidas · 9 victorias · mejor: Oro V'), findsOneWidget);
      expect(find.text('T1'), findsOneWidget);
      expect(find.text('Sin clasificar'), findsOneWidget);
    });

    testWidgets('sin temporadas pasadas no hay tarjeta', (tester) async {
      await abrirPerfil(tester, perfilJson('ana', rangoJson('oro', 2, 45), temporada: 1));

      expect(find.byKey(const ValueKey('temporadas-pasadas')), findsNothing);
    });

    testWidgets('una partida anulada se marca en el historial', (tester) async {
      await abrirPerfil(
        tester,
        perfilJson(
          'ana',
          rangoJson('oro', 2, 45),
          recientes: [partidaJson(codigo: 'ANULAD', puesto: 1, cambio: 0, anulada: true)],
        ),
      );

      expect(find.textContaining('Anulada'), findsWidgets);
      expect(find.byKey(const ValueKey('partida-ANULAD')), findsOneWidget);
    });
  });
}
