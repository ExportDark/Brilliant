import 'package:brilliant/clasificacion/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../amigos/ayudantes_amigos.dart';
import '../../clasificacion/ayudantes_clasificacion.dart';
import '../../cuenta/ayudantes_cuenta.dart';
import '../../multijugador/ayudantes_cola.dart';
import '../../multijugador/ayudantes_salas.dart';
import '../pantallas/ayudantes_pantallas.dart';

void main() {
  group('El inicio sin conexión', () {
    testWidgets('tiene el logo, las opciones con su ficha de ícono, y termina quieto', (tester) async {
      await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);

      expect(find.byKey(const ValueKey('ficha-del-logo-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('opcion-contra-bots')), findsOneWidget);
      expect(find.text('¿Cómo quieres jugar?'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('con el ambiente encendido, el logo da una ola de saltitos y vuelve a su sitio', (tester) async {
      await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true, ambiente: true);
      // La ficha de verdad (la que se mueve) es lo de adentro del `Transform` con la clave.
      Finder ficha(int i) => find.descendant(of: find.byKey(ValueKey('ficha-del-logo-$i')), matching: find.byType(Container));
      final quieto = [for (var i = 0; i < 5; i++) tester.getCenter(ficha(i)).dy];

      await tester.pump(const Duration(seconds: 10));
      var subio = false;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 45));
        for (var f = 0; f < 5; f++) {
          if (tester.getCenter(ficha(f)).dy < quieto[f] - 2) subio = true;
        }
      }
      expect(subio, isTrue, reason: 'alguna ficha salta');

      await tester.pump(const Duration(seconds: 2));
      expect([for (var i = 0; i < 5; i++) tester.getCenter(ficha(i)).dy], quieto);
    });

    testWidgets('con el ambiente apagado el logo no se mueve', (tester) async {
      await abrirApp(tester, servidor: ServidorFalso()..apagado = true, sinConexion: true);
      Finder ficha() => find.descendant(of: find.byKey(const ValueKey('ficha-del-logo-2')), matching: find.byType(Container));
      final quieto = tester.getCenter(ficha());

      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(seconds: 1));
        expect(tester.getCenter(ficha()), quieto);
      }
    });
  });

  group('Entrar y crear cuenta', () {
    testWidgets('los campos y botones entran y todo termina quieto', (tester) async {
      await abrirApp(tester, conSesion: false);

      expect(find.byKey(const ValueKey('campo-usuario')), findsOneWidget);
      expect(find.byKey(const ValueKey('boton-entrar')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('se puede escribir en el campo apenas aparece, sin perder lo escrito', (tester) async {
      await abrirApp(tester, conSesion: false);

      await tester.enterText(find.byKey(const ValueKey('campo-usuario')), 'ana');
      await tester.pumpAndSettle();

      expect(find.text('ana'), findsOneWidget);
    });

    testWidgets('crear cuenta: sus campos entran y terminan quietos', (tester) async {
      await abrirApp(tester, conSesion: false);

      await tocar(tester, enlaceCrearCuenta);

      expect(find.byKey(const ValueKey('campo-usuario-nuevo')), findsOneWidget);
      expect(find.byKey(const ValueKey('campo-contrasena-repetida')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Mi cuenta y el perfil', () {
    Future<void> abrir(WidgetTester tester) async {
      final falsa = ClasificacionFalsa()
        ..perfiles['ana'] = PerfilDeJugador.desdeJson(
          perfilJson(
            'ana',
            rangoJson('oro', 2, 45),
            partidas: 20,
            victorias: 9,
            recientes: [partidaJson(codigo: 'A', puesto: 1, cambio: 10, antes: rangoJson('oro', 2, 35), despues: rangoJson('oro', 2, 45))],
          ),
        );
      await abrirApp(tester, salas: SalasFalsas(), clasificacion: falsa, cola: ColaFalsa(), amigos: AmigosFalsos());
    }

    testWidgets('Mi cuenta: las piezas entran y terminan quietas', (tester) async {
      await abrir(tester);

      await tocar(tester, botonMiCuenta);

      expect(find.byKey(const ValueKey('boton-ver-mi-perfil')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('El perfil cuenta sus cifras hasta el final y todo termina quieto', (tester) async {
      await abrir(tester);
      await tocar(tester, botonMiCuenta);

      await tocar(tester, find.byKey(const ValueKey('boton-ver-mi-perfil')));

      expect(find.text('20'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('45 %'), findsOneWidget);
      expect(find.text('45 / 100 LP'), findsOneWidget);
      expect(find.byKey(const ValueKey('partida-A')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('El perfil al empezar muestra las cifras en cero y cuenta hacia arriba', (tester) async {
      await abrir(tester);
      await tocar(tester, botonMiCuenta);
      await tester.tap(find.byKey(const ValueKey('boton-ver-mi-perfil')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('20'), findsNothing, reason: 'todavía contando');

      await tester.pumpAndSettle();
      expect(find.text('20'), findsOneWidget);
    });
  });
}
