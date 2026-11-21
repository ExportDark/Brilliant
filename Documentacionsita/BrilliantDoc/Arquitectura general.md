# Arquitectura general

El diseño tiene **cuatro capas**, cada una respondiendo a una pregunta distinta y sin
saber casi nada de las demás.

Ver también: [[Modelo de dominio]] · [[Reglas de color en código]]

## Las 4 capas

### 1. ¿Dónde estoy? — `Posicion`

Un concepto puro de coordenadas (fila, columna). No sabe nada de colores, reglas ni
valores. Es solo "un lugar en la grilla". Ver [[Sistema de coordenadas]].

### 2. ¿Qué hay ahí? — `Celda`

Una posición + un valor (o vacío) + si es una casilla inicial. No sabe qué regla la
gobierna ni si su región está completa — solo es un dato.

### 3. ¿Qué regla aplica y a quién? — `TipoRegion` / `Region`

- `TipoRegion` es la idea abstracta de "un color de zona": qué regla de colocación le
  corresponde y cuántas casillas debe tener cada región de ese tipo. Es una definición,
  no una instancia física del tablero.
- `Region` es una instancia física concreta: un grupo real de casillas del tablero que
  comparte un `TipoRegion`. El tablero tiene 9 de estas.

La idea clave: **la regla no vive "suelta"** — vive pegada al tipo de región, y cada
región concreta sabe a cuál tipo pertenece. Así, validar un movimiento es siempre la
misma pregunta hecha de la misma forma: "¿esta región, con su regla, acepta este valor
nuevo?", sin importar si es rojo, verde o el color que sea.

### 4. ¿Cómo se arma todo y quién manda? — `Tablero` y los blocs

`Tablero` es el que conoce el layout fijo (qué región cae en qué posición) — es la única
pieza que "sabe todo" al construirse, y por eso puede armar las 9 regiones sin que nadie
tenga que buscar nada en tiempo de ejecución.

Encima van los **blocs**, uno por cada momento del juego: reciben lo que el jugador
intenta hacer, deciden si es válido y publican el estado resultante para que la pantalla
lo dibuje:

- `PreparacionBloc` administra el reparto de los valores iniciales. Ver
  [[Preparación de la partida]].
- `SalaBloc` sigue la sala en la que se juega: las rondas las manda la sala (el servidor,
  o el motor de salas dentro del celular). La validación de cada jugada es una función
  pura aparte, `evaluarJugada`, con la que la app explica por qué no se puede anotar en
  una casilla. Ver [[Turnos y jugadas]] y [[Multijugador]].

Hasta el 2026-11-21 también estaba `PartidaBloc`, de la partida sola, que se quitó.

Las pantallas (`ui/pantallas/`) se conectan a los blocs con `flutter_bloc`: cada una crea
su bloc con `BlocProvider`, lo dibuja con `BlocBuilder`/`BlocConsumer` y solo le manda
eventos. No decide nada por su cuenta. Para dibujar el tablero usan `TableroWidget`
(`ui/widgets/`), que recibe un `Tablero` ya con sus valores.

## El principio que atraviesa todo

Cada capa solo sabe resolver una pregunta (posición, valor, regla, layout, turno) y
nunca se mete en el trabajo de la capa vecina.

## Qué permite este diseño

| Pregunta | Quién la responde | Por qué funciona |
|---|---|---|
| ¿Qué pasa cuando haya **nuevos mapas**? | Un `Tablero` nuevo | El tablero es solo un layout separado de las reglas: un mapa nuevo es un archivo nuevo, sin tocar ninguna regla |
| ¿Y si hay **colores nuevos** con reglas? | Un `TipoRegion` nuevo | Se suma el color al enum, se reusa o escribe una función de regla, y una clase que la envuelva — sin tocar los demás colores |
| ¿A quién le pregunto si algo **está lleno**? | `Celda` (una casilla) y `Region` (una zona) | Las reglas no lo saben: solo validan movimientos, no llevan la cuenta del progreso |
| ¿Quién sabe la **puntuación final**? | El módulo `puntuacion/` | Lee el tablero ya terminado; ni las reglas ni el tablero calculan puntos |
| ¿Quién sabe qué regiones **están terminadas**? | `Region` (y `Tablero` agregando) | Compara casillas llenas contra su tamaño; ver [[Modelado de regiones]] |

En resumen: separar "¿puedo poner esto aquí?" (reglas) de "¿qué hay en el tablero?"
(modelo) y de "¿cómo va la partida?" (juego/puntuación) permite que cada pregunta nueva
se resuelva agregando código en su capa, sin tocar lo que ya funciona y ya está probado.

## Estructura de carpetas

```
lib/
  modelo/     Posicion, Celda, ColorZona, TipoRegion, Region, extraerValores, Tablero
  reglas/     ReglaColor + funciones puras + una clase por color
  juego/      PreparacionBloc, con su estado y sus eventos, y evaluarJugada /
              jugadasLegales (validación de jugadas)
  cuenta/     ClienteCuentas, AlmacenDeSesion, BuscadorDeServidores,
              ServidorCubit, SesionBloc y ModoDeJuego
  multijugador/ modelos de la sala, ClienteSalas y SalaBloc
    motor/    MotorDeSalas (las salas dentro del celular, sin conexión), la
              puntuación y ClienteSalasLocal
    bots/     Bot (fácil, normal, difícil), TableroDelBot y ConductorDeBots
    lan/      SalaLan (la sala del celular anfitrión, por HTTP), abrir y anunciar
              la sala, y ClienteLan (buscar salas en la WiFi y unirse)
  ui/
    widgets/    CeldaWidget, TableroWidget, DadoWidget, TarjetaDeMapa,
                ListaDeServidores, IndicadorDelServidor…
    pantallas/  elegir mapa, preparación y partida (cada una con su bloc),
                las de cuenta, y multijugador/ (lobby, partida en línea, resultado)
tool/         exportar_para_el_servidor.dart: los mapas y las jugadas en JSON
test/         misma estructura que lib/, un test por archivo de lógica
(el servidor es un programa aparte, en Python/Django, en el repo `Brilliant-servidor`)
```

Las cuentas del lado de la app viven en su propia capa, `lib/cuenta/`: el cliente HTTP
del servidor, el almacén cifrado de la sesión, el buscador de servidores en la red, el
`ServidorCubit` (dónde está el servidor y si contesta) y el `SesionBloc`. No saben nada del juego,
y el juego no sabe nada de ellas: solo la raíz de la app decide si se juega o se inicia
sesión. Ver [[Cuentas en la app]].

El multijugador también tiene su capa, `lib/multijugador/`: no valida jugadas ni calcula
puntos, solo habla con el servidor (que manda) y guarda la sala como se la devuelve. Ver
[[Multijugador]]. Sin conexión no hay servidor: `lib/multijugador/motor/` tiene un port del
motor de salas del servidor, que da la misma vista, y las pantallas no saben dónde está la
sala. Ver [[Multijugador#Las salas en el celular (2026-11-20)]]. En la WiFi, un celular
atiende ese motor por HTTP con las mismas rutas que el servidor (`lib/multijugador/lan/`,
ver [[Multijugador en LAN]]).

El servidor no comparte código con la app: se hablan por HTTPS, con una API JSON. Las
reglas del juego están en los dos (Dart y Python), y una prueba de cada lado exige que den
lo mismo. Ver [[Servidor de cuentas]].
