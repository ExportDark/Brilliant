import 'package:flutter/foundation.dart';

/// Una lista larga que vive en el servidor, que se pide **por trozos**: solo se trae lo que se va
/// a ver (la página que está en pantalla), en trozos de [tamanoDelTrozo] filas alineados (del 0
/// al 49, del 50 al 99…), y lo ya traído se conserva. Avisa cuando llega algo.
///
/// `lista[i]` es la fila `i`, o `null` si todavía no llegó; [total] es cuántas hay, o `null` hasta
/// la primera respuesta. [necesita] pide lo que falte de un rango. Si un pedido falla, queda el
/// [error] y no se vuelve a pedir ese trozo hasta [reintentar] (si no, una pantalla que falla
/// pediría sin parar).
class TablaPorTrozos<T> extends ChangeNotifier {
  /// Trae [cuantos] filas desde la [desde], y cuántas hay en total.
  final Future<({int total, List<T> filas})> Function(int desde, int cuantos) pedir;
  final int tamanoDelTrozo;

  final _trozos = <int, List<T>>{};
  final _pidiendo = <int>{};
  final _conError = <int>{};
  var _generacion = 0;
  var _cerrada = false;

  int? total;
  Object? error;

  TablaPorTrozos({required this.pedir, this.tamanoDelTrozo = 50});

  /// La fila [indice], o `null` si todavía no llegó (o no existe).
  T? operator [](int indice) {
    final trozo = _trozos[indice ~/ tamanoDelTrozo];
    if (trozo == null) return null;
    final dentro = indice % tamanoDelTrozo;
    return dentro < trozo.length ? trozo[dentro] : null;
  }

  /// Si hay algún pedido en camino.
  bool get cargando => _pidiendo.isNotEmpty;

  /// Pide lo que falte de las filas de [desde] a [hasta] (sin incluir [hasta]).
  void necesita(int desde, int hasta) {
    if (hasta <= desde) return;
    for (var trozo = desde ~/ tamanoDelTrozo; trozo <= (hasta - 1) ~/ tamanoDelTrozo; trozo++) {
      if (_trozos.containsKey(trozo) || _pidiendo.contains(trozo) || _conError.contains(trozo)) continue;
      _pedir(trozo);
    }
  }

  Future<void> _pedir(int trozo) async {
    final generacion = _generacion;
    _pidiendo.add(trozo);
    notifyListeners();
    try {
      final respuesta = await pedir(trozo * tamanoDelTrozo, tamanoDelTrozo);
      if (_cerrada || generacion != _generacion) return;
      _trozos[trozo] = respuesta.filas;
      total = respuesta.total;
      error = null;
    } catch (e) {
      if (_cerrada || generacion != _generacion) return;
      _conError.add(trozo);
      error = e;
    } finally {
      if (!_cerrada && generacion == _generacion) {
        _pidiendo.remove(trozo);
        notifyListeners();
      }
    }
  }

  /// Vuelve a pedir lo que falló.
  void reintentar() {
    if (_conError.isEmpty) return;
    _conError.clear();
    error = null;
    notifyListeners();
  }

  /// Olvida todo lo traído (la tabla cambió: otra búsqueda, otro filtro, o actualizar). Lo que
  /// estaba en camino se descarta.
  void reiniciar() {
    _generacion++;
    _trozos.clear();
    _pidiendo.clear();
    _conError.clear();
    total = null;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _cerrada = true;
    super.dispose();
  }
}
