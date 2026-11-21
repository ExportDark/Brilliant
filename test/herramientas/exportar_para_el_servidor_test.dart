import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/exportar_para_el_servidor.dart';

/// Sin distinguir saltos de línea: git puede cambiarlos entre Windows y Linux.
String _leer(String ruta) => File(ruta).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  group('Los archivos que comparte el servidor', () {
    test('mapas.json es lo que genera el código actual', () {
      expect(
        _leer('tool/exportado/mapas.json'),
        generarMapas(),
        reason: 'Cambió un mapa. Vuelve a exportar con `dart run tool/exportar_para_el_servidor.dart` '
            'y copia tool/exportado/ a Brilliant-servidor/juego/datos/.',
      );
    });

    test('casos_de_jugadas.json es lo que responden las reglas actuales', () {
      expect(
        _leer('tool/exportado/casos_de_jugadas.json'),
        generarCasos(),
        reason: 'Cambió una regla. Vuelve a exportar con `dart run tool/exportar_para_el_servidor.dart` '
            'y copia tool/exportado/ a Brilliant-servidor/juego/datos/.',
      );
    });

    test('puntos.json es la tabla de puntos y la meta de la app', () {
      expect(
        _leer('tool/exportado/puntos.json'),
        generarPuntos(),
        reason: 'Cambió la tabla de puntos o la meta. Vuelve a exportar y copia '
            'tool/exportado/ a Brilliant-servidor/juego/datos/.',
      );
    });

    test('casos_de_salas.json es lo que juega el motor de salas de hoy', () {
      expect(
        _leer('tool/exportado/casos_de_salas.json'),
        generarCasosDeSalas(),
        reason: 'Cambió el motor de salas. Vuelve a exportar y copia tool/exportado/ a '
            'Brilliant-servidor/juego/datos/: el servidor exige ver lo mismo.',
      );
    });

    test('los casos de salas cubren los 4 mapas, cómo termina una partida y los rechazos', () {
      final casos = generarCasosDeSalas();
      for (final nivel in [1, 2, 3, 4]) {
        expect(casos, contains('"nombre":"partida_entera_nivel_$nivel"'));
      }
      for (final motivo in ['meta_alcanzada', 'anfitrion_se_fue', 'ultimo_jugador', 'sala_cerrada']) {
        expect(casos, contains('"motivo":"$motivo"'));
      }
      for (final codigo in [
        'ya_estas_en_la_sala',
        'sala_no_existe',
        'no_eres_anfitrion',
        'mapa_invalido',
        'estado_incorrecto',
        'preparacion_invalida',
        'ya_preparaste',
        'dado_invalido',
        'casilla_invalida',
        'ronda_incorrecta',
        'jugada_invalida',
        'tienes_jugada',
        'ya_jugaste',
        'no_eres_parte',
      ]) {
        expect(casos, contains('"codigo":"$codigo"'));
      }
      for (final motivo in ['casillas', 'numeros', 'zona', 'ocupada', 'sin_vecino']) {
        expect(casos, contains('"motivo":"$motivo"'));
      }
    });

    test('los casos cubren los cuatro resultados y todos los mapas', () {
      final casos = generarCasos();
      for (final resultado in ['valida', 'ocupada', 'sin_vecino', 'regla_rota']) {
        expect(casos, contains('"resultado":"$resultado"'));
      }
      for (final nivel in [1, 2, 3, 4]) {
        expect(casos, contains('"nivel":$nivel'));
      }
    });
  });
}
