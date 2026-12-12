#!/bin/sh
# 99-giro-flotante.sh — BOTÓN FLOTANTE PARA ROTAR LA PANTALLA con el giro bloqueado (2026-11-22).
#
# Con el giro automático parado (bloqueo interno de phosh), al girar el móvil aparece a los ~1,5 s un
# botón flotante abajo a la derecha (gtk4-layer-shell) que rota la pantalla a mano; el bloqueo sigue
# puesto. Diseño y comprobaciones previas: docs/GIRO-FLOTANTE.md.
#
# ⚠️ 2026-12-10: era un complemento de phosh (packages/phosh-plugin-rotar), pero phosh/phrog de
# phone crasheaban en bucle alrededor de los complementos (cores con y sin nuestro .so), y un
# fallo dentro del proceso de phosh tumba la sesión. Se sacó a PROCESO PROPIO: paquete
# packages/rotar-flotante (binario /usr/bin/rotar-flotante + servicio de usuario). Si revienta,
# revienta él solo; phosh ni se entera.
#
#   1. copia packages/rotar-flotante/ al pmaports PROPIO de spacewar en ia (temp/)
#   2. pmbootstrap checksum + build (aarch64) y trae el APKBUILD con las sumas
#   3. trae el .apk a ~/compilados-ia/spacewar/rotar-flotante-<ver>/ con SHA256SUMS
#   4. con INSTALAR=si: quita el viejo phosh-plugin-rotar si quedara, instala, activa el servicio
#      de usuario y lo arranca en la sesión
#
# El servicio se activa en graphical-session.target (lo alcanza gnome-session/phosh al entrar en
# la sesión gráfica); en la greeter (phrog) el binario sale sin hacer nada a propósito.
#
# Uso: [INSTALAR=si] [MOVIL=phone] [SSH_OPTS=…] sh scripts/99-giro-flotante.sh
set -eu
HERE="$(cd "$(dirname "$0")/.." && pwd)"
IA_SSH=${IA_SSH:-ia}
BASE=$HOME/postmarketos-spacewar
MOVIL=${MOVIL:-phone}
SSH_OPTS=${SSH_OPTS:-}
PKG=rotar-flotante
P="$HERE/packages/$PKG"
APORT=$BASE/pmaports/temp/$PKG

if [ "${SOLO_INSTALAR:-no}" != si ]; then
	echo ">> 1. copia a $IA_SSH:$APORT"
	ssh "$IA_SSH" "mkdir -p $APORT"
	rsync -a --delete "$P"/ "$IA_SSH:$APORT/"

	echo ">> 2. checksum y compilación"
	sh "$HERE/scripts/pmb.sh" checksum $PKG
	sh "$HERE/scripts/pmb.sh" shutdown
	# ⚠️ el mismo apaño que 94/96: el buildroot aarch64 no se crea bien con el systemd 262.2 de
	# systemd-edge (ficheros duplicados bin/ vs usr/bin/); `--lax` + `apk fix` y reintento.
	if ! sh "$HERE/scripts/pmb.sh" build --lax --force --arch aarch64 $PKG; then
		echo ">> buildroot con errores de apk: apk fix y reintento"
		sh "$HERE/scripts/pmb.sh" chroot -b aarch64 -- apk fix || true
		sh "$HERE/scripts/pmb.sh" build --lax --force --arch aarch64 $PKG || {
			echo "ERROR: la compilación falló; NO se instala nada"; exit 1; }
	fi
	scp -q "$IA_SSH:$APORT/APKBUILD" "$P/APKBUILD"
fi

echo ">> 3. traer el .apk"
V=$(sed -n 's/^pkgver=//p' "$P/APKBUILD" | head -1)
R=$(sed -n 's/^pkgrel=//p' "$P/APKBUILD" | head -1)
D="$HOME/compilados-ia/spacewar/$PKG-$V-r$R"; mkdir -p "$D"
rsync -a "$IA_SSH:$BASE/work/packages/edge/aarch64/$PKG-$V-r$R.apk" "$D/"
( cd "$D" && sha256sum *.apk > SHA256SUMS && cat SHA256SUMS )

[ "${INSTALAR:-no}" = si ] || { echo ">> Hecho: $D  (instalar: INSTALAR=si sh scripts/99-giro-flotante.sh)"; exit 0; }

echo ">> 4. instalar en $MOVIL"
ssh $SSH_OPTS "$MOVIL" true 2>/dev/null || { echo "ERROR: $MOVIL no responde por ssh"; exit 1; }
ssh $SSH_OPTS "$MOVIL" 'df -h / | tail -1'
F="/tmp/$PKG-$V-r$R.apk"
scp -q $SSH_OPTS "$D/$PKG-$V-r$R.apk" "$MOVIL:$F"
# guardia: si apk fuera a tocar algo más que nuestro paquete y sus dependencias nuevas, se para
OTROS=$(ssh $SSH_OPTS "$MOVIL" "sudo -n apk add --simulate --allow-untrusted $F 2>&1" \
	| grep -E 'Upgrading|Installing' | grep -vE "(Upgrading|Installing) ($PKG|gtk4-layer-shell|gtk4.0) " || true)
if [ -n "$OTROS" ] && [ "${ACTUALIZAR_OTROS:-no}" != si ]; then
	echo "ERROR: además de lo nuestro, apk actualizaría esto (repetir con ACTUALIZAR_OTROS=si si se acepta):"
	echo "$OTROS" | sed 's/^/   /'; ssh $SSH_OPTS "$MOVIL" "rm -f $F"; exit 1
fi
ssh $SSH_OPTS "$MOVIL" "
	# el viejo complemento (si quedó instalado de las pruebas del 2026-12-10) fuera: su .so ya no
	# debe cargarse en phosh/phrog. El .so puede estar movido a mano (/root/rotar.so.off); apk del
	# se apaña igual.
	if apk info -e phosh-plugin-rotar >/dev/null 2>&1; then
		sudo -n apk del phosh-plugin-rotar 2>&1 | tail -1 || true
		sudo -n rm -f /usr/lib/phosh/plugins/libphosh-plugin-rotar.so /usr/lib/phosh/plugins/phosh-plugin-rotar.plugin
	fi
	sudo -n apk add --allow-untrusted $F && rm -f $F && apk info -v 2>/dev/null | grep -E '^$PKG'
	# activar el servicio de usuario en la sesión gráfica (el enable es por usuario: user@10000)
	sudo -n -u \$(id -un) XDG_RUNTIME_DIR=/run/user/\$(id -u) \
		systemctl --user enable rotar-flotante.service 2>&1 | tail -1 || true
"

echo ">> 5. comprobación"
ssh $SSH_OPTS "$MOVIL" 'set -u
ls -l /usr/bin/rotar-flotante /usr/lib/systemd/user/rotar-flotante.service 2>&1
[ -e /usr/lib/phosh/plugins/libphosh-plugin-rotar.so ] && echo "   ⚠️ el viejo .so sigue en phosh" || echo "   ✅ el viejo phosh-plugin-rotar ya no está"
E=$(sudo -n -u $(id -un) XDG_RUNTIME_DIR=/run/user/$(id -u) systemctl --user is-enabled rotar-flotante.service 2>&1 || true)
echo "   servicio (usuario): ${E:-?}"
A=$(sudo -n -u $(id -un) XDG_RUNTIME_DIR=/run/user/$(id -u) systemctl --user is-active rotar-flotante.service 2>&1 || true)
if [ "$A" = active ]; then echo "   ✅ servicio activo en la sesión"
else echo "   ⚠️ el servicio no está activo todavía ($A): se activará solo al ENTRAR en la sesión gráfica;"
     echo "      si estás dentro ya, sal y entra (o: systemctl --user start rotar-flotante)"
fi'
echo ">> Prueba: bloquear el giro (ajuste de phosh), girar el móvil, esperar ~1,5 s → botón abajo a la"
echo ">> derecha; pulsarlo → gira y el bloqueo sigue puesto."