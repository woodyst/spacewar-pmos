# whats-gtk en spacewar — qué hicimos y por qué

**Cliente WhatsApp nativo para el Nothing Phone 1 con postmarketOS/phosh.**
Sin Electron, sin WebKit: Go + GTK4/libadwaita, con whatsmeow (protocolo
multi-dispositivo de WhatsApp) por dentro. Receta nueva, sin parchear el
upstream más allá de lo necesario para que compile y para adaptarlo al móvil.

- Repositorio de origen: <https://github.com/n-qber/whats-gtk> (sin releases;
  seguimos la rama `main`).
- Instalación: paquete `whats-gtk 0.1.0-r0`, en `packages/whats-gtk/`
  (APKBUILD + `0001-musl-sin-malloc_trim.patch` + `0003-espanol-y-responsive.patch`).
- Binario en el dispositivo: `/usr/bin/whats-gtk`.

## Origen

Lo pidió el usuario: quería WhatsApp nativo en el móvil. La primera opción que
apuntó una sesión de gentle-shell fue un `apk add go gtk+3.0-dev g++
libcanberra-dev`, que arrastró 147 paquetes, se cortó a mitad (dejó
`libxml2.so.2` borrado y tumbaron el `greetd`) y **tuvo que deshacerse** — es el
incidente documentado en `PLAN-ARREGLOS.md`. Después se compiló whats-gtk por su
cuenta: Go, GTK4/libadwaita y whatsmeow, que es exactamente lo que se pedía
(nativo, sin navegador).

## Por qué este y no otro

- `whats-gtk` (n-qber): Go + GTK4 + whatsmeow, ya usaba `AdwOverlaySplitView`,
  que en pantallas estrechas pasa a modo overlay. Es la mejor base.
- `lin-whatsapp-native` (Novaturiente): el mismo stack, 1 estrella, sin
  traducciones. Descartado.
- `whatsappgo` (shukiv): Qt6/QML, no encaja con phosh/GTK.
- Clientes tipo "wrapper" de WhatsApp Web: serían Electron o WebView, justo lo
  que no se quería.

## Cambios aplicados

### 0001 — compilar con musl

`malloc_trim()` y `mallinfo()` son de **glibc**; Alpine usa musl y el build
fallaba con `implicit declaration of function 'malloc_trim'`. El parche protege
ambos con `#ifdef __GLIBC__`; en musl quedan a cero (es solo un ajuste de
rendimiento de memoria, no es funcional). Dos ficheros:

- `internal/memreclaim/malloc_glibc.go`: `memreclaim_trim()`.
- `internal/memdiag/mallinfo_glibc.go`: `memdiag_mallinfo()` (separamos la rama
  `mallinfo2` de la de `mallinfo` y añadimos la de musl).

Ojo: el tag de construcción `musl` **no existe** en Go (no es una constraint
real); la señal fiable es el preprocesador de C (`__GLIBC__`).

### 0003 — móvil, español y varios arreglos

Un solo parche grande (`0003-espanol-y-responsive.patch`), porque todo va contra
el mismo árbol:

1. **Responsive**: al elegir chat, `SetCollapsed(true)` pliega la barra lateral;
   la flecha `go-previous-symbolic` junto al avatar la recupera. Se pliega
   **siempre**, también al volver de un chat a otro (`SetShowSidebar(false)`, no
   solo si ya estaba plegado).
2. **Cabecera del chat**: `SetDecorationLayout(":close")` — quitamos
   minimizar/maximizar, que no tienen sentido en móvil.
3. **La foto de perfil abre la ficha del contacto** (`OnAvatarClick` →
   `infoFlap.SetRevealFlap(true)`), en vez de repliegas el chat.
4. **i18n al español**: el proyecto **no tiene ninguna infraestructura i18n**
   (cadenas en duro, en portugués e inglés — el autor es brasileño). Se añadió
   `internal/i18n` con un diccionario de ~200 cadenas y un `T()`; un alias
   `zz_i18n.go` por paquete que crea texto (`var T = i18n.T`), porque el paquete
   `ui` no es visible desde los subpaquetes (`chat`, `bubbles`, `info`,
   `sidebar`, `call`). Si una cadena no está en el diccionario, se ve el
   original.
5. **Preferencias a ventana completa**: `win.Maximize()` sobre el
   `AdwPreferencesWindow` (que ya trae su botón de cerrar).
6. **Barra de entrada**: clase CSS `input-bar-btn` con fondo negro translúcido
   al 50% y radio completo, porque los iconos blancos se perdían sobre el fondo
   claro de WhatsApp.
7. **Nombres `@lid` en la lista**: los chats cuyo JID es un `@lid` salían con el
   número crudo. Se añadió `AppDB.DisplayNameFor(jid)`, que busca el nombre en la
   fila del teléfono vinculada por la misma lid, y `RefreshSidebarUI` lo usa.
8. **Seguir recibiendo mensajes al cerrar**: `SetHideOnClose(true)` (antes
   `false`, es decir, salía). El proceso queda vivo con `application.Hold()` y
   whatsmeow sigue conectado, así que las notificaciones llegan. Para volver, se
   relanza la app.

### Instalación en el dispositivo

- El `.desktop` lleva `X-Purism-FormFactor=Workstation;Mobile;` y la categoría
  `Phone` para que phosh lo muestre como aplicación móvil (lo añade el
  `package()` del APKBUILD, así sobrevive a una reinstalación).
- El paquete es `0.1.0-r0` y **no se versiona por revisión**, así que
  `apk upgrade` no lo pisa; como tampoco `apk add` lo ve como actualización
  cuando cambia el binario con el mismo `pkgrel`, se instala extrayendo el
  `.apk` (es un tar.gz) y copiando `/usr/bin/whats-gtk` a mano.

## Cómo compilar

```sh
sh scripts/pmb.sh checksum whats-gtk
sh scripts/pmb.sh build --lax --force --arch aarch64 whats-gtk
```

Dependencias de compilación: `go gtk4.0-dev libadwaita-dev alsa-lib-dev
sqlite-dev mold pkgconf` (Go 1.27.5 y mold están en Alpine community).
Runtime: `gtk4.0 libadwaita alsa-lib sqlite-libs`.

## Pendiente / avisos

- **El primer arranque pide vincular el dispositivo** escaneando un QR
  (multi-dispositivo de WhatsApp).
- **Actualizaciones de upstream**: el parche 0003 toca mucho código (sobre todo
  el i18n y los `zz_i18n.go`), así que si n-qber publica cambios habrá que
  regenerarlo. El 0001 es pequeño y fácil de reaplicar.
- **Las traducciones son un diccionario propio**, no gettext: no hay
  `msgmerge`, hay que ampliar el mapa a mano.
- Los `.apk` se guardan en `~/compilados-ia/spacewar/whats-gtk-0.1.0-r0/`.
- Las cadenas que queden en portugués/inglés se ven tal cual; si aparece alguna,
  se añade al diccionario de `internal/i18n/i18n.go`.
