# Animaciones del menú

Las animaciones del menú en línea (la barra de abajo y sus pestañas), con el mismo estilo de
caricatura vieja de [[Interfaz del tablero]]: rebote de goma, aplastar y estirar, "¡ding!" con
rayitas, y lo decorativo "en dos" (12 cuadros por segundo). Pedido el 2026-11-26: "más animaciones,
simples, sin costar tanto en procesamiento". Todo vive en `lib/ui/animacion/`.

## Las dos clases

1. **Cuando aparece algo o pasa algo** (siempre, una sola vez):
   - **`EntradaEscalonada`**: la pieza sube 16 px, crece de 0,94 a 1 con la goma y se hace visible,
     una tras otra (55 ms de diferencia por pieza, como mucho 8 piezas de demora: una lista larga
     no tarda). Solo `Transform` y opacidad, dentro de un `RepaintBoundary`.
   - **`NumeroQueCuenta`** (los LP) y **`FraccionQueSeLlena`** (la barra de LP): 0,6 s.
   - **`EmblemaConDing`**: el emblema entra con el rebote y suelta las rayitas de brillo.
   - **La barra de abajo**: el ícono elegido rebota; el número rojo de Amigos entra con el "¡ding!" y
     da un saltito cada vez que cambia.
   - **Las pestañas** entran con un fundido y un desliz corto, hacia el lado de donde vienen.
   - **Ligas**: cada liga crece al abrirse (`AnimatedSize`) y su flecha se da vuelta; las filas de la
     Clasificación y los amigos entran una tras otra.
   - **El código de la sala**: cada casilla da un saltito cuando se le escribe una letra.
2. **Algo vivo en reposo** (**`Ambiente`**), en ráfagas cortas:
   - el botón de **Jugar** da un brinco cada ~10 s; **buscando partida**, late y su reloj de arena se
     da vuelta cada ~2,5 s (así se ve que busca desde cualquier pestaña);
   - el emblema de tu rango brilla cada ~12 s;
   - el punto de "en línea" de cada amigo late cada ~4 s, cada uno un poco después del anterior.

## Por qué cuesta poco

- **En reposo no se dibuja ningún cuadro**: `Ambiente` es un `Timer` que cada tanto lanza una
  ráfaga de 0,4 a 0,6 s en un `AnimationController`, y entre ráfagas no hay nada animándose. No es
  una animación sin fin.
- **Solo lo que se ve**: las pestañas que no están a la vista tienen el `TickerMode` apagado, y
  `Ambiente` tampoco lanza nada si está apagado o fuera de pantalla.
- **Con "Quitar animaciones"** del sistema, nada se mueve: todo aparece en su estado final y lo
  ambiental no se lanza.
- **Un interruptor** (`AjustesDeAnimacion`, que enciende la raíz de la app con
  `BrilliantApp.animacionesAmbientales`): las pruebas lo apagan, así en reposo no se mueve nada y
  `pumpAndSettle` no se traba. Las entradas (que terminan solas) sí corren en las pruebas.
- **La partida** no cambió: sigue sin moverse en reposo.

## Pruebas

`test/ui/animacion/entradas_y_ambiente_test.dart` (21 casos): las entradas (empiezan abajo, terminan
quietas, las de más abajo esperan su turno, sin movimiento no hay envolturas), los números y las
barras, el emblema, `Ambiente` (reposo, la ráfaga a los 10 s, el desfase, apagado, sin movimiento,
fuera de pantalla, sin temporizadores al salir) y, en la app, que el botón de jugar brinca y vuelve a
su sitio solo si el ambiente está encendido. Ver [[Pruebas]].

## Medir el costo

En el emulador: `adb shell dumpsys gfxinfo com.exportdark.brilliant` (los cuadros dibujados) antes y
después de un minuto en el inicio.
