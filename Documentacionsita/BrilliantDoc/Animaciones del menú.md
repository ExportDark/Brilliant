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
   - el botón de **Jugar** da un brinco cada ~15 s; **buscando partida**, late y su reloj de arena se
     da vuelta cada ~3 s (así se ve que busca desde cualquier pestaña);
   - el emblema de tu rango brilla cada ~20 s;
   - el punto de "en línea" de cada amigo late cada ~6 s, cada uno un poco después del anterior;
   - el logo da una ola de saltitos cada ~12 s.

## Fuera del menú en línea

- **El perfil:** el emblema entra con su "¡ding!", la barra de LP se llena y los LP y las cifras
  (partidas, victorias, % ganadas) cuentan; las partidas entran una tras otra.
- **Mi cuenta:** cada pieza entra con su turno.
- **El inicio sin conexión:** ahora lleva el **logo** arriba (las fichas caen y, cada ~8 s, una **ola
  de saltitos** de izquierda a derecha); las opciones entran una tras otra y su ícono va en una
  **ficha redonda amarilla** con borde y sombra dura, como las insignias del juego.
- **Entrar y crear cuenta:** el texto, los campos y el botón entran escalonados. El campo de usuario
  no se mueve ni pierde lo escrito (la entrada es solo del primer cuadro).

## Por qué cuesta poco

- **En reposo no se dibuja ningún cuadro**: `Ambiente` es un `Timer` que cada tanto lanza una
  ráfaga de 0,4 a 0,6 s, y entre ráfagas no hay nada animándose. No es una animación sin fin.
- **Y la ráfaga va a 12 cuadros por segundo** ("animar en dos", como las caricaturas): otro `Timer` cambia
  el valor cada 83 ms, en vez de redibujar en cada refresco de la pantalla (60 por segundo). Esto
  salió de medir (ver abajo): con un `AnimationController` el menú gastaba 5 veces más.
- **Solo lo que se ve**: las pestañas que no están a la vista tienen el `TickerMode` apagado, y
  `Ambiente` tampoco lanza nada si está apagado o fuera de pantalla.
- **Con "Quitar animaciones"** del sistema, nada se mueve: todo aparece en su estado final y lo
  ambiental no se lanza.
- **Un interruptor** (`AjustesDeAnimacion`, que enciende la raíz de la app con
  `BrilliantApp.animacionesAmbientales`): las pruebas lo apagan, así en reposo no se mueve nada y
  `pumpAndSettle` no se traba. Las entradas (que terminan solas) sí corren en las pruebas.
- **La partida** no cambió: sigue sin moverse en reposo.

## Pruebas

`test/ui/animacion/pulido_y_entradas_test.dart` (9 casos: el logo y su ola, Entrar y crear cuenta, Mi cuenta y el perfil que cuenta sus cifras) y `test/ui/animacion/entradas_y_ambiente_test.dart` (21 casos): las entradas (empiezan abajo, terminan
quietas, las de más abajo esperan su turno, sin movimiento no hay envolturas), los números y las
barras, el emblema, `Ambiente` (reposo, la ráfaga a los 10 s, el desfase, apagado, sin movimiento,
fuera de pantalla, sin temporizadores al salir) y, en la app, que el botón de jugar brinca y vuelve a
su sitio solo si el ambiente está encendido. Ver [[Pruebas]].

## Medir el costo

`gfxinfo` no ve los cuadros de Flutter (da 0 siempre). Se mide el tiempo de CPU del proceso
(`/proc/<pid>/stat`, utime + stime en ticks de 10 ms) durante 60 s quieto en cada pantalla, en el
emulador (que dibuja por software: en un celular real gasta menos). **2026-11-29:**

| 60 s en… | Con `AnimationController` (primera versión) | Con ráfagas a 12 cuadros |
|---|---|---|
| Jugar (todo el ambiente) | 413 ticks | **79** |
| Sala (solo el brinco de la barra) | 262 | **49** |
| Amigos | — | **54** |
| Mi cuenta (sin barra ni ambiente) | 28 | **24** |

Es decir, de ~7 % de un núcleo a ~1,3 % (y ~0,4 % sin nada ambiental). Por eso la frecuencia bajó
(brinco cada 15 s, brillo cada 20 s) y todo va a 12 cuadros.

## Diálogos, fichas y el lobby (2026-11-30)

Todo esto pasa cuando algo pasa (nada se mueve solo) y con "Quitar animaciones" se ve directo el final:

- **Todos los diálogos** se abren con `mostrarDialogoDeCarton` (en lugar de `showDialog`): crecen desde un poco más
  chicos con el **rebote de goma** y un fundido de 320 ms. Y se ven iguales: el tema (`dialogTheme`) usa el cartón claro
  con borde de tinta y redondeo de 22, el mismo de los que arman su propio `Dialog` (invitación, partida encontrada,
  resumen de fin de temporada). Antes había tres estilos.
- **`FichasDeOpcion<T>`** reemplaza al `SegmentedButton` de Material en "Contra bots" (los bots y la dificultad): fichas de
  cartón en una fila, la elegida en amarillo, que se hunden al tocarlas.
- **"¡Partida encontrada!"**: el anillo de los segundos se vacía **de a poquito, "en dos" (12 cuadros por segundo)**, en lugar
  de saltar una vez por segundo; en los últimos 5 segundos se pone rojo y el número **tiembla** con cada segundo; y cada
  marca de "aceptó" entra con rebote.
- **Lobby**: el que llega después **entra con un rebote de goma** (los que ya estaban, no), y copiar el código pasa del ícono
  a la palomita con rebote.
