// Genera los archivos que comparten la app y el servidor (repo
// Brilliant-servidor): los mapas y casos de jugadas con la respuesta de las
// reglas en Dart. El servidor valida las jugadas del multijugador con las
// mismas reglas portadas a Python, y sus tests exigen dar lo mismo que aquí.
//
// Desde el 2026-11-20 también la tabla de puntos (`puntos.json`) y partidas
// guionadas del motor de salas de la app (`casos_de_salas.json`): el servidor
// las repite con su `Salas` y exige ver lo mismo en cada paso.
//
//   dart run tool/exportar_para_el_servidor.dart
//
// Escribe en tool/exportado/, y de ahí se copian a mano a
// Brilliant-servidor/juego/datos/. Un test de la app falla si lo que está en
// tool/exportado/ no es lo que generaría el código actual: así cambiar una
// regla sin volver a exportar no pasa desapercibido.

import 'dart:convert';
import 'dart:io';

import 'dart:math';

import 'package:brilliant/juego/validacion_jugada.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/modelo/posicion.dart';
import 'package:brilliant/modelo/tablero.dart';
import 'package:brilliant/multijugador/modelos.dart';
import 'package:brilliant/multijugador/motor/motor_de_salas.dart';
import 'package:brilliant/multijugador/motor/puntuacion.dart';

/// Cuántas partidas al azar se simulan por mapa, y cada cuántas casillas
/// anotadas se saca una foto del tablero.
const partidasPorMapa = 10;
const casillasEntreFotos = 7;
const jugadasPorFoto = 30;

// El nombre de cada tipo de zona (`nombreDelTipo`) vive en
// lib/multijugador/motor/puntuacion.dart: lo usa también el motor de salas.

/// Un generador de números al azar propio (congruencial lineal), para que los
/// archivos no cambien con la versión de Dart.
class _Azar {
  int _estado;

  _Azar(int semilla) : _estado = semilla & 0x7fffffff;

  int siguiente(int limite) {
    _estado = (_estado * 1103515245 + 12345) & 0x7fffffff;
    return (_estado >> 8) % limite;
  }

  T elegir<T>(List<T> lista) => lista[siguiente(lista.length)];
}

String generarMapas() {
  final datos = {
    'mapas': [
      for (final mapa in mapas)
        {
          'nivel': mapa.nivel,
          'iniciales': mapa.casillasIniciales,
          'zonas': [
            for (final (indice, zona) in mapa.zonas.indexed)
              {'id': indice + 1, 'tipo': nombreDelTipo(zona.tipo), 'casillas': zona.casillas},
          ],
        },
    ],
  };
  return '${const JsonEncoder.withIndent(' ').convert(datos)}\n';
}

String generarCasos() {
  final casos = <Map<String, Object>>[];
  for (final mapa in mapas) {
    for (var partida = 0; partida < partidasPorMapa; partida++) {
      final azar = _Azar(mapa.nivel * 1000 + partida);
      casos.addAll(_fotosDeUnaPartida(mapa, azar));
    }
  }
  return '${jsonEncode({'casos': casos})}\n';
}

/// Juega una partida al azar y saca fotos del tablero cada pocas casillas.
List<Map<String, Object>> _fotosDeUnaPartida(Mapa mapa, _Azar azar) {
  var tablero = _tableroInicial(mapa, azar);
  final fotos = <Map<String, Object>>[_foto(mapa, tablero, azar)];

  var anotadas = 0;
  for (var intento = 0; intento < 400; intento++) {
    final a = azar.siguiente(6) + 1;
    final b = azar.siguiente(6) + 1;
    // Se prueba con cada dado como ancla, en orden al azar.
    final orden = azar.siguiente(2) == 0 ? [(a, b), (b, a)] : [(b, a), (a, b)];
    Posicion? elegida;
    int? valor;
    for (final (ancla, aColocar) in orden) {
      final legales = [
        for (final celda in tablero.celdas)
          if (evaluarJugada(tablero, celda.posicion, ancla: ancla, valor: aColocar)
              is JugadaValida)
            celda.posicion,
      ];
      if (legales.isNotEmpty) {
        elegida = azar.elegir(legales);
        valor = aColocar;
        break;
      }
    }
    if (elegida == null) continue;

    tablero = tablero.conValor(elegida, valor!);
    anotadas++;
    if (anotadas % casillasEntreFotos == 0) fotos.add(_foto(mapa, tablero, azar));
  }
  fotos.add(_foto(mapa, tablero, azar));
  return fotos;
}

/// El tablero con un reparto al azar de los números del 1 al 6 en las casillas
/// iniciales, en el que cada número cabe en su casilla.
Tablero _tableroInicial(Mapa mapa, _Azar azar) {
  final vacio = Tablero.desdeMapa(mapa);
  final casillas = [for (final notacion in mapa.casillasIniciales) Posicion.desdeNotacion(notacion)];
  while (true) {
    final numeros = [1, 2, 3, 4, 5, 6];
    for (var i = numeros.length - 1; i > 0; i--) {
      final j = azar.siguiente(i + 1);
      final temporal = numeros[i];
      numeros[i] = numeros[j];
      numeros[j] = temporal;
    }
    final cabe = [
      for (final (i, casilla) in casillas.indexed) vacio.aceptaComoInicial(casilla, numeros[i]),
    ].every((c) => c);
    if (cabe) {
      return vacio.conValores({for (final (i, casilla) in casillas.indexed) casilla: numeros[i]});
    }
  }
}

Map<String, Object> _foto(Mapa mapa, Tablero tablero, _Azar azar) {
  final celdas = tablero.celdas.toList();
  String nombre(JugadaValida _) => 'valida';

  final jugadas = <Map<String, Object>>[];
  for (var i = 0; i < jugadasPorFoto; i++) {
    final celda = azar.elegir(celdas);
    final ancla = azar.siguiente(6) + 1;
    final valor = azar.siguiente(6) + 1;
    final resultado = evaluarJugada(tablero, celda.posicion, ancla: ancla, valor: valor);
    jugadas.add({
      'casilla': celda.posicion.notacion,
      'ancla': ancla,
      'valor': valor,
      'resultado': switch (resultado) {
        JugadaValida() => nombre(resultado),
        CasillaOcupada() => 'ocupada',
        SinVecinoConNumero() => 'sin_vecino',
        ReglaRota() => 'regla_rota',
      },
    });
  }

  return {
    'nivel': mapa.nivel,
    'valores': {
      for (final celda in celdas)
        if (celda.valor != null) celda.posicion.notacion: celda.valor!,
    },
    'jugadas': jugadas,
    // Para cada pareja (ancla, valor), si hay alguna casilla donde se pueda
    // anotar: es la regla del fin de partida.
    'hay_jugada': {
      for (var ancla = 1; ancla <= 6; ancla++)
        for (var valor = 1; valor <= 6; valor++)
          '$ancla-$valor': hayJugada(tablero, ancla: ancla, valor: valor),
    },
    // Las zonas que ya están llenas.
    'zonas_llenas': [
      for (final region in tablero.regiones)
        if (region.completada) region.identificador,
    ],
  };
}

void main() {
  final carpeta = Directory('tool/exportado')..createSync(recursive: true);
  File('${carpeta.path}/mapas.json').writeAsStringSync(generarMapas());
  File('${carpeta.path}/casos_de_jugadas.json').writeAsStringSync(generarCasos());
  File('${carpeta.path}/puntos.json').writeAsStringSync(generarPuntos());
  File('${carpeta.path}/casos_de_salas.json').writeAsStringSync(generarCasosDeSalas());
  stdout.writeln(
    'Escrito en ${carpeta.path}: mapas.json, casos_de_jugadas.json, puntos.json y '
    'casos_de_salas.json',
  );
}

// ------------------------------------------------------------ puntos.json

String generarPuntos() {
  final datos = {
    'puntos': {
      for (final MapEntry(key: nivel, value: tabla) in puntos.entries) '$nivel': tabla,
    },
    'meta_por_jugadores': {
      for (final MapEntry(key: jugadores, value: meta) in metaPorJugadores.entries)
        '$jugadores': meta,
    },
  };
  return '${const JsonEncoder.withIndent(' ').convert(datos)}\n';
}

// ------------------------------------------------------ casos_de_salas.json

/// El azar del motor de salas para estas partidas: el mismo generador de arriba, que el
/// servidor imita para barajar el reparto al azar igual (`random.shuffle` llama a
/// `nextInt(i + 1)` desde el final, como el motor).
class _AzarComoElServidor implements Random {
  final _Azar _azar;

  _AzarComoElServidor(int semilla) : _azar = _Azar(semilla);

  @override
  int nextInt(int max) => _azar.siguiente(max);

  @override
  double nextDouble() => throw UnsupportedError('El motor solo baraja con nextInt');

  @override
  bool nextBool() => throw UnsupportedError('El motor solo baraja con nextInt');
}

/// Una partida guionada: cada paso es lo que hizo un jugador, a qué hora, y lo que vio
/// después (la vista, o el error). El servidor la repite paso a paso.
class _Guion {
  final String nombre;
  final int semilla;
  final _Azar _politica;
  final _Azar _caras;
  final dados = <int>[];
  final pasos = <Map<String, Object?>>[];
  double t = 1000;
  String codigo = '';
  var _salas = 0;
  late final MotorDeSalas motor;

  _Guion(this.nombre, this.semilla)
      : _politica = _Azar(semilla * 7 + 1),
        _caras = _Azar(semilla * 13 + 5) {
    motor = MotorDeSalas(
      reloj: () => t,
      azar: _AzarComoElServidor(semilla),
      tirarDado: () {
        final cara = _caras.siguiente(6) + 1;
        dados.add(cara);
        return cara;
      },
      codigoNuevo: () => 'SALA${(++_salas).toString().padLeft(2, '0')}',
    );
  }

  Map<String, Object?> json() => {
        'nombre': nombre,
        'semilla': semilla,
        'dados': dados,
        'pasos': pasos,
      };

  /// Hace un paso de [usuario] y lo anota. Después de una acción que sale bien se pregunta
  /// la sala (como responde la API), y se guarda lo que ve si [guardar].
  Map<String, Object?>? _paso(
    String usuario,
    String accion,
    Map<String, Object?> datos,
    Object? Function() hacer, {
    bool guardar = true,
  }) {
    final paso = <String, Object?>{'t': t, 'usuario': usuario, 'accion': accion, ...datos};
    pasos.add(paso);
    try {
      final resultado = hacer();
      if (accion == 'estado') {
        final vista = resultado as Map<String, Object?>?;
        if (guardar) paso['vista'] = vista;
        return vista;
      }
      if (accion == 'rendirse' && resultado == false) {
        paso['sigue'] = false;
        return null;
      }
      final vista = motor.estado(codigo, usuario)!;
      if (guardar) paso['vista'] = vista;
      return vista;
    } on ErrorDeSala catch (error) {
      paso['error'] = {
        'codigo': error.codigo,
        'estado_http': error.estadoHttp,
        'motivo': error.motivo,
        'mensaje': error.mensaje,
      };
      return null;
    }
  }

  void crear(String usuario) {
    pasos.add({'t': t, 'usuario': usuario, 'accion': 'crear'});
    codigo = motor.crear(usuario);
    pasos.last['vista'] = motor.estado(codigo, usuario);
  }

  void unirse(String usuario, {String? otroCodigo}) {
    final elCodigo = otroCodigo ?? codigo;
    _paso(usuario, 'unirse', {'codigo': elCodigo}, () => motor.unirse(elCodigo, usuario));
  }

  void mapa(String usuario, Object? nivel) =>
      _paso(usuario, 'mapa', {'nivel': nivel}, () => motor.elegirMapa(codigo, usuario, nivel));

  void empezar(String usuario) => _paso(usuario, 'empezar', {}, () => motor.empezar(codigo, usuario));

  void preparar(String usuario, Object? valores) => _paso(
        usuario,
        'preparar',
        {'valores': valores},
        () => motor.preparar(codigo, usuario, valores),
      );

  void jugar(String usuario, Object? ronda, Object? ancla, Object? casilla) => _paso(
        usuario,
        'jugar',
        {'ronda': ronda, 'ancla': ancla, 'casilla': casilla},
        () => motor.jugar(codigo, usuario, ronda, ancla, casilla),
      );

  void pasar(String usuario, Object? ronda) =>
      _paso(usuario, 'pasar', {'ronda': ronda}, () => motor.pasar(codigo, usuario, ronda));

  void rendirse(String usuario) =>
      _paso(usuario, 'rendirse', {}, () => motor.rendirse(codigo, usuario));

  Map<String, Object?>? estado(String usuario, {bool guardar = false}) =>
      _paso(usuario, 'estado', {}, () => motor.estado(codigo, usuario), guardar: guardar);

  /// Un reparto válido al azar para el mapa [nivel].
  Map<String, int> reparto(int nivel) {
    final mapa = mapas.firstWhere((m) => m.nivel == nivel);
    final tablero = _tableroInicial(mapa, _politica);
    return {
      for (final notacion in mapa.casillasIniciales)
        notacion: tablero.celdaEn(Posicion.desdeNotacion(notacion))!.valor!,
    };
  }

  /// Arma la sala con [usuarios] (el primero es el anfitrión) en el mapa [nivel], y
  /// empieza.
  void armar(List<String> usuarios, int nivel) {
    crear(usuarios.first);
    for (final usuario in usuarios.skip(1)) {
      t += 1;
      unirse(usuario);
    }
    mapa(usuarios.first, nivel);
    empezar(usuarios.first);
  }

  /// Le toca a [usuario]: pregunta y, si tiene que jugar, juega una jugada al azar de las
  /// que puede (o pasa si no tiene). Devuelve la vista, o `null` si ya no está.
  Map<String, Object?>? turno(String usuario) {
    final vista = estado(usuario);
    if (vista == null || vista['estado'] != 'jugando') return vista;
    final yo = vista['yo']! as Map<String, Object?>;
    if (yo['estado'] != 'activo' || yo['accion'] != 'pendiente') return vista;
    final ronda = vista['ronda'];
    if (yo['puede_pasar'] == true) {
      pasar(usuario, ronda);
      return vista;
    }
    final opciones = [
      for (final jugada in (yo['jugadas']! as List).cast<Map<String, Object?>>())
        for (final casilla in jugada['casillas']! as List) (jugada['ancla'], casilla),
    ];
    final (ancla, casilla) = _politica.elegir(opciones);
    jugar(usuario, ronda, ancla, casilla);
    return vista;
  }

  /// Juega hasta que la partida termina (o [rondas] como mucho), todos de turno.
  void jugarHastaElFinal(List<String> usuarios, {int rondas = 400}) {
    for (var i = 0; i < rondas; i++) {
      for (final usuario in usuarios) {
        t += 1;
        final vista = turno(usuario);
        if (vista?['estado'] == 'terminada') return;
      }
    }
  }

  /// Al final, cada uno guarda lo que ve.
  void verTodos(List<String> usuarios) {
    for (final usuario in usuarios) {
      t += 1;
      estado(usuario, guardar: true);
    }
  }
}

String generarCasosDeSalas() => '${jsonEncode({
      'casos': [
        for (final mapa in mapas) _partidaEntera(mapa.nivel).json(),
        _rendirseYElAnfitrion().json(),
        _desconexion().json(),
        _tiemposVencidos().json(),
        _lobbyYErrores().json(),
      ],
    })}\n';

/// Una partida entera en el mapa [nivel], con jugadas al azar, hasta que termina.
_Guion _partidaEntera(int nivel) {
  final usuarios = nivel == 3 ? ['ana', 'beto', 'carla'] : ['ana', 'beto'];
  final guion = _Guion('partida_entera_nivel_$nivel', 100 + nivel)..armar(usuarios, nivel);
  for (final usuario in usuarios) {
    guion
      ..t += 1
      ..preparar(usuario, guion.reparto(nivel));
  }
  guion
    ..jugarHastaElFinal(usuarios)
    ..verTodos(usuarios);
  return guion;
}

/// Tres jugadores: uno que no es el anfitrión se rinde y la partida sigue; después se
/// rinde el anfitrión y ganan los demás.
_Guion _rendirseYElAnfitrion() {
  const usuarios = ['ana', 'beto', 'carla'];
  final guion = _Guion('rendirse_y_el_anfitrion', 201)..armar(usuarios, 2);
  for (final usuario in usuarios) {
    guion
      ..t += 1
      ..preparar(usuario, guion.reparto(2));
  }
  guion
    ..jugarHastaElFinal(usuarios, rondas: 2)
    ..t += 1
    ..rendirse('carla')
    ..rendirse('carla')
    ..jugarHastaElFinal(['ana', 'beto'], rondas: 2)
    ..t += 1
    ..rendirse('ana')
    ..verTodos(usuarios);
  return guion;
}

/// Dos jugadores: uno deja de preguntar y, pasados los 10 s, queda fuera y gana el otro.
_Guion _desconexion() {
  const usuarios = ['ana', 'beto'];
  final guion = _Guion('desconexion', 301)..armar(usuarios, 1);
  for (final usuario in usuarios) {
    guion
      ..t += 1
      ..preparar(usuario, guion.reparto(1));
  }
  guion.jugarHastaElFinal(usuarios, rondas: 3);
  for (var i = 0; i < 7; i++) {
    guion
      ..t += 2
      ..estado('ana', guardar: true);
  }
  guion.verTodos(usuarios);
  return guion;
}

/// Tres jugadores en el mapa 4: solo el anfitrión reparte, y a los 60 s se reparte al azar
/// a los demás (barajando como el servidor); después vence una ronda.
_Guion _tiemposVencidos() {
  const usuarios = ['ana', 'beto', 'carla'];
  final guion = _Guion('tiempos_vencidos', 401)..armar(usuarios, 4);
  guion
    ..t += 1
    ..preparar('ana', guion.reparto(4));
  for (var i = 0; i < 31; i++) {
    guion.t += 2;
    for (final usuario in usuarios) {
      guion.estado(usuario, guardar: i == 30);
    }
  }
  // Juega solo el anfitrión: a los 60 s, los demás pasan.
  guion
    ..t += 1
    ..turno('ana');
  for (var i = 0; i < 31; i++) {
    guion.t += 2;
    for (final usuario in usuarios) {
      guion.estado(usuario, guardar: i == 30);
    }
  }
  guion
    ..jugarHastaElFinal(usuarios, rondas: 3)
    ..verTodos(usuarios);
  return guion;
}

/// El lobby y los pedidos que se rechazan, cada uno con su código y su mensaje. El reloj
/// avanza medio segundo por paso, y beto pregunta en cada uno: así nadie queda fuera por
/// no preguntar, que no es lo que se prueba aquí.
_Guion _lobbyYErrores() {
  final guion = _Guion('lobby_y_errores', 501)..crear('ana');
  var conBeto = false;
  void paso(void Function() hacer) {
    guion.t += 0.5;
    hacer();
    if (conBeto) guion.estado('beto');
  }

  paso(() => guion.unirse('beto'));
  conBeto = true;
  paso(() => guion.unirse('beto'));
  paso(() => guion.unirse('carla', otroCodigo: 'NOEXISTE'));
  paso(() => guion.unirse('carla'));
  paso(() => guion.empezar('beto'));
  paso(() => guion.mapa('beto', 3));
  for (final nivel in [9, '2', true, null]) {
    paso(() => guion.mapa('ana', nivel));
  }
  paso(() => guion.mapa('ana', 4));
  paso(() => guion.rendirse('carla'));
  paso(() => guion.preparar('ana', guion.reparto(4)));
  paso(() => guion.empezar('ana'));
  paso(() => guion.empezar('ana'));
  paso(() => guion.mapa('ana', 2));
  paso(() => guion.preparar('ana', {'E1': 4}));
  paso(() => guion.preparar('ana', {'E1': 4, 'C3': 6, 'F3': 2, 'A4': 3, 'E6': 5, 'B7': 5}));
  paso(() => guion.preparar('ana', {'E1': 3, 'C3': 1, 'F3': 2, 'A4': 4, 'E6': 5, 'B7': 6}));
  paso(() => guion.preparar('ana', {'E1': 4, 'C3': 6, 'F3': 2, 'A4': 3, 'E6': 5, 'B7': 1}));
  paso(() => guion.preparar('ana', guion.reparto(4)));
  paso(() => guion.jugar('ana', 1, 1, 'D1'));
  paso(() => guion.preparar('beto', guion.reparto(4)));

  guion.t += 0.5;
  final vista = guion.estado('ana', guardar: true)!;
  final ronda = vista['ronda'];
  final dados = (vista['dados']! as List).cast<int>();
  final a = dados.first;
  final noSalio = [for (var d = 1; d <= 6; d++) d].firstWhere((d) => !dados.contains(d));
  for (final dado in [noSalio, 0, '1', null]) {
    paso(() => guion.jugar('ana', ronda, dado, 'D1'));
  }
  for (final casilla in ['Z9', 'D10', '', null]) {
    paso(() => guion.jugar('ana', ronda, a, casilla));
  }
  paso(() => guion.jugar('ana', 99, a, 'D1'));
  // Una casilla inicial (ocupada) y una lejos de todo.
  paso(() => guion.jugar('ana', ronda, a, 'E1'));
  paso(() => guion.jugar('ana', ronda, a, 'G7'));
  paso(() => guion.pasar('ana', ronda));
  paso(() => guion.turno('ana'));
  paso(() => guion.jugar('ana', ronda, a, 'A1'));
  paso(() => guion.estado('zoe'));
  paso(() => guion.rendirse('ana'));
  paso(() => guion.rendirse('ana'));
  guion.verTodos(['ana', 'beto']);

  // Y una sala que cierra el anfitrión en el lobby.
  conBeto = false;
  paso(() => guion.crear('dani'));
  paso(() => guion.unirse('eva'));
  paso(() => guion.rendirse('dani'));
  paso(() => guion.estado('eva', guardar: true));
  return guion;
}
