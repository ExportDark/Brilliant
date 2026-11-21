# Turnos y jugadas

Lo que pasa después de la preparación: tirar los dados, elegir uno como **dado ancla** y
anotar el otro junto a una casilla que tenga el número del dado ancla. Implementado en
`lib/juego/`.

Ver también: [[Reglas del juego]] · [[Preparación de la partida]] · [[Reglas de color en código]]

> [!important] El ancla es solo un dado
> "Ancla" se refiere únicamente a uno de los dos dados. **En el tablero no hay anclas**: hay
> casillas que tienen números. El dado ancla dice qué número buscar en el tablero, y el
> otro dado se anota junto a alguna casilla que tenga ese número (decisión del
> 2026-10-09).

## Un turno

1. Se tiran los **dos dados**. Por ejemplo, salen 2 y 4.
2. El jugador elige uno como **dado ancla**, por ejemplo el 4. El otro dado (el 2) es el
   número que va a anotar. Mientras no lo coloque, puede cambiar el ancla al otro dado.
3. Se buscan en el tablero **las casillas que tienen un 4**, y el 2 se anota en una
   **casilla libre pegada a alguna de ellas**: arriba, abajo, a la izquierda o a la
   derecha. **Las diagonales no cuentan.** Además, la regla de color de la zona donde cae
   tiene que aceptar el 2. Anotar cierra el turno.
4. Si **no hay jugada con ninguno de los dos dados como ancla**, el turno se pasa sin
   anotar.

Cualquier casilla con el número sirve, sea inicial o anotada en un turno anterior: un 3
que anotaste hoy cuenta igual que el 3 inicial cuando mañana el dado ancla saque 3.

La partida **termina** cuando ninguna tirada posible tiene jugada: no hay combinación de
dado ancla y número del 1 al 6 que quepa en ningún lado.

En la práctica eso es **el tablero lleno**. Jugando, ninguna zona se queda sin salida, y
toda casilla vacía tarde o temprano queda junto a una llena, así que la partida siempre
acaba con las 49 casillas (lo confirmaron las partidas simuladas de [[Pruebas]]). Un
tablero con casillas libres que nadie puede llenar, como una zona roja con un número
repetido, solo se puede armar a mano en los tests, saltándose las reglas. Ver
[[Puntuación]] para lo que esto significa al contar puntos.

Al empezar siempre hay jugada: la preparación pone los 6 números, uno en cada casilla
inicial, así que saque lo que saque el dado ancla, hay al menos una casilla con ese
número.

> [!warning] Difiere del manual (decisión del 2026-10-04)
> El PDF dice que el número se anota en *cualquier* casilla libre. En este proyecto se
> decidió que el otro dado vaya pegado a una casilla con el número del dado ancla, para
> que cada jugada dependa de lo que ya hay en el tablero. Ver [[Reglas del juego]].

## La validación de una jugada

`evaluarJugada(tablero, posicion, ancla: a, valor: v)` (`validacion_jugada.dart`) responde
qué pasaría al anotar `v` en `posicion` cuando el dado ancla sacó `a`. Revisa en este orden
y devuelve uno de cuatro resultados (`sealed`):

| Resultado | Cuándo |
|---|---|
| `CasillaOcupada` | La casilla ya tiene número (por ejemplo, una de las 6 iniciales) |
| `SinVecinoConNumero(numero)` | Ninguna de sus vecinas (arriba, abajo, izquierda, derecha) tiene el número que se busca |
| `ReglaRota(region, valoresEnZona)` | Está junto a una casilla con el número, pero la regla de su zona no acepta el valor |
| `JugadaValida` | Libre, junto a una casilla con el número, y la zona lo acepta |

Las vecinas salen de `Posicion.vecinas`, que da las 4 ortogonales. En los bordes del
tablero algunas caen fuera de la grilla, y como `tablero.celdaEn` devuelve `null` para
esas, simplemente no cuentan.

La regla de color es la misma pregunta de siempre,
`region.tipo.regla.puedeAgregar(extraerValores(region), valor)`.

`SinVecinoConNumero` y `ReglaRota` traen lo necesario para explicarle al jugador **por
qué** no puede ponerlo ahí. La pantalla arma mensajes como estos, **sin coordenadas**:

- *"Esa casilla no está junto a ningún 4: el 2 va arriba, abajo o a un lado de un 4."*
- *"Zona azul — Todos iguales: todas las casillas llevan el mismo número. Ya tiene: 4"*, con
  la `descripcion` de cada regla.
- *"Zona naranja — Solo del 4 al 6."* Una zona naranja rechaza los números de fuera de
  su rango aunque esté vacía; como no tiene nada, el mensaje no dice "Ya tiene".

Entre "un" y el número va un espacio que no se corta (`\u00A0`), para que el número nunca
quede solo en la línea de abajo.

`hayJugada(tablero, ancla: a, valor: v)` dice si alguna casilla acepta `v` cuando el dado
ancla sacó `a`. Con eso se calculan "no hay jugada" y "la partida terminó".

## En la partida

Se juega siempre en una sala: la del servidor (en línea), o una dentro del celular (contra
bots y en la WiFi, ver [[Multijugador#Las salas en el celular (2026-11-20)]]). Cada
**ronda** es un turno para todos a la vez, con los mismos dados: la sala los tira, manda a
cada uno sus jugadas legales (`jugadas`, una por dado de ancla) y espera a que cada uno
anote o pase.

La pantalla (`vista_partida_en_linea.dart`), de arriba abajo:

- **La ronda** y los segundos que quedan (sin reloj contra bots).
- **Los dos dados** (`DadoWidget`). Se toca uno para hacerlo dado ancla: lleva aro lavanda
  y debajo ⚓ "ancla". Es el único lugar donde aparece el ancla. Un dado sin jugadas se ve
  apagado y no responde; si solo uno tiene jugadas, queda elegido solo.
- **Una indicación** de qué hacer: "Toca un dado: es el ancla…", "Anota el 2 en una casilla
  iluminada.", "Anotaste. Esperando a los demás…".
- **El tablero.** Las casillas que tienen el número del dado ancla **iluminan su número**:
  va en tinta oscura sobre un círculo blanco. Las casillas donde se puede anotar (las que
  mandó la sala) quedan encendidas, con aro blanco y brillo (`Iluminacion.posible`); las
  demás, nada: sin luz a medias (hasta el 2026-11-21, las que estaban junto al número pero
  la regla de su zona no dejaba se aclaraban un poco). **En el tablero no aparece ninguna ⚓
  ni ninguna coordenada.** Ver [[Interfaz del tablero]].
- **La explicación.** Al tocar una casilla vacía donde no se puede, la línea de arriba del
  tablero dice por qué durante 4 segundos (un punto del color de la zona y el texto, sin
  recuadro), con las reglas de la app, y no se manda nada. Se borra al cambiar de dado
  ancla, al anotar y con la ronda nueva.
- **Pasar turno**, solo cuando ningún dado tiene dónde anotar. La sala no pasa sola: así
  el jugador ve la tirada que le tocó, y solo se acepta si de verdad no hay jugada.

`CeldaWidget` recibe la `Iluminacion` y `numeroResaltado`, y `TableroWidget` los reparte con
`iluminacionDe` y `numeroResaltadoEn`. Así el tablero no sabe nada de dados ni de reglas:
solo dibuja lo que le dicen.

> [!note] La partida sola se quitó (2026-11-21)
> Hasta entonces se podía jugar solo, sin conexión: `PartidaBloc` (tirar, elegir el ancla,
> anotar, pasar) y `PantallaPartida`, con "Tirar dados", una barra de progreso de las 49
> casillas y "Jugar otra vez". Se decidió que no era una forma de jugar: sin conexión se
> juega contra bots o en la WiFi, y para practicar está "Contra bots" con un bot. Su código
> y sus pruebas quedan en git.

## Decisión: el ancla es solo un dado (2026-10-09)

Al principio la pantalla marcaba con un ⚓ las casillas del tablero que tenían el número del
dado ancla, y el código las llamaba "anclas" (`esAncla`, `SinAncla`). Eso mezclaba dos
cosas: el ancla es una decisión sobre los dados, y lo que hay en el tablero son solo
números. Se dejó el ancla únicamente en los dados, y en el tablero:

- la ⚓ se reemplazó por **iluminar el número** de esas casillas;
- en el código, `SinAncla` pasó a ser `SinVecinoConNumero`, `esAncla` pasó a ser
  `tieneNumeroBuscado`, y el `esAncla` de los widgets pasó a ser `numeroResaltado` /
  `numeroResaltadoEn`;
- los tests que hablaban de "ancla nueva" o "lejos del ancla" ahora hablan del número.

La mecánica no cambió: sigue siendo la misma regla.
