import 'package:flutter_test/flutter_test.dart';
import 'package:brilliant/modelo/mapa.dart';
import 'package:brilliant/ui/widgets/celda_widget.dart';

import '../../../multijugador/ayudantes_salas.dart';
import '../ayudantes_pantallas.dart';

void main() {
  group('En la partida, las 49 casillas caben a lo ancho de la pantalla', () {
    for (final mapa in mapas) {
      for (final MapEntry(key: nombre, value: tamano) in tamanosDePantalla.entries) {
        final medidas = '${tamano.width.toInt()}×${tamano.height.toInt()}';
        testWidgets('${mapa.nombre}, en $nombre ($medidas)', (tester) async {
          final salas = SalasFalsas();
          await abrirMultijugador(tester, salas, tamano: tamano);
          await crearSala(
            tester,
            salas,
            rondaConLasReglas(nivel: mapa.nivel, tablero: inicialesDePrueba(mapa)),
          );

          final casillas = find.byType(CeldaWidget);
          expect(casillas, findsNWidgets(49));
          for (final casilla in casillas.evaluate()) {
            final notacion = (casilla.widget as CeldaWidget).celda.posicion.notacion;
            expect(
              cabeALoAncho(tester, find.byWidget(casilla.widget)),
              isTrue,
              reason: 'la casilla $notacion se sale de la pantalla',
            );
          }
        });
      }
    }
  });
}
