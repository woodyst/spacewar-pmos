# PLAN DE ARREGLOS — pendiente tras la actualización (2026-12-24)

Pendiente de planificar y ejecutar (orden por decidir):

1. **Copiar y pegar en aplicaciones Electron** — el portapapeles entre apps y Electron
   (¿Wayland/Ozone? ¿`wl-clipboard`? ¿xclip?) — investigar.
2. **WhatsApp nativo** — currently no hay WhatsApp en phosh; valorar chatty? no; es otra cosa:
   el cliente nativo (¿webapp/flatpak? ¿Waydroid?). Decidir enfoque.
3. **Agenda/contactos no añade contactos** — ya pasó antes; **tiene que ver con la agenda
   sincronizada WebDAV** (contactos de Evolution/GNOME-Contacts sobre CalDAV/CardDAV WebDAV).
   Reproducir, mirar errores de sincronización y de escritura.
4. **Revisar la app de llamadas (Calls) con nuestros parches** — verificar que los parches
   (calls 51.1-r101) siguen bien aplicados y funcionan tras la actualización.
5. **Compartir localizaciones** — funcionalidad de compartir ubicación (GNOME? phosh?) — revisar.
6. **Cámaras, micrófono y ubicación en Waydroid** — permisos/passthrough a Android.

Notas:
- El punto 3 es el único con historia previa ("ya pasó antes") — mirar registros.
- El punto 4 es verificación de los parches nuestros de calls, no un arreglo nuevo.
- El punto 6 requiere investigar qué soporta Waydroid con cámaras/mic/ubicación en phoc.

## ARREGLADO 2026-12-25 (incidente)
- Una sesión de gentle-shell hizo `apk add go gtk+3.0-dev g++ libcanberra-dev` y la
  actualización quedó interrumpida en el paquete 6/147: **libxml2.so.2 borrado de disco**
  → `libLLVM.so.23.1` no localizaba sus símbolos → phrog/greetd fallaba → sin sesión gráfica.
- Remedio: enlazar `/usr/lib/libxml2.so.2` → `libxml2.so.16.1.4` (los símbolos están ahí);
  greetd arranca. Pendiente de limpieza: la DB dice 2.13.9 pero el .so real es 2.15.4
  (se pondrá coherente en la próxima actualización real); gvfs-dav quedó purgado.
- `apk fix` NO restaura ficheros borrados si la DB cree que los paquetes están bien:
  hay que reinstalar o, como aquí, enlazar. Y ojo: `apk-inhibit`/`apk-polkit` retienen el
  lock y hace `apk` muere con «Resource temporarily unavailable» → matarlos antes.
- Nuestras piezas intactas (phosh r100, libcamera r100, kernel r145, etc., todas pinneadas).
