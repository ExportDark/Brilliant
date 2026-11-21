import 'dart:math';

import '../../juego/validacion_jugada.dart' as validacion;
import '../../modelo/mapa.dart';
import '../../modelo/posicion.dart';
import '../../modelo/tablero.dart';
import '../modelos.dart';
import 'puntuacion.dart' as puntuacion;

/// Las salas del multijugador, dentro de la app: el lobby, la preparación, las rondas, los
/// puntos y las salidas. Es un port fiel de `salas/dominio.py` del servidor, con los mismos
/// estados, códigos y mensajes, y la misma vista para cada jugador (la que la app lee con
/// `VistaDeSala.desdeJson`). Una prueba de paridad exige que den lo mismo
/// (`tool/exportado/casos_de_salas.json`).
///
/// Sirve para lo que corre en el celular (sin conexión): la partida contra bots y el
/// celular que hace de anfitrión en la WiFi. Nada de esto le habla al servidor.
///
/// Igual que en Python, el tiempo lo mueve una sola función, `_actualizar`, que corre al
/// inicio de cada pedido con la hora de un [reloj] que los tests cambian. Con
/// [TiemposDeSala.sinLimites] no vence nada: ni la ronda, ni el reparto, ni nadie queda
/// fuera por no preguntar (contra bots, que esperan al jugador).
class MotorDeSalas {
  static const maximoDeJugadores = 6;
  static const minimoParaEmpezar = 2;
  static const segundosParaLimpiar = 600.0;

  /// Sin los caracteres que se confunden al dictar un código: 0 y O, 1, I y L.
  static const alfabetoDelCodigo = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const largoDelCodigo = 6;

  final TiemposDeSala tiempos;
  final double Function() _reloj;
  final Random _azar;
  final int Function() _tirarDado;
  final String Function() _codigoNuevo;
  final _salas = <String, _Sala>{};

  /// [reloj] da la hora en segundos (monótona: no salta si el teléfono cambia su hora);
  /// [tirarDado], cada dado; [azar], el reparto al azar de quien no repartió a tiempo;
  /// [codigoNuevo], el código de cada sala. Sin ellos, de verdad; los tests los fijan.
  MotorDeSalas({
    this.tiempos = const TiemposDeSala(),
    double Function()? reloj,
    Random? azar,
    int Function()? tirarDado,
    String Function()? codigoNuevo,
  })  : _reloj = reloj ?? _cronometro(),
        _azar = azar ?? Random(),
        _tirarDado = tirarDado ?? _dado(azar ?? Random()),
        _codigoNuevo = codigoNuevo ?? _codigoAlAzar;

  static double Function() _cronometro() {
    final cronometro = Stopwatch()..start();
    return () => cronometro.elapsedMicroseconds / 1e6;
  }

  static int Function() _dado(Random azar) => () => azar.nextInt(6) + 1;

  static final _seguro = Random.secure();

  /// Con el azar seguro, como `secrets` en Python: un código no se adivina sabiendo los
  /// anteriores.
  static String _codigoAlAzar() => String.fromCharCodes([
        for (var i = 0; i < largoDelCodigo; i++)
          alfabetoDelCodigo.codeUnitAt(_seguro.nextInt(alfabetoDelCodigo.length)),
      ]);

  // -------------------------------------------------------------------- lobby

  /// Crea una sala con [usuario] de anfitrión. Devuelve su código.
  String crear(String usuario) {
    final ahora = _reloj();
    _limpiar(ahora);
    _exigirSinSala(usuario, ahora);
    var codigo = _codigoNuevo();
    while (_salas.containsKey(codigo)) {
      codigo = _codigoNuevo();
    }
    final sala = _Sala(codigo: codigo, anfitrion: usuario);
    sala.jugadores[usuario] = _Jugador(usuario, ahora);
    _salas[codigo] = sala;
    return codigo;
  }

  /// [usuario] entra a la sala [codigo]. Con [bot], es un bot: lo juega la app.
  void unirse(Object? codigo, String usuario, {bool bot = false}) {
    final ahora = _reloj();
    final sala = _sala(codigo, ahora);
    final yaEsta = sala.jugadores[usuario];
    if (yaEsta != null && yaEsta.estado == _activo) {
      throw _error('ya_estas_en_la_sala', 'Todavía estás en esa sala. Espera unos segundos.', 409);
    }
    if (sala.estado != _esperando) {
      throw _error('ya_empezo', 'La partida ya empezó o terminó.', 409);
    }
    _exigirSinSala(usuario, ahora);
    if (sala.jugadores.length >= maximoDeJugadores) {
      throw _error('sala_llena', 'La sala ya tiene $maximoDeJugadores jugadores.', 409);
    }
    sala.jugadores[usuario] = _Jugador(usuario, ahora, bot: bot);
    sala.cambio();
  }

  void elegirMapa(Object? codigo, String usuario, Object? nivel) {
    final ahora = _reloj();
    final (sala, _) = _miembro(codigo, usuario, ahora);
    _exigirAnfitrion(sala, usuario);
    if (sala.estado != _esperando) {
      throw _error('estado_incorrecto', 'El mapa solo se elige antes de empezar.', 409);
    }
    if (nivel is! int || !_mapas.containsKey(nivel)) {
      throw _error('mapa_invalido', 'Ese mapa no existe.');
    }
    if (sala.nivel != nivel) {
      sala.nivel = nivel;
      sala.cambio();
    }
  }

  void empezar(Object? codigo, String usuario) {
    final ahora = _reloj();
    final (sala, _) = _miembro(codigo, usuario, ahora);
    _exigirAnfitrion(sala, usuario);
    if (sala.estado != _esperando) {
      throw _error('estado_incorrecto', 'La partida ya empezó.', 409);
    }
    if (sala.activos.length < minimoParaEmpezar) {
      throw _error(
        'pocos_jugadores',
        'Hacen falta al menos $minimoParaEmpezar jugadores para empezar.',
        409,
      );
    }
    sala.estado = _preparando;
    sala.meta = puntuacion.metaPara(sala.activos.length);
    sala.limite = _mas(ahora, tiempos.segundosDePreparacion);
    for (final jugador in sala.jugadores.values) {
      jugador.tablero = _TableroDeJuego(sala.nivel);
    }
    sala.cambio();
  }

  /// Salirse de la sala. En el lobby, simplemente sale (si es el anfitrión, la sala se
  /// cierra); en la partida, queda fuera y los demás siguen. Devuelve si quien pidió sigue
  /// teniendo qué ver: `false` al salir del lobby (o al cerrarlo el anfitrión).
  bool rendirse(Object? codigo, String usuario) {
    final ahora = _reloj();
    final (sala, jugador) = _miembro(codigo, usuario, ahora);
    if (sala.estado == _esperando) {
      _salirDelLobby(sala, usuario, ahora);
    } else if ((sala.estado == _preparando || sala.estado == _jugando) &&
        jugador.estado == _activo) {
      jugador.estado = _seRindio;
      sala.cambio();
      _actualizar(sala, ahora);
    }
    final cerroElLobby = sala.motivo == _salaCerrada && usuario == sala.anfitrion;
    return sala.jugadores.containsKey(usuario) && !cerroElLobby;
  }

  // -------------------------------------------------------------- preparación

  /// Los números iniciales: del 1 al 6, uno en cada casilla inicial del mapa.
  void preparar(Object? codigo, String usuario, Object? valores) {
    final ahora = _reloj();
    final (sala, jugador) = _miembro(codigo, usuario, ahora);
    if (sala.estado != _preparando) {
      throw _error('estado_incorrecto', 'Ahora no se están repartiendo números.', 409);
    }
    _exigirActivo(jugador);
    if (jugador.preparado) throw _error('ya_preparaste', 'Ya repartiste tus números.', 409);

    final iniciales = _mapas[sala.nivel]!.casillasIniciales;
    final reparto = _validarReparto(jugador.tablero!, iniciales, valores);
    for (final casilla in iniciales) {
      jugador.tablero!.poner(casilla, reparto[casilla]!);
    }
    jugador.preparado = true;
    sala.cambio();
    _actualizar(sala, ahora);
  }

  static Map<String, int> _validarReparto(
    _TableroDeJuego tablero,
    List<String> iniciales,
    Object? valores,
  ) {
    if (valores is! Map ||
        valores.length != iniciales.length ||
        !valores.keys.every(iniciales.contains)) {
      throw _error(
        'preparacion_invalida',
        'Hay que dar un número para cada casilla inicial.',
        400,
        'casillas',
      );
    }
    final numeros = valores.values.toList();
    if (numeros.any((n) => n is! int) ||
        !_sonDelUnoAlSeis([for (final n in numeros) n as int])) {
      throw _error(
        'preparacion_invalida',
        'Tienen que ser los números del 1 al 6, sin repetir.',
        400,
        'numeros',
      );
    }
    final reparto = {for (final MapEntry(:key, :value) in valores.entries) key as String: value as int};
    for (final MapEntry(key: casilla, value: numero) in reparto.entries) {
      if (!tablero.aceptaComoInicial(casilla, numero)) {
        throw _error('preparacion_invalida', 'El $numero no cabe ahí.', 400, 'zona');
      }
    }
    return reparto;
  }

  static bool _sonDelUnoAlSeis(List<int> numeros) {
    final ordenados = [...numeros]..sort();
    return ordenados.length == 6 &&
        [for (var i = 0; i < 6; i++) ordenados[i] == i + 1].every((igual) => igual);
  }

  // ---------------------------------------------------------------- la partida

  /// Anota el otro dado en [casilla], pegada a una casilla con el número del dado ancla,
  /// [dadoAncla].
  void jugar(Object? codigo, String usuario, Object? ronda, Object? dadoAncla, Object? casilla) {
    final ahora = _reloj();
    final (sala, jugador) = _miembro(codigo, usuario, ahora);
    _exigirRonda(sala, jugador, ronda);
    final (a, b) = sala.dados!;
    if (dadoAncla is! int || (dadoAncla != a && dadoAncla != b)) {
      throw _error('dado_invalido', 'Ese número no salió en los dados.');
    }
    if (!_casillaValida(casilla)) throw _error('casilla_invalida', 'Esa casilla no existe.');
    final laCasilla = casilla as String;

    final valor = dadoAncla == a ? b : a;
    final resultado = jugador.tablero!.evaluar(laCasilla, dadoAncla, valor);
    if (resultado != 'valida') {
      throw _error('jugada_invalida', 'Ahí no se puede anotar.', 400, resultado);
    }
    jugador.tablero!.poner(laCasilla, valor);
    jugador.jugadas[sala.ronda] = laCasilla;
    jugador.accion = _coloco;
    sala.cambio();
    _actualizar(sala, ahora);
  }

  /// Pasar el turno. Solo se puede si con esta tirada no hay jugada, con ninguno de los dos
  /// dados como ancla.
  void pasar(Object? codigo, String usuario, Object? ronda) {
    final ahora = _reloj();
    final (sala, jugador) = _miembro(codigo, usuario, ahora);
    _exigirRonda(sala, jugador, ronda);
    final (a, b) = sala.dados!;
    if (jugador.tablero!.hayJugada(a, b) || jugador.tablero!.hayJugada(b, a)) {
      throw _error('tienes_jugada', 'Con esta tirada sí tienes dónde anotar.', 409);
    }
    jugador.accion = _paso;
    sala.cambio();
    _actualizar(sala, ahora);
  }

  void _exigirRonda(_Sala sala, _Jugador jugador, Object? ronda) {
    if (sala.estado != _jugando) {
      throw _error('estado_incorrecto', 'La partida no está en juego.', 409);
    }
    _exigirActivo(jugador);
    if (ronda is! int || ronda != sala.ronda) {
      throw _error('ronda_incorrecta', 'Esa ronda ya pasó.', 409);
    }
    if (jugador.accion != _pendiente) throw _error('ya_jugaste', 'Ya jugaste esta ronda.', 409);
  }

  // -------------------------------------------------------------------- estado

  /// Lo que ve [usuario] de la sala, como el JSON de `GET /salas/<código>/`, o `null` si
  /// no cambió desde [version]. Preguntar cuenta como estar conectado.
  Map<String, Object?>? estado(Object? codigo, String usuario, {int? version}) {
    final ahora = _reloj();
    final sala = _sala(codigo, ahora, actualizar: false);
    final jugador = sala.jugadores[usuario];
    if (jugador == null) throw _error('no_eres_parte', 'No estás en esta sala.', 403);
    if (jugador.estado == _activo) jugador.ultimoContacto = ahora;
    _actualizar(sala, ahora);
    if (version != null && version == sala.version) return null;
    return _vista(sala, jugador, ahora);
  }

  /// Si a [usuario] le toca hacer algo ahora: repartir sus números, o jugar la ronda. Lo
  /// pregunta el conductor de los bots cada vez que la pantalla pregunta, sin armar la
  /// vista entera. Como [estado], cuenta como estar conectado.
  bool leToca(Object? codigo, String usuario) {
    final ahora = _reloj();
    final sala = _sala(codigo, ahora, actualizar: false);
    final jugador = sala.jugadores[usuario];
    if (jugador == null) return false;
    if (jugador.estado == _activo) jugador.ultimoContacto = ahora;
    _actualizar(sala, ahora);
    if (jugador.estado != _activo) return false;
    return switch (sala.estado) {
      _preparando => !jugador.preparado,
      _jugando => jugador.accion == _pendiente,
      _ => false,
    };
  }

  /// El código de la sala en la que está [usuario] ahora, si está en alguna.
  String? salaDe(String usuario) => _salaActivaDe(usuario, _reloj())?.codigo;

  /// Los jugadores de la sala [codigo] que son bots, con su estado actual.
  List<String> botsDe(String codigo) => [
        for (final jugador in _salas[codigo]?.jugadores.values ?? const <_Jugador>[])
          if (jugador.bot) jugador.usuario,
      ];

  // ------------------------------------------------------------------ el tiempo

  /// Mueve la sala hasta donde llega con la hora [ahora]: desconectados, salidas, tiempos
  /// vencidos y rondas completas. Es lo único que mueve el tiempo.
  void _actualizar(_Sala sala, double ahora) {
    for (var i = 0; i < 1000; i++) {
      if (!_unPaso(sala, ahora)) return;
    }
  }

  /// Hace una cosa pendiente. Verdadero si hizo algo (y hay que volver a mirar).
  bool _unPaso(_Sala sala, double ahora) {
    if (sala.estado == _terminada) return false;

    final desconectar = tiempos.segundosParaDesconectar;
    if (desconectar != null) {
      for (final jugador in sala.jugadores.values.toList()) {
        if (jugador.estado == _activo && ahora - jugador.ultimoContacto > desconectar) {
          if (sala.estado == _esperando) {
            _salirDelLobby(sala, jugador.usuario, ahora);
          } else {
            jugador.estado = _desconectado;
            sala.cambio();
          }
          return true;
        }
      }
    }

    if (sala.estado == _esperando) return false;

    if (_aplicarSalidas(sala, ahora)) return true;

    if (sala.estado == _preparando) {
      final limite = sala.limite;
      final vencida = limite != null && ahora >= limite;
      if (vencida) {
        for (final jugador in sala.activos) {
          if (!jugador.preparado) _repartirAlAzar(sala, jugador);
        }
      }
      if (vencida || sala.activos.every((j) => j.preparado)) {
        sala.estado = _jugando;
        _siguienteRonda(sala, ahora);
        sala.cambio();
        return true;
      }
      return false;
    }

    // JUGANDO
    final limite = sala.limite;
    if (limite != null && ahora >= limite) {
      for (final jugador in sala.activos) {
        if (jugador.accion == _pendiente) jugador.accion = _paso;
      }
      sala.cambio();
    }
    if (sala.activos.every((j) => j.accion != _pendiente)) {
      _cerrarRonda(sala, ahora);
      return true;
    }
    return false;
  }

  /// Las reglas de salida. Se va el anfitrión: ganan los demás. Queda uno solo: gana. No
  /// queda nadie: nadie gana.
  bool _aplicarSalidas(_Sala sala, double ahora) {
    final activos = sala.activos;
    if (activos.isEmpty) {
      _terminar(sala, _todosSeFueron, [], ahora);
      return true;
    }
    if (sala.jugadores[sala.anfitrion]!.estado != _activo) {
      _terminar(sala, _anfitrionSeFue, [for (final j in activos) j.usuario], ahora);
      return true;
    }
    if (activos.length == 1) {
      _terminar(sala, _ultimoJugador, [activos.single.usuario], ahora);
      return true;
    }
    return false;
  }

  void _terminar(_Sala sala, String motivo, List<String> ganadores, double ahora) {
    sala
      ..estado = _terminada
      ..motivo = motivo
      ..ganadores = ganadores
      ..terminadaEn = ahora
      ..limite = null
      ..cambio();
  }

  void _salirDelLobby(_Sala sala, String usuario, double ahora) {
    if (usuario == sala.anfitrion) {
      // Sin anfitrión no hay quien empiece: la sala se cierra. No hubo partida, así que no
      // es "ganan los demás".
      _terminar(sala, _salaCerrada, [], ahora);
      return;
    }
    sala.jugadores.remove(usuario);
    sala.cambio();
  }

  // -------------------------------------------------------------------- rondas

  /// Tira los dados de la ronda que sigue, o termina la partida si ya nadie puede jugar.
  /// Los que no tienen jugada con la tirada pasan solos; si pasan todos, se tira otra vez.
  void _siguienteRonda(_Sala sala, double ahora) {
    for (var i = 0; i < 1000; i++) {
      final activos = sala.activos;
      if (activos.every((j) => j.tablero!.lleno || !j.tablero!.hayJugadaPosible())) {
        final motivo = activos.every((j) => j.tablero!.lleno) ? _tableroLleno : _sinJugadas;
        _terminar(sala, motivo, _ganadoresPorPuntos(sala), ahora);
        return;
      }

      sala.ronda += 1;
      final a = _tirarDado();
      final b = _tirarDado();
      sala.dados = (a, b);
      sala.limite = _mas(ahora, tiempos.segundosPorRonda);
      for (final jugador in activos) {
        final sinJugada = !(jugador.tablero!.hayJugada(a, b) || jugador.tablero!.hayJugada(b, a));
        jugador.accion = sinJugada ? _paso : _pendiente;
      }
      if (activos.any((j) => j.accion == _pendiente)) return;
    }
    _terminar(sala, _sinJugadas, _ganadoresPorPuntos(sala), ahora);
  }

  /// Todos jugaron: se reparten los puestos de las zonas que se llenaron en esta ronda. Si
  /// alguien llegó a la meta, la partida termina; si no, empieza la siguiente.
  void _cerrarRonda(_Sala sala, double ahora) {
    _repartirPuestos(sala);
    sala.cambio();
    if (_alguienLlegoALaMeta(sala)) {
      // Si llegaron varios en la misma ronda, gana el que más puntos tiene (y si empatan,
      // el de más primeros puestos), como siempre.
      _terminar(sala, _metaAlcanzada, _ganadoresPorPuntos(sala), ahora);
      return;
    }
    _siguienteRonda(sala, ahora);
  }

  /// Si algún jugador que sigue en la partida llegó a la meta. Los que se fueron no
  /// cuentan, aunque tengan más puntos.
  static bool _alguienLlegoALaMeta(_Sala sala) {
    final meta = sala.meta;
    return meta != null && sala.activos.any((j) => j.puntos >= meta);
  }

  void _repartirPuestos(_Sala sala) {
    for (final zona in _zonasDe(sala.nivel)) {
      final tomados = sala.puestos.putIfAbsent(zona.id, () => []);
      final ya = {for (final p in tomados) p.usuario};
      // Solo los que siguen en la partida: quien anotó y se fue antes de que terminara la
      // ronda no se lleva el puesto (ni corre a los demás un lugar).
      final nuevos = [
        for (final j in sala.activos)
          if (j.tablero != null && !ya.contains(j.usuario) && j.tablero!.zonaLlena(zona)) j,
      ];
      if (nuevos.isEmpty) continue;
      // Todos los que la llenaron en esta ronda toman el mismo puesto.
      final puesto = puntuacion.puestoQueSigue(tomados.length);
      final puntos = puntuacion.puntosDelPuesto(sala.nivel, zona.tipo, puesto);
      for (final jugador in nuevos) {
        tomados.add(_Puesto(jugador.usuario, puesto, sala.ronda));
        jugador.zonas[zona.id] = (puesto, sala.ronda);
        jugador.puntos += puntos;
        if (puesto == 1) jugador.primeros += 1;
      }
    }
  }

  /// Quien más puntos suma, y si empatan, quien más primeros puestos tenga. Si siguen
  /// empatados, ganan todos los empatados. Solo ganan los que siguen en la partida.
  static List<String> _ganadoresPorPuntos(_Sala sala) {
    final activos = sala.activos;
    if (activos.isEmpty) return [];
    var mejor = activos.first;
    for (final j in activos) {
      if (_comparar(j, mejor) > 0) mejor = j;
    }
    return [
      for (final j in activos)
        if (j.puntos == mejor.puntos && j.primeros == mejor.primeros) j.usuario,
    ];
  }

  static int _comparar(_Jugador a, _Jugador b) =>
      a.puntos != b.puntos ? a.puntos.compareTo(b.puntos) : a.primeros.compareTo(b.primeros);

  /// Un reparto al azar en el que cada número cabe en su casilla. Baraja como Python
  /// (Fisher-Yates desde el final), así un azar fijo da lo mismo de los dos lados.
  void _repartirAlAzar(_Sala sala, _Jugador jugador) {
    final iniciales = _mapas[sala.nivel]!.casillasIniciales;
    var numeros = [1, 2, 3, 4, 5, 6];
    for (var intento = 0; intento < 1000; intento++) {
      numeros = [1, 2, 3, 4, 5, 6];
      for (var i = numeros.length - 1; i > 0; i--) {
        final j = _azar.nextInt(i + 1);
        final temporal = numeros[i];
        numeros[i] = numeros[j];
        numeros[j] = temporal;
      }
      final cabe = [
        for (final (i, casilla) in iniciales.indexed)
          jugador.tablero!.aceptaComoInicial(casilla, numeros[i]),
      ].every((c) => c);
      if (cabe) break;
    }
    for (final (i, casilla) in iniciales.indexed) {
      jugador.tablero!.poner(casilla, numeros[i]);
    }
    jugador.preparado = true;
  }

  // -------------------------------------------------------------------- vistas

  /// Lo que ve [jugador]. De sí mismo, su tablero y sus jugadas; de los demás, solo lo
  /// público. Nunca el tablero de otro.
  Map<String, Object?> _vista(_Sala sala, _Jugador jugador, double ahora) {
    final limite = sala.limite;
    return {
      'codigo': sala.codigo,
      'version': sala.version,
      'estado': sala.estado,
      'nivel': sala.nivel,
      'anfitrion': sala.anfitrion,
      'ronda': sala.ronda,
      // En el lobby, la que tocaría con los que ya entraron; desde que empieza, la fija.
      'meta': sala.meta ?? puntuacion.metaPara(sala.activos.length),
      'dados': sala.dados != null && sala.estado == _jugando
          ? [sala.dados!.$1, sala.dados!.$2]
          : null,
      'segundos_restantes': limite == null ? null : max(0.0, _unDecimal(limite - ahora)),
      'yo': _vistaDeMi(sala, jugador),
      'jugadores': [
        for (final j in sala.jugadores.values)
          {
            'usuario': j.usuario,
            'estado': j.estado,
            'anfitrion': j.usuario == sala.anfitrion,
            'listo': switch (sala.estado) {
              _preparando => j.preparado,
              _jugando => j.accion != _pendiente,
              _ => false,
            },
            'puntos': j.puntos,
            'primeros': j.primeros,
            'zonas': j.zonas.keys.toList()..sort(),
            ..._tableroPublico(sala, j),
            // Solo los bots lo llevan: el servidor no los tiene.
            if (j.bot) 'bot': true,
          },
      ],
      'zonas': [for (final zona in _zonasDe(sala.nivel)) _vistaDeZona(sala, zona)],
      'resultado': sala.estado == _terminada ? _resultado(sala) : null,
    };
  }

  /// Redondea a un decimal, como `round(x, 1)` de Python con los tiempos de la partida.
  static double _unDecimal(double x) => (x * 10).round() / 10;

  /// Lo que todos ven del tablero de [jugador]: qué casillas tiene ocupadas (`ocupadas`),
  /// con qué número (`numeros`, desde el 2026-11-21) y cuál ocupó en la última ronda que
  /// terminó (`ultima`). La de la ronda en curso no se ve, ni su número, hasta que la
  /// ronda termina; en la preparación no se ve nada (el reparto es secreto); al terminar
  /// la partida, todo.
  static Map<String, Object?> _tableroPublico(_Sala sala, _Jugador jugador) {
    final tablero = jugador.tablero;
    if (tablero == null || sala.estado == _esperando || sala.estado == _preparando) {
      return {'ocupadas': <String>[], 'numeros': <String, int>{}, 'ultima': null};
    }
    final String? oculta;
    final String? ultima;
    if (sala.estado == _jugando) {
      oculta = jugador.jugadas[sala.ronda];
      ultima = jugador.jugadas[sala.ronda - 1];
    } else {
      oculta = null;
      ultima = jugador.jugadas[sala.ronda];
    }
    final visibles = [
      for (final c in tablero.valores.keys)
        if (c != oculta) c,
    ]..sort();
    return {
      'ocupadas': visibles,
      'numeros': {for (final c in visibles) c: tablero.valores[c]},
      'ultima': ultima,
    };
  }

  Map<String, Object?> _vistaDeMi(_Sala sala, _Jugador jugador) {
    final tablero = jugador.tablero;
    final jugadas = <Map<String, Object?>>[];
    var puedePasar = false;
    if (sala.estado == _jugando && jugador.estado == _activo && jugador.accion == _pendiente) {
      final (a, b) = sala.dados!;
      final combinaciones = a == b ? [(a, b)] : [(a, b), (b, a)];
      for (final (ancla, valor) in combinaciones) {
        jugadas.add({
          'ancla': ancla,
          'valor': valor,
          'casillas': tablero!.jugadasLegales(ancla, valor),
        });
      }
      jugadas.sort((x, y) => (x['ancla'] as int).compareTo(y['ancla'] as int));
      puedePasar = !jugadas.any((j) => (j['casillas'] as List).isNotEmpty);
    }
    return {
      'usuario': jugador.usuario,
      'estado': jugador.estado,
      'preparado': jugador.preparado,
      'accion': jugador.accion,
      'tablero': tablero == null ? <String, int>{} : {...tablero.valores},
      'iniciales': [..._mapas[sala.nivel]!.casillasIniciales],
      'jugadas': jugadas,
      'puede_pasar': puedePasar,
    };
  }

  static Map<String, Object?> _vistaDeZona(_Sala sala, _Zona zona) {
    final tomados = sala.puestos[zona.id] ?? const <_Puesto>[];
    final siguiente = puntuacion.puestoQueSigue(tomados.length);
    final agotada = puntuacion.agotada(tomados.length);
    return {
      'id': zona.id,
      'tipo': zona.tipo,
      'color': puntuacion.colorDe(zona.tipo),
      'casillas': [...zona.casillas],
      'puestos': [
        for (final p in tomados) {'usuario': p.usuario, 'puesto': p.puesto, 'ronda': p.ronda},
      ],
      'agotada': agotada,
      'puntos_siguiente':
          agotada ? 0 : puntuacion.puntosDelPuesto(sala.nivel, zona.tipo, siguiente),
      // Lo que paga cada puesto (1.º, 2.º, 3.º), para que la app los muestre todos.
      'puntos_por_puesto': [
        for (var puesto = 1; puesto <= puntuacion.puestosQuePagan; puesto++)
          puntuacion.puntosDelPuesto(sala.nivel, zona.tipo, puesto),
      ],
    };
  }

  static Map<String, Object?> _resultado(_Sala sala) {
    // Como `sorted(..., reverse=True)` de Python, que es estable: los empatados quedan en
    // el orden en que entraron.
    final jugadores = sala.jugadores.values.toList();
    final orden = [for (var i = 0; i < jugadores.length; i++) i]..sort((x, y) {
        final a = jugadores[x];
        final b = jugadores[y];
        final activoA = a.estado == _activo ? 1 : 0;
        final activoB = b.estado == _activo ? 1 : 0;
        if (activoA != activoB) return activoB.compareTo(activoA);
        final porPuntos = _comparar(b, a);
        return porPuntos != 0 ? porPuntos : x.compareTo(y);
      });
    return {
      'motivo': sala.motivo,
      'ganadores': [...sala.ganadores],
      'ranking': [
        for (final i in orden)
          {
            'usuario': jugadores[i].usuario,
            'estado': jugadores[i].estado,
            'puntos': jugadores[i].puntos,
            'primeros': jugadores[i].primeros,
          },
      ],
    };
  }

  // ----------------------------------------------------------------- ayudantes

  _Sala _sala(Object? codigo, double ahora, {bool actualizar = true}) {
    final sala = codigo is String ? _salas[codigo.trim().toUpperCase()] : null;
    if (sala == null) throw _error('sala_no_existe', 'No hay ninguna sala con ese código.', 404);
    if (actualizar) _actualizar(sala, ahora);
    return sala;
  }

  (_Sala, _Jugador) _miembro(Object? codigo, String usuario, double ahora) {
    // Hablarle a la sala cuenta como estar conectado, igual que preguntar (`estado`): el
    // contacto se anota antes de mirar quién se desconectó.
    final sala = _sala(codigo, ahora, actualizar: false);
    final jugador = sala.jugadores[usuario];
    if (jugador == null) throw _error('no_eres_parte', 'No estás en esta sala.', 403);
    if (jugador.estado == _activo) jugador.ultimoContacto = ahora;
    _actualizar(sala, ahora);
    return (sala, jugador);
  }

  static void _exigirAnfitrion(_Sala sala, String usuario) {
    if (sala.anfitrion != usuario) {
      throw _error('no_eres_anfitrion', 'Solo el anfitrión puede hacer eso.', 403);
    }
  }

  static void _exigirActivo(_Jugador jugador) {
    if (jugador.estado != _activo) throw _error('no_activo', 'Ya no estás en la partida.', 409);
  }

  _Sala? _salaActivaDe(String usuario, double ahora) {
    for (final sala in _salas.values.toList()) {
      if (!sala.jugadores.containsKey(usuario)) continue;
      _actualizar(sala, ahora);
      final jugador = sala.jugadores[usuario];
      if (jugador != null && jugador.estado == _activo && sala.estado != _terminada) {
        return sala;
      }
    }
    return null;
  }

  void _exigirSinSala(String usuario, double ahora) {
    if (_salaActivaDe(usuario, ahora) != null) {
      throw _error(
        'ya_estas_en_una_sala',
        'Todavía estás en otra sala. Espera unos segundos.',
        409,
      );
    }
  }

  /// Olvida las salas terminadas hace rato. Antes pone al día cada sala: el tiempo de una
  /// sala solo corre cuando alguien le pregunta.
  void _limpiar(double ahora) {
    for (final MapEntry(key: codigo, value: sala) in _salas.entries.toList()) {
      _actualizar(sala, ahora);
      if (sala.estado == _terminada &&
          ahora - (sala.terminadaEn ?? ahora) > segundosParaLimpiar) {
        _salas.remove(codigo);
      }
    }
  }

  static double? _mas(double ahora, double? segundos) => segundos == null ? null : ahora + segundos;

  static bool _casillaValida(Object? casilla) =>
      casilla is String &&
      casilla.length == 2 &&
      'ABCDEFG'.contains(casilla[0]) &&
      '1234567'.contains(casilla[1]);

  static ErrorDeSala _error(String codigo, String mensaje, [int estadoHttp = 400, String? motivo]) =>
      ErrorDeSala(codigo: codigo, mensaje: mensaje, estadoHttp: estadoHttp, motivo: motivo);
}

/// Cuánto duran las cosas en una sala. Con `null`, no vence nunca.
class TiemposDeSala {
  /// Quien pasa más que esto sin hablarle a la sala queda fuera.
  final double? segundosParaDesconectar;
  final double? segundosPorRonda;
  final double? segundosDePreparacion;

  /// Los de siempre, los mismos del servidor: 10 s para desconectar, 60 por ronda y 60
  /// para repartir.
  const TiemposDeSala({
    this.segundosParaDesconectar = 10,
    this.segundosPorRonda = 60,
    this.segundosDePreparacion = 60,
  });

  /// Sin reloj: nada vence y nadie queda fuera por no preguntar. Contra bots, que esperan
  /// al jugador.
  const TiemposDeSala.sinLimites()
      : segundosParaDesconectar = null,
        segundosPorRonda = null,
        segundosDePreparacion = null;
}

// Estados de la sala.
const _esperando = 'esperando';
const _preparando = 'preparando';
const _jugando = 'jugando';
const _terminada = 'terminada';

// Estados de un jugador.
const _activo = 'activo';
const _seRindio = 'se_rindio';
const _desconectado = 'desconectado';

// Lo que hizo un jugador en la ronda.
const _pendiente = 'pendiente';
const _coloco = 'coloco';
const _paso = 'paso';

// Por qué terminó una partida.
const _tableroLleno = 'tablero_lleno';
const _sinJugadas = 'sin_jugadas';
const _anfitrionSeFue = 'anfitrion_se_fue';
const _salaCerrada = 'sala_cerrada';
const _ultimoJugador = 'ultimo_jugador';
const _todosSeFueron = 'todos_se_fueron';
const _metaAlcanzada = 'meta_alcanzada';

/// Los mapas por nivel.
final _mapas = {for (final mapa in mapas) mapa.nivel: mapa};

/// Una zona de un mapa con su id (desde 1, en el orden del mapa) y el nombre de su tipo.
class _Zona {
  final int id;
  final String tipo;
  final List<String> casillas;

  const _Zona(this.id, this.tipo, this.casillas);
}

final _zonasPorNivel = {
  for (final mapa in mapas)
    mapa.nivel: [
      for (final (indice, zona) in mapa.zonas.indexed)
        _Zona(indice + 1, puntuacion.nombreDelTipo(zona.tipo), zona.casillas),
    ],
};

List<_Zona> _zonasDe(int nivel) => _zonasPorNivel[nivel]!;

/// El tablero de un jugador, con las preguntas que le hace la sala. Por dentro es el
/// `Tablero` de la app, con las mismas reglas.
class _TableroDeJuego {
  Tablero _tablero;

  /// Casilla -> número, en el orden en que se anotaron.
  final valores = <String, int>{};

  _TableroDeJuego(int nivel) : _tablero = Tablero.desdeMapa(_mapas[nivel]!);

  void poner(String casilla, int valor) {
    _tablero = _tablero.conValor(Posicion.desdeNotacion(casilla), valor);
    valores[casilla] = valor;
  }

  bool get lleno => valores.length == Tablero.filas * Tablero.columnas;

  bool zonaLlena(_Zona zona) => zona.casillas.every(valores.containsKey);

  bool aceptaComoInicial(String casilla, int valor) =>
      _tablero.aceptaComoInicial(Posicion.desdeNotacion(casilla), valor);

  String evaluar(String casilla, int ancla, int valor) =>
      switch (validacion.evaluarJugada(
        _tablero,
        Posicion.desdeNotacion(casilla),
        ancla: ancla,
        valor: valor,
      )) {
        validacion.JugadaValida() => 'valida',
        validacion.CasillaOcupada() => 'ocupada',
        validacion.SinVecinoConNumero() => 'sin_vecino',
        validacion.ReglaRota() => 'regla_rota',
      };

  bool hayJugada(int ancla, int valor) =>
      validacion.hayJugada(_tablero, ancla: ancla, valor: valor);

  bool hayJugadaPosible() => validacion.hayJugadaPosible(_tablero);

  List<String> jugadasLegales(int ancla, int valor) => [
        for (final posicion in validacion.jugadasLegales(_tablero, ancla: ancla, valor: valor))
          posicion.notacion,
      ];
}

class _Jugador {
  final String usuario;
  double ultimoContacto;
  final bool bot;
  String estado = _activo;
  _TableroDeJuego? tablero;
  bool preparado = false;
  String accion = _pendiente;
  int puntos = 0;
  int primeros = 0;

  /// Zona -> (puesto, ronda en que la llenó).
  final zonas = <int, (int, int)>{};

  /// Ronda -> la casilla que anotó en ella.
  final jugadas = <int, String>{};

  _Jugador(this.usuario, this.ultimoContacto, {this.bot = false});
}

class _Puesto {
  final String usuario;
  final int puesto;
  final int ronda;

  const _Puesto(this.usuario, this.puesto, this.ronda);
}

class _Sala {
  final String codigo;
  final String anfitrion;
  int nivel = 1;
  String estado = _esperando;
  final jugadores = <String, _Jugador>{};
  int ronda = 0;
  (int, int)? dados;
  double? limite;
  String? motivo;

  /// Los puntos para ganar. Se fija al empezar, con los que empiezan.
  int? meta;
  List<String> ganadores = [];
  double? terminadaEn;

  /// Zona -> quiénes la llenaron, en orden.
  final puestos = <int, List<_Puesto>>{};
  int version = 1;

  _Sala({required this.codigo, required this.anfitrion});

  void cambio() => version += 1;

  List<_Jugador> get activos => [
        for (final j in jugadores.values)
          if (j.estado == _activo) j,
      ];
}
