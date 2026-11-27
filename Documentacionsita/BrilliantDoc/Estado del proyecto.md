# Estado del proyecto

Última actualización: 2026-11-20 · Repos: https://github.com/ExportDark/Brilliant (la app)
y https://github.com/ExportDark/Brilliant-Servidor (el servidor, en la carpeta hermana
`Brilliant-servidor`)

Ver también: [[Cómo trabajar en el proyecto]] · [[Arquitectura general]] · [[Historial de cambios]]

## Qué está construido

- [x] **Scaffold** del proyecto Flutter, con las plataformas `web` y, desde el
      2026-10-17, `android` (`windows` se quitó el 2026-11-10: no se usaba)
- [x] **`Posicion`** — value object con notación del manual ([[Sistema de coordenadas]])
- [x] **`Celda`** + `CeldaWidget` para renderizarla
- [x] **Las 5 reglas de color** — rojo, amarillo, verde, azul, morado
      ([[Reglas de color en código]])
- [x] **`TipoRegion`, `Region`, `extraerValores`** ([[Modelado de regiones]])
- [x] **`Tablero`** — las 9 regiones del mapa, con autovalidación del layout
      ([[Tablero y regiones]])
- [x] **Anotar valores en el tablero** — `Tablero.conValor` / `conValores` / `sinValor`,
      `Region.conCasilla` / `sinCasilla`, `Celda.sinValor`, todos devolviendo copias
      nuevas sin mutar nada
- [x] **`TableroWidget`** — las 7×7 fichas con el color de cada región y el número
      anotado en cada casilla, sin coordenadas a la vista
- [x] **`PreparacionBloc`** — el reparto de los valores iniciales, que no deja empezar
      la partida hasta tener las 6 casillas llenas ([[Preparación de la partida]])
- [x] **Pantalla de preparación** — el jugador reparte los 1-6 tocando las casillas del
      tablero y ve cada número en su posición. El botón **Inicio** solo se habilita con
      las 6 llenas y lleva a la pantalla de partida
- [x] **Botón Aleatorio** en la preparación — completa al azar las casillas que falten
- [x] **Layout verificado contra el PDF** (2026-09-30) — se compararon los colores de las
      49 casillas de los 5 tableros del PDF con el modelo y con la pantalla, y coinciden
      todas, igual que las 6 casillas iniciales ([[Decisiones de extracción del manual]])
- [x] **`PartidaBloc` y validación de jugadas** — dados (2d6), turnos, la **regla del
      dado ancla** (el otro dado va pegado, sin diagonales, a una casilla con el número
      del dado ancla), las reglas de color, pasar turno y fin de partida
      ([[Turnos y jugadas]]). Se quitó el 2026-11-21, con la partida sola
- [x] **Pantalla de partida** — tirar los dados, elegir el dado ancla, iluminar el número
      de las casillas que lo tienen, iluminar dónde cabe el otro dado (y apenas dónde la
      regla de color lo impide), explicar al tocar por qué no se puede; pasar turno y fin
      de partida. La ⚓ solo aparece en los dados. La de jugar solo se quitó el 2026-11-21
- [x] **El ancla es solo un dado** (2026-10-09) — en el tablero no hay anclas, solo
      casillas con números; el código, los tests y la pantalla ya hablan así
- [x] **Partidas completas simuladas** — 10 partidas con dados al azar (semillas fijas)
      jugadas hasta el final por el `PartidaBloc`: todas terminan y ninguna zona rompe su
      regla de color (`test/juego/partida_completa_test.dart`). Ver [[Pruebas]]
- [x] **Un archivo por prueba** para los casos sueltos, con ayudantes compartidos en
      `test/juego/ayudantes.dart` y `test/ui/pantallas/ayudantes_pantallas.dart`
- [x] **Tests de todo lo que faltaba** (2026-10-13) — 41 pruebas sueltas que cubren desde
      el modelo hasta las pantallas: casillas exactas que se iluminan, el dado de verdad,
      la preparación, las indicaciones y el arranque de la app. Ver [[Pruebas]]
- [x] **Versión Android** (2026-10-17) — APK instalable en el teléfono, solo vertical, con
      el tablero que se adapta al ancho de la pantalla; probada en un emulador de 360 px.
      Ver [[Versión Android]]
- [x] **Camino feliz** (2026-10-18) — una partida entera sin pantalla, de la preparación
      al tablero lleno, con dados que recorren las 36 combinaciones. Ver [[Pruebas]]
- [x] **Camino feliz por la pantalla** (2026-10-19) — la misma idea como widget test:
      la app entera, jugada tocando, de la preparación a "Jugar otra vez". Ver [[Pruebas]]
- [x] **Interfaz suave** (2026-10-18) — tema crema con colores suaves, fichas
      redondeadas sin cuadrícula negra, **ninguna coordenada a la vista**, dados con
      puntos (`DadoWidget`), casillas encendidas con aro blanco y brillo, barra de
      progreso y una tarjeta de fin de partida con "Jugar otra vez". Ver
      [[Interfaz del tablero]]
- [x] **Los 4 mapas oficiales en el modelo** (2026-10-24) — `nivel1` a `nivel4`, con el
      gris y el naranja, sus casillas iniciales (las de la estrellita, desde el
      2026-10-26), y las partidas simuladas y el camino feliz corriendo en los cuatro.
      Ver [[Mapas]]
- [x] **Elegir el mapa en la app** (2026-10-24) — la app abre en "Elige un mapa", con
      los 4 niveles en miniatura. "Jugar otra vez" repite el mismo mapa, y salir a mitad
      de partida pide confirmación. Ver [[Mapas]]
- [x] **Servidor de cuentas** (2026-11-02) — un programa aparte en `Brilliant-servidor/`, con
      Django, djoser y knox: crear la cuenta, iniciar y cerrar sesión, y borrarla, por
      HTTPS con una autoridad local. Desde el 2026-11-03 se anuncia en la WiFi (mDNS) y
      se vuelve a levantar solo si la PC cambia de red. Desde el 2026-11-04, con reglas
      para el nombre de usuario y la contraseña, y una sola sesión activa por cuenta.
      76 tests. Ver [[Servidor de cuentas]]
- [x] **Las cuentas en la app** (2026-11-02) — "Iniciar sesión", "Crear cuenta" y
      "Mi cuenta" (cerrar sesión y borrar la cuenta, con la contraseña). Sin sesión no
      se juega, y la sesión se recuerda. Ver [[Cuentas en la app]]
- [x] **La app encuentra el servidor** (2026-11-03) — si no contesta, lo busca en la WiFi
      (mDNS) y se cambia solo. En "Iniciar sesión" > Servidor se elige de la lista de los
      que encuentra, o se escribe la IP. Ya no hay que recompilar el APK si cambia la IP
      de la PC. Ver [[Cuentas en la app#Encontrar el servidor]]
- [x] **El servidor disponible, a la vista** (2026-11-04) — "Iniciar sesión" muestra
      "Servidor disponible" con un punto verde, o "Sin servidor" con uno rojo. Lo vuelve
      a revisar solo al abrir, al volver a la app, al cambiar la red del aparato y cada
      10 segundos mientras no hay. Ver [[Cuentas en la app#Si está disponible, a la vista]]
- [x] **Las reglas de las cuentas** (2026-11-04) — usuario de 3 a 20 letras sin acento,
      números, `.`, `_` y `-`; "Ana" y "ana" son la misma cuenta; contraseña de 8 a 128,
      sin recortar; y una sola sesión activa por cuenta, con un aviso cada 2 minutos. En
      el servidor y en la app, con los mismos mensajes. Ver
      [[Cuentas en la app#Las reglas de las cuentas]]
- [x] **El servidor en su propio repositorio** (2026-11-10) — `Brilliant-servidor`, con su
      historial. La app y el servidor solo se hablan por HTTPS. Ver [[Servidor de cuentas]]
- [x] **El cierre de sesión llega** (2026-11-10) — antes se perdía en silencio; las sesiones
      vencen a los 5 minutos sin uso y reiniciar el servidor las cierra todas
- [x] **Multijugador** (2026-11-10) — salas con código de 2 a 6 jugadores, lobby con los
      mapas en tarjetas, preparación con cuenta regresiva, rondas con dados compartidos,
      panel de zonas, rendirse, desconexiones y resultado. El servidor manda; nadie ve el
      tablero de otro. Jugable, sin diseño. Ver [[Multijugador]]
- [x] **Puntos del multijugador** (2026-11-10) — la tabla por mapa y color, por puesto en
      que se llena cada zona. Ver [[Puntuación]]
- [x] **Buscar partida, temporadas y partidas anuladas** (2026-11-25) — la cola del servidor
      con aceptar o rechazar, la única forma de que una partida cuente para el rango; las
      temporadas (a mano, con reinicio suave) y las partidas anuladas. Ver [[Buscar partida]]
- [x] **Clasificación y ELO** (2026-11-24) — el servidor guarda las partidas en línea y le
      da a cada cuenta un rating (OpenSkill) con rangos de LoL antiguo; la app muestra la
      tabla y el perfil de cada jugador. Ver [[Clasificación y ELO]]
- [x] **"Contra bots" en una sola pantalla** (2026-11-21) — los mapas en una fila y
      "Empezar" fijo abajo. Ver [[Contra bots]]
- [x] **La partida se entiende mejor** (2026-11-21) — tableros chicos con un punto en las
      ocupadas y ordenados por puntos; el aviso de zona, un popup sobre la indicación; el
      nombre del mapa en la barra
- [x] **Fluidez** (2026-11-21) — los bots piensan en otro isolate, y la partida ya no se
      redibuja entera cada segundo. Ver [[Multijugador#Fluidez (2026-11-21)]]
- [x] **La partida reordenada** (2026-11-21) — arriba, los tableros de los demás (tocar uno
      lo abre en grande, con sus números); abajo de mi tablero, los dados; "Cómo va" junto
      a "Reglas", con el marcador, lo que pasó y las zonas; y un aviso cuando alguien llena
      una zona, con la zona parpadeando en su tablero chico. Ver
      [[Multijugador#La partida, de arriba abajo (2026-11-21)]]
- [x] **Los números de los demás viajan** (2026-11-21) — la sala manda el tablero ya
      jugado de cada uno con sus números (sin la ronda en curso ni el reparto), para verlo
      en grande. Servidor y motor del celular iguales, por la paridad. Ver
      [[Multijugador#El tablero chico de cada uno (2026-11-17)]]
- [x] **Estrellas en las casillas iniciales y luz sin medias tintas** (2026-11-21) — las
      6 iniciales llevan una estrellita toda la partida, que se enciende al elegir la
      casilla en el reparto; el reparto dice qué números acepta una zona que limita; y
      una casilla se ilumina o no. Ver [[Interfaz del tablero]]
- [x] **El inicio sin conexión: contra bots y en esta WiFi** (2026-11-21) — dos opciones,
      sin "Elige un mapa". **Jugar solo se quitó**: no es una forma de jugar; para
      practicar, un bot. Ver [[Modos de juego]]
- [x] **En esta WiFi** (2026-11-20) — sin conexión, un celular crea la sala y los demás de
      la misma WiFi la ven en una lista y se unen con su nombre; sin PC, sin servidor y
      sin cuentas. Ver [[Multijugador en LAN]]
- [x] **Contra bots** (2026-11-20) — sin conexión, de 1 a 5 bots en fácil, normal o
      difícil, sin reloj, con las pantallas del multijugador. Ver [[Contra bots]]
- [x] **Las salas dentro del celular** (2026-11-20) — `MotorDeSalas`, un port del motor
      de salas del servidor que da lo mismo (una prueba de paridad lo exige paso a paso),
      para jugar sin conexión con las pantallas de siempre. Ver
      [[Multijugador#Las salas en el celular (2026-11-20)]]
- [x] **Dos modos: "Sin conexión" y "En línea"** (2026-11-20) — sin conexión se entra solo
      con un nombre y nada queda registrado; en línea, con la cuenta, el
      inicio es el multijugador del servidor, lo único que a futuro contará para el ELO.
      "Entrar" cambia de cara sin saltos. Ver [[Modos de juego]]
- [x] **Animaciones de cartoon viejo** (2026-11-18) — aplastar y estirar, rebotes de goma,
      polvo y brillo, e iris al empezar y al terminar la partida; nada se mueve en reposo.
      Ver [[Interfaz del tablero#Animaciones (cartoon viejo)]]
- [x] **Cuarta revisión: rendirse, los mensajes y los botones** (2026-11-18) — ver
      [[Revisión de lógica#Cuarta revisión: rendirse, los mensajes y los botones (2026-11-18)]]
- [x] **Tercera revisión: las animaciones** (2026-11-18) — el lector de pantalla, un
      botón que quedaba hundido, lo que se movía con "Quitar animaciones", el tablero de
      otro mapa que festejaba, el iris que no tapaba toda la pantalla y la partida que se
      podía tocar a ciegas durante el iris. Ver
      [[Revisión de lógica#Tercera revisión: las animaciones (2026-11-18)]]
- [x] **Segunda revisión de integridad y lógica** (2026-11-17) — 3 errores arreglados con
      su prueba, invariantes en las partidas simuladas y un script para correr todo. Ver
      [[Revisión de lógica]]
- [x] **El tablero chico de cada jugador** (2026-11-17) — en el marcador, qué casillas
      ocupó cada uno (sin números) y la de la última ronda. Ver
      [[Multijugador#El tablero chico de cada uno (2026-11-17)]]
- [x] **La meta de puntos** (2026-11-17) — en línea gana el primero que llega a 26, 24, 22
      o 20 puntos, según cuántos empiezan. Ver [[Puntuación#La meta (2026-11-17)]]
- [x] **El login más fácil** (2026-11-10) — la lista de servidores en la misma pantalla
      cuando hay varios, "Entrar" espera al servidor, se recuerda el último usuario, y
      mensajes claros para el límite de intentos y el servidor lento. Ver
      [[Cuentas en la app]]
- [x] **Revisión de lógica** (2026-11-11) — 14 errores arreglados con su prueba, y los
      riesgos que quedan anotados. Ver [[Revisión de lógica]]
- [x] **Encontrar el servidor sin escribir la IP, aunque mDNS no llegue** (2026-11-11) —
      la app prueba el puerto del servidor en las direcciones de su red WiFi, a la vez que
      busca el anuncio mDNS. Verificado en el emulador. Ver
      [[Cuentas en la app#Si no contesta, se busca en la red]]
- [x] **Por qué no se puede anotar, sutil** (2026-11-11) — en los dos modos, en la línea de
      arriba del tablero, con un punto del color de la zona y un aro en la casilla. Ver
      [[Interfaz del tablero]]
- [x] **Marcador y zonas rediseñados** (2026-11-11) — en la partida en línea. Ver
      [[Multijugador#El marcador y el panel de zonas]]
- [x] **Botón "Reglas"** (2026-11-12) — en la preparación y la partida, sola y en línea:
      las reglas de cada color del mapa en una hoja que sube desde abajo, sin dejar la
      partida. Ver [[Interfaz del tablero#Las reglas, a mano]]
- [x] **Diseño de piezas de mesa** (2026-11-12) — toda la app: fieltro, bandejas de
      cartón, borde de tinta, sombra dura, letra Archivo; botones y dado ancla que se
      hunden. Revisado pantalla por pantalla en el emulador. Ver [[Interfaz del tablero]]
- [x] **Diálogos y resultado** (2026-11-13) — lo que no tiene vuelta en rojo, el cartel del
      resultado, el código de sala en fichas y los nombres que ya no se cortan. Ver
      [[Interfaz del tablero#Diálogos, avisos y el final]]
- [x] **Ícono propio y arranque** (2026-11-13) — un dado con el cinco en los colores de las
      zonas, sobre el fieltro, en Android y en la web; la app arranca en la mesa. Ver
      [[Versión Android#El ícono y el arranque]]

**Ya se puede jugar sin conexión y en línea**, en la PC (web) y en un teléfono Android.
Sin conexión: contra bots y (en Android) en esta WiFi. En línea, de 2 a 6 jugadores con
puntos por zona. 1234 tests de la app y 1276 del servidor, todos pasando, más 22 que
juegan contra el servidor de verdad.

## Qué falta

- [ ] **Probar en un celular de verdad que encuentra el servidor solo.** En el emulador
      la búsqueda corre, pero no puede encontrar el de la PC: su red (NAT) no deja pasar
      el multicast
- [ ] **Probar el multijugador con varios celulares** de verdad en la misma WiFi: el del
      servidor y "En esta WiFi" (con un celular de anfitrión, y en el hotspot de uno)
- [ ] Tests de integración reproduciendo las Partidas 1 y 2 del manual. Ojo: esas partidas
      se jugaron con la regla del PDF (cualquier casilla libre), sin la regla del dado
      ancla. Sirven para validar las reglas de color, no la del dado ancla

## Cómo se viene trabajando

Construcción **incremental, módulo por módulo**: cada pieza se agrega con sus tests y su
commit propio, con la documentación actualizada en el mismo commit. Nada de commits
gigantes que mezclen varias cosas.

Qué se hizo y cuándo, con su porqué, está en [[Historial de cambios]]. El detalle exacto
de cada commit está en el repositorio: `git log --oneline`, o en
https://github.com/ExportDark/Brilliant/commits.
