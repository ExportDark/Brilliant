import '../../modelo/mapa.dart';
import '../../modelo/posicion.dart';
import '../../reglas/regla_color.dart';

/// El tablero de un bot: el mismo de la partida, en una forma liviana para probar muchas
/// jugadas rápido (un bot difícil mira miles por ronda). Las reglas son las de la app: la
/// regla de color de cada zona ([ReglaColor]) y el dado ancla pegado, sin diagonales.
///
/// Solo sabe del tablero del propio bot: lo que el bot ve en su `VistaDeSala`.
class TableroDelBot {
  final _Forma _forma;

  /// El número de cada casilla (0 si está vacía), por índice.
  final List<int> _valores;

  /// Los números de cada zona, por índice de zona.
  final List<List<int>> _deLaZona;

  TableroDelBot._(this._forma, this._valores, this._deLaZona);

  /// El tablero de [mapa] con [valores] (casilla -> número) anotados.
  factory TableroDelBot(Mapa mapa, Map<String, int> valores) {
    final forma = _Forma.de(mapa);
    final tablero = TableroDelBot._(
      forma,
      List.filled(forma.casillas.length, 0),
      [for (var z = 0; z < forma.reglas.length; z++) <int>[]],
    );
    for (final MapEntry(key: casilla, value: valor) in valores.entries) {
      final indice = forma.indice[casilla];
      if (indice != null) tablero._poner(indice, valor);
    }
    return tablero;
  }

  /// Una copia, para probar una jugada sin tocar este.
  TableroDelBot copia() => TableroDelBot._(
        _forma,
        [..._valores],
        [for (final valores in _deLaZona) [...valores]],
      );

  int get cantidadDeZonas => _forma.reglas.length;

  /// Las casillas (por nombre) de la zona [zona].
  List<String> casillasDeLaZona(int zona) =>
      [for (final i in _forma.casillasDeZona[zona]) _forma.casillas[i]];

  /// La zona (por índice, desde 0) de [casilla].
  int zonaDe(String casilla) => _forma.zona[_forma.indice[casilla]!];

  /// Anota [valor] en [casilla].
  void poner(String casilla, int valor) => _poner(_forma.indice[casilla]!, valor);

  void _poner(int i, int valor) {
    _valores[i] = valor;
    _deLaZona[_forma.zona[i]].add(valor);
  }

  /// Cuántas casillas le faltan a la zona [zona].
  int faltanEn(int zona) => _forma.casillasDeZona[zona].length - _deLaZona[zona].length;

  int tamanoDe(int zona) => _forma.casillasDeZona[zona].length;

  /// Si [valor] cabe en [casilla] al empezar, con su zona vacía (el reparto inicial).
  bool aceptaComoInicial(String casilla, int valor) =>
      _forma.reglas[zonaDe(casilla)].puedeAgregar(const [], valor);

  /// Las casillas vacías de la zona [zona] donde ya no cabe ningún número.
  int muertasEn(int zona) {
    var muertas = 0;
    for (final i in _forma.casillasDeZona[zona]) {
      if (_valores[i] != 0) continue;
      var alguno = false;
      for (var v = 1; v <= 6 && !alguno; v++) {
        alguno = _cabe(i, v);
      }
      if (!alguno) muertas++;
    }
    return muertas;
  }

  /// La única casilla vacía de la zona [zona], si le falta una sola.
  String? ultimaQueFaltaEn(int zona) {
    final vacias = [
      for (final i in _forma.casillasDeZona[zona])
        if (_valores[i] == 0) i,
    ];
    return vacias.length == 1 ? _forma.casillas[vacias.single] : null;
  }

  /// Si [valor] cabe en la casilla vacía [i] por la regla de su zona.
  bool _cabe(int i, int valor) {
    final zona = _forma.zona[i];
    return _forma.reglas[zona].puedeAgregar(_deLaZona[zona], valor);
  }

  /// Si se puede anotar [valor] con el dado ancla en [ancla] en alguna casilla.
  bool hayJugada(int ancla, int valor) {
    for (var i = 0; i < _valores.length; i++) {
      if (_valores[i] != ancla) continue;
      for (final vecina in _forma.vecinas[i]) {
        if (_valores[vecina] == 0 && _cabe(vecina, valor)) return true;
      }
    }
    return false;
  }

  /// Las casillas donde se puede anotar [valor] con el dado ancla en [ancla].
  List<String> casillasLegales(int ancla, int valor) {
    final legales = <String>{};
    for (var i = 0; i < _valores.length; i++) {
      if (_valores[i] != ancla) continue;
      for (final vecina in _forma.vecinas[i]) {
        if (_valores[vecina] == 0 && _cabe(vecina, valor)) legales.add(_forma.casillas[vecina]);
      }
    }
    return legales.toList();
  }

  /// Si con la tirada ([a], [b]) habría jugada, con cualquiera de los dos dados de ancla.
  bool hayJugadaConLaTirada(int a, int b) => hayJugada(a, b) || hayJugada(b, a);

  /// La probabilidad de tener jugada en la próxima tirada (las 36 combinaciones de dos
  /// dados).
  double probabilidadDeJugar() {
    var con = 0;
    for (var a = 1; a <= 6; a++) {
      for (var b = a; b <= 6; b++) {
        if (hayJugadaConLaTirada(a, b)) con += a == b ? 1 : 2;
      }
    }
    return con / 36;
  }

  /// La probabilidad de que la próxima tirada deje anotar algo en [casilla] (vacía).
  double probabilidadDeLlenar(String casilla) {
    final i = _forma.indice[casilla]!;
    var con = 0;
    for (var a = 1; a <= 6; a++) {
      for (var b = a; b <= 6; b++) {
        if (_seLlenaCon(i, a, b) || _seLlenaCon(i, b, a)) con += a == b ? 1 : 2;
      }
    }
    return con / 36;
  }

  bool _seLlenaCon(int i, int ancla, int valor) =>
      _forma.vecinas[i].any((v) => _valores[v] == ancla) && _cabe(i, valor);

}

/// Lo que no cambia de un mapa: casillas, zonas, vecinas y reglas. Se arma una vez por mapa.
class _Forma {
  final List<String> casillas;
  final Map<String, int> indice;
  final List<int> zona;
  final List<List<int>> vecinas;
  final List<List<int>> casillasDeZona;
  final List<ReglaColor> reglas;

  _Forma(this.casillas, this.indice, this.zona, this.vecinas, this.casillasDeZona, this.reglas);

  static final _porNivel = <int, _Forma>{};

  static _Forma de(Mapa mapa) => _porNivel.putIfAbsent(mapa.nivel, () {
        final casillas = <String>[];
        final zona = <int>[];
        final casillasDeZona = <List<int>>[];
        for (final (z, laZona) in mapa.zonas.indexed) {
          casillasDeZona.add([]);
          for (final casilla in laZona.casillas) {
            casillasDeZona[z].add(casillas.length);
            casillas.add(casilla);
            zona.add(z);
          }
        }
        final indice = {for (final (i, c) in casillas.indexed) c: i};
        final vecinas = [
          for (final casilla in casillas)
            [
              for (final vecina in Posicion.desdeNotacion(casilla).vecinas)
                ?indice[vecina.notacion],
            ],
        ];
        return _Forma(
          casillas,
          indice,
          zona,
          vecinas,
          casillasDeZona,
          [for (final laZona in mapa.zonas) laZona.tipo.regla],
        );
      });
}
