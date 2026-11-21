# Multijugador en LAN

"En esta WiFi": jugar con otros celulares de la misma red, sin PC, sin servidor y sin
cuentas. Un celular crea la sala y los demás la ven en una lista y se unen con su nombre.
Construido el 2026-11-20. Solo existe **sin conexión**: lo que corre en un celular no
cuenta para el ELO (ver [[Modos de juego]]), y en línea se juega en las salas del servidor.

Ver también: [[Modos de juego]] · [[Multijugador]] · [[Contra bots]] · [[Pruebas]]

## Cómo se juega

1. El inicio sin conexión tiene dos opciones: **"Contra bots"** y **"En esta WiFi"**. En
   la web no aparece la WiFi: el navegador no deja atender una sala.
2. **"En esta WiFi"** tiene **"Crear sala"** y la lista **"Salas en esta WiFi"**, que se
   llena sola al abrir y con "Buscar de nuevo". Cada sala dice cuántos hay ("2 de 6"), o
   por qué no se puede entrar: "Ya empezó.", "Está llena." o "Es de otra versión de la
   app.".
3. **Quien crea la sala** es el anfitrión. Su lobby dice "Sala de ana" en lugar de un
   código, y "Los demás la encuentran en "En esta WiFi". Deja la app abierta mientras
   juegan.".
4. **Quien toca una sala** entra con su nombre de sin conexión. Si ya hay alguien con ese
   nombre (sin importar mayúsculas), lo dice: "Ese nombre ya está en la sala.". Su lobby
   dice el nombre de la sala y "Pueden entrar hasta 6.".
5. La partida es la del multijugador, con **los tiempos del servidor**: 60 s para repartir
   y por ronda, y quien pasa 10 s sin preguntar queda fuera. Los avisos de conexión son
   los de siempre ("Reconectando…", "Se perdió la conexión.").
6. **Si el anfitrión se va**: desde el lobby, la sala se cierra para todos ("El anfitrión
   cerró la sala."); en la partida, los demás ganan. Su celular sigue atendiendo la sala
   **15 s** más, para que alcancen a verlo, y se cierra.

## Cómo está hecho

**El anfitrión** (`lib/multijugador/lan/`):

- `SalaLan` (`sala_lan.dart`) es un `MotorDeSalas` con los tiempos de siempre y las rutas
  HTTP para los demás (`shelf_router`). Son **las mismas rutas y el mismo JSON que el
  servidor de la PC** (`/salas/<código>/` con el 304, `mapa/`, `empezar/`, `preparacion/`,
  `jugada/`, `rendirse/`), así los invitados juegan con el `ClienteSalasHttp` de siempre,
  sin cambiarlo. Las propias de la WiFi:
  - `GET /lan/`: qué sala es (nombre, anfitrión, cuántos hay, estado y versión), sin
    token;
  - `POST /lan/unirse/` con `{"nombre"}`: entra y devuelve `{"token", "codigo"}`.
- **El token** es de esta sala: 128 bits de `Random.secure()`, nunca uno de una cuenta.
  Sin token, o con uno inventado: 401.
- **Los límites:** el nombre sigue las reglas del usuario de una cuenta y no se repite en la
  sala; un cuerpo de más de 4 KB se rechaza (413) sin leerlo entero; hasta 6 jugadores.
- El anfitrión juega dentro de su app con `ClienteSalasLocal`, sobre el mismo motor.
- `abrirAnfitrionLan` (`anfitrion_lan_io.dart`) atiende con `shelf_io` en el puerto
  **8444**, en todas las direcciones del celular, y anuncia la sala en la red (mDNS, con el
  paquete `nsd`) como `_brilliant-sala._tcp`. Si no se puede anunciar, la sala igual se
  encuentra probando direcciones. Al cerrar, quita el anuncio y apaga el servidor. Solo
  está encendido mientras hay sala.

**Los invitados:**

- `crearBuscadorDeSalasLan` busca **por las dos vías a la vez**: el anuncio mDNS y el
  barrido del puerto 8444 en las direcciones de la red, porque los hotspots y muchos
  routers no dejan pasar el anuncio. Son los buscadores del servidor
  (`BuscadorNsd`, `BuscadorPorBarrido`), que ahora reciben el tipo, el puerto y el esquema.
- `ClienteLan` (`cliente_lan.dart`) le pregunta a cada dirección encontrada qué sala es
  (2 s como mucho; lo que no contesta como una sala de Brilliant no se lista), se une, y
  arma el cliente de salas: un `ClienteSalasHttp` sobre un `ClienteCuentas` con un cliente
  HTTP común, la dirección del anfitrión y el token de la sala.
- **HTTP sin TLS:** por la WiFi solo viajan nombres, jugadas y el token de la sala, nunca
  contraseñas ni tokens de cuenta. En Android, `dart:io` deja usar HTTP sin configurar
  nada (se comprobó en el emulador).
- **La versión** (`versionDeLaSalaLan`, hoy 2: desde el 2026-11-21, con los números del
  tablero de los demás) va en `GET /lan/`. Si cambia lo que se
  hablan los celulares, se sube, y una app de otra versión ve la sala pero no puede
  entrar. Si aun así contesta algo que la app no entiende: "Esa sala es de otra versión
  de la app.".

`PantallaEnEstaWifi` (`lib/ui/pantallas/pantalla_en_esta_wifi.dart`) arma todo esto, y la
partida es `PantallaMultijugador` con `enLaWifi: true`, que solo cambia lo que dice el
lobby.

## Probar sin dos celulares

- **El emulador de invitado:** `dart run tool/anfitrion_lan.dart [nombre] [--con=N]
  [--dificultad=normal]` atiende una sala en la PC, que juega un bot. El emulador la
  encuentra por barrido en 10.0.2.2 (su red no deja pasar el mDNS).
- **El emulador de anfitrión:** `adb -s emulator-5554 forward tcp:8444 tcp:8444`, y desde la
  PC cualquier cliente HTTP le habla a `http://127.0.0.1:8444/` con las rutas de arriba.

Se probó así el 2026-11-20:

- de invitado, encontrar la sala de la PC, unirse, repartir y jugar una ronda; con el modo
  avión, "Reconectando…" y "Se perdió la conexión.", y la PC lo marcó desconectado;
- de anfitrión, el lobby con "Sala de …", el invitado de la PC que aparece, empezar,
  repartir y jugar; al rendirse el anfitrión, el invitado vio que ganó por "el anfitrión se
  fue"; y al cerrar la sala desde el lobby, siguió contestando 15 s y se apagó.

## Lo que hay que saber

- ⚠️ **El anfitrión tiene que dejar la app abierta.** Si la pasa a segundo plano, Android
  puede dormirla: deja de atender y, a los 10 s, los demás ven que se perdió la conexión.
- Algunos routers no dejan que los aparatos de la WiFi se hablen entre sí (aislamiento de
  clientes). Ahí, el hotspot de uno de los celulares.
- Falta probar con **dos celulares de verdad** en la misma WiFi o en un hotspot.

## Pruebas

- `test/multijugador/lan/sala_lan_test.dart`: una `SalaLan` de verdad en `localhost`, por
  HTTP. Qué dice sin token, unirse y ver la sala como la del servidor, el nombre repetido o
  inválido, el 401, el 304, el 413, **una partida entera de 3** (el anfitrión dentro de la
  app y dos invitados por HTTP), el anfitrión que se va y buscar.
- `test/ui/pantallas/en_esta_wifi/en_esta_wifi_test.dart`: por la pantalla, con un cliente
  HTTP falso que lleva cada pedido directo al manejador de la sala. La opción en "Jugar con
  otros", la lista (con la de otra versión), "Buscar de nuevo", unirse hasta el reparto, el
  nombre repetido, crear la sala y cerrarla, el error al crearla, y los 5 tamaños.
