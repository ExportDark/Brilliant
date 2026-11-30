// Ayudantes compartidos por los tests de pantallas. No termina en
// `_test.dart`, así que `flutter test` no lo corre: solo lo importan los tests.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/clasificacion/cliente_clasificacion.dart';
import 'package:brilliant/cuenta/buscador_de_servidores.dart';
import 'package:brilliant/cuenta/modo_de_juego.dart';
import 'package:brilliant/cuenta/direccion_del_servidor.dart';
import 'package:brilliant/cuenta/servidor_cubit.dart';
import 'package:brilliant/amigos/cliente_amigos.dart';
import 'package:brilliant/multijugador/cliente_cola.dart';
import 'package:brilliant/multijugador/cliente_salas.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/ui/pantallas/multijugador/pantalla_multijugador.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:brilliant/main.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:brilliant/ui/pantallas/pantalla_preparacion.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';
import 'package:brilliant/ui/widgets/indicador_del_servidor.dart';

import '../../cuenta/ayudantes_cuenta.dart';
import '../../amigos/ayudantes_amigos.dart';
import '../../multijugador/ayudantes_cola.dart';
import '../../multijugador/ayudantes_salas.dart';
import '../../juego/ayudantes.dart';

/// Los tamaños de pantalla en los que se prueba que todo quepa, en píxeles
/// lógicos (los que usa Flutter, no los físicos del aparato).
const tamanosDePantalla = {
  'celular chico': Size(320, 568),
  'celular': Size(360, 640),
  'celular grande': Size(412, 915),
  'tablet': Size(768, 1024),
  'escritorio': Size(1280, 800),
};

/// Por defecto, una superficie grande: las pantallas son más altas que la
/// superficie de prueba de Flutter.
void _superficie(WidgetTester tester, Size tamano, {bool conZonaSegura = false}) {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  // La barra de estado y la de gestos de un celular de verdad.
  if (conZonaSegura) tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.reset);
}

/// Abre la app entera, como al lanzarla. Habla con [servidor] (por defecto, uno falso
/// nuevo).
///
/// Con [conSesion], la app ya tiene guardada una sesión de la cuenta "ana" y arranca
/// directo en el inicio en línea (las salas); sin ella, en "Entrar". Con [sinConexion],
/// "ana" ya entró sin conexión y arranca en el inicio sin conexión. Con [almacen],
/// usa ese, con lo que tenga guardado. Con [buscador], busca servidores en la
/// red con ese; sin él, no busca. Con [cambiosDeRed], cada evento es como si
/// el aparato cambiara de red; con [revisarCada], revisa solo el servidor
/// mientras no hay; con [latidoCada], avisa al servidor que la sesión sigue
/// en uso.
Future<void> abrirApp(
  WidgetTester tester, {
  Size tamano = const Size(1000, 1400),
  ServidorFalso? servidor,
  bool conSesion = true,
  bool sinConexion = false,
  AlmacenEnMemoria? almacen,
  BuscadorDeServidores buscador = const SinBuscar(),
  Stream<Object?>? cambiosDeRed,
  Duration? revisarCada,
  Duration? latidoCada,
  ClienteSalas? salas,
  ClienteClasificacion? clasificacion,
  ClienteCola? cola,
  ClienteAmigos? amigos,
  bool ambiente = false,
  bool conZonaSegura = false,
}) async {
  _superficie(tester, tamano, conZonaSegura: conZonaSegura);
  final elServidor = servidor ?? ServidorFalso();
  final elAlmacen = almacen ??
      (sinConexion
          ? (AlmacenEnMemoria()
            ..nombreSinConexion = 'ana'
            ..ultimoModo = ModoDeJuego.sinConexion)
          : AlmacenEnMemoria(conSesion ? elServidor.sesionIniciada('ana') : null));
  await tester.pumpWidget(
    BrilliantApp(
      cuentas: elServidor.cliente(),
      almacen: elAlmacen,
      buscador: buscador,
      cambiosDeRed: cambiosDeRed,
      revisarCada: revisarCada,
      latidoCada: latidoCada,
      salas: salas,
      clasificacion: clasificacion,
      cola: cola,
      // Por defecto, unos amigos falsos que no tienen nada: así el sondeo de avisos no le pega al
      // servidor falso de las cuentas.
      amigos: amigos ?? AmigosFalsos(),
      // Lo ambiental (lo que se mueve solo) apagado: en reposo no se mueve nada.
      animacionesAmbientales: ambiente,
    ),
  );
  await tester.pumpAndSettle();
}

/// Abre la preparación de [mapa] (por defecto, el Nivel 1), sola, sin la sala alrededor.
/// El reparto que se confirma va a [alConfirmar].
Future<void> abrirPreparacion(
  WidgetTester tester, {
  Mapa mapa = nivel1,
  Size tamano = const Size(1000, 1400),
  void Function(Map<Posicion, int> valores)? alConfirmar,
}) async {
  _superficie(tester, tamano);
  await tester.pumpWidget(
    MaterialApp(home: PantallaPreparacion(mapa: mapa, alConfirmar: alConfirmar ?? (_) {})),
  );
}

/// La ronda y su tiempo en la partida en línea, juntos: "Ronda 2 · 55 s" (o "Ronda 2" sin
/// tiempo). En la pantalla van separados: el número y una ficha con los segundos.
String rondaYTiempo(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('ronda-y-tiempo')),
        matching: find.byType(Text),
      ),
    )
    .map((texto) => texto.data)
    .join(' · ');

Future<void> tocar(WidgetTester tester, Finder objetivo) async {
  // Como una persona: si está más abajo, primero se desplaza hasta verlo. Un solo
  // cuadro, sin dejar pasar tiempo: así no corren los relojes de la pantalla.
  await tester.ensureVisible(objetivo);
  await tester.pump();
  // Y como un dedo: queda apoyado mientras se dibuja un cuadro antes de levantarse (un
  // dedo de verdad queda unos 100 ms). `tester.tap` lo levanta sin dibujar nada en el
  // medio, y así no se veía que el botón, al aplastarse, perdía el toque (2026-11-18).
  final dedo = await tester.startGesture(tester.getCenter(objetivo));
  await tester.pump();
  await dedo.up();
  await tester.pumpAndSettle();
}

/// La tarjeta de [mapa] donde se elige el mapa (contra bots, el lobby).
Finder tarjetaDe(Mapa mapa) => find.byKey(ValueKey('mapa-${mapa.nivel}'));

/// El inicio sin conexión: "Contra bots" a la vista.
final inicioSinConexion = find.byKey(const ValueKey('opcion-contra-bots'));

/// Escribe [texto] en el campo de clave [clave] (un `TextFormField` o un
/// `CampoDeContrasena`).
Future<void> escribir(WidgetTester tester, String clave, String texto) async {
  await tester.enterText(find.byKey(ValueKey(clave)), texto);
  await tester.pump();
}

final botonEntrar = find.widgetWithText(FilledButton, 'Entrar');

final botonCrearCuenta = find.widgetWithText(FilledButton, 'Crear cuenta');

final enlaceCrearCuenta = find.widgetWithText(TextButton, '¿No tienes cuenta? Crea una');

/// En "Crear cuenta", escribe [usuario] y [contrasena] (dos veces, o la
/// segunda [repetida]) y toca "Crear cuenta".
Future<void> crearCuentaCon(
  WidgetTester tester,
  String usuario,
  String contrasena, {
  String? repetida,
}) async {
  await escribir(tester, 'campo-usuario-nuevo', usuario);
  await escribir(tester, 'campo-contrasena-nueva', contrasena);
  await escribir(tester, 'campo-contrasena-repetida', repetida ?? contrasena);
  await tocar(tester, botonCrearCuenta);
}

/// El error que muestra el campo de clave [clave], o `null` si no tiene.
String? errorDelCampo(WidgetTester tester, String clave) => tester
    .widget<TextField>(
      find.descendant(of: find.byKey(ValueKey(clave)), matching: find.byType(TextField)),
    )
    .decoration
    ?.errorText;

final botonMiCuenta = find.byKey(const ValueKey('boton-mi-cuenta'));

final botonServidor = find.byKey(const ValueKey('boton-servidor'));

/// Lo que dice el indicador del servidor de "Iniciar sesión", con sus textos
/// unidos por " · ". Por ejemplo, "Servidor disponible · servidor.test".
String indicadorDelServidor(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(of: find.byType(IndicadorDelServidor), matching: find.byType(Text)),
    )
    .map((texto) => texto.data)
    .join(' · ');

/// La dirección del servidor que usa la app ahora ("servidor.test", "192.168.137.252"). No
/// se lee de la pantalla: la dirección es un dato de adentro y no se le muestra al jugador.
String servidorEnUso(WidgetTester tester) => textoDeDireccion(
  tester.element(find.byType(IndicadorDelServidor)).read<ServidorCubit>().state.direccion,
);

/// Lo que dice el indicador cuando el servidor contesta y no se sabe su nombre.
const servidorListo = 'Servidor disponible · Listo para jugar.';

/// Lo que dice el indicador cuando el servidor no contesta y se puede buscar otro.
const sinServidor = 'Sin servidor · No contesta. Toca para buscar otro.';

/// Lo mismo donde no se puede buscar (la web, o una app de prueba sin buscador): se
/// cambia la dirección a mano.
const sinServidorSinBuscar = 'Sin servidor · No contesta. Toca para cambiar la dirección.';

/// Que la app revise el servidor ahora (como al volver a ella) y espere a que termine. El
/// `Future` no se espera directo: los relojes de la prueba solo corren con `pump`.
Future<void> revisarElServidor(WidgetTester tester) async {
  unawaited(tester.element(find.byType(MaterialApp)).read<ServidorCubit>().revisar());
  await tester.pumpAndSettle();
}

/// Escribe [direccion] en el diálogo del servidor y la guarda.
Future<void> cambiarServidor(WidgetTester tester, String direccion) async {
  await tocar(tester, botonServidor);
  await escribir(tester, 'campo-servidor', direccion);
  await tocar(tester, find.widgetWithText(FilledButton, 'Guardar'));
}

/// Inicia sesión desde "Iniciar sesión" con [usuario] y [contrasena].
Future<void> entrarCon(WidgetTester tester, String usuario, String contrasena) async {
  await escribir(tester, 'campo-usuario', usuario);
  await escribir(tester, 'campo-contrasena', contrasena);
  await tocar(tester, botonEntrar);
}

final botonPasar = find.widgetWithText(FilledButton, 'Pasar turno');

final explicacion = find.byKey(const ValueKey('explicacion'));

Finder dadoEn(int indice) => find.byKey(ValueKey('dado-$indice'));

/// La casilla [notacion], solo si responde al toque.
Finder casillaTocable(String notacion) => find.byKey(ValueKey('casilla-$notacion'));

/// El dibujo de la casilla [notacion], responda o no al toque.
Finder dibujoDe(String notacion) => find.byWidgetPredicate(
      (widget) => widget is CeldaWidget && widget.celda.posicion == pos(notacion),
    );

CeldaWidget celdaEn(WidgetTester tester, String notacion) =>
    tester.widget<CeldaWidget>(dibujoDe(notacion));

/// Las casillas dibujadas que cumplen [condicion], en notación del manual.
Set<String> celdasDibujadasDonde(WidgetTester tester, bool Function(CeldaWidget) condicion) => {
      for (final celda in tester.widgetList<CeldaWidget>(find.byType(CeldaWidget)))
        if (condicion(celda)) celda.celda.posicion.notacion,
    };

/// Verdadero si el widget de [objetivo] cabe completo a lo ancho de la pantalla.
bool cabeALoAncho(WidgetTester tester, Finder objetivo) {
  final rect = tester.getRect(objetivo);
  final ancho = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  return rect.left >= 0 && rect.right <= ancho;
}

bool habilitado(WidgetTester tester, Finder boton) =>
    tester.widget<ButtonStyleButton>(boton).onPressed != null;

/// Abre la app con la cuenta y [salas] (una sala falsa): en línea, el inicio es el
/// multijugador.
Future<void> abrirMultijugador(
  WidgetTester tester,
  SalasFalsas salas, {
  Size tamano = const Size(1000, 1400),
  bool conZonaSegura = false,
}) async {
  await abrirApp(tester, salas: salas, tamano: tamano, conZonaSegura: conZonaSegura);
  // Las salas con código están en la pestaña "Sala".
  await irALaSala(tester);
}

/// Busca partida, la acepta y entra a la sala [vista] que armó la cola: la única partida del
/// servidor que cuenta para la clasificación.
Future<void> jugarUnaPartidaDeLaCola(
  WidgetTester tester, {
  required ColaFalsa cola,
  required SalasFalsas salas,
  required VistaDeSala vista,
}) async {
  salas.vista = vista;
  cola.codigoDeLaSala = vista.codigo;
  await tocar(tester, find.byKey(const ValueKey('boton-buscar-partida')));
  cola.actual = propuestaDePrueba();
  await pasarSegundos(tester, 1);
  await tocar(tester, find.byKey(const ValueKey('boton-aceptar-partida')));
  await pasarSegundos(tester, 1);
}

/// El inicio en línea, sin sala: la barra de abajo, que está en cualquier pestaña.
final inicioEnLinea = find.byKey(const ValueKey('barra-del-inicio'));

/// Los botones de la barra de abajo.
Finder pestana(String nombre) => find.byKey(ValueKey('pestana-$nombre'));

/// Cambia a la pestaña "Sala" del inicio: ahí están crear sala y el código.
Future<void> irALaSala(WidgetTester tester) => tocar(tester, pestana('sala'));

/// Abre solo la pantalla del multijugador, sin la app alrededor, para controlar cada
/// cuánto pregunta y la hora ([ahora]).
Future<void> abrirSalaSola(
  WidgetTester tester,
  SalasFalsas salas, {
  Duration? intervalo = const Duration(seconds: 1),
  DateTime Function()? ahora,
  Size tamano = const Size(1000, 1400),
}) async {
  _superficie(tester, tamano);
  await tester.pumpWidget(
    MaterialApp(
      home: RepositoryProvider<ClienteSalas>.value(
        value: salas,
        child: PantallaMultijugador(intervalo: intervalo, ahora: ahora),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Que pase [segundos] de reloj de los tests, preguntándole a la sala cada segundo como
/// hace la app.
Future<void> pasarSegundos(WidgetTester tester, int segundos) async {
  for (var i = 0; i < segundos; i++) {
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Abre la hoja "Cómo va" de la partida (el marcador, lo que pasó y las zonas).
Future<void> abrirComoVa(WidgetTester tester) =>
    tocar(tester, find.byKey(const ValueKey('boton-como-va')));

final hojaComoVa = find.byKey(const ValueKey('hoja-como-va'));

/// [objetivo], solo dentro de la hoja "Cómo va" (detrás está la partida, con los mismos
/// nombres).
Finder enLaHoja(Finder objetivo) => find.descendant(of: hojaComoVa, matching: objetivo);

final botonCrearSala = find.byKey(const ValueKey('boton-crear-sala'));
final botonUnirse = find.byKey(const ValueKey('boton-unirse'));
final campoCodigo = find.byKey(const ValueKey('campo-codigo'));
final botonEmpezar = find.byKey(const ValueKey('boton-empezar'));
final errorDeSala = find.byKey(const ValueKey('error-de-sala'));

/// Crea una sala desde la pantalla, con [salas] contestando [vista].
Future<void> crearSala(WidgetTester tester, SalasFalsas salas, VistaDeSala vista) async {
  salas.vista = vista;
  if (botonCrearSala.evaluate().isEmpty) await irALaSala(tester);
  await tocar(tester, botonCrearSala);
}

/// Los tamaños en los que **no tiene que haber nada que desplazar**: un celular de 360×800 (el
/// de verdad, con la zona segura de arriba y de abajo) y el de 360×640.
const tamanosSinDesplazar = {
  'celular de verdad': Size(360, 800),
  'celular': Size(360, 640),
};

/// Si [objetivo] se ve entero en la pantalla, sin desplazar nada.
bool seVeEntero(WidgetTester tester, Finder objetivo) {
  final rect = tester.getRect(objetivo);
  final pantalla = tester.view.physicalSize / tester.view.devicePixelRatio;
  return rect.left >= 0 && rect.top >= 0 && rect.right <= pantalla.width && rect.bottom <= pantalla.height;
}

/// Que ninguna lista vertical de la pantalla se pueda desplazar: todo se ve de una vez. (Los
/// campos de texto de una línea tienen un desplazamiento horizontal: no cuentan.)
bool nadaSeDesplaza(WidgetTester tester) {
  for (final estado in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (estado.position.axis == Axis.vertical && estado.position.maxScrollExtent > 0.5) return false;
  }
  return true;
}

/// Pasa de página con "siguiente" de la lista [clave] hasta ver [objetivo] (como mucho 20 veces).
Future<void> irALaPaginaCon(WidgetTester tester, Finder objetivo, String clave) async {
  for (var i = 0; i < 20 && objetivo.evaluate().isEmpty; i++) {
    final siguiente = find.byKey(ValueKey('$clave-siguiente'));
    if (siguiente.evaluate().isEmpty) break;
    await tocar(tester, siguiente);
  }
}

/// Carga las letras de la app (Archivo y Archivo Black) en vez de la "Ahem" de las pruebas, que
/// pone todas las letras cuadradas y mucho más anchas: con ella, un texto que en un celular cabe
/// en dos líneas sale en cuatro. Para las pruebas de "cabe sin desplazar", que dependen de cuánto
/// miden los textos de verdad. Se llama en `setUpAll`.
Future<void> cargarLasFuentes() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> cargar(String familia, List<String> archivos) async {
    final cargador = FontLoader(familia);
    for (final archivo in archivos) {
      cargador.addFont(rootBundle.load('assets/fuentes/$archivo'));
    }
    await cargador.load();
  }

  await cargar('Archivo', ['Archivo-400.ttf', 'Archivo-600.ttf', 'Archivo-700.ttf', 'Archivo-800.ttf']);
  await cargar('ArchivoBlack', ['ArchivoBlack-Regular.ttf']);
}
