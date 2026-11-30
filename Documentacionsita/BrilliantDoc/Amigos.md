# Amigos

Agregar amigos por su nombre de usuario, ver si están en línea, buscando partida o jugando, e
invitarlos al lobby de tu sala. Solo en línea. Construido el 2026-11-26.

Ver también: [[Buscar partida]] · [[Clasificación y ELO]] · [[Servidor de cuentas]] · [[Multijugador]]

## Qué se puede hacer

- **La pestaña es una sola hoja que no se desplaza** (2026-11-30, ver [[Pantallas sin desplazar]]): el
  campo del nombre y el botón de mandar en **una fila**, un renglón fijo para el mensaje del último
  pedido (así no mueve la lista), y **una sola lista por páginas** con filas del mismo alto: primero las
  solicitudes que te llegaron (con ✓ y ✕), después tus amigos y al final las que mandaste (con
  "Cancelar"). Las solicitudes siempre quedan en la primera página.
- **Agregar:** en la pestaña **Amigos** se escribe el nombre exacto (sin distinguir mayúsculas) y se
  manda la solicitud. **No hay búsqueda ni listado de cuentas**: hay que saber el nombre. Si el otro
  ya te había pedido, quedan como amigos en el acto.
- **Solicitudes:** las que te mandaron salen arriba con ✓ (aceptar) y ✕ (rechazar); las que mandaste
  salen al final ("Esperando respuesta") con "Cancelar". Sin respuesta no vencen.
- **Tus amigos:** cada uno con su emblema, su rango y un puntito de color: **En línea** (verde),
  **Jugando** (azul), **Buscando partida** y **En una sala** (ámbar) o **Desconectado** (gris). Los que
  juegan van primero. Al tocar uno, su perfil; en el menú (⋮), "Quitar de mis amigos", con
  confirmación. La lista se actualiza sola cada 15 s mientras se ve, y al volver a la pestaña.
- **Invitar:** en el lobby de una **sala con código** del inicio en línea, "Invitar amigos" abre una
  hoja con tus amigos; solo se puede invitar a los que están **en línea**. Al invitar, el botón pasa a
  "Invitado". No hay en contra bots, en la WiFi ni en las salas de la cola.
- **Recibir una invitación:** sale un diálogo encima de lo que se esté viendo: "beto te invita a su
  sala", con **"Unirme"** (si estabas buscando partida, primero sales de la cola) y **"Ahora no"**
  (la rechaza). Cada invitación se muestra **una sola vez**; si hay una partida encontrada por
  aceptar, esa va primero. Dura 2 minutos y vale mientras la sala siga abierta en el lobby.
- **El número rojo** en "Amigos" de la barra de abajo suma las solicitudes y las invitaciones que
  esperan respuesta.

## Por dentro

- **Servidor** (`amigos/`): `Amistad` (una fila por par, `de` y `para`, `aceptada`), las reglas en
  `servicio.py` (no agregarte a ti mismo, no repetir, hasta 100 amigos y 20 enviadas, **30
  solicitudes por hora**, que cuenta también las que fallan: así no se adivinan nombres), el estado
  de cada amigo (`Salas.estado_de` para jugando, en sala y buscando; "en línea" sale de si usó su
  sesión hace menos de 3 minutos), y las invitaciones en memoria (`invitaciones.py`). **Solo los
  amigos se ven el estado.** Borrar una cuenta borra sus amistades. La API está en el README del
  servidor.
- **App:** `lib/amigos/` (`modelos.dart`, `cliente_amigos.dart` con "respuesta rara" como los demás,
  `avisos_cubit.dart`) y la pestaña (`pestana_amigos.dart`), la hoja (`hoja_de_invitar.dart`) y el
  diálogo (`dialogo_de_invitacion.dart`). **Los avisos se preguntan cada 5 s solo en el inicio, fuera
  de una sala** (`SondeoDeAvisos`): en una partida no se pregunta nada. Aceptar una invitación arma de
  nuevo la pantalla del multijugador con `codigoParaUnirse`, que manda `UnirseConCodigo`.

## Lo que queda

- Invitar a los amigos que están en una sala o buscando (hoy solo a los que están en línea).
- Buscar partida juntos: armar un grupo y entrar a la cola a la vez.
- Que la solicitud avise sin tener que abrir la app (notificaciones).

## Pruebas

Servidor (`amigos/tests/`, 38): cada regla y cada error, los topes, el límite por hora, el estado de
cada amigo y que solo lo ven los amigos, y las invitaciones. App: el cliente
(`test/amigos/cliente_amigos_test.dart`), los avisos (`avisos_cubit_test.dart`) y las pantallas con
unos amigos falsos (`test/ui/pantallas/amigos/`: la pestaña, las invitaciones y la hoja del lobby),
en los 5 tamaños. Y contra el servidor de verdad: dos cuentas se hacen amigas, una invita a su sala
y la otra la ve y entra. Ver [[Pruebas]].
