# Cuentas en la app

Cómo la app crea la cuenta, inicia y cierra la sesión, y borra la cuenta, hablando con el
[[Servidor de cuentas]]. Desde el 2026-11-20 también se entra **sin conexión**, solo con
un nombre: ver [[#Los dos modos (2026-11-20)]] y [[Modos de juego]].

Ver también: [[Servidor de cuentas]] · [[Modos de juego]] · [[Arquitectura general]] ·
[[Pruebas]]

## Los dos modos (2026-11-20)

- **"Entrar"** (antes "Iniciar sesión") tiene dos caras: **en línea** (usuario,
  contraseña, crear la cuenta y el enlace discreto "Jugar sin conexión") si hay servidor,
  y **sin conexión** (solo el usuario y "Jugar sin conexión", y el enlace "Iniciar sesión"
  si aparece un servidor) si no. Cambia sin saltos: el campo "Usuario" es el mismo, solo
  con un resultado firme del servidor, nunca a mitad de algo, y lo que eligió el jugador
  se respeta. El detalle, en [[Modos de juego#Cómo se entra, sin saltos]].
- **Sin conexión** el nombre sigue las mismas reglas que el usuario de una cuenta
  (`problemaConElUsuario`), se guarda en el aparato (`leerNombreSinConexion`) y al abrir
  la app se entra directo, sin esperar al servidor. Nada se le manda al servidor.
- **Con la cuenta**, el inicio es el multijugador del servidor (contra bots y la WiFi son
  de sin conexión). "Mi cuenta" suma **"Jugar sin conexión"**, que cierra la sesión de la
  cuenta y entra sin conexión con el mismo nombre.
- **Sin conexión**, el ícono de persona abre **"Tu nombre"** (`pantalla_tu_nombre.dart`):
  cambiar el nombre, el indicador del servidor e "Iniciar sesión".
- `AlmacenDeSesion` guarda también el último modo (`leerUltimoModo`): "Entrar" empieza
  con esa cara mientras busca el servidor. El `SesionBloc` lo tiene leído desde que revisa
  la sesión (`ultimoModo`), así la pantalla no parpadea en el primer cuadro.
- El `ServidorCubit` ya no pasa por "Buscando…" en la revisión que se hace sola cada 10 s
  si ya estaba sin servidor, y sin conexión no la hace (`reintentosAutomaticos`).

## El recorrido

1. **Al abrir la app**, si se entró sin conexión, entra directo al inicio sin conexión
   (contra bots o en la WiFi). Si hay
   una sesión de cuenta guardada, se revisa con el servidor (`quién soy`):
   - si el token sirve, entra directo al **inicio en línea** (el multijugador);
   - si venció, lo olvida y muestra **"Iniciar sesión"** con el aviso "Tu sesión se cerró. Vuelve a entrar.";
   - si el servidor no contesta, lo busca en la red (ver [[#Encontrar el servidor]]); si
     tampoco así, deja jugar igual: el juego no necesita el servidor, y la sesión se
     vuelve a revisar la próxima vez.
2. **"Entrar"**, en su cara en línea, pide usuario y contraseña. Desde ahí, **"Crear
   cuenta"** pide el usuario y la contraseña dos veces. Al crearla, la sesión se inicia
   sola.
3. En el **inicio en línea**, el ícono de persona abre **"Mi cuenta"**, con el usuario y
   tres acciones:
   - **Cerrar sesión**;
   - **Jugar sin conexión** (desde el 2026-11-20): cierra la sesión y entra sin conexión
     con el mismo nombre;
   - **Borrar cuenta**, en rojo. Abre un diálogo que avisa que no se puede deshacer y
     pide la contraseña.
4. Al cerrar sesión o borrar la cuenta, la app vuelve sola a "Iniciar sesión", con el
   aviso "Cuenta borrada." al borrarla (al cerrar sesión, ninguno: repetiría lo que el
   jugador acaba de hacer).

La sesión se recuerda: al cerrar la app y volverla a abrir no hay que escribir la
contraseña otra vez.

## El código: la capa `lib/cuenta/`

| Archivo | Qué hace |
|---|---|
| `cliente_cuentas.dart` | `ClienteCuentas`: un método por cada ruta de la API (`crearCuenta`, `entrar`, `quienSoy`, `salir`, `borrarCuenta`). Convierte las respuestas en errores con tipo: `ErrorDeCuenta` (los mensajes del servidor, por campo y generales), `SesionVencida` (401) y `SinConexion` |
| `cliente_http.dart` + `_io` / `_web` | Crean el cliente HTTP de cada plataforma (import condicional) |
| `direccion_del_servidor.dart` | La dirección por defecto, leer la que escribe el jugador (`192.168.137.252`, `ip:puerto` o una URL `https`) y mostrarla corta |
| `buscador_de_servidores.dart` + `_io` / `_web` | `BuscadorDeServidores`: busca en la red los servidores que se anuncian. En Android, `BuscadorNsd`, con el paquete nsd; en la web, `SinBuscar` |
| `almacen_de_sesion.dart` | `AlmacenSeguro` guarda el usuario, el token y la dirección del servidor elegida con `flutter_secure_storage`: cifrados, con una clave del Keystore de Android. La contraseña nunca se guarda |
| `reglas_de_cuenta.dart` | Las reglas del nombre de usuario y de la contraseña, las mismas del servidor y con los mismos mensajes: `problemaConElUsuario` y `problemaConLaContrasena` |
| `servidor_cubit.dart` (+ `_state`) | `ServidorCubit`: dónde está el servidor y si contesta (`revisando`, `disponible`, `noDisponible`), arriba de toda la app |
| `sesion_bloc.dart` (+ `_event`, `_state`) | `SesionBloc`: la sesión del jugador, arriba de toda la app: con la cuenta o sin conexión |
| `modo_de_juego.dart` | `ModoDeJuego`: sin conexión o en línea (ver [[Modos de juego]]) |

Las pantallas están en `lib/ui/pantallas/`:

- `pantalla_entrar.dart`;
- `pantalla_crear_cuenta.dart`;
- `pantalla_mi_cuenta.dart`, con el diálogo de borrar;
- `dialogo_del_servidor.dart`, que se abre tocando el indicador del servidor en "Iniciar
  sesión";
- `pantalla_tu_nombre.dart`, sin conexión: el nombre, cambiarlo e "Iniciar sesión";
- `puerta_de_sesion.dart`, la raíz: muestra "Entrar", el inicio en línea (el
  multijugador) o el inicio sin conexión (`pantalla_inicio_sin_conexion.dart`) según la
  sesión.

Tres piezas son compartidas:

- `CampoDeContrasena`: el campo con el ojo para mostrar la contraseña;
- `LogoBrilliant`: cinco fichas con los colores de las zonas;
- `RecuadroDeAviso`: el recuadro arena de los avisos, que antes era solo la explicación
  de la partida.

## Decisiones

- **La app solo confía en la autoridad local.** En Android y Windows, el cliente HTTP usa
  un `SecurityContext(withTrustedRoots: false)` con el certificado de la autoridad del
  servidor (`assets/certificados/brilliant_ca.pem`). Es como fijar el certificado: un
  certificado de otra autoridad, aunque sea válido, no sirve. En la web decide el
  navegador. Ver [[Servidor de cuentas]].
- **El token no sale del bloc.** Las pantallas solo ven el usuario; el token lo guarda
  el almacén cifrado y lo usa el bloc.
- **Los pedidos se atienden de a uno, en orden.** El bloc tiene un solo manejador con un
  transformador secuencial (`asyncExpand`). Por defecto, bloc atiende los eventos al
  mismo tiempo: un segundo toque a "Entrar", o cerrar sesión mientras se revisa la sesión
  guardada, se cruzaban con el pedido anterior. Lo encontraron los tests del bloc.
- **Los errores del servidor se muestran tal cual**, en español, debajo de su campo
  ("Ya existe un usuario con este nombre.") o en el recuadro de avisos ("No puede iniciar
  sesión con las credenciales proporcionadas."). También los de knox, que vienen en
  `error`: antes se perdían. Ver [[#Las reglas de las cuentas]].
- **Al escribir de nuevo, el error anterior se va**, y también al pasar de una pantalla de
  cuenta a otra (`AvisosDescartados`).
- **Cerrar sesión sin conexión la cierra igual** en el aparato: el token se olvida, y en
  el servidor vence solo.
- **Al entrar o salir, se vuelve a la raíz.** Un `BlocListener` arriba del `MaterialApp`
  cierra todo lo que haya encima (crear cuenta, mi cuenta, el diálogo de borrar) cuando
  cambia la etapa de la sesión.

## Las reglas de las cuentas

Las mismas del servidor (ver [[Servidor de cuentas#Las reglas de las cuentas]]). La app
las revisa en "Crear cuenta" antes de mandar nada, con los mismos mensajes:

| Qué | Regla en la app |
|---|---|
| Nombre de usuario | De 3 a 20 caracteres: letras sin acento, números, punto, guion y guion bajo. El campo no deja escribir más de 20 y lo explica debajo. Se recortan los espacios del borde |
| Contraseña | De 8 a 128 caracteres. **Nunca se recorta**: los espacios del borde son parte de ella |
| Las dos contraseñas | Tienen que coincidir |

Lo que solo sabe el servidor lo dice él, en su campo o en el recuadro de avisos:

- que el nombre ya existe, también con otras mayúsculas: "ANA" choca con "ana";
- que la contraseña es común o se parece al usuario;
- que la cuenta tiene la sesión activa en otro aparato.

"Iniciar sesión" no revisa reglas: manda lo escrito, con el usuario recortado, y se entra
escribiéndolo con cualquier mayúscula.

Los largos se cuentan en caracteres (runas), como Python, y no en unidades de UTF-16:
un emoji cuenta como uno.

### Cerrar sesión llega al servidor

El servidor cierra las conexiones inactivas a los 5 segundos. El cliente HTTP
(`cliente_http_io.dart`) cierra las suyas a los 2, y `ClienteCuentas._pedir` reintenta una
vez, por una conexión nueva, los pedidos que no cambian nada (todos menos crear y borrar la
cuenta) cuando el primero falla por conexión. Antes, el primer pedido después de una pausa
fallaba sin llegar y el cierre de sesión se perdía. Ver [[Historial de cambios]].

### Si el cierre de sesión no llega: "sesión por cerrar"

Al cerrar sesión, `SesionBloc` le avisa al servidor (pasando por `_conElServidor`, así
lo encuentra si cambió de IP). En este aparato la sesión se cierra siempre, pero:

- si el servidor se enteró (204, o 401 porque ya no valía), listo;
- si no, guarda el token como **sesión por cerrar** (`AlmacenDeSesion.leerPorCerrar` /
  `guardarPorCerrar`) para avisarle después.

En los dos casos vuelve a "Iniciar sesión" **sin aviso** (desde el 2026-11-18): decir
"Cerraste sesión." repetía lo que el jugador acababa de hacer, y explicar cómo se le avisa
al servidor después era un detalle de adentro.

`_cerrarPendiente()` lo reintenta **al abrir la app, antes de entrar o de crear la cuenta**
(así, en el mismo celular, nunca te bloquea el 409 de tu propia sesión) **y en cada latido
sin sesión**. Si el servidor ya no sabe de esa sesión (se reinició o venció), se da por
cerrada. Antes, `_alSalir` se tragaba el error y decía "Cerraste sesión." aunque la sesión
siguiera abierta en el servidor.

### Una sola sesión activa: el latido

Una cuenta tiene una sola sesión **activa**: usada en los últimos 5 minutos. Para que la
del aparato que se está usando cuente como activa:

- **cada 2 minutos, con la app en primer plano**, `BrilliantApp` manda `SesionLatido`, y
  el `SesionBloc` pregunta "quién soy" con el token;
- **al volver a la app**, también;
- **en segundo plano no**: un celular guardado en el bolsillo deja de contar como activo
  y se puede entrar en otro.

Si el latido recibe 401 (la sesión venció a los 5 minutos sin uso, el servidor se
reinició o se entró con la cuenta en otro aparato), la app vuelve a "Iniciar sesión" con el
aviso "Tu sesión se cerró. Vuelve a entrar.". Sin conexión no cierra nada: el
juego sigue.

Entrar con la cuenta activa en otro aparato muestra el mensaje del servidor en el recuadro
de avisos: "Esta cuenta ya tiene la sesión iniciada en otro aparato. Ciérrala allá, o
espera unos minutos si ya no la usas."

## Encontrar el servidor

El servidor corre en la PC, y la IP de la PC cambia con la red: en otra WiFi, el APK
compilado con la IP vieja ya no lo encontraba. Por eso la dirección es dinámica.

### La dirección de partida

Se elige al compilar, con `--dart-define=SERVIDOR=...`. Sin eso:

| Dónde corre la app | Dónde busca el servidor primero |
|---|---|
| Emulador de Android | `https://10.0.2.2:8443` (así ve el emulador a la PC) |
| Web y Windows | `https://localhost:8443` |

Si el jugador elige otra, se guarda en el aparato y se usa desde que se abre la app.

### Si está disponible, a la vista

En "Iniciar sesión", debajo de los botones, el **indicador del servidor** dice si se puede
entrar, antes de intentarlo:

| Se ve | Cuándo |
|---|---|
| Una ruedita y "Buscando el servidor…" | Mientras revisa o busca |
| Un punto verde y **"Servidor disponible"**, con el nombre si lo encontró buscando ("Brilliant en ORION"), o "Listo para jugar." | El servidor contesta |
| Un punto rojo y **"Sin servidor"**: "No contesta. Toca para buscar otro." | No contesta, y en la red no se encontró otro |

Desde el 2026-11-18, **nada de lo que se ve al buscar el servidor habla de cómo funciona por
dentro**: ni direcciones ni puertos (antes decía "No contesta en 10.0.2.2"), ni la PC, ni
los archivos del servidor. La dirección solo se ve en el campo donde se escribe, en el
diálogo "Servidor".

Tocándolo se abre el diálogo "Servidor".

Lo lleva el `ServidorCubit`, que **vuelve a revisar solo**:

- al abrir la app;
- al volver a la app desde segundo plano (por ejemplo, después de cambiar de WiFi en los
  ajustes), con un `AppLifecycleListener`;
- cuando cambia la red del aparato (otra WiFi, o se queda sin red), con el paquete
  connectivity_plus;
- cada 10 segundos mientras no hay servidor, para notar cuando se enciende;
- cuando un pedido de la sesión no llega.

Revisar es preguntar "quién soy" sin token, esperando 4 segundos como mucho: el servidor
contesta 401, y eso es que está. Si no contesta, se busca en la red.

### Si no contesta, se busca en la red

El servidor se anuncia en la WiFi con mDNS / DNS-SD, como un servicio `_brilliant._tcp`
(ver [[Servidor de cuentas]]). Cuando el servidor no contesta, al revisarlo o en un pedido
de la sesión (al abrir con la sesión guardada, al entrar, al crear la cuenta o al
borrarla), el `ServidorCubit`:

1. busca en la red de **dos formas a la vez** (`BuscadorCombinado`), unos 3 segundos:
   - **mDNS**: los servidores que se anuncian (`BuscadorNsd`);
   - **probando direcciones** (`BuscadorPorBarrido`, desde el 2026-11-11): toma la IP del
     celular en la WiFi (por ejemplo 192.168.1.37) y prueba el puerto 8443 en las otras 253
     de su red, 48 a la vez y con 0,4 s de espera cada una. Sirve cuando el anuncio mDNS
     no llega, que es lo común: lo bloquean el firewall de Windows (con la red como
     "Pública"), muchos routers y los hotspots. El puerto 8443 tiene que estar abierto
     igual para jugar, así que esto funciona donde funcione el juego. Solo recorre redes
     locales (10.x, 172.16–31.x, 192.168.x), no la de los datos móviles. Las direcciones
     que encuentra no traen nombre: se le pregunta a cada servidor con `GET /servidor/`
     ("Brilliant en ORION"), y si es uno de antes que no lo dice, se llama "Servidor
     Brilliant" (hasta el 2026-11-18, por su IP; dos así no se juntan en uno);
2. le pregunta a cada dirección si contesta, con el mismo cliente que solo confía en la
   autoridad de Brilliant: así solo cuentan los servidores de Brilliant. Si un servidor
   aparece con varias IPs, o por las dos búsquedas, queda una vez;
3. según cuántos contestan:
   - **uno**: se cambia a él y lo guarda; si era un pedido, el `SesionBloc` lo repite. El
     jugador no nota nada;
   - **varios**: no elige, porque cada uno tiene sus propias cuentas. "Iniciar sesión"
     muestra la lista ("Elige un servidor:");
   - **ninguno**: "Sin servidor" en el indicador, y nada más: desde el 2026-11-18 no se
     repite en un recuadro rojo.

Mientras el servidor contesta, no se busca nada. Así, **si la PC y el celular se pasan a
otra WiFi**, el servidor se vuelve a levantar y a anunciar en la nueva, y la app, al
notar el cambio de red, lo encuentra ahí.

### El diálogo "Servidor"

El indicador abre un diálogo con:

- **"En tu red"**: los servidores que encuentra al abrirse, cada uno con su nombre, como
  "Brilliant en ORION", y "Disponible". Solo aparecen los que contestan. Basta con tocar
  uno; el que se usa ahora lleva una palomita. Si no hay ninguno, lo dice y deja
  **buscar de nuevo**;
- **la dirección a mano**, por si no aparece: "¿No aparece? Escribe su dirección. Pídesela a
  quien encendió el servidor." (en la web, donde no se busca: "Escribe la dirección del
  servidor. Pídesela a quien lo encendió."). Hasta el 2026-11-18 mandaba a mirar lo que
  muestra `iniciar.bat` al arrancar: un archivo del servidor que el jugador no conoce;
- **Restablecer**, que vuelve a la dirección de partida.

Al elegir o guardar, el `ServidorCubit` lo guarda y revisa que conteste, y el indicador lo
muestra. El diálogo solo se abre desde "Iniciar sesión": la sesión es de un servidor en
particular.

### Decisiones

- **mDNS con paquetes**, como pide "Desiciones NETWORK.txt": zeroconf en el servidor y
  nsd en la app, que usa el `NsdManager` de Android. Nada de sockets a mano.
- **Que se anuncie no lo hace confiable.** Antes de usar un servidor encontrado se le
  pregunta por HTTPS con la autoridad de Brilliant: uno ajeno que se anunciara igual no
  pasa.
- **En la web no se busca**: el navegador no deja hacer mDNS. Ahí solo se escribe la
  dirección.
- **El permiso `CHANGE_WIFI_MULTICAST_STATE`** en `AndroidManifest.xml`, para que Android
  deje recibir el multicast de mDNS. Además del de internet, que el APK de release no
  traía. Ver [[Versión Android]].
- **Un cubit aparte para el servidor**, no un pedazo del `SesionBloc`: dónde está el
  servidor y si contesta no es lo mismo que quién inició sesión, y así cualquier pantalla
  puede mostrarlo. Es un cubit y no un bloc con eventos porque la sesión necesita la
  respuesta de `buscarOtro` para saber si puede repetir el pedido.
- **Revisar, buscar y elegir van de a uno** en el cubit, y dos revisiones pedidas antes de
  empezar son una sola: al cambiar de WiFi llegan varios avisos de red seguidos.
- **Si mientras tanto ya se cambió a otro**, la sesión no vuelve a buscar: al abrir con la
  sesión guardada, la revisión del cubit y la de la sesión no buscan dos veces.
- **Todo se inyecta en `BrilliantApp`**: el cliente, el almacén, el buscador, los avisos
  de cambio de red y cada cuánto revisar. Los tests usan `BuscadorFalso`, que
  "encuentra" lo que cada test anuncia, y un `StreamController` como red.

## Cómo se probó

- **Tests**, con un servidor falso en memoria (`ServidorFalso`, en
  `test/cuenta/ayudantes_cuenta.dart`). Contesta como el de verdad: las mismas rutas,
  los mismos códigos y los mismos mensajes. Ver [[Pruebas]].
- **Contra el servidor de verdad**, con
  `flutter test --dart-define=CON_SERVIDOR=true test/cuenta/contra_el_servidor_test.dart`:
  - crear la cuenta, entrar, quién soy, salir y borrarla, por HTTPS;
  - un cliente que confía en las autoridades del sistema, y no en la de Brilliant, no se
    conecta.
- **En el emulador de 360 px**, con el servidor levantado:
  - crear la cuenta lleva a elegir el mapa;
  - al cerrar y reabrir la app, sigue la sesión;
  - en "Mi cuenta", una contraseña mala muestra "Contraseña inválida." y con la buena
    la cuenta se borra.
- **En Edge sin ventana** (ignorando el certificado): crear la cuenta, mi cuenta y
  borrarla en la versión web.
- **Al cambiar la PC de red** (a 192.168.137.252), en el emulador: escribir la
  dirección nueva en "Servidor" conecta.
- **Las reglas, con el servidor de verdad** (2026-11-04):
  - las 3 pruebas de `contra_el_servidor_test.dart` pasan;
  - en el emulador, "ana@x" muestra "Solo puede tener letras sin acento…" sin mandar
    nada;
  - con la cuenta abierta desde un script de Python que hace de otro celular, entrar en
    el emulador escribiendo el nombre en mayúsculas muestra "Esta cuenta ya tiene la
    sesión iniciada en otro aparato…".
- **El indicador, con el servidor de verdad**, en el emulador (2026-11-04):
  - al abrir, "Servidor disponible · 10.0.2.2";
  - al apagarle la WiFi y los datos al emulador (`adb shell svc wifi disable`), la app
    lo nota sola y pasa a "Sin servidor";
  - al prenderlos, vuelve sola a "Servidor disponible", sin tocar nada;
  - crear una cuenta lleva a "Elige un mapa", y borrarla vuelve a "Iniciar sesión" con el
    indicador en verde.
- **La búsqueda en la red**, en el emulador: el registro de Android muestra que la app
  toma el permiso de multicast y busca `_brilliant._tcp.local` durante 3 segundos, y el
  diálogo pasa de "Buscando servidores…" a "No se encontró ningún servidor". El emulador
  no puede encontrar el de la PC, porque su red (NAT) no deja pasar el multicast. Eso se
  prueba en un celular de verdad.
- **El anuncio**, desde la PC: un `ServiceBrowser` de zeroconf encuentra "Brilliant en
  ORION" en 192.168.137.252, puerto 8443.

## Varios servidores en la red

Si en la red contestan varios servidores, `ServidorCubit` no elige: pasa a `Disponibilidad.variosEncontrados` y guarda la lista en `ServidorState.encontrados`, para que el jugador elija (cada servidor tiene sus cuentas). `buscarEnLaRed()` vuelve a buscar sin revisar antes el servidor de ahora.

En "Iniciar sesión" y "Crear cuenta", `ServidorParaEntrar` muestra la lista de servidores (`ListaDeServidores`, la misma del diálogo) cuando hay varios, y qué hacer cuando no hay ninguno. "Entrar" y "Crear cuenta" solo se habilitan con un servidor que contesta (`servidorListo`), y se habilitan solos cuando aparece.

"Iniciar sesión" recuerda el último usuario que entró (`AlmacenDeSesion.leerUltimoUsuario`, clave `ultimo.usuario`) y deja el cursor en la contraseña. La contraseña nunca se guarda. Al borrar la cuenta, el usuario se olvida.

## Mensajes de error

Desde el 2026-11-18, **una situación, un mensaje**, corto, de tú y sin datos de adentro:

- **Demasiados intentos** (el servidor responde 429): "Demasiados intentos. Espera 42 s." (o "Espera 50 min." si es larga; el número sale del mensaje del servidor).
- **El servidor no contestó a tiempo** (`SinConexion.agotada`): "El servidor tardó en contestar. Intenta de nuevo."
- **No hay con quién hablar**: lo dice el indicador ("Sin servidor"), sin un recuadro que lo repita. Al borrar la cuenta, donde no hay indicador: "Sin conexión con el servidor. Intenta de nuevo."
- **Cualquier otra respuesta inesperada** (un 401 al entrar, un "sí" sin token, un rechazo sin mensaje, un 500): "El servidor tuvo un problema. Intenta de nuevo."
- Los mensajes del servidor (usuario tomado, contraseña común, sesión en otro aparato…) se escriben en el servidor, cortos y de tú: "Usuario o contraseña incorrectos.", "Ese nombre ya está en uso", "Es demasiado común", "Tu cuenta está abierta en otro aparato. Ciérrala allá o espera 5 min.".
- Usuario que no existe y contraseña mala dan el mismo mensaje. Cuenta abierta en otro aparato: ya tenía su mensaje.
- Un servidor que contesta 429 u otro rechazo **está disponible**: `probarConexion` ya no lo toma por "sin servidor".

### Los botones de cuenta (2026-11-18)

- **Enter en el teclado** respeta lo mismo que el botón: sin servidor, o con un pedido en
  camino, no manda nada.
- **Lo que va en camino no se corta:** el diálogo de borrar la cuenta no se cierra
  mientras se borra, y "Crear cuenta" no deja salir mientras se crea.
- **Nada se manda dos veces:** después de un tiempo agotado, entrar, crear o borrar la
  cuenta no se repiten en otro servidor (el pedido pudo haber llegado); solo se repite si
  no hubo conexión. Un segundo "Entrar" con la sesión ya iniciada no se manda.
- **Si la cuenta se creó pero no se pudo entrar**, "Crear cuenta" vuelve sola a "Iniciar
  sesión" con el aviso y el usuario escrito.
- **Lo inesperado no deja esperando** (el almacén que falla, una respuesta de otra forma).
- **Solo una respuesta de Brilliant (JSON) cuenta como "Servidor disponible"**: una
  página de otro programa en esa dirección no.
