import '../../cuenta/buscador_de_servidores.dart';

/// En la web el navegador no deja buscar en la red local.
BuscadorDeServidores crearBuscadorDeSalasLan() => const SinBuscar();
