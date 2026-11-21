import '../../cuenta/buscador_de_servidores.dart';
import '../../cuenta/buscador_de_servidores_io.dart';
import 'sala_lan.dart';

/// En Android: el anuncio mDNS de las salas y, a la vez, probar su puerto en la red (los
/// hotspots y muchos routers no dejan pasar el anuncio).
BuscadorDeServidores crearBuscadorDeSalasLan() => BuscadorCombinado([
      const BuscadorNsd(tipo: tipoDeLaSalaLan, esquema: 'http', puerto: puertoDeLaSalaLan),
      BuscadorPorBarrido(puerto: puertoDeLaSalaLan, esquema: 'http'),
    ]);
