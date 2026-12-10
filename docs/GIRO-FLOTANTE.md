# Aviso de giro flotante (como Android) — plan para implementar

**Qué queremos**: con el giro automático parado, si giras el móvil aparece un **botón flotante** (como
en Android) para poner la pantalla en horizontal o vertical a mano. Al pulsarlo, la pantalla gira y el
bloqueo sigue puesto.

Estado: **diseño cerrado y verificado, sin implementar** (2026-11-22).

## Lo que ya está comprobado en el móvil

- **El acelerómetro funciona** y hay orientación. `iio-sensor-proxy` corre desde el arranque y expone
  `net.hadess.SensorProxy` en el **bus del sistema** (⚠️ no en el de sesión: con `gdbus --session` da
  «The name is not activatable» y parece que falta el servicio, y no es eso):

  ```
  $ gdbus call --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy \
      --method org.freedesktop.DBus.Properties.Get net.hadess.SensorProxy AccelerometerOrientation
  (<'normal'>,)
  ```
  Valores: `normal`, `left-up`, `right-up`, `bottom-up`, `undefined` (y `AccelerometerTilt`).
  También hay luz ambiental (`LightLevel`), aunque aquí no hace falta.
- **El bloqueo de giro no es un ajuste de gsettings**: es una propiedad interna de phosh
  (`PhoshRotationManager:orientation-locked`, `src/rotation-manager.c`), así que un complemento de fuera
  **no puede leerla**. No hace falta: ver «lógica» abajo.
- **phosh 0.59 permite complementos fuera del árbol** (antes no): el paquete `phosh-dev` instala
  `/usr/include/phosh/phosh-plugin.h` y `/usr/lib/pkgconfig/phosh-plugins.pc` con los puntos de extensión
  (`status-icon-widget`, `quick-setting-widget`, `lockscreen-widget`).
- **`gtk4-layer-shell` 1.3.0 está empaquetado** (`gtk4-layer-shell`, `-dev`), que es lo que permite una
  ventana flotante encima de la sesión.
- `libphosh-dev` existe pero al instalarlo arrastra conflictos con el `networkmanager` de pmOS; solo hace
  falta si el complemento usa clases de `libphosh` (con el punto de extensión de iconos, sí conviene).

## Diseño

**Paquete aparte** `phosh-plugin-rotar` (no se parchea phosh: sobrevive a las actualizaciones).

- Se registra en el punto de extensión **`phosh-status-icon-widget`** solo para que phosh lo cargue, con
  el icono de la barra **oculto** (`gtk_widget_set_visible (FALSE)`).
- Crea su propia ventana con **`gtk4-layer-shell`**: capa `overlay`, anclada **abajo a la derecha**,
  botón redondo de ~56 px con `object-rotate-right-symbolic` (y `object-rotate-left-symbolic` cuando toque
  girar al otro lado).
- **Lógica** (no necesita saber si el bloqueo está puesto):
  1. escucha `PropertiesChanged` de `AccelerometerOrientation` (bus del sistema);
  2. lee la rotación actual de la pantalla por `org.gnome.Mutter.DisplayConfig` (`GetCurrentState`, que es
     lo que usa phosh por dentro);
  3. si la orientación implica una transformación **distinta** de la actual durante **~1,5 s**, muestra el
     botón. Con el giro automático activo phosh ya habría girado en ~200 ms, así que el botón no parpadea;
  4. al pulsar: aplica esa transformación (`ApplyMonitorsConfig`) y oculta el botón. El bloqueo sigue como
     estaba.
- Mapeo orientación → transformación (el mismo que usa phosh en `match_orientation()`):
  `normal` → `NORMAL`, `left-up` → `90`, `right-up` → `270`, `bottom-up` → `180`, `undefined` → no hacer nada.

## Pasos

1. Aport nuevo `packages/phosh-plugin-rotar/` (`APKBUILD` + fuentes), `depends="phosh gtk4-layer-shell"`,
   `makedepends="phosh-dev gtk4-layer-shell-dev gtk+4.0-dev libadwaita-dev"`.
2. `meson.build` que compile el `.so` en `/usr/lib/phosh/plugins/` y el `.plugin` con
   `Provides=phosh-status-icon-widget` (mirar `plugins/*/meson.build` de phosh 0.59 como plantilla).
3. `scripts/9x-giro-flotante.sh` para compilar (con el mismo apaño de `--lax` + `apk fix` que
   `94-libcamera.sh`/`96-botones-mandato.sh`), instalar y comprobar que phosh lo carga.
4. Tras instalar: **cerrar sesión y volver a entrar** (el cargador de complementos explora al arrancar).
5. Prueba: bloquear el giro, girar el móvil, esperar 1,5 s → botón; pulsar → gira.
6. `verificar-instalado.sh`: comprobar que el `.so` y el `.plugin` están y que el paquete está instalado.

## Decisiones tomadas

- **Flotante** (no icono en la barra): el usuario lo prefiere así.
- Posición abajo a la derecha, ~56 px, 24 px de margen; aparece a los ~1,5 s de mantener el móvil girado.
- Al pulsar: gira y **se queda bloqueado** ahí (no reactiva el giro automático).

## Riesgos

- La API de complementos de phosh **no es estable entre versiones**: al actualizar phosh puede haber que
  recompilar el complemento (a diferencia de un parche, no hay que recompilar phosh entero).
- `gtk4-layer-shell` necesita que el compositor soporte `zwlr_layer_shell_v1`: phoc lo soporta.
- Si phosh algún día mueve el bloqueo de giro a gsettings, se puede afinar para no mostrar el botón cuando
  el automático esté activo (hoy el criterio de los 1,5 s basta).
