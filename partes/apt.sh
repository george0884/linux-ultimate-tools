#@ partes/apt.sh — Lo que comparten Ubuntu y Debian (apt): instalar y quitar programas, kernels, navegadores, Flatpak, Steam, firmware....
#@ Pieza para armar los scripts: no se ejecuta sola. Después de editarla corre "bash armar.sh".
#@ Cada "#@@ nombre" empieza una función o un bloque; las líneas "#@" no pasan a los scripts.
#@@ free
free() { LC_ALL=C command free "$@"; }
#@@ apt_update

# 'apt update' solo una vez por sesión (o si el sistema lo hizo hace menos de 30 min).
# Tras añadir o quitar un repositorio hay que llamarlo con "force".
apt_update() {
    if [ "$1" != "force" ]; then
        $APT_LISTS_FRESH && return 0
        if [ -n "$(find /var/lib/apt/periodic/update-success-stamp -mmin -30 2>/dev/null)" ]; then
            APT_LISTS_FRESH=true
            return 0
        fi
    fi
    run "$(t 'Falló '\''apt update'\''')" sudo apt-get update || return 1
    APT_LISTS_FRESH=true
}
#@@ apt_autoremove_freed

# Paso «Eliminando paquetes huérfanos» de la actualización: apt-get autoremove --purge, y al final cuánto ocupaban
# los paquetes que de verdad se quitaron (su tamaño instalado, que dpkg anota en KiB)
apt_autoremove_freed() {
    local pkgs=() p s kib=0 rc
    local -A sizes=()
    mapfile -t pkgs < <(LC_ALL=C apt-get -s autoremove --purge 2>/dev/null | awk '/^(Purg|Remv) / {print $2}')
    for p in "${pkgs[@]}"; do
        sizes[$p]=$(dpkg-query -W -f='${Installed-Size}' "$p" 2>/dev/null)
    done
    run "$(t 'Falló autoremove')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    rc=$?
    for p in "${pkgs[@]}"; do
        dpkg-query -W -f='${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' && continue
        s=${sizes[$p]}
        [[ "$s" =~ ^[0-9]+$ ]] && kib=$((kib + s))
    done
    freed_report $((kib * 1024))
    return $rc
}
#@@ apt_autoclean_freed

# Paso «Limpiando caché de paquetes»: apt-get autoclean, y al final cuánto pesaban los .deb que borró de la caché
apt_cache_bytes() {
    find /var/cache/apt/archives -maxdepth 1 -type f -name '*.deb' -printf '%s\n' 2>/dev/null | awk '{s += $1} END {printf "%d\n", s}'
}
apt_autoclean_freed() {
    local before rc
    before=$(apt_cache_bytes)
    run "$(t 'Falló autoclean')" sudo apt-get autoclean -y
    rc=$?
    freed_report $((before - $(apt_cache_bytes)))
    return $rc
}
#@@ apt_install
apt_install() { run "$(t 'No se pudo instalar: %s' "$*")" sudo env DEBIAN_FRONTEND=noninteractive apt-get install "${APT_OPTS[@]}" "$@"; }
#@@ apt_purge
apt_purge() { run "$(t 'No se pudo eliminar: %s' "$*")" sudo env DEBIAN_FRONTEND=noninteractive apt-get purge "${APT_OPTS[@]}" "$@"; }
#@@ repo_key_install

# Baja la clave de un repositorio de origenes.conf y la deja en $2. Si origenes.conf tiene su huella,
# comprueba que la clave bajada sea esa (si no coincide, no se instala nada).
# Si $2 termina en .asc queda en texto; si no, binaria (la que piden "signed-by" y trusted.gpg.d)
repo_key_install() {
    local id="$1" dest="$2" url name want got fp tmp
    url=$(origen "$id.clave") || return 1
    name=${ORIGEN[$id.nombre]:-$id}
    want=${ORIGEN[$id.huella]-}
    command -v wget &> /dev/null || apt_install wget || return 1
    command -v gpg &> /dev/null || apt_install gpg || return 1
    tmp=$(mktemp -d)
    if ! run "$(t 'No se pudo descargar la clave de %s' "$name")" wget -qO "$tmp/clave" "$url" || ! [ -s "$tmp/clave" ]; then
        [ -s "$tmp/clave" ] || log_error "$(t 'La clave de %s llegó vacía (%s)' "$name" "$url")"
        rm -rf "$tmp"
        return 1
    fi
    # Huellas de las claves principales del archivo (sin tocar el llavero del usuario)
    got=$(gpg --batch --homedir "$tmp" --show-keys --with-colons "$tmp/clave" 2>/dev/null \
        | awk -F: '$1 == "pub" {p = 1; next} $1 == "fpr" && p {print $10; p = 0}')
    if [ -z "$got" ]; then
        log_error "$(t 'Lo que se bajó de %s no es una clave válida: no se agrega el repositorio de %s' "$url" "$name")"
        rm -rf "$tmp"
        return 1
    fi
    if [ -n "$want" ]; then
        for fp in $got; do
            if [[ " $want " != *" $fp "* ]]; then
                log_error "$(t 'La clave de %s no es la esperada (huella %s): no se agrega su repositorio' "$name" "$fp")"
                echo -e "${YELLOW}   $(t 'Puede que %s haya cambiado de clave o que la descarga no sea legítima.' "$name")${NC}"
                echo -e "${YELLOW}   $(t 'Avísanos en el repositorio de Linux Ultimate Tools para revisarlo.')${NC}"
                rm -rf "$tmp"
                return 1
            fi
        done
        echo "[$(date '+%H:%M:%S')] Clave de $name comprobada: $got" >> "$LOG_FILE"
    fi
    sudo install -d -m 0755 "$(dirname "$dest")"
    if [[ "$dest" != *.asc ]] && grep -q 'BEGIN PGP' "$tmp/clave"; then
        gpg --batch --homedir "$tmp" --dearmor --yes -o "$tmp/clave.gpg" "$tmp/clave" 2>> "$LOG_FILE" \
            && mv -f "$tmp/clave.gpg" "$tmp/clave"
    fi
    run "$(t 'No se pudo instalar la clave de %s' "$name")" sudo install -m 0644 "$tmp/clave" "$dest"
    local rc=$?
    rm -rf "$tmp"
    # Con la huella fijada, se renueva sola cada día (ver keys_renew_setup)
    [ $rc -eq 0 ] && keys_renew_register "$id" "$dest" "$url" "$want"
    return $rc
}
#@@ datos_keys_renew
# Renovación de las claves de los repositorios externos (Spotify, Brave, Edge, Mozilla, XanMod,
# Liquorix), aunque se actualice con Discover, el Centro de software o apt sin pasar por el script:
# un temporizador de systemd la corre cada día. Ver keys_renew_setup.
KEYS_RENEW_BIN="/usr/local/sbin/linux-ultimate-tools-claves"
KEYS_RENEW_LIST="/etc/linux-ultimate-tools/claves.list"
KEYS_RENEW_UNIT="linux-ultimate-tools-claves"
#@@ keys_renew_setup

# Instala (o deja al día) el programa que renueva las claves y su temporizador diario.
# Las direcciones y las huellas las lee de origenes.conf del repositorio, así una clave nueva
# (Spotify cambia la suya cada tanto) llega sola en cuanto se fija ahí; si no responde, usa las
# guardadas al agregar el repositorio. Solo instala una clave cuya huella esté fijada.
keys_renew_setup() {
    [ -d /run/systemd/system ] || return 0
    local tmp
    tmp=$(mktemp -d)
    {
        echo '#!/bin/bash'
        echo '# Linux Ultimate Tools: renueva las claves de los repositorios externos que agregó el script.'
        echo "# Lo corre cada día $KEYS_RENEW_UNIT.timer (y la opción Actualizar del script)."
        echo '# Direcciones y huellas: las de origenes.conf del repositorio; si no responde, las guardadas'
        echo "# en $KEYS_RENEW_LIST. Solo se instala una clave cuya huella esté fijada."
        echo "# Para quitarlo: sudo $KEYS_RENEW_BIN --quitar"
        echo "CONF_URL=\"$UT_RAW_URL/origenes.conf\""
        echo "LISTA=\"$KEYS_RENEW_LIST\""
        echo "UNIDAD=\"$KEYS_RENEW_UNIT\""
        cat << 'EOF'
set -u
[ "$(id -u)" -eq 0 ] || { echo "Hay que correrlo con sudo" >&2; exit 1; }
quitar() {
    systemctl disable --now "$UNIDAD.timer" > /dev/null 2>&1
    rm -f "/etc/systemd/system/$UNIDAD.timer" "/etc/systemd/system/$UNIDAD.service" "$LISTA" "$0"
    rmdir "$(dirname "$LISTA")" 2> /dev/null
    systemctl daemon-reload 2> /dev/null
}
if [ "${1:-}" = --quitar ]; then quitar; echo "✓ Renovación de claves quitada"; exit 0; fi
[ -s "$LISTA" ] || exit 0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GNUPGHOME="$tmp/gpg"
mkdir -m 700 "$GNUPGHOME"
bajar() { wget -qO "$2" --timeout=20 --tries=2 "$1" 2> /dev/null || curl -fsSL --connect-timeout 20 -m 60 -o "$2" "$1" 2> /dev/null; }
bajar "$CONF_URL" "$tmp/conf" || : > "$tmp/conf"
campo() {
    awk -v id="$1" -v k="$2" '/^\[/ { s = substr($0, 2, index($0, "]") - 2); next }
        s == id && $1 == k && $2 == "=" { sub(/^[^=]*=[ \t]*/, ""); print; exit }' "$tmp/conf"
}
rc=0
: > "$tmp/lista"
while IFS=$'\t' read -r id dest url want; do
    # Si el archivo de la clave ya no está, se quitó el repositorio: deja de renovarse
    [ -n "$id" ] && [ -f "$dest" ] || continue
    u=$(campo "$id" clave)
    h=$(campo "$id" huella)
    if [ -n "$u" ] && [ -n "$h" ]; then url=$u; want=$h; fi
    printf '%s\t%s\t%s\t%s\n' "$id" "$dest" "$url" "$want" >> "$tmp/lista"
    [ -n "$want" ] || continue
    rm -f "$tmp/k" "$tmp/k.gpg"
    if ! bajar "$url" "$tmp/k" || ! [ -s "$tmp/k" ]; then
        echo "⚠ $id: no se pudo bajar la clave ($url); se prueba de nuevo mañana"; rc=1; continue
    fi
    got=$(gpg --batch --show-keys --with-colons "$tmp/k" 2> /dev/null \
        | awk -F: '$1 == "pub" {p = 1; next} $1 == "fpr" && p {print $10; p = 0}')
    if [ -z "$got" ]; then echo "⚠ $id: lo que se bajó de $url no es una clave"; rc=1; continue; fi
    ok=true
    for fp in $got; do [[ " $want " == *" $fp "* ]] || ok=false; done
    if ! $ok; then
        echo "⚠ $id: la clave bajada no tiene la huella fijada ($got): no se cambia"; rc=1; continue
    fi
    if [[ "$dest" != *.asc ]] && grep -q 'BEGIN PGP' "$tmp/k"; then
        gpg --batch --yes --dearmor -o "$tmp/k.gpg" "$tmp/k" 2> /dev/null && mv -f "$tmp/k.gpg" "$tmp/k"
    fi
    if ! cmp -s "$tmp/k" "$dest"; then
        install -m 0644 "$tmp/k" "$dest" && echo "✓ $id: clave renovada"
    fi
done < "$LISTA"
# Sin repositorios que renovar, se quita solo
if ! [ -s "$tmp/lista" ]; then quitar; exit 0; fi
cmp -s "$tmp/lista" "$LISTA" || install -m 0644 "$tmp/lista" "$LISTA"
exit $rc
EOF
    } > "$tmp/bin"
    cat > "$tmp/service" << EOF
[Unit]
Description=Linux Ultimate Tools: renovar las claves de los repositorios externos
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=$KEYS_RENEW_BIN
EOF
    cat > "$tmp/timer" << EOF
[Unit]
Description=Linux Ultimate Tools: renovar cada día las claves de los repositorios externos

[Timer]
OnCalendar=daily
RandomizedDelaySec=2h
Persistent=true

[Install]
WantedBy=timers.target
EOF
    local changed=false f dest
    for f in bin service timer; do
        case $f in
            bin) dest=$KEYS_RENEW_BIN ;;
            *) dest="/etc/systemd/system/$KEYS_RENEW_UNIT.$f" ;;
        esac
        cmp -s "$tmp/$f" "$dest" && continue
        if [ $f = bin ]; then
            sudo install -D -m 0755 "$tmp/$f" "$dest" 2>> "$LOG_FILE"
        else
            sudo install -D -m 0644 "$tmp/$f" "$dest" 2>> "$LOG_FILE"
        fi
        changed=true
    done
    rm -rf "$tmp"
    $changed && sudo systemctl daemon-reload 2>> "$LOG_FILE"
    systemctl is-enabled --quiet "$KEYS_RENEW_UNIT.timer" 2> /dev/null \
        || sudo systemctl enable --now "$KEYS_RENEW_UNIT.timer" >> "$LOG_FILE" 2>&1
    return 0
}
#@@ keys_renew_register

# Anota la clave de un repositorio de origenes.conf (con huella fijada) para renovarla sola
keys_renew_register() {
    local id="$1" dest="$2" url="$3" want="$4" tmp
    [ -n "$want" ] && [ -d /run/systemd/system ] || return 0
    tmp=$(mktemp)
    { sudo cat "$KEYS_RENEW_LIST" 2> /dev/null | awk -F'\t' -v d="$dest" '$2 != d'
      printf '%s\t%s\t%s\t%s\n' "$id" "$dest" "$url" "$want"; } > "$tmp"
    if ! sudo cmp -s "$tmp" "$KEYS_RENEW_LIST"; then
        sudo install -D -m 0644 "$tmp" "$KEYS_RENEW_LIST" 2>> "$LOG_FILE"
    fi
    rm -f "$tmp"
    keys_renew_setup
}
#@@ keys_renew_now

# Opción Actualizar: anota las claves de los repositorios que el script agregó antes (de versiones
# sin renovación), deja al día el programa que las renueva y lo corre antes de apt update
keys_renew_now() {
    local pair id dest url tab=$'\t'
    for pair in "mozilla:/etc/apt/keyrings/packages.mozilla.org.asc" "brave:${BRAVE_KEYRING:-}" \
        "edge:${EDGE_KEYRING:-}" "spotify:/etc/apt/trusted.gpg.d/spotify.gpg" "tor:${TOR_KEYRING:-}" \
        "xanmod:${XANMOD_KEYRING:-}" "liquorix:${LIQUORIX_KEYRING:-}"; do
        id=${pair%%:*} dest=${pair#*:}
        [ -n "$dest" ] && [ -f "$dest" ] && [ -n "${ORIGEN[$id.huella]-}" ] || continue
        url=$(origen "$id.clave" 2> /dev/null) || continue
        sudo grep -qF "$tab$dest$tab" "$KEYS_RENEW_LIST" 2> /dev/null && continue
        keys_renew_register "$id" "$dest" "$url" "${ORIGEN[$id.huella]}"
    done
    [ -f "$KEYS_RENEW_LIST" ] || return 0
    keys_renew_setup
    echo -e "  ${CYAN}$(t 'Claves de los repositorios externos (Spotify, Brave, Edge...):')${NC}"
    local out
    out=$(sudo "$KEYS_RENEW_BIN" 2>&1)
    echo "$out" >> "$LOG_FILE"
    if [ -n "$out" ]; then
        sed 's/^/    /' <<< "$out"
    else
        echo -e "    ${GREEN}✓ $(t 'al día')${NC}"
    fi
    return 0
}
#@@ apt_install_recorded

# Instala y anota en INSTALLED_LIST los paquetes que NO estaban instalados antes,
# para poder quitarlos después desde "Deshacer optimizaciones" (opción 10).
# Acepta nombres de paquete y rutas a archivos .deb.
apt_install_recorded() {
    local new=() arg name
    for arg in "$@"; do
        [[ "$arg" == -* ]] && continue
        name=$arg
        [[ "$arg" == *.deb ]] && name=$(dpkg-deb -f "$arg" Package 2>/dev/null)
        [ -n "$name" ] || continue
        installed_pkgs "$name" | grep -qx -- "$name" || new+=("$name")
    done
    apt_install "$@" || return 1
    if [ ${#new[@]} -gt 0 ]; then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "${new[@]}" >> "$INSTALLED_LIST"
        sort -u -o "$INSTALLED_LIST" "$INSTALLED_LIST"
    fi
}
#@@ forget_installed

# Quita paquetes del registro de instalados
forget_installed() {
    local p
    for p in "$@"; do
        [ -f "$INSTALLED_LIST" ] && sed -i "/^${p//./\\.}\$/d" "$INSTALLED_LIST"
        [ -f "$INSTALL_ORIGIN" ] && sed -i "/^${p//./\\.}|/d" "$INSTALL_ORIGIN"
    done
    return 0
}
#@@ record_installed

# Anota en el registro un programa instalado por el script, con la fecha y de dónde salió
record_installed() {
    local pkg="$1" origin="$2"
    mkdir -p "$STATE_DIR"
    echo "$pkg" >> "$INSTALLED_LIST"
    sort -u -o "$INSTALLED_LIST" "$INSTALLED_LIST"
    [ -f "$INSTALL_ORIGIN" ] && sed -i "/^${pkg//./\\.}|/d" "$INSTALL_ORIGIN"
    echo "$pkg|$(date '+%Y-%m-%d %H:%M')|$origin" >> "$INSTALL_ORIGIN"
}
#@@ install_origin

# "origen, fecha" de un programa del registro (vacío si no está anotado)
install_origin() {
    [ -f "$INSTALL_ORIGIN" ] || return 0
    awk -F'|' -v p="$1" '$1 == p {o = $3 ", instalado el " $2} END {if (o) print o}' "$INSTALL_ORIGIN"
}
#@@ installed_pkgs

# Lista los paquetes instalados que coinciden con los patrones dados
installed_pkgs() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' "$@" 2>/dev/null | awk '$1 ~ /^.i/ {print $2}'
}
#@@ purge_and_record

# Elimina paquetes y anota todo lo que apt quita (también dependencias) para poder revertir
purge_and_record() {
    local removed
    removed=$(LC_ALL=C apt-get -s purge "$@" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}')
    apt_purge "$@" || return 1
    if [ -n "$removed" ]; then
        mkdir -p "$STATE_DIR"
        echo "$removed" >> "$REMOVED_LIST"
        sort -u -o "$REMOVED_LIST" "$REMOVED_LIST"
    fi
}
#@@ flavor_meta_pkgs

# Dependencias y recomendaciones del meta-paquete del sabor (las apps originales)
flavor_meta_pkgs() {
    [ -n "$FLAVOR_META" ] || return 0
    apt-cache depends "$FLAVOR_META" 2>/dev/null \
        | awk '$1 ~ /^\|?(Depends|Recommends):$/ && $2 !~ /^</ {print $2}' | sort -u
}
#@@ remove_flavor_meta

# ============================================================
# OPCIÓN 12: CONFIGURAR SISTEMA (COLOR: VERDE)
# ============================================================

remove_flavor_meta() {
    if [ -z "$FLAVOR_META" ] || ! installed_pkgs "$FLAVOR_META" | grep -qx -- "$FLAVOR_META"; then
        echo -e "  ${YELLOW}ℹ $(t 'El meta-paquete de %s ya no está instalado' "${FLAVOR_NAME}")${NC}"
        return 0
    fi
    # Sin el meta-paquete, sus apps quedan "huérfanas" y 'apt autoremove' (opción 1)
    # las borraría. Se marcan como instaladas manualmente para conservarlas.
    local kd_pkgs
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t kd_pkgs < <(installed_pkgs $(flavor_meta_pkgs))
    [ ${#kd_pkgs[@]} -gt 0 ] && run "$(t 'No se pudieron proteger las apps de %s' "${FLAVOR_NAME}")" sudo apt-mark manual "${kd_pkgs[@]}"
    purge_and_record "$FLAVOR_META" && log_success "$(t 'Se eliminó %s (las apps se conservan)' "$FLAVOR_META")"
}
#@@ disable_mandb

# man-db reindexa los manuales tras cada instalación: es lo más lento de apt/dpkg
disable_mandb() {
    echo "man-db man-db/auto-update boolean false" | sudo debconf-set-selections
    sudo rm -f /var/lib/man-db/auto-update
    log_success "$(t 'Indexación de manuales desactivada (apt será más rápido)')"
}
#@@ enable_mandb

enable_mandb() {
    echo "man-db man-db/auto-update boolean true" | sudo debconf-set-selections
    sudo touch /var/lib/man-db/auto-update
    log_success "$(t 'Indexación de manuales activada')"
}
#@@ kernel_versions

# Versiones de kernel instaladas que contienen el texto dado (de menor a mayor)
kernel_versions() {
    installed_pkgs 'linux-image-[0-9]*' | sed 's/^linux-image-//' | grep -- "$1" | sort -V
}
#@@ custom_kernel_confirm

# Resumen y confirmación antes de instalar Liquorix o XanMod: custom_kernel_confirm NOMBRE OTRO_ID OTRO_NOMBRE
custom_kernel_confirm() {
    echo -e "\n${BLUE}📋 $(t 'Se va a hacer:')${NC}"
    echo -e "  • $(t 'Agregar el repositorio de %s e instalar su kernel con los headers (puede tardar varios minutos)' "$1")"
    echo -e "  • ${YELLOW}$(t 'No está firmado')${NC}: $(t 'no arranca con Secure Boot (ya se comprobó que lo tienes desactivado)')"
    [ -n "$(kernel_versions "$2")" ] && echo -e "  • $(t 'Quitar el kernel %s, que tienes instalado' "$3")"
    echo -e "  • $(t 'Dejarlo como predeterminado en GRUB. El kernel oficial queda instalado de respaldo')"
    echo ""
    confirm "${BLUE}$(t '¿Instalar el kernel %s?' "$1")${NC}"
}
#@@ purge_kernel_pkgs

# Elimina paquetes de kernel, salvo los del kernel en uso: esos se apuntan
# en KERNEL_CLEANUP_FILE y se borran en la próxima ejecución, tras reiniciar.
purge_kernel_pkgs() {
    local running pkgs=() pending=() p
    running=$(uname -r)
    for p in "$@"; do
        if [[ "$p" == *"$running"* ]]; then
            pending+=("$p")
        else
            pkgs+=("$p")
        fi
    done

    if [ ${#pending[@]} -gt 0 ]; then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "${pending[@]}" >> "$KERNEL_CLEANUP_FILE"
        sort -u -o "$KERNEL_CLEANUP_FILE" "$KERNEL_CLEANUP_FILE"
        KERNEL_PENDING_CLEANUP=true
        log_warning "$(t 'El kernel en uso (%s) se eliminará al reiniciar y volver a abrir el script' "$running")"
    fi
    [ ${#pkgs[@]} -eq 0 ] && return 0
    apt_purge "${pkgs[@]}"
}
#@@ grub_select

grub_select() {
    local target="$1" cfg="/boot/grub/grub.cfg" regenerated=false _ rc
    ensure_grub_saved
    rc=$?
    [ "$rc" -eq 1 ] && return 1
    [ "$rc" -eq 2 ] && regenerated=true

    if [ "$target" = "0" ]; then
        run "$(t 'No se pudo fijar el kernel por defecto')" sudo grub-set-default 0
        return
    fi

    local path=""
    for _ in 1 2; do
        path=$(grub_entry_path "$target" "$cfg") && break
        $regenerated && break
        run "$(t 'Falló update-grub')" sudo update-grub || return 1
        regenerated=true
    done

    if [ -n "$path" ]; then
        run "$(t 'No se pudo fijar el kernel por defecto')" sudo grub-set-default "$path" \
            && log_success "$(t 'GRUB arrancará por defecto: %s' "$target")"
    else
        log_warning "$(t 'No se encontró %s en GRUB; se arrancará el kernel más reciente' "$target")"
        run "$(t 'No se pudo fijar el kernel por defecto')" sudo grub-set-default 0
    fi
}
#@@ x86_64_level

# Nivel de microarquitectura x86-64 soportado por la CPU (para XanMod)
x86_64_level() {
    local out
    out=$(/lib64/ld-linux-x86-64.so.2 --help 2>/dev/null)
    if grep -q 'x86-64-v3 (supported' <<< "$out"; then
        echo 3
    elif grep -q 'x86-64-v2 (supported' <<< "$out"; then
        echo 2
    fi
}
#@@ available_pkgs

# Paquetes de la lista que tienen versión disponible en los repositorios
available_pkgs() {
    apt-cache policy "$@" 2>/dev/null | awk '/^[^ ]/ {p = $1; sub(/:$/, "", p)} /^  Candidate:/ && $2 != "(none)" {print p}'
}
#@@ os_release_value

os_release_value() {
    # shellcheck disable=SC1091
    (. /etc/os-release && eval "echo \"\${$1:-}\"")
}
#@@ cleanup_pending_kernels

# Al iniciar el script: borra los kernels que no se pudieron quitar porque estaban en uso
cleanup_pending_kernels() {
    [ -s "$KERNEL_CLEANUP_FILE" ] || return 0
    local running pkgs
    running=$(uname -r)
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t pkgs < <(installed_pkgs $(cat "$KERNEL_CLEANUP_FILE") | grep -vF -- "$running")
    if grep -qF -- "$running" "$KERNEL_CLEANUP_FILE"; then
        log_warning "$(t 'Sigues usando un kernel marcado para eliminar (%s): reinicia y elige el nuevo' "$running")"
        return 0
    fi
    if [ ${#pkgs[@]} -gt 0 ]; then
        echo -e "${YELLOW}🧹 $(t 'Kernels anteriores pendientes de eliminar:')${NC}"
        printf '  • %s\n' "${pkgs[@]}"
        confirm "${YELLOW}$(t '¿Eliminarlos ahora?')${NC}" || return 0
        apt_purge "${pkgs[@]}" || return 1
    fi
    rm -f "$KERNEL_CLEANUP_FILE"
    if [ -f "$GRUB_TEMP_PIN_FILE" ]; then
        grub_select 0
        rm -f "$GRUB_TEMP_PIN_FILE"
    fi
    log_success "$(t 'Kernels anteriores eliminados')"
}
#@@ advanced_kernel_tweaks

advanced_kernel_tweaks() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🔧 $(t 'AJUSTES AVANZADOS')")"
    echo -e "${NC}\n"

    echo -e "${YELLOW}⚠ $(t 'ADVERTENCIA: Estos ajustes pueden afectar la seguridad')${NC}\n"

    if grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=.*mitigations=off' /etc/default/grub; then
        echo -e "${YELLOW}ℹ $(t 'Las mitigaciones de Spectre/Meltdown ya están deshabilitadas')${NC}"
        if confirm "${BLUE}$(t '¿Volver a habilitarlas? (recomendado por seguridad)')${NC}"; then
            sudo sed -i '/^GRUB_CMDLINE_LINUX_DEFAULT=/s/ *mitigations=off//' /etc/default/grub
            run "$(t 'Falló update-grub')" sudo update-grub && log_success "$(t 'Mitigaciones habilitadas (requiere reinicio)')"
        fi
    elif confirm "${BLUE}$(t '¿Deshabilitar mitigaciones de Spectre/Meltdown? (+rendimiento, riesgo alto)')${NC}"; then
        sudo sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 mitigations=off"/' /etc/default/grub
        run "$(t 'Falló update-grub')" sudo update-grub && log_success "$(t 'Mitigaciones deshabilitadas (requiere reinicio)')"
    fi

    if confirm "${BLUE}$(t '¿Habilitar TRIM automático para SSD?')${NC}"; then
        enable_trim
    fi

    echo -e "${GREEN}✓ $(t 'Ajustes avanzados aplicados')${NC}"
}
#@@ enable_zram

enable_zram() {
    echo -e "${YELLOW}📦 $(t 'Configurando ZRAM...')${NC}"
    apt_update
    apt_install_recorded zram-tools || return 1
    printf 'ALGO=zstd\nPERCENT=50\n' | sudo tee /etc/default/zramswap > /dev/null
    run "$(t 'No se pudo reiniciar zramswap')" sudo systemctl restart zramswap.service \
        && log_success "$(t 'ZRAM configurado (50% de RAM como compresión)')"
    ram_swappiness_auto
}
#@@ install_custom_software

install_custom_software() {
    if ! has_desktop; then
        log_warning "$(t 'Alacritty y los temas necesitan un escritorio (este sistema no tiene)')"
        pause
        return 0
    fi
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "$(box_line "💻 $(t 'ALACRITTY Y TEMA TOKYO NIGHT')")"
    echo -e "${NC}"

    echo -e "\n${CYAN}✨ $(t 'Alacritty es una terminal moderna que usa la GPU para renderizar')${NC}\n"

    if confirm "${CYAN}$(t '¿Instalar Alacritty (terminal con aceleración GPU)?')${NC}"; then
        echo -e "${CYAN}📦 $(t 'Instalando Alacritty...')${NC}"
        apt_update
        if ! apt_install_recorded alacritty; then
            pause
            return 1
        fi

        mkdir -p ~/.config/alacritty
        cat > ~/.config/alacritty/alacritty.toml << 'EOF'
[window]
opacity = 0.95
padding = { x = 10, y = 10 }

[font]
size = 12

[font.normal]
family = "Monospace"
style = "Regular"

[colors]
primary = { background = "#1a1b26", foreground = "#c0caf5" }
normal = { black = "#15161e", red = "#f7768e", green = "#9ece6a", yellow = "#e0af68", blue = "#7aa2f7", magenta = "#bb9af7", cyan = "#7dcfff", white = "#a9b1d6" }
EOF
        echo -e "${GREEN}✓ $(t 'Alacritty instalado (usando GPU para renderizado)')${NC}"
    fi

    echo -e "${CYAN}ℹ $(t 'El tema Tokyo Night completo para el escritorio (Plasma o GNOME) está en la opción %s.' "$(menu_n tema)")${NC}"

    pause
}
#@@ android_studio_installed
android_studio_installed() {
    [ -x "$ANDROID_STUDIO_DIR/bin/studio" ] || [ -x "$ANDROID_STUDIO_DIR/bin/studio.sh" ] \
        || snap list android-studio &> /dev/null
}
#@@ install_android_studio_google

# Android Studio oficial de Google: la página de descargas tiene el enlace y su SHA-256
install_android_studio_google() {
    local html url file sum tmp old=""
    enough_space "$HOME" 2 && enough_space /opt 4 || return 1
    command -v wget &> /dev/null || { apt_update; apt_install wget; }
    echo -e "${BLUE}⬇ $(t 'Buscando la última versión estable en developer.android.com...')${NC}"
    html=$(wget -qO- "${ORIGEN[android_studio.pagina]}" 2>> "$LOG_FILE" | tr -d '\n')
    url=$(grep -oE "${ORIGEN[android_studio.patron]}" <<< "$html" | head -n1)
    if [ -z "$url" ]; then
        log_error "$(t 'No se encontró la descarga de Android Studio (¿sin internet o cambió la página de Google?)')"
        return 1
    fi
    file=${url##*/}
    sum=$(grep -oE "${file//./\\.}.{0,800}" <<< "$html" | grep -oE '\b[0-9a-f]{64}\b' | head -n1)
    tmp=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}" 2>/dev/null || mktemp -d)
    echo -e "${BLUE}⬇ $(t 'Descargando %s (más de 1 GB)...' "$file")${NC}"
    if ! wget -q --show-progress -O "$tmp/$file" "$url"; then
        log_error "$(t 'No se pudo descargar Android Studio')"
        rm -rf "$tmp"
        return 1
    fi
    if [ -n "$sum" ]; then
        if ! check_sum "$tmp/$file" "$sum"; then
            log_error "$(t 'La descarga de Android Studio llegó dañada (la suma de comprobación no coincide)')"
            rm -rf "$tmp"
            return 1
        fi
        log_success "$(t 'Descarga verificada (SHA-256)')"
    else
        log_warning "$(t 'Google no publicó la suma de comprobación en su página: no se pudo verificar la descarga')"
        confirm "${YELLOW}$(t '¿Instalarla igual? (viene de la descarga oficial de Google por HTTPS)')${NC}" \
            || { rm -rf "$tmp"; return 1; }
    fi
    # Si había una versión anterior, se aparta hasta que la nueva quede instalada
    if [ -d "$ANDROID_STUDIO_DIR" ]; then
        old="$ANDROID_STUDIO_DIR.anterior"
        sudo rm -rf "$old"
        sudo mv "$ANDROID_STUDIO_DIR" "$old"
    fi
    if ! sudo tar -xzf "$tmp/$file" -C /opt >> "$LOG_FILE" 2>&1 || [ ! -d "$ANDROID_STUDIO_DIR/bin" ]; then
        log_error "$(t 'No se pudo descomprimir Android Studio')"
        sudo rm -rf "$ANDROID_STUDIO_DIR"
        [ -n "$old" ] && sudo mv "$old" "$ANDROID_STUDIO_DIR"
        rm -rf "$tmp"
        return 1
    fi
    [ -n "$old" ] && sudo rm -rf "$old"
    rm -rf "$tmp"
    # A nombre de tu usuario, para que se actualice solo (Ayuda → Buscar actualizaciones)
    sudo chown -R "$(id -un):$(id -gn)" "$ANDROID_STUDIO_DIR"

    local exe=studio icon=studio.svg
    [ -x "$ANDROID_STUDIO_DIR/bin/studio" ] || exe=studio.sh
    [ -f "$ANDROID_STUDIO_DIR/bin/$icon" ] || icon=studio.png
    mkdir -p "$(dirname "$ANDROID_STUDIO_DESKTOP")"
    cat > "$ANDROID_STUDIO_DESKTOP" << DESKTOP
[Desktop Entry]
Type=Application
Name=Android Studio
Comment=Crear apps para Android
Exec="$ANDROID_STUDIO_DIR/bin/$exe" %f
Icon=$ANDROID_STUDIO_DIR/bin/$icon
Categories=Development;IDE;
Terminal=false
StartupWMClass=jetbrains-studio
DESKTOP
    mkdir -p "$STATE_DIR"
    echo google > "$ANDROID_STUDIO_STATE"
    # La versión es la carpeta de la descarga (el archivo ahora lleva el nombre clave: "rabbit3")
    file=${url%/*}
    log_success "$(t 'Android Studio %s instalado en %s (está en el menú de aplicaciones)' "${file##*/}" "$ANDROID_STUDIO_DIR")"
}
#@@ install_android_studio

install_android_studio() {
    if ! has_desktop; then
        log_warning "$(t 'Android Studio necesita un escritorio (este sistema no tiene)')"
        return 1
    fi
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_warning "$(t 'Android Studio para Linux solo existe para PC de 64 bits (amd64)')"
        return 1
    fi
    echo -e "\n${BLUE}🤖 $(t 'ANDROID STUDIO - para programar apps de Android (con emulador)')${NC}"
    echo -e "${CYAN}  $(t 'Ocupa unos 3 GB, más el SDK y los emuladores que bajes (unos 10 GB en total).')${NC}"
    echo -e "${CYAN}  $(t 'La primera vez que lo abras, un asistente baja el SDK a %s' "$ANDROID_SDK")${NC}"
    echo -e "${CYAN}  $(t '(si ya instalaste las herramientas para compilar APK, las usa).')${NC}\n"
    echo -e "  ${BLUE}1)${NC} $(t 'Versión oficial de Google (recomendado): en %s, se actualiza' "$ANDROID_STUDIO_DIR")"
    echo -e "     $(t 'desde el propio Android Studio (Ayuda → Buscar actualizaciones)')"
    echo -e "  ${BLUE}2)${NC} $(t 'Snap: se actualiza solo con el sistema (lo empaqueta la comunidad, no Google)')"
    echo -e "  ${BLUE}0)${NC} 🔙 $(t 'No instalar')"
    local choice
    read -r -p "📌 $(t 'Opción (0-2):') " choice
    case $choice in
        1) install_android_studio_google || return 1 ;;
        2) install_android_studio_snap || return 1 ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se instaló Android Studio')${NC}"; return 0 ;;
    esac
    check_kvm
}
#@@ remove_android

# Quita Android Studio y/o el SDK (las claves de firma de ~/.android nunca se tocan)
remove_android() {
    local found=false
    if android_studio_installed; then
        found=true
        if confirm "${RED}$(t '¿Quitar Android Studio?')${NC}"; then
            if snap list android-studio &> /dev/null; then
                run "$(t 'No se pudo quitar el snap')" sudo snap remove android-studio
            fi
            sudo rm -rf "$ANDROID_STUDIO_DIR"
            rm -f "$ANDROID_STUDIO_DESKTOP" "$ANDROID_STUDIO_STATE"
            log_success "$(t 'Android Studio quitado (su configuración queda en ~/.config/Google por si lo reinstalas)')"
        fi
    fi
    if [ -d "$ANDROID_SDK" ]; then
        found=true
        echo -e "${YELLOW}ℹ $(t 'El SDK de Android ocupa %s en %s (incluye los emuladores)' "$(du -sh "$ANDROID_SDK" 2>/dev/null | cut -f1)" "$ANDROID_SDK")${NC}"
        if confirm "${RED}$(t '¿Borrar el SDK de Android? (tus proyectos y tus claves de firma en ~/.android no se tocan)')${NC}"; then
            [ "${NUCLEAR_ALL:-false}" = true ] || { [ -d "$HOME/.android" ] && make_backup android-claves "$HOME/.android"; }
            rm -rf "$ANDROID_SDK" "$ANDROID_ENV"
            sed -i "/$ANDROID_ENV_MARK\$/d" "$HOME/.bashrc" "$HOME/.profile" 2>/dev/null
            log_success "$(t 'SDK de Android borrado')"
            echo -e "${CYAN}ℹ $(t 'El JDK y las reglas USB son paquetes: se quitan en '\''Ver y quitar PROGRAMAS'\'' (1)')${NC}"
        fi
    fi
    $found || echo -e "${YELLOW}ℹ $(t 'No hay Android Studio ni SDK de Android instalados')${NC}"
}
#@@ install_flatpak

install_flatpak() {
    if ! has_desktop; then
        log_warning "$(t 'Flatpak es para apps de escritorio (este sistema no tiene)')"
        return 1
    fi
    apt_update
    local pkgs=(flatpak)
    # Para ver e instalar Flatpaks desde la tienda del escritorio
    case $DESKTOP in
        kde) installed_pkgs plasma-discover | grep -qx plasma-discover && pkgs+=(plasma-discover-backend-flatpak) ;;
        *) installed_pkgs gnome-software | grep -qx gnome-software && pkgs+=(gnome-software-plugin-flatpak) ;;
    esac
    apt_install_recorded "${pkgs[@]}" || return 1
    run "$(t 'No se pudo agregar Flathub')" sudo flatpak remote-add --if-not-exists flathub \
        "$(origen flathub.url)" || return 1
    log_success "$(t 'Flatpak y Flathub listos (cierra sesión y vuelve a entrar para ver las apps en el menú)')"
    [ ${#pkgs[@]} -gt 1 ] && log_info "$(t 'También puedes instalar Flatpaks desde la tienda de aplicaciones de tu escritorio')"
    return 0
}
#@@ install_flatpak_builder

install_flatpak_builder() {
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    apt_install_recorded flatpak-builder || return 1
    log_success "$(t 'flatpak-builder instalado')"

    if $AUTO_MODE; then return 0; fi
    echo -e "\n${BLUE}📦 $(t '¿Para qué tipo de app vas a compilar? Cada SDK pesa entre 1 y 3 GB.')${NC}"
    echo -e "${CYAN}  $(t 'Usa el que diga el manifiesto de tu app (runtime: / sdk:). Puedes elegir varios: 1 2')${NC}"
    echo -e "  ${BLUE}1)${NC} $(t 'KDE / Qt         (org.kde.Sdk)')"
    echo -e "  ${BLUE}2)${NC} $(t 'GNOME / GTK      (org.gnome.Sdk)')"
    echo -e "  ${BLUE}3)${NC} $(t 'Básico           (org.freedesktop.Sdk: apps en C, C++, Rust, Python, juegos...)')"
    echo -e "  ${BLUE}0)${NC} $(t 'Ninguno por ahora')"
    local choice c app branch refs=()
    read -r -p "📌 $(t 'Opción:') " choice
    for c in $choice; do
        case $c in
            1) app=org.kde ;;
            2) app=org.gnome ;;
            3) app=org.freedesktop ;;
            *) continue ;;
        esac
        branch=$(flatpak_latest_branch "$app.Sdk")
        if [ -z "$branch" ]; then
            log_error "$(t 'No se pudo consultar la versión de %s.Sdk en Flathub' "$app")"
            continue
        fi
        refs+=("$app.Sdk//$branch" "$app.Platform//$branch")
    done
    if [ ${#refs[@]} -gt 0 ]; then
        echo -e "${BLUE}⬇ $(t 'Instalando %s...' "${refs[*]}")${NC}"
        if flatpak_install "$(t 'No se pudieron instalar los SDK de Flatpak')" \
            --system flathub "${refs[@]}"; then
            mkdir -p "$STATE_DIR"
            printf '%s\n' "${refs[@]}" >> "$FLATPAK_SDK_LIST"
            sort -u -o "$FLATPAK_SDK_LIST" "$FLATPAK_SDK_LIST"
            log_success "$(t 'SDK instalados: %s' "${refs[*]}")"
        fi
    fi
    echo ""
    echo "  $(t '📖 CÓMO COMPILAR UN FLATPAK (en la carpeta donde está el manifiesto .yml)')"
    echo "     $(t 'Probarlo en tu PC:')"
    echo '       flatpak-builder --user --install --force-clean compilacion com.ejemplo.App.yml'
    echo '       flatpak run com.ejemplo.App'
    echo "     $(t 'Crear un archivo .flatpak para compartir (se instala con doble clic):')"
    echo '       flatpak-builder --repo=repo --force-clean compilacion com.ejemplo.App.yml'
    echo '       flatpak build-bundle repo mi-app.flatpak com.ejemplo.App'
}
#@@ docker_remove_programs

docker_remove_programs() {
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs "${DOCKER_PKGS[@]}" docker-ce docker-ce-cli containerd.io)
    [ ${#pkgs[@]} -gt 0 ] || { echo -e "${YELLOW}ℹ $(t 'No hay paquetes de Docker instalados')${NC}"; return 0; }
    confirm "${RED}$(t '¿Quitar %s? (los datos en /var/lib/docker se conservan)' "${pkgs[*]}")${NC}" || return 0
    sudo systemctl stop docker.service docker.socket >> "$LOG_FILE" 2>&1
    run "$(t 'No se pudo quitar Docker')" sudo env DEBIAN_FRONTEND=noninteractive apt-get remove "${APT_OPTS[@]}" "${pkgs[@]}" || return 1
    forget_installed "${pkgs[@]}"
    log_success "$(t 'Docker quitado (tus imágenes y volúmenes siguen en /var/lib/docker)')"
}
#@@ docker_nuclear

docker_nuclear() {
    echo -e "\n${RED}${BOLD}⚠️  $(t 'ELIMINACIÓN NUCLEAR DE DOCKER')${NC}"
    echo -e "${RED}  $(t 'Se borran para siempre: todos los contenedores, imágenes, volúmenes y redes,')${NC}"
    echo -e "${RED}  /$(t 'var/lib/docker, /var/lib/containerd, /etc/docker, ~/.docker y el grupo '\''docker'\''.')${NC}\n"
    if [ "${NUCLEAR_ALL:-false}" != true ]; then
        confirm "${RED}$(t '¿Seguro que quieres borrar Docker y TODOS sus datos?')${NC}" || return 0
        confirm "${RED}$(t 'ÚLTIMA ADVERTENCIA: ¿confirmar la eliminación total?')${NC}" || return 0
    fi

    # Respaldos: la configuración siempre (es chica); los volúmenes (tus datos), si quieres
    make_backup docker-config /etc/docker "$HOME/.docker"
    if sudo test -d /var/lib/docker/volumes && [ -n "$(sudo ls -A /var/lib/docker/volumes 2>/dev/null | grep -vx metadata.db)" ]; then
        echo -e "${YELLOW}ℹ $(t 'Tus volúmenes (datos de los contenedores) ocupan %s' "$(sudo du -sh /var/lib/docker/volumes | cut -f1)")${NC}"
        if confirm "${BLUE}$(t '¿Guardar un respaldo de los volúmenes antes de borrarlos?')${NC}"; then
            enough_space "$HOME" "$(( $(sudo du -s --block-size=1G /var/lib/docker/volumes | cut -f1) + 1 ))" \
                && make_backup docker-volumes /var/lib/docker/volumes
        fi
    fi

    echo -e "${RED}[1/4] $(t 'Deteniendo y borrando contenedores...')${NC}"
    if docker_installed; then
        sudo docker ps -aq 2>/dev/null | xargs -r sudo docker rm -f >> "$LOG_FILE" 2>&1
    fi
    sudo systemctl stop docker.service docker.socket containerd.service >> "$LOG_FILE" 2>&1

    echo -e "${RED}[2/4] $(t 'Quitando los programas...')${NC}"
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs "${DOCKER_PKGS[@]}" docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin containerd runc)
    if [ ${#pkgs[@]} -gt 0 ]; then
        apt_purge "${pkgs[@]}"
        forget_installed "${pkgs[@]}"
        run "$(t 'Falló la limpieza de dependencias')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    fi

    echo -e "${RED}[3/4] $(t 'Borrando datos y configuración...')${NC}"
    sudo rm -rf /var/lib/docker /var/lib/containerd /etc/docker /run/docker.sock "$HOME/.docker"

    echo -e "${RED}[4/4] $(t 'Quitando el grupo docker...')${NC}"
    getent group docker > /dev/null && sudo groupdel docker >> "$LOG_FILE" 2>&1

    log_success "$(t 'Docker eliminado por completo')"
    [ -d "$BACKUP_DIR" ] && echo -e "${CYAN}💾 $(t 'Respaldos en: %s' "$BACKUP_DIR")${NC}"
}
#@@ dev_nuclear

# Todo lo de desarrollo que instala el script, de una vez
dev_nuclear() {
    echo -e "${RED}${BOLD}☢️  $(t 'ELIMINACIÓN NUCLEAR DE LAS HERRAMIENTAS DE DESARROLLO')${NC}\n"
    echo -e "${RED}📋 $(t 'Se borra:')${NC}"
    android_studio_installed && echo -e "  • $(t 'Android Studio')"
    [ -d "$ANDROID_SDK" ] && echo -e "  • $(t 'SDK de Android (%s, con emuladores y NDK)' "$(du -sh "$ANDROID_SDK" 2>/dev/null | cut -f1)")"
    [ -s "$FLATPAK_SDK_LIST" ] && echo -e "  • $(t 'SDK de Flatpak: %s' "$(paste -sd' ' "$FLATPAK_SDK_LIST")")"
    { docker_installed || sudo test -d /var/lib/docker; } && echo -e "  • $(t 'Docker con TODAS sus imágenes, contenedores y volúmenes')"
    echo -e "  • $(t 'Java (JDK), reglas USB de Android y flatpak-builder')"
    echo -e "\n${GREEN}✓ $(t 'No se tocan: tus proyectos, tus claves de firma (~/.android) ni tus apps Flatpak.')${NC}"
    echo -e "${GREEN}  $(t 'Antes se guardan respaldos en %s' "$BACKUP_DIR")${NC}\n"
    confirm "${RED}$(t '¿Borrar todo lo anterior?')${NC}" || return 0
    confirm "${RED}$(t 'ÚLTIMA ADVERTENCIA: ¿confirmar la eliminación total?')${NC}" || return 0

    # Las claves de firma no se borran, pero un respaldo extra nunca sobra
    [ -d "$HOME/.android" ] && make_backup android-claves "$HOME/.android"

    local was_force=${FORCE_YES:-false}
    if android_studio_installed || [ -d "$ANDROID_SDK" ]; then
        FORCE_YES=true NUCLEAR_ALL=true remove_android
    fi
    [ -s "$FLATPAK_SDK_LIST" ] && FORCE_YES=true remove_flatpak_sdks
    if docker_installed || sudo test -d /var/lib/docker; then
        NUCLEAR_ALL=true docker_nuclear
    fi
    FORCE_YES=$was_force

    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs openjdk-21-jdk-headless openjdk-17-jdk-headless \
        android-sdk-platform-tools-common flatpak-builder)
    if [ ${#pkgs[@]} -gt 0 ]; then
        apt_purge "${pkgs[@]}" && forget_installed "${pkgs[@]}"
        run "$(t 'Falló la limpieza de dependencias')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    fi
    echo ""
    log_success "$(t 'Herramientas de desarrollo eliminadas')"
    [ -d "$BACKUP_DIR" ] && echo -e "${CYAN}💾 $(t 'Respaldos en: %s' "$BACKUP_DIR")${NC}"
}
#@@ migrate_snap_profiles

# ------------------------------------------------------------
# Navegadores sin Snap: Firefox (.deb oficial de Mozilla) y Brave (repositorio oficial de Brave)
# ------------------------------------------------------------

# Copia los perfiles de Firefox/Thunderbird del snap a la ubicación de la versión .deb
migrate_snap_profiles() {
    local pair app dir
    for pair in firefox:.mozilla thunderbird:.thunderbird; do
        app=${pair%%:*}
        dir=${pair#*:}
        if [ -d "$HOME/snap/$app/common/$dir" ] && [ ! -e "$HOME/$dir" ]; then
            cp -a "$HOME/snap/$app/common/$dir" "$HOME/$dir" \
                && log_success "$(t 'Perfil de %s copiado a ~/%s (marcadores y contraseñas)' "$app" "$dir")"
        fi
    done
}
#@@ install_firefox_deb

# Firefox .deb desde el repositorio oficial de Mozilla (el de Ubuntu instala el snap)
install_firefox_deb() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' firefox 2>/dev/null)
    # El paquete de Ubuntu es un "puente" al snap (versión 1:1snap1-...)
    if [[ "$status" == ?i* ]] && [[ "$status" != *snap* ]]; then
        echo -e "  ${GREEN}✓ $(t 'Firefox .deb ya está instalado')${NC}"
        return 0
    fi
    command -v wget &> /dev/null || { apt_update; apt_install wget; } || return 1
    repo_key_install mozilla /etc/apt/keyrings/packages.mozilla.org.asc || return 1
    echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] $(origen mozilla.url) mozilla main" \
        | sudo tee /etc/apt/sources.list.d/mozilla.list > /dev/null
    # Prioridad alta para que no se use el paquete de Ubuntu que instala el snap
    printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' \
        | sudo tee /etc/apt/preferences.d/mozilla > /dev/null
    if ! apt_update force; then
        log_error "$(t 'No se pudo leer el repositorio de Mozilla: se quita')"
        sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla /etc/apt/keyrings/packages.mozilla.org.asc
        apt_update force
        return 1
    fi
    apt_install --allow-downgrades firefox || return 1
    record_installed firefox "repositorio de Mozilla (packages.mozilla.org)"
    log_success "$(t 'Firefox .deb instalado (se puede quitar en la opción %s → Quitar programas)' "$(menu_n deshacer)")"
}
#@@ firefox_mozilla_installed

# ¿Firefox viene del repositorio de Mozilla? (lo puso este script)
firefox_mozilla_installed() {
    firefox_nosnap_installed && [ -f /etc/apt/sources.list.d/mozilla.list ]
}
#@@ remove_mozilla_repo

# Quita el repositorio de Mozilla cuando ya no hay Firefox que lo use
remove_mozilla_repo() {
    sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla \
        /etc/apt/keyrings/packages.mozilla.org.asc
    log_success "$(t 'Repositorio de Mozilla quitado')"
}
#@@ firefox_nosnap_installed

# ¿Está el Firefox sin Snap? (el .deb de Mozilla o el de la distribución, no el puente al snap)
firefox_nosnap_installed() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' firefox 2>/dev/null)
    [[ "$status" == ?i* && "$status" != *snap* ]]
}
#@@ install_firefox

install_firefox() {
    echo -e "${BLUE}🦊 $(t 'Firefox sin Snap (el .deb oficial de Mozilla, se actualiza con el sistema)')${NC}"
    local had_snap=false
    command -v snap &> /dev/null && snap list firefox &> /dev/null && had_snap=true
    # Antes de nada se copian los marcadores y contraseñas del snap
    $had_snap && migrate_snap_profiles
    install_firefox_deb || return 1
    if $had_snap; then
        echo -e "${YELLOW}ℹ $(t 'También sigue instalado el Firefox snap (tus datos ya se copiaron al nuevo)')${NC}"
        if confirm "${BLUE}$(t '¿Quitar el Firefox snap para no tener dos?')${NC}"; then
            run "$(t 'No se pudo quitar el snap de Firefox')" sudo snap remove firefox && log_success "$(t 'Firefox snap quitado')"
        fi
    fi
    if [ -n "$(installed_pkgs firefox-esr)" ]; then
        echo -e "${CYAN}ℹ $(t 'Firefox ESR (el que trae Debian) queda instalado; puedes usar los dos o quitarlo después')${NC}"
    fi
    echo -e "${CYAN}ℹ $(t 'Si no lo ves en el menú, cierra sesión y vuelve a entrar')${NC}"
}
#@@ brave_installed

brave_installed() {
    [ -n "$(installed_pkgs brave-browser)" ] \
        || { command -v flatpak &> /dev/null && flatpak info com.brave.Browser &> /dev/null; }
}
#@@ install_brave

# Brave desde su repositorio oficial. Si no se puede (sin conexión, arquitectura), Flathub.
install_brave() {
    echo -e "${BLUE}🦁 $(t 'Brave (navegador basado en Chromium, con bloqueo de anuncios y rastreadores)')${NC}"
    if brave_installed; then
        echo -e "  ${GREEN}✓ $(t 'Brave ya está instalado')${NC}"
        return 0
    fi
    local arch ok=false
    arch=$(dpkg --print-architecture)
    if [ "$arch" = amd64 ] || [ "$arch" = arm64 ]; then
        command -v wget &> /dev/null || { apt_update; apt_install wget; }
        if repo_key_install brave "$BRAVE_KEYRING"; then
            echo "deb [arch=$arch signed-by=$BRAVE_KEYRING] $(origen brave.url) stable main" \
                | sudo tee "$BRAVE_LIST" > /dev/null
            if apt_update force && apt_install_recorded brave-browser; then
                record_installed brave-browser "repositorio oficial de Brave (brave-browser-apt-release.s3.brave.com)"
                ok=true
            else
                # Se deja todo como estaba: sin un repositorio que hace fallar apt update
                log_warning "$(t 'No se pudo instalar Brave desde su repositorio: se quita')"
                sudo rm -f "$BRAVE_LIST" "$BRAVE_KEYRING"
                apt_update force
            fi
        fi
    else
        log_warning "$(t 'Brave no tiene paquete para tu procesador (%s)' "$arch")"
    fi
    if $ok; then
        log_success "$(t 'Brave instalado (se actualiza con el sistema)')"
        return 0
    fi
    # Alternativa: Flathub
    if confirm "${BLUE}$(t '¿Instalar Brave desde Flathub?')${NC}"; then
        command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
        flatpak_install "$(t 'No se pudo instalar Brave desde Flathub')" flathub com.brave.Browser \
            && record_installed "flatpak:com.brave.Browser" "Flathub (com.brave.Browser)" \
            && log_success "$(t 'Brave instalado desde Flathub')"
        return
    fi
    return 1
}
#@@ chromium_flatpak_installed
chromium_flatpak_installed() { command -v flatpak &> /dev/null && flatpak info "$CHROMIUM_FLATPAK" &> /dev/null; }
#@@ chromium_deb_installed
# El paquete chromium de verdad (no el puente al snap de Ubuntu)
chromium_deb_installed() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' chromium 2>/dev/null)
    [[ "$status" == ?i* && "$status" != *snap* ]]
}
#@@ chromium_installed
chromium_installed() { chromium_deb_installed || chromium_flatpak_installed; }
#@@ install_chromium_flatpak

install_chromium_flatpak() {
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    flatpak_install "$(t 'No se pudo instalar Chromium desde Flathub')" \
        flathub "$CHROMIUM_FLATPAK" || return 1
    record_installed "flatpak:$CHROMIUM_FLATPAK" "Flathub ($CHROMIUM_FLATPAK)"
    log_success "$(t 'Chromium instalado desde Flathub (se actualiza con el sistema; se quita en 10 → Quitar programas)')"
}
#@@ setup_edge_repo

# Repositorio oficial de Microsoft para Edge (como el de Google para Chrome)
setup_edge_repo() {
    [ -f "$EDGE_LIST" ] && return 0
    [ "$(dpkg --print-architecture 2>/dev/null)" = amd64 ] || { log_error "$(t 'Microsoft Edge solo existe para PC de 64 bits (amd64)')"; return 1; }
    repo_key_install edge "$EDGE_KEYRING" || return 1
    echo "deb [arch=amd64 signed-by=$EDGE_KEYRING] $(origen edge.url) stable main" \
        | sudo tee "$EDGE_LIST" > /dev/null
}
#@@ tor_installed
tor_installed() {
    command -v torbrowser-launcher &> /dev/null \
        || { command -v flatpak &> /dev/null && flatpak info "$TOR_FLATPAK" &> /dev/null; }
}
#@@ install_tor
install_tor() {
    echo -e "${BLUE}🧅 $(t 'Tor Browser (navegar de forma anónima por la red Tor)')${NC}"
    if tor_installed; then
        echo -e "  ${GREEN}✓ $(t 'Ya está instalado')${NC}"
        return 0
    fi
    if declare -F available_pkgs > /dev/null && [ -n "$(available_pkgs torbrowser-launcher)" ]; then
        apt_install_recorded torbrowser-launcher || return 1
    elif declare -F pkg_install_recorded > /dev/null && ! declare -F apt_install_recorded > /dev/null; then
        pkg_install_recorded torbrowser-launcher || return 1
    else
        echo -e "${CYAN}ℹ $(t 'Tu distribución no lo trae (en Debian está en '\''contrib'\''): se instala desde Flathub')${NC}"
        command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
        flatpak_install "$(t 'No se pudo instalar Tor Browser desde Flathub')" \
            flathub "$TOR_FLATPAK" || return 1
        record_installed "flatpak:$TOR_FLATPAK" "Flathub ($TOR_FLATPAK)" 2>/dev/null
    fi
    log_success "$(t 'Tor Browser instalado: la primera vez que lo abras, descarga y verifica el navegador')"
}
#@@ tor_service_installed

tor_service_installed() { [ -n "$(installed_pkgs tor)" ]; }
#@@ setup_tor_repo

# Repositorio oficial de Tor Project (el que recomiendan: el de la distribución suele ir atrasado).
# Devuelve 1 si no sirve en este equipo (otra arquitectura o versión que no tienen): se usa el tor de la distribución
setup_tor_repo() {
    local arch cn
    [ -f "$TOR_LIST" ] && return 0
    arch=$(dpkg --print-architecture 2>/dev/null)
    if [[ " $(origen tor.arq) " != *" $arch "* ]]; then
        echo -e "${CYAN}ℹ $(t 'Tor Project no tiene paquetes para %s: se usa el tor de tu distribución' "$arch")${NC}"
        return 1
    fi
    cn=$(os_release_value UBUNTU_CODENAME)
    [ -n "$cn" ] || cn=$(os_release_value VERSION_CODENAME)
    if [ -z "$cn" ] || ! curl -fsSI --connect-timeout 10 -m 20 "$(origen tor.url)/dists/$cn/InRelease" > /dev/null 2>&1; then
        echo -e "${CYAN}ℹ $(t 'Tor Project todavía no tiene paquetes para %s: se usa el tor de tu distribución' "${cn:-esta versión}")${NC}"
        return 1
    fi
    repo_key_install tor "$TOR_KEYRING" || return 1
    echo "deb [arch=$arch signed-by=$TOR_KEYRING] $(origen tor.url) $cn main" | sudo tee "$TOR_LIST" > /dev/null
}
#@@ install_tor_servicio

# Tor (el servicio, «little-t tor»): la conexión a la red Tor para otros programas, sin navegador
install_tor_servicio() {
    echo -e "${BLUE}🧅 $(t 'Tor (servicio de la red Tor)')${NC}"
    if tor_service_installed; then
        echo -e "  ${GREEN}✓ $(t 'Ya está instalado')${NC}"
        return 0
    fi
    if setup_tor_repo; then
        apt_update force || { sudo rm -f "$TOR_LIST"; apt_update force; }
    fi
    apt_install_recorded tor || return 1
    tor_service_started
}
#@@ install_torbrowser_launcher

install_torbrowser_launcher() { install_tor; }
#@@ core_pkgs_removed_by

# ============================================================
# FUNCIONES DE EJECUCIÓN
# ============================================================

# Elimina todas las apps en una sola operación de apt (mucho más rápido que una a una:
# dpkg ejecuta sus tareas posteriores una sola vez). Si falla, reintenta de a una.
# Seguro: qué piezas esenciales (CORE_PKGS) arrastraría quitar estos paquetes
core_pkgs_removed_by() {
    LC_ALL=C apt-get -s purge "$@" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' \
        | grep -xF -f <(printf '%s\n' "${CORE_PKGS[@]}")
}
#@@ setup_spotify_repo

setup_spotify_repo() {
    # La clave se renueva siempre: Spotify la cambia cada tanto y con la vieja apt update falla
    repo_key_install spotify /etc/apt/trusted.gpg.d/spotify.gpg || return 1
    [ -f /etc/apt/sources.list.d/spotify.list ] && return 0
    echo "deb $(origen spotify.url) stable non-free" | sudo tee /etc/apt/sources.list.d/spotify.list > /dev/null
}
#@@ boot_pkg_installed

boot_pkg_installed() {
    case $BOOT_FAMILY in
        debian) installed_pkgs "$@" ;;
        arch) pacman -Qq "$@" 2>/dev/null ;;
        fedora|suse) rpm -q --qf '%{NAME}\n' "$@" 2>/dev/null | grep -v 'not installed' ;;
    esac
}
#@@ boot_pkg_install

boot_pkg_install() {
    boot_pkg_supported || return 1
    case $BOOT_FAMILY in
        debian)
            [ -z "$BOOT_ROOT" ] && apt_update
            on_target env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" ;;
        arch) on_target pacman -S --needed --noconfirm "$@" ;;
        fedora) on_target dnf install -y "$@" ;;
        suse) on_target zypper --non-interactive install "$@" ;;
    esac
}
#@@ boot_pkg_reinstall

# Reinstala paquetes reponiendo los archivos que falten
boot_pkg_reinstall() {
    boot_pkg_supported || return 1
    case $BOOT_FAMILY in
        debian)
            [ -z "$BOOT_ROOT" ] && apt_update
            on_target env DEBIAN_FRONTEND=noninteractive apt-get install --reinstall -y \
                -o Dpkg::Options::=--force-confmiss "$@" ;;
        arch) on_target pacman -S --noconfirm "$@" ;;
        fedora) on_target dnf reinstall -y "$@" ;;
        suse) on_target zypper --non-interactive install --force "$@" ;;
    esac
}
#@@ nvidia_back_to_nouveau

# Quita el driver de NVIDIA y vuelve al libre (nouveau). En Debian, si está el repositorio de NVIDIA,
# ofrece quitarlo también (así apt vuelve a los drivers de Debian).
nvidia_back_to_nouveau() {
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs 'nvidia-*' 'libnvidia-*' 'linux-modules-nvidia-*' 'linux-objects-nvidia-*' \
        'linux-signatures-nvidia-*' 'xserver-xorg-video-nvidia*' 'firmware-nvidia-*' 'cuda-drivers*' | sort -u)
    if [ ${#pkgs[@]} -eq 0 ]; then
        log_success "$(t 'No hay driver de NVIDIA instalado: ya se usa el libre (nouveau)')"
    else
        echo -e "${PURPLE}$(t 'Se van a quitar:')${NC} ${pkgs[*]}"
        echo -e "${YELLOW}$(t 'Con nouveau la pantalla funciona, pero sin la aceleración completa (juegos, CUDA).')${NC}"
        confirm "${PURPLE}$(t '¿Quitar el driver de NVIDIA?')${NC}" || return 2
        apt_purge "${pkgs[@]}" || return 1
        forget_installed "${pkgs[@]}"
        [ -n "$(available_pkgs xserver-xorg-video-nouveau)" ] && apt_install xserver-xorg-video-nouveau
        run "$(t 'No se pudo rehacer el arranque (initramfs)')" sudo update-initramfs -u
        log_success "$(t 'Driver de NVIDIA quitado: al reiniciar se usa nouveau')"
    fi
    if [ -n "$(installed_pkgs cuda-keyring)" ] && confirm "${PURPLE}$(t '¿Quitar también el repositorio de NVIDIA?')${NC}"; then
        apt_purge cuda-keyring && forget_installed cuda-keyring && apt_update
    fi
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para aplicar el cambio')${NC}"
}
#@@ update_firmware

# Firmware de BIOS/UEFI, SSD, docks, etc. desde LVFS
update_firmware() {
    apt_update
    command -v fwupdmgr &> /dev/null || apt_install fwupd || return 1
    run "$(t 'No se pudo consultar el servicio de firmware')" fwupdmgr refresh --force
    echo -e "${BLUE}📋 $(t 'Actualizaciones de firmware disponibles:')${NC}"
    if ! fwupdmgr get-updates 2>&1 | tee -a "$LOG_FILE"; then
        echo -e "${GREEN}✓ $(t 'No hay actualizaciones de firmware')${NC}"
        return 0
    fi
    if confirm "${BLUE}$(t '¿Instalar las actualizaciones de firmware? (no apagues el equipo durante el proceso)')${NC}"; then
        run_visible "$(t 'Falló la actualización de firmware')" sudo fwupdmgr update -y --no-reboot-check \
            && log_success "$(t 'Firmware actualizado (puede requerir reinicio)')"
    fi
}
#@@ set_power_profile

set_power_profile() {
    local profile="$1"
    if ! command -v powerprofilesctl &> /dev/null; then
        if installed_pkgs tlp | grep -qx tlp; then
            log_error "$(t 'Usas TLP: los perfiles de energía los maneja TLP (quítalo en la opción %s para usar estos)' "$(menu_n deshacer)")"
            return 1
        fi
        # Xubuntu, Lubuntu y otros no lo traen: es el servicio estándar de perfiles de energía
        echo -e "${YELLOW}📦 $(t 'Instalando power-profiles-daemon (perfiles de energía)...')${NC}"
        apt_update
        apt_install_recorded power-profiles-daemon || return 1
        run "$(t 'No se pudo iniciar power-profiles-daemon')" sudo systemctl enable --now power-profiles-daemon || return 1
    fi
    if ! powerprofilesctl list 2>/dev/null | grep -q "$profile:"; then
        log_error "$(t 'Tu equipo no admite el perfil '\''%s'\'' (disponibles: %s)' "$profile" "$(power_profiles_available)")"
        return 1
    fi
    run "$(t 'No se pudo cambiar el perfil de energía')" powerprofilesctl set "$profile" \
        && log_success "$(t 'Perfil de energía: %s' "$profile")"
}
#@@ install_tlp

install_tlp() {
    echo -e "${YELLOW}ℹ $(t 'TLP reemplaza a power-profiles-daemon: el selector de perfiles del escritorio desaparecerá')${NC}"
    apt_update
    apt_install_recorded tlp tlp-rdw || return 1
    run "$(t 'No se pudo activar TLP')" sudo systemctl enable --now tlp \
        && log_success "$(t 'TLP activado (para volver: sudo apt install power-profiles-daemon)')"
}
#@@ install_gaming_tools

install_gaming_tools() {
    apt_update
    # GameMode: el juego pide máximo rendimiento al sistema. MangoHud: FPS y temperaturas en pantalla
    apt_install_recorded gamemode mangohud || return 1
    # Valor que usan SteamOS y Fedora: evita cierres en juegos modernos (Proton)
    set_sysctl vm.max_map_count 1048576
    configure_mangohud
    log_success "$(t 'GameMode y MangoHud instalados (en Steam: gamemoderun mangohud %command%)')"
}
#@@ steam_installed

steam_installed() {
    [ -n "$(installed_pkgs steam-launcher steam-installer steam)" ] \
        || flatpak info com.valvesoftware.Steam &> /dev/null
}
#@@ steam_dir

# Carpeta de datos de Steam (existe aunque todavía no se haya abierto)
steam_dir() {
    if [ -z "$(installed_pkgs steam-launcher steam-installer steam)" ] \
        && [ -d "$HOME/.var/app/com.valvesoftware.Steam/data/Steam" ]; then
        echo "$HOME/.var/app/com.valvesoftware.Steam/data/Steam"
    elif [ -d "$HOME/.steam/root" ]; then
        readlink -f "$HOME/.steam/root"
    else
        echo "$HOME/.local/share/Steam"
    fi
}
#@@ steam_supported

steam_supported() {
    if ! has_desktop; then
        log_warning "$(t 'Steam necesita un escritorio (este sistema no tiene)')"
        return 1
    fi
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_warning "$(t 'Steam solo existe para PC de 64 bits (amd64)')"
        return 1
    fi
}
#@@ steam_i386_libs

# Librerías gráficas de 32 bits: la mayoría de los juegos de Windows (Proton) las necesitan
steam_i386_libs() {
    local libs=() nv
    if [ -n "$(available_pkgs steam-libs-amd64)" ]; then
        libs+=(steam-libs-amd64:amd64 steam-libs-i386:i386)
    else
        libs+=(libgl1:i386 libgl1-mesa-dri:i386 mesa-vulkan-drivers:i386)
    fi
    # Con el driver de NVIDIA hace falta también su parte de 32 bits
    nv=$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'libnvidia-gl-*' 2>/dev/null \
        | awk '$1 ~ /^.i/ && $2 ~ /^libnvidia-gl-[0-9]+(-server)?$/ {print $2; exit}')
    [ -n "$nv" ] && libs+=("$nv:i386")
    apt_install_recorded "${libs[@]}"
}
#@@ install_proton_ge

# Proton-GE: versión de la comunidad con arreglos para juegos y vídeos que el oficial aún no tiene
install_proton_ge() {
    steam_supported || return 1
    command -v wget &> /dev/null || { apt_update; apt_install wget; }
    local tag dir tmp
    tag=$(wget -qO- "${ORIGEN[proton_ge.api]}" 2>> "$LOG_FILE" \
        | grep -m1 '"tag_name"' | cut -d'"' -f4)
    if [[ ! "$tag" =~ ^GE-Proton[0-9A-Za-z.-]+$ ]]; then
        log_error "$(t 'No se pudo consultar la última versión de Proton-GE (¿sin internet?)')"
        return 1
    fi
    dir="$(steam_dir)/compatibilitytools.d"
    if [ -d "$dir/$tag" ]; then
        echo -e "  ${GREEN}✓ $(t '%s ya está instalado (es la última versión)' "$tag")${NC}"
        return 0
    fi

    echo -e "${BLUE}⬇ $(t 'Descargando %s (unos 500 MB)...' "$tag")${NC}"
    mkdir -p "$dir" "${XDG_CACHE_HOME:-$HOME/.cache}"
    tmp=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}")
    local base
    base=$(origen proton_ge.descarga tag="$tag") || return 1
    if ! wget -q --show-progress -O "$tmp/$tag.tar.gz" "$base.tar.gz" \
        || ! wget -qO "$tmp/$tag.sha512sum" "$base.sha512sum"; then
        log_error "$(t 'No se pudo descargar %s' "$tag")"
        rm -rf "$tmp"
        return 1
    fi
    # Se comprueba que el archivo llegó entero y es el publicado
    if ! (cd "$tmp" && sha512sum -c --status "$tag.sha512sum"); then
        log_error "$(t 'La descarga de %s está dañada (la suma de comprobación no coincide)' "$tag")"
        rm -rf "$tmp"
        return 1
    fi
    if ! tar -xzf "$tmp/$tag.tar.gz" -C "$dir" >> "$LOG_FILE" 2>&1 || [ ! -d "$dir/$tag" ]; then
        log_error "$(t 'No se pudo descomprimir %s' "$tag")"
        rm -rf "$tmp" "${dir:?}/$tag"
        return 1
    fi
    rm -rf "$tmp"
    mkdir -p "$STATE_DIR"
    echo "$dir/$tag" >> "$PROTON_GE_LIST"
    log_success "$(t '%s instalado' "$tag")"
    log_info "$(t 'Para usarlo en un juego: Propiedades → Compatibilidad → %s (reinicia Steam si estaba abierto)' "$tag")"
}
#@@ remove_installed_programs

remove_installed_programs() {
    local logged=() known=() entries=() p desc origin
    # shellcheck disable=SC2046  # lista de paquetes: se separa a propósito
    [ -f "$INSTALLED_LIST" ] && mapfile -t logged < <(installed_pkgs $(cat "$INSTALLED_LIST"))
    mapfile -t known < <(installed_pkgs "${SCRIPT_PROGRAMS[@]}")

    # Firefox del repositorio de Mozilla: se reconoce aunque se instalara antes del registro
    if firefox_mozilla_installed && ! printf '%s\n' "${logged[@]}" | grep -qx firefox; then
        logged+=(firefox)
        [ -n "$(install_origin firefox)" ] || {
            mkdir -p "$STATE_DIR"
            echo "firefox|$(date -r /etc/apt/sources.list.d/mozilla.list '+%Y-%m-%d %H:%M')|repositorio de Mozilla (packages.mozilla.org)" >> "$INSTALL_ORIGIN"
        }
    fi
    # Apps de Flathub que instala el script (se quitan con flatpak, no con apt)
    local fp flatpaks=()
    for fp in "$CHROMIUM_FLATPAK|Chromium" "com.brave.Browser|Brave"; do
        command -v flatpak &> /dev/null && flatpak info "${fp%%|*}" &> /dev/null || continue
        origin=$(install_origin "flatpak:${fp%%|*}")
        entries+=("flatpak:${fp%%|*}|${fp#*|} (Flathub) ${origin:+[$origin]}")
    done
    # SeaMonkey no es un paquete: se instaló en /opt
    seamonkey_installed && entries+=("opt:seamonkey|SeaMonkey (descarga oficial en $SEAMONKEY_DIR)")
    sysmon_installed && entries+=("opt:sysmonitorpro|SysMonitorPro (monitor en vivo, en $SYSMON_DIR)")
    for p in "${logged[@]}"; do
        [[ "$p" == flatpak:* ]] && continue
        desc=$(dpkg-query -W -f='${binary:Summary}' "$p" 2>/dev/null)
        origin=$(install_origin "$p")
        entries+=("$p|${desc:-instalado por el script}${origin:+ [$origin]}")
    done
    for p in "${known[@]}"; do
        printf '%s\n' "${logged[@]}" | grep -qx -- "$p" && continue
        entries+=("$p|$(t '(sin registro: puede que ya lo tuvieras)') $(dpkg-query -W -f='${binary:Summary}' "$p" 2>/dev/null)")
    done

    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay programas instalados por el script')${NC}"
        return 0
    fi
    if ! checklist_select "$(t 'Quitar programas')" "$(t 'Marca los programas que quieres DESINSTALAR')" "${entries[@]}" \
        || [ ${#CHOSEN[@]} -eq 0 ]; then
        clear
        echo -e "${YELLOW}ℹ $(t 'No seleccionaste ningún programa')${NC}"
        return 0
    fi
    clear

    # Las apps de Flathub van aparte: el resto se quita con apt
    local sel=()
    for p in "${CHOSEN[@]}"; do
        if [[ "$p" == flatpak:* ]]; then flatpaks+=("${p#flatpak:}")
        elif [ "$p" = opt:seamonkey ]; then remove_seamonkey
        elif [ "$p" = opt:sysmonitorpro ]; then remove_sysmonitor
        else sel+=("$p"); fi
    done
    CHOSEN=("${sel[@]}")
    for fp in "${flatpaks[@]}"; do
        origin=$(install_origin "flatpak:$fp")
        echo -e "${RED}📋 $(t 'Se desinstalará de Flathub:')${NC} $fp${origin:+ ${CYAN}($origin)${NC}}"
        if confirm "${RED}$(t '¿Desinstalar %s?' "$fp")${NC}"; then
            run "$(t 'No se pudo quitar %s' "$fp")" sudo flatpak uninstall -y --noninteractive "$fp" \
                && forget_installed "flatpak:$fp" && log_success "$(t 'Desinstalado: %s (tus datos en ~/.var/app/%s no se borran)' "$fp" "$fp")"
        fi
    done
    [ ${#CHOSEN[@]} -gt 0 ] || return 0

    # Lo que apt quitaría de verdad: puede arrastrar otros paquetes que dependen de estos
    local extra=()
    mapfile -t extra < <(LC_ALL=C apt-get -s purge "${CHOSEN[@]}" 2>/dev/null \
        | awk '/^(Purg|Remv) / {print $2}' | grep -vxF -f <(printf '%s\n' "${CHOSEN[@]}"))
    echo -e "${RED}📋 $(t 'Se desinstalarán:')${NC}"
    for p in "${CHOSEN[@]}"; do
        origin=$(install_origin "$p")
        echo -e "  ${RED}•${NC} $p${origin:+ ${CYAN}($origin)${NC}}"
    done
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx firefox; then
        echo -e "\n${YELLOW}ℹ $(t 'Tus marcadores y contraseñas de ~/.mozilla no se borran')${NC}"
        { [ -n "$(installed_pkgs firefox-esr brave-browser google-chrome-stable microsoft-edge-stable)" ] || chromium_installed || brave_installed || seamonkey_installed; } || echo -e "${YELLOW}⚠ $(t 'No tienes otro navegador instalado: te quedarás sin ninguno')${NC}"
    fi
    if [ ${#extra[@]} -gt 0 ]; then
        echo -e "\n${YELLOW}⚠ $(t 'También se quitarán porque dependen de ellos:')${NC}"
        print_pkgs_described "${extra[@]}"
    fi
    echo ""
    if ! confirm "${RED}$(t '¿Desinstalar?')${NC}"; then
        echo -e "${YELLOW}ℹ $(t 'Cancelado: no se desinstaló nada')${NC}"
        return 0
    fi

    apt_purge "${CHOSEN[@]}" || return 1
    # Sin Brave, su repositorio ya no hace falta
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx brave-browser; then
        sudo rm -f "$BRAVE_LIST" "$BRAVE_KEYRING"
    fi
    # Sin Edge, el repositorio de Microsoft para Edge tampoco
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx microsoft-edge-stable; then
        sudo rm -f "$EDGE_LIST" "$EDGE_KEYRING"
    fi
    # Sin tor, el repositorio de Tor Project tampoco
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx tor && [ -n "${TOR_LIST:-}" ]; then
        sudo rm -f "$TOR_LIST" "$TOR_KEYRING"
    fi
    # Sin Firefox, el repositorio de Mozilla tampoco
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx firefox; then
        remove_mozilla_repo
        apt_update force
    fi
    forget_installed "${CHOSEN[@]}" "${extra[@]}"
    log_success "$(t 'Desinstalado: %s' "${CHOSEN[*]}")"
    run "$(t 'Falló la limpieza de dependencias')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    # Sin TLP, el selector de energía del escritorio necesita power-profiles-daemon
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx tlp; then
        apt_update
        apt_install power-profiles-daemon \
            && run "$(t 'No se pudo activar power-profiles-daemon')" sudo systemctl enable --now power-profiles-daemon \
            && log_success "$(t 'Vuelve el selector de energía del escritorio')"
    fi
}
#@@ disable_zram

disable_zram() {
    if ! installed_pkgs zram-tools | grep -qx zram-tools; then
        echo -e "  ${GREEN}✓ $(t 'ZRAM no está instalado')${NC}"
        return 0
    fi
    run "$(t 'No se pudo detener ZRAM')" sudo systemctl disable --now zramswap.service \
        && log_success "$(t 'ZRAM desactivado')"
    if confirm "${YELLOW}$(t '¿Desinstalar también zram-tools?')${NC}"; then
        apt_purge zram-tools && forget_installed zram-tools
    fi
}
#@@ remove_tlp

remove_tlp() {
    if ! installed_pkgs tlp | grep -qx tlp; then
        echo -e "  ${GREEN}✓ $(t 'TLP no está instalado')${NC}"
        return 0
    fi
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs tlp tlp-rdw)
    apt_purge "${pkgs[@]}" || return 1
    forget_installed tlp tlp-rdw
    apt_update
    apt_install power-profiles-daemon \
        && run "$(t 'No se pudo activar power-profiles-daemon')" sudo systemctl enable --now power-profiles-daemon \
        && log_success "$(t 'TLP quitado: vuelve el selector de energía del escritorio')"
}
#@@ info_fastfetch

# Ejecuta fastfetch: el instalado o uno temporal que se borra al terminar
info_fastfetch() {
    if command -v fastfetch &> /dev/null; then
        fastfetch
        return
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ $(t 'fastfetch no está instalado. Se puede ver sin instalar: se descarga (~1,5 MB) a una')${NC}"
    echo -e "${CYAN}  $(t 'carpeta temporal desde su página oficial y se borra al terminar.')${NC}"
    confirm "${CYAN}$(t '¿Verlo sin instalar?')${NC}" || return 0
    local tmp arch
    arch=$(dpkg --print-architecture)
    [ "$arch" = arm64 ] && arch=aarch64
    tmp=$(mktemp -d)
    if run "$(t 'No se pudo descargar fastfetch')" wget -qO "$tmp/ff.tar.gz" \
        "$(origen fastfetch.tgz arch="$arch")" \
        && tar -xzf "$tmp/ff.tar.gz" -C "$tmp"; then
        local ffbin=("$tmp"/fastfetch-linux-*/usr/bin/fastfetch)
        "${ffbin[0]}"
    fi
    rm -rf "$tmp"
}
#@@ info_disks

info_disks() {
    local disk
    info_title "$(t 'DISCOS Y PARTICIONES')"
    lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL 2>/dev/null | grep -v -E 'loop|zram' | sed 's/^/  /'
    info_title "$(t 'ESPACIO')"
    df -h -x tmpfs -x devtmpfs -x squashfs -x overlay -x efivarfs 2>/dev/null | sed 's/^/  /'
    info_title "$(t 'SALUD DE LOS DISCOS (SMART)')"
    if ! command -v smartctl &> /dev/null; then
        if $INFO_QUIET; then
            echo "  $(t '(smartmontools no está instalado)')"
            return 0
        fi
        echo -e "${CYAN}ℹ $(t 'Para leer la salud de los discos hace falta smartmontools (se puede quitar en la opción %s)' "$(menu_n deshacer)")${NC}"
        confirm "${CYAN}$(t '¿Instalarlo?')${NC}" || return 0
        apt_update
        apt_install_recorded smartmontools || return 1
    fi
    for disk in $(lsblk -dnpo NAME,TYPE | awk '$2 == "disk" && $1 !~ /zram/ {print $1}'); do
        echo "  $disk"
        LC_ALL=C sudo smartctl -H -A "$disk" 2>/dev/null | grep -E \
            'overall-health|Percentage Used|Power On Hours|Power_On_Hours|^Temperature:|Temperature_Celsius|Media and Data Integrity|Reallocated_Sector|Wear_Leveling|Percent_Lifetime|Unsafe Shutdowns|Available Spare:' \
            | sed -e "s/SMART overall-health self-assessment test result:/$(t 'Estado general:')/" -e 's/  */ /g; s/^/    /'
    done
}
#@@ info_script_changes

info_script_changes() {
    local custom count
    info_title "$(t 'CAMBIOS HECHOS POR ESTE SCRIPT')"
    echo "  $(t 'Kernel en uso: %s' "$(uname -r)")"
    custom=$(installed_pkgs 'linux-image-[0-9]*' | grep -E 'liquorix|xanmod' | sed 's/^linux-image-//' | tr '\n' ' ')
    [ -n "$custom" ] && echo "  $(t 'Kernels de terceros instalados: %s' "$custom")"
    [ -n "$FLAVOR_META" ] && ! installed_pkgs "$FLAVOR_META" | grep -qx -- "$FLAVOR_META" \
        && echo "  $(t 'Meta-paquete %s: quitado' "$FLAVOR_META")"
    [ -f /etc/default/grub ] && echo "  $(t 'GRUB: %s' "$(grep -E '^GRUB_(DEFAULT|TIMEOUT)=' /etc/default/grub | tr '\n' ' ')")"
    if [ -s "$GRUB_HIDDEN_LIST" ]; then
        echo "  $(t 'Entradas ocultas en GRUB: %s' "$(wc -l < "$GRUB_HIDDEN_LIST")")"
    fi
    [ -f "$GRUB_OTHERS_FIRST" ] && echo "  $(t 'GRUB: otros sistemas antes que %s' "${FLAVOR_NAME}")"
    [ -f "$GRUB_LOOK_FILE" ] && echo "  $(t 'GRUB: colores personalizados')"
    if [ -f "$REMOVED_LIST" ]; then
        count=$(wc -l < "$REMOVED_LIST")
        echo "  $(t 'Paquetes eliminados: %s' "$count")"
    fi
    if [ -f "$INSTALLED_LIST" ]; then
        echo "  $(t 'Programas instalados: %s' "$(tr '\n' ' ' < "$INSTALLED_LIST")")"
        [ -s "$INSTALL_ORIGIN" ] && awk -F'|' '{print "    • " $1 ": " $3 " (" $2 ")"}' "$INSTALL_ORIGIN"
    fi
    show_tweaks_status | sed 's/\x1b\[[0-9;]*m//g' | grep -v '^$' | grep -vF "$(t 'Estado actual de los ajustes:')" | sed 's/^ */  /'
    return 0
}
#@@ security_audit_lynis

security_audit_lynis() {
    clear
    echo -e "${CYAN}${BOLD}🛡️ $(t 'AUDITORÍA DE SEGURIDAD CON LYNIS')${NC}\n"
    echo -e "$(t 'Lynis (de CISOfy, licencia GPL-3.0) revisa cientos de puntos de seguridad: usuarios,')"
    echo -e "$(t 'contraseñas, SSH, cortafuegos, servicios, permisos, kernel... y da un puntaje con consejos.')"
    echo -e "${GREEN}$(t 'Solo mira: no cambia nada. Tarda unos minutos.')${NC}\n"

    local stamp out lynis_cmd=() tmp="" choice
    stamp=$(date +%Y%m%d-%H%M)
    out="$SECURITY_DIR/$stamp"

    if command -v lynis &> /dev/null; then
        lynis_cmd=(lynis)
    else
        echo -e "  ${CYAN}1)${NC} $(t 'Usarlo SIN INSTALAR (se baja el paquete oficial, ~230 KB, y se borra al terminar)')"
        echo -e "  ${CYAN}2)${NC} $(t 'Instalarlo (para usarlo cuando quieras; se quita en %s → 1)' "$(menu_n deshacer)")"
        echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
        read -r -p "🔢 $(t 'Opción:') " choice
        case $choice in
            1)
                tmp=$(mktemp -d)
                apt_update
                if ! (cd "$tmp" && run "$(t 'No se pudo descargar Lynis')" apt-get download lynis); then
                    rm -rf "$tmp"
                    return 1
                fi
                # Lynis exige que sus archivos sean de root cuando corre con sudo
                sudo dpkg-deb -x "$tmp"/lynis_*.deb "$tmp/x" || { rm -rf "$tmp"; return 1; }
                sudo cp -a "$tmp/x/etc/lynis/." "$tmp/x/usr/share/lynis/"
                sudo cp "$tmp/x/usr/sbin/lynis" "$tmp/x/usr/share/lynis/lynis"
                lynis_cmd=(env -C "$tmp/x/usr/share/lynis" sh ./lynis)
                ;;
            2)
                apt_update
                apt_install_recorded lynis || return 1
                record_installed lynis "repositorios oficiales de la distro"
                lynis_cmd=(lynis)
                ;;
            *) return 0 ;;
        esac
    fi

    mkdir -p "$out"
    chmod 700 "$SECURITY_DIR" "$out"
    echo -e "\n${BLUE}🔍 $(t 'Revisando el sistema (puede tardar unos minutos)...')${NC}\n"
    sudo "${lynis_cmd[@]}" audit system --quick --logfile "$out/lynis.log" --report-file "$out/lynis-informe.dat"
    [ -n "$tmp" ] && sudo rm -rf "$tmp"
    if [ ! -s "$out/lynis-informe.dat" ]; then
        log_error "$(t 'Lynis no generó el informe (detalles en %s)' "$out")"
        return 1
    fi
    sudo chown -R "$(id -u):$(id -g)" "$out"
    lynis_summary "$out/lynis-informe.dat" | tee "$out/resumen.txt"
    echo -e "\n${GREEN}📁 $(t 'Informe completo en %s' "$out")${NC}"
    echo -e "${YELLOW}  $(t 'Contiene datos de tu sistema: no lo compartas en público.')${NC}"
    [ -n "$tmp" ] && echo -e "${GREEN}✓ $(t 'Lynis se borró: no quedó nada instalado')${NC}"
}
#@@ enable_audit

enable_audit() {
    echo -e "${CYAN}📝 $(t 'Registro de auditoría (auditd, Linux Audit, GPL-2.0)')${NC}"
    echo -e "   $(t 'Anota quién y cuándo cambia usuarios, contraseñas, sudo, SSH, la hora, la red,')"
    echo -e "   $(t 'tareas programadas, servicios, repositorios y módulos del kernel.')"
    echo -e "   ${GREEN}$(t 'No protege por sí solo: sirve para saber qué pasó si algo cambia.')${NC}"
    echo -e "   $(t 'Los registros van a /var/log/audit (auditd los rota solo, ~40 MB como máximo).')\n"
    if ! command -v auditctl &> /dev/null; then
        confirm "${CYAN}$(t '¿Instalar auditd (~1 MB, se quita desde aquí mismo)?')${NC}" || return 0
        apt_update
        apt_install_recorded auditd || return 1
        record_installed auditd "repositorios oficiales de la distro"
    fi
    local tmp
    tmp=$(mktemp)
    build_audit_rules > "$tmp"
    sudo install -D -m 0640 "$tmp" "$AUDIT_RULES_FILE"
    rm -f "$tmp"
    run "$(t 'No se pudo activar auditd')" sudo systemctl enable --now auditd
    if sudo auditctl -s 2>/dev/null | grep -q '^enabled 2'; then
        log_warning "$(t 'Las reglas de auditoría están bloqueadas hasta reiniciar (las puso otro programa): se aplican al reiniciar')"
        return 0
    fi
    if sudo augenrules --load >> "$LOG_FILE" 2>&1 && sudo auditctl -l 2>/dev/null | grep -q -- '-k identidad'; then
        log_success "$(t 'Registro de auditoría activo (%s reglas)' "$(sudo auditctl -l | grep -c -- ' -k ')")"
        echo -e "${CYAN}ℹ $(t 'Para verlo: opción 2 → 4 (Ver qué se registró)')${NC}"
    else
        sudo rm -f "$AUDIT_RULES_FILE"
        sudo augenrules --load >> "$LOG_FILE" 2>&1
        log_error "$(t 'auditd no aceptó las reglas en este sistema (¿contenedor o WSL?): se quitaron, todo queda como estaba')"
        return 1
    fi
}
#@@ disable_audit

disable_audit() {
    if ! audit_rules_active && ! grep -qx auditd "$INSTALLED_LIST" 2>/dev/null; then
        echo -e "${YELLOW}ℹ $(t 'El script no activó el registro de auditoría')${NC}"
        return 0
    fi
    confirm "${RED}$(t '¿Quitar el registro de auditoría del script?')${NC}" || return 0
    if audit_rules_active; then
        sudo rm -f "$AUDIT_RULES_FILE"
        command -v augenrules &> /dev/null && sudo augenrules --load >> "$LOG_FILE" 2>&1
        log_success "$(t 'Reglas de auditoría del script quitadas')"
    fi
    if grep -qx auditd "$INSTALLED_LIST" 2>/dev/null \
        && confirm "${RED}$(t '¿Desinstalar también auditd (lo instaló el script)?')${NC}"; then
        apt_purge auditd && forget_installed auditd && log_success "$(t 'auditd desinstalado')"
        if [ -d /var/log/audit ] && confirm "${RED}$(t '¿Borrar también los registros guardados en /var/log/audit?')${NC}"; then
            sudo rm -rf /var/log/audit && log_success "$(t 'Registros borrados')"
        fi
    fi
}
#@@ install_wine

# Wine: programas y juegos de Windows fuera de Steam. Del repositorio de la distro (estable), con
# la parte de 32 bits (muchos instaladores de Windows todavía son de 32 bits) y winetricks
install_wine() {
    local pkgs=(wine)
    if command -v wine &> /dev/null; then
        echo -e "  ${GREEN}✓ $(t 'Wine ya está instalado (%s)' "$(wine --version 2>/dev/null)")${NC}"
        return 0
    fi
    echo -e "${BLUE}🍷 $(t 'Instalando Wine...')${NC}"
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        run "$(t 'No se pudo activar la arquitectura de 32 bits')" sudo dpkg --add-architecture i386 || return 1
        log_success "$(t 'Arquitectura de 32 bits (i386) activada')"
        apt_update force || return 1
    fi
    apt-cache policy wine32:i386 2>/dev/null | grep -q 'Candidate: [0-9]' && pkgs+=(wine32:i386)
    [ -n "$(available_pkgs winetricks)" ] && pkgs+=(winetricks)
    apt_install_recorded "${pkgs[@]}" || return 1
    log_success "$(t 'Wine instalado: abre un programa de Windows con "wine programa.exe"%s' "$([[ " ${pkgs[*]} " == *" winetricks "* ]] && echo " (winetricks agrega lo que le falte)")")"
}
#@@ datos_kernel_txn
# ------------------------------------------------------------
# Vuelta atrás al instalar un kernel: si algo falla, se quita lo que entró en ese intento
# (aunque haya quedado a medio instalar) y GRUB vuelve a arrancar el kernel que estaba por defecto.
# Así nunca queda apt trabado ni la PC arrancando un kernel que no funciona.
# ------------------------------------------------------------

KERNEL_TXN_PKGS=""
KERNEL_TXN_SAVED=""
KERNEL_TXN_DEFAULT=""
#@@ kernel_pkgs_present

# Paquetes de kernel presentes (instalados o a medias)
kernel_pkgs_present() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-image-*' 'linux-modules-*' 'linux-headers-*' 'linux-generic*' 2>/dev/null \
        | awk 'substr($1, 2, 1) !~ /[nc]/ { print $2 }' | sort -u
}
#@@ kernel_txn_begin

# Antes de instalar: anota los kernels que hay y a cuál arranca GRUB
kernel_txn_begin() {
    # apt tiene que estar sano antes de empezar
    if ! repair_broken_packages; then
        log_error "$(t 'apt tiene paquetes rotos que no se pudieron reparar: no se instala nada')"
        return 1
    fi
    KERNEL_TXN_PKGS=$(kernel_pkgs_present)
    KERNEL_TXN_SAVED=$(sudo grub-editenv list 2>/dev/null | sed -n 's/^saved_entry=//p')
    KERNEL_TXN_DEFAULT=$(sed -n 's/^GRUB_DEFAULT=//p' /etc/default/grub 2>/dev/null | head -n1)
}
#@@ kernel_txn_rollback

# Algo falló: se deja todo como estaba antes de kernel_txn_begin
kernel_txn_rollback() {
    local new=() left=() running madeflag=false
    running=$(uname -r)
    echo -e "\n${YELLOW}↩ $(t 'Volviendo a como estaba antes (kernel %s)...' "$running")${NC}"
    # Sin DKMS mientras se arregla: suele ser lo que hizo fallar (controladores que no compilan)
    if [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    mapfile -t new < <(kernel_pkgs_present | comm -23 - <(printf '%s\n' "$KERNEL_TXN_PKGS") | grep -v -- "$running")
    if [ ${#new[@]} -gt 0 ]; then
        echo -e "   $(t 'Se quita lo que entró en este intento: %s' "${new[*]}")"
        # Lo que otro paquete necesita no se puede quitar: se resuelve en el paso siguiente
        # shellcheck disable=SC2024  # el registro es del usuario: se escribe sin sudo
        sudo env DEBIAN_FRONTEND=noninteractive dpkg --purge --force-remove-reinstreq "${new[@]}" >> "$LOG_FILE" 2>&1
    fi
    # Lo que no se pudo quitar (otro paquete lo necesita) se termina de configurar, sin DKMS
    run "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
    [ -n "$(dpkg_broken_pkgs)" ] && run "$(t 'apt no pudo reparar las dependencias')" \
        sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    mapfile -t left < <(kernel_pkgs_present | comm -23 - <(printf '%s\n' "$KERNEL_TXN_PKGS") | grep -v -- "$running")

    # GRUB: la misma configuración que antes y arrancando el kernel de antes
    if [ -n "$KERNEL_TXN_DEFAULT" ] && ! grep -qx "GRUB_DEFAULT=$KERNEL_TXN_DEFAULT" /etc/default/grub 2>/dev/null; then
        sudo sed -i "s|^GRUB_DEFAULT=.*|GRUB_DEFAULT=$KERNEL_TXN_DEFAULT|" /etc/default/grub
    fi
    run "$(t 'Falló update-grub')" sudo update-grub
    if [ ${#left[@]} -gt 0 ]; then
        # Quedó un kernel nuevo que no se pudo quitar: GRUB se fija en el que estabas usando
        grub_select "$running"
        echo -e "${YELLOW}ℹ $(t 'No se pudo quitar %s (lo necesita otro paquete): quedó instalado sin' "${left[*]}")${NC}"
        echo -e "${YELLOW}  $(t 'controladores DKMS, pero GRUB arranca tu kernel de siempre (%s)' "$running")${NC}"
    elif [ -n "$KERNEL_TXN_SAVED" ]; then
        run "$(t 'No se pudo fijar el kernel por defecto')" sudo grub-set-default "$KERNEL_TXN_SAVED"
    else
        sudo grub-editenv - unset saved_entry 2>/dev/null
    fi

    if [ -n "$(dpkg_broken_pkgs)" ] || ! kernel_file_ok "$running"; then
        log_error "$(t 'No se pudo dejar todo como antes. Quedó pendiente: %s' "$(dpkg_broken_pkgs | tr '\n' ' ')")"
        echo -e "${YELLOW}   $(t 'Tu kernel actual (%s) sigue instalado; detalle en %s' "$running" "$LOG_FILE")${NC}"
        return 1
    fi
    log_success "$(t 'Listo: arranca con el kernel que tenías (%s) y apt funciona normal' "$running")"
}
#@@ repair_broken_packages

# Al abrir el script: si una instalación anterior se cortó y dejó paquetes a medias (apt trabado),
# se reparan solos. Si es un kernel, se termina sin DKMS y GRUB sigue con el kernel en uso.
repair_broken_packages() {
    local rc
    # (Ubuntu) run-parts de transición para los kernels de kernel.org
    declare -F runparts_shim_on > /dev/null && runparts_shim_on > /dev/null
    repair_broken_packages_steps
    rc=$?
    declare -F runparts_shim_off > /dev/null && runparts_shim_off
    return $rc
}
#@@ repair_broken_packages_steps

repair_broken_packages_steps() {
    local broken=() running madeflag=false sim removes=() p
    mapfile -t broken < <(dpkg_broken_pkgs)
    if [ ${#broken[@]} -eq 0 ] && ! apt_unmet; then
        return 0
    fi
    running=$(uname -r)
    echo -e "${YELLOW}🩹 $(t 'Una instalación anterior quedó cortada y dejó apt trabado: se repara')${NC}"
    [ ${#broken[@]} -gt 0 ] && echo -e "   $(t 'A medias: %s' "${broken[*]}")"
    # Los de kernel.org a medias se quitan (no se pueden terminar sin headers)
    declare -F kernel_org_clean_broken > /dev/null && kernel_org_clean_broken
    # Kernels que dpkg marcó "necesita ser reinstalado" y no están en uso: se quitan a la fuerza
    local reinst=()
    mapfile -t reinst < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-*' 2>/dev/null \
        | awk 'substr($1, 3, 1) == "R" { print $2 }' | grep -v -- "$running")
    if [ ${#reinst[@]} -gt 0 ]; then
        echo -e "   $(t 'Kernel dañado (no se puede terminar ni reinstalar): se quita %s' "${reinst[*]}")"
        if [ ! -e /etc/dkms/no-autoinstall ]; then
            sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
        fi
        run "$(t 'No se pudo quitar el kernel dañado')" sudo env DEBIAN_FRONTEND=noninteractive \
            dpkg --purge --force-remove-reinstreq --force-depends "${reinst[@]}"
        $madeflag && sudo rm -f /etc/dkms/no-autoinstall
        madeflag=false
    fi
    # shellcheck disable=SC2024  # el registro es del usuario: se escribe sin sudo
    sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a >> "$LOG_FILE" 2>&1
    if [ -n "$(dpkg_broken_pkgs)" ] && printf '%s\n' "${broken[@]}" | grep -q '^linux-'; then
        # Un kernel que no termina por DKMS: se termina sin compilar controladores para él
        if [ ! -e /etc/dkms/no-autoinstall ]; then
            sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
        fi
        run "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        $madeflag && sudo rm -f /etc/dkms/no-autoinstall
        grub_select "$running"
    fi
    # Paquetes instalados pero incompletos (p. ej. un kernel sin sus módulos): "apt --fix-broken install"
    if [ -n "$(dpkg_broken_pkgs)" ] || apt_unmet; then
        sim=$(LC_ALL=C apt-get -s -f install 2>&1)
        mapfile -t removes < <(awk '/^Remv / {print $2}' <<< "$sim")
        if [ ${#removes[@]} -gt 0 ]; then
            echo -e "   $(t 'Para destrabar apt se quita: %s' "${removes[*]}")"
            # Si no son solo kernels que no están en uso, se pregunta
            for p in "${removes[@]}"; do
                if [[ "$p" != linux-* ]] || [[ "$p" == *"$running"* ]]; then
                    confirm "${YELLOW}$(t '¿Quitar esos paquetes para reparar apt?')${NC}" || return 1
                    break
                fi
            done
        fi
        if [ ! -e /etc/dkms/no-autoinstall ]; then
            sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
        fi
        run "$(t 'apt no pudo reparar las dependencias')" \
            sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
        $madeflag && sudo rm -f /etc/dkms/no-autoinstall
        madeflag=false
        grub_select "$running" > /dev/null
    fi
    if [ -n "$(dpkg_broken_pkgs)" ] || apt_unmet; then
        log_error "$(t 'No se pudo reparar apt (detalle en %s)' "$LOG_FILE")"
        return 1
    fi
    log_success "$(t 'Reparado: apt funciona normal y arranca tu kernel de siempre (%s)' "$running")"
    sleep 2
}
#@@ apt_unmet

# ¿apt tiene dependencias rotas? (lo que pide "apt --fix-broken install")
# Sin sudo: con Debug::NoLocking no necesita el bloqueo de apt (sin eso, como usuario siempre "falla")
apt_unmet() {
    LC_ALL=C apt-get check -o Debug::NoLocking=1 2>&1 | grep -qiE 'unmet dependencies|fix-broken'
}
#@@ kernel_file_ok

# ¿Está el archivo del kernel en /boot?
kernel_file_ok() { [ -e "/boot/vmlinuz-$1" ]; }
#@@ dpkg_broken_pkgs

# Paquetes a medio instalar o configurar en todo el sistema
dpkg_broken_pkgs() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null | awk 'substr($1, 2, 1) ~ /[UFHWt]/ { print $2 }'
}

# ------------------------------------------------------------
# Instalar un kernel resolviendo las fallas: si apt falla, se busca la causa en su salida, se resuelve
# y se sigue con la instalación (hasta 3 reintentos). Solo si no hay forma, quien llama vuelve atrás.
# ------------------------------------------------------------

KERNEL_DKMS_SKIPPED=""   # Controladores DKMS que no se pudieron compilar para el kernel nuevo
#@@ wait_for_apt_lock

# Espera a que otro programa (Discover, actualizaciones automáticas) suelte apt
wait_for_apt_lock() {
    local i=0
    while sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock &> /dev/null; do
        [ $i -eq 0 ] && echo -e "${YELLOW}⏳ $(t 'Otro programa está instalando paquetes; esperando a que termine...')${NC}"
        i=$((i + 1))
        if [ $i -ge 60 ]; then
            log_error "$(t 'apt sigue ocupado después de 5 minutos: cierra Discover y vuelve a intentar')"
            return 1
        fi
        sleep 5
    done
    return 0
}
#@@ kernel_install_retry

kernel_install_retry() {
    local desc="$1" try start out madeflag=false
    shift
    KERNEL_DKMS_SKIPPED=""
    for try in 1 2 3 4; do
        start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
        if run_visible "$desc" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" install "$@" \
            && [ -z "$(dpkg_broken_pkgs)" ] && ! apt_unmet; then
            $madeflag && sudo rm -f /etc/dkms/no-autoinstall
            return 0
        fi
        [ "$try" -eq 4 ] && break
        out=$(tail -n +"$((start + 1))" "$LOG_FILE" 2>/dev/null)
        echo -e "\n${CYAN}🔧 $(t 'Falló el intento %s: se busca la causa para resolverla y seguir...' "$try")${NC}"
        if grep -qiE 'dkms' <<< "$out" && [ -z "$KERNEL_DKMS_SKIPPED" ]; then
            KERNEL_DKMS_SKIPPED=$(grep -oE 'failed for .*' <<< "$out" | head -n1 | sed 's/^failed for //')
            KERNEL_DKMS_SKIPPED=${KERNEL_DKMS_SKIPPED:-controladores DKMS}
            echo -e "   $(t 'Causa: DKMS no pudo compilar') ${BOLD}$KERNEL_DKMS_SKIPPED${NC} $(t 'para el kernel nuevo')"
            echo -e "   ${GREEN}→ $(t 'Se termina la instalación sin compilarlos (con tu kernel actual siguen funcionando)')${NC}"
            if [ ! -e /etc/dkms/no-autoinstall ]; then
                sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
            fi
            run "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        elif grep -qiE 'Could not get lock|Unable to acquire|is locked|dpkg was interrupted' <<< "$out"; then
            echo -e "   $(t 'Causa: otro programa estaba usando apt, o una instalación quedó interrumpida')"
            echo -e "   ${GREEN}→ $(t 'Se espera a que termine y se completa lo pendiente')${NC}"
            wait_for_apt_lock || break
            run "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        elif grep -qiE 'No space left|not enough free space|enough free space' <<< "$out"; then
            echo -e "   $(t 'Causa: falta espacio en el disco (suele ser /boot)')"
            echo -e "   ${GREEN}→ $(t 'Se quitan los kernels viejos que ya no se usan y la caché de paquetes')${NC}"
            run "$(t 'Falló autoremove')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
            run "$(t 'Falló apt clean')" sudo apt-get clean
        elif grep -qiE 'Failed to fetch|Temporary failure|Could not resolve|Connection (failed|timed out)|Hash Sum mismatch|File has unexpected size' <<< "$out"; then
            echo -e "   $(t 'Causa: falló la descarga de algún paquete')"
            echo -e "   ${GREEN}→ $(t 'Se actualiza la lista de paquetes y se reintenta')${NC}"
            run "$(t 'Falló '\''apt update'\''')" sudo apt-get update
            sleep 3
        elif grep -qiE 'unmet dependencies|fix-broken|held broken|dependency problems' <<< "$out" || apt_unmet || [ -n "$(dpkg_broken_pkgs)" ]; then
            echo -e "   $(t 'Causa: dependencias sin resolver')"
            echo -e "   ${GREEN}→ $(t 'Se reparan (como apt --fix-broken install) y se sigue')${NC}"
            if [ ! -e /etc/dkms/no-autoinstall ] && grep -qiE 'dkms' <<< "$out"; then
                sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
            fi
            run "$(t 'apt no pudo reparar las dependencias')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
        else
            echo -e "   ${YELLOW}$(t 'No se reconoce la causa (detalle en %s): no se puede resolver sola' "$LOG_FILE")${NC}"
            break
        fi
    done
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    return 1
}
#@@ kernel_default_ok

# Si el kernel nuevo quedó sin algún controlador DKMS (p. ej. NVIDIA), se pregunta si arrancarlo por defecto.
# Devuelve 1 si se queda arrancando el kernel actual.
kernel_default_ok() {
    [ -n "$KERNEL_DKMS_SKIPPED" ] || return 0
    echo -e "\n${YELLOW}⚠ $(t 'El kernel nuevo quedó instalado, pero sin:') ${BOLD}$KERNEL_DKMS_SKIPPED${NC}"
    echo -e "${YELLOW}  $(t 'Con ese kernel esos controladores no funcionan (si es NVIDIA, el video queda con el controlador libre).')${NC}"
    if confirm "${BLUE}$(t '¿Arrancar igual con el kernel nuevo por defecto?')${NC}"; then
        return 0
    fi
    grub_select "$(uname -r)"
    echo -e "${GREEN}✓ $(t 'Se queda arrancando tu kernel de siempre (%s); el nuevo está en '\''Opciones avanzadas'\'' de GRUB' "$(uname -r)")${NC}"
    return 1
}
#@@ pkg_sources
# Paquete fuente de cada paquete instalado (de qué programa es): vlc, vlc-bin y vlc-plugin-* → vlc
pkg_sources() {
    dpkg-query -W -f='${source:Package}\n' "$@" 2>/dev/null | sort -u
}
#@@ app_leftovers
# Lo que apt quitaría con "autoremove" (dependencias que ya nadie usa) y es de los mismos programas
# (paquetes fuente en $1) que las apps que se acaban de quitar. Nunca kernels
app_leftovers() {
    local orphans=()
    [ -n "$1" ] || return 0
    mapfile -t orphans < <(LC_ALL=C apt-get -s autoremove 2>/dev/null | awk '/^Remv / {print $2}' | grep -v '^linux-')
    [ ${#orphans[@]} -gt 0 ] || return 0
    dpkg-query -W -f='${Package} ${source:Package}\n' "${orphans[@]}" 2>/dev/null \
        | awk 'NR == FNR { src[$1] = 1; next } ($2 in src) { print $1 }' <(printf '%s\n' "$1") - | sort -u
}
#@@ datos_flathub_fallback
# Si un programa del software opcional no está en los repositorios de tu distribución (p. ej. Telegram
# en Ubuntu 24.04, KDE neon y Linux Mint 22) o no se pudo bajar su .deb oficial, se instala desde
# Flathub: la versión oficial o verificada por sus autores
FLATHUB_FALLBACK=(
    "telegram-desktop|org.telegram.desktop"
    "qrca|org.kde.qrca"
    "filezilla|org.filezillaproject.Filezilla"
    "obs-studio|com.obsproject.Studio"
    "discord|com.discordapp.Discord"
    "code|com.visualstudio.code"
    "google-chrome-stable|com.google.Chrome"
    "spotify|com.spotify.Client"
)
#@@ flathub_fallback_id

flathub_fallback_id() {
    printf '%s\n' "${FLATHUB_FALLBACK[@]}" | awk -F'|' -v p="$1" '$1 == p { print $2; exit }'
}
#@@ install_flathub_apps

# Instala apps de Flathub (agrega Flatpak y Flathub si hace falta); se quitan en la opción 4
install_flathub_apps() {
    local id ok=true
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    for id in "$@"; do
        if flatpak_install "$(t 'No se pudo instalar %s desde Flathub' "$id")" flathub "$id"; then
            echo -e "  ${GREEN}✓ $(t 'Instalado desde Flathub: %s' "$id")${NC}"
        else
            ok=false
        fi
    done
    $ok
}
#@@ datos_apt_red
# Opciones de red y de fuentes para la actualización en curso (las pone apt_update_checked):
# APT_NET_OPTS = por IPv4 si por IPv6 no respondía; APT_SRC_OPTS = espejo temporal (sin tocar tus fuentes)
APT_NET_OPTS=()
APT_SRC_OPTS=()
APT_SRC_TMP=""
UPDATE_PARTIAL=false
#@@ apt_update_failed

# Repositorios que no respondieron en el último "apt update" (lo que quedó en el registro desde la línea $1)
apt_update_failed() {
    tail -n +"$(( $1 + 1 ))" "$LOG_FILE" 2>/dev/null \
        | grep -aE '^(W|E): (Fallo al obtener|Failed to fetch|No se pudo obtener|Some index files)' \
        | grep -aoE 'https?://[^/ ]+' | sed 's#https\?://##' | sort -u | tr '\n' ' '
}
#@@ apt_find_mirror

# Primer espejo de Ubuntu que responde (para cuando los servidores de Canonical no responden)
apt_find_mirror() {
    local code cc m
    code=$(os_release_value UBUNTU_CODENAME)
    [ -n "$code" ] || code=$(os_release_value VERSION_CODENAME)
    cc=$(echo "${LANG:-}" | sed -n 's/^[a-z][a-z]_\([A-Z][A-Z]\).*/\1/p' | tr 'A-Z' 'a-z')
    for m in ${cc:+"http://$cc.archive.ubuntu.com/ubuntu"} http://br.archive.ubuntu.com/ubuntu \
             http://ubuntu.c3sl.ufpr.br/ubuntu http://mirror.math.princeton.edu/pub/ubuntu \
             http://ftp.uni-stuttgart.de/ubuntu https://mirrors.edge.kernel.org/ubuntu; do
        curl -fsI --connect-timeout 5 -m 10 "$m/dists/$code/Release" > /dev/null 2>&1 && { echo "$m"; return 0; }
    done
    return 1
}
#@@ apt_update_checked

# "apt update" que no da por buena una lista vieja. apt termina bien aunque un repositorio no responda
# (solo deja una advertencia): aquí se detecta, se reintenta por IPv4 y, si los que fallan son los
# servidores de Ubuntu, se ofrece un espejo solo para esta actualización (con una copia de tus fuentes:
# los archivos del sistema no se cambian). Devuelve 1 si falla del todo, 2 si quedaron repositorios sin leer
apt_update_checked() {
    local start failed mirror f
    APT_NET_OPTS=() APT_SRC_OPTS=()
    UPDATE_PARTIAL=false
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update || return 1
    failed=$(apt_update_failed "$start")
    [ -z "$failed" ] && return 0

    echo -e "${YELLOW}⚠ $(t 'No respondieron: %s→ se reintenta por IPv4' "${failed}")${NC}"
    APT_NET_OPTS=(-o Acquire::ForceIPv4=true)
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get "${APT_NET_OPTS[@]}" -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
    failed=$(apt_update_failed "$start")
    if [ -z "$failed" ]; then
        echo -e "${GREEN}✓ $(t 'Por IPv4 respondieron todos')${NC}"
        return 0
    fi

    if grep -qE 'ubuntu\.com' <<< "$failed"; then
        echo -e "${CYAN}🔎 $(t 'Los servidores de Ubuntu no responden: buscando un espejo que funcione...')${NC}"
        if mirror=$(apt_find_mirror) && confirm "${GREEN}$(t '¿Usar el espejo %s solo para esta actualización? (tus fuentes no se cambian)' "$mirror")${NC}"; then
            APT_SRC_TMP=$(mktemp -d)
            mkdir -p "$APT_SRC_TMP/sources.list.d"
            [ -f /etc/apt/sources.list ] && cp /etc/apt/sources.list "$APT_SRC_TMP/sources.list"
            for f in /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
                [ -f "$f" ] && cp "$f" "$APT_SRC_TMP/sources.list.d/"
            done
            touch "$APT_SRC_TMP/sources.list"
            sed -i -E "s#https?://(archive|security|[a-z]{2}\.archive)\.ubuntu\.com/ubuntu/?#$mirror/#g" \
                "$APT_SRC_TMP/sources.list" "$APT_SRC_TMP"/sources.list.d/* 2>/dev/null
            # List-Cleanup=false: sin esto, apt borra las listas de los repositorios que no están en la copia
            # (las oficiales) y después no encuentra ningún paquete hasta la próxima actualización normal
            APT_SRC_OPTS=(-o APT::Get::List-Cleanup=false
                -o "Dir::Etc::sourcelist=$APT_SRC_TMP/sources.list" -o "Dir::Etc::sourceparts=$APT_SRC_TMP/sources.list.d")
            start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
            run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" \
                -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
            failed=$(apt_update_failed "$start")
            if [ -z "$failed" ]; then
                echo -e "${GREEN}✓ $(t 'Con el espejo respondieron todos (tus fuentes siguen siendo las oficiales)')${NC}"
                return 0
            fi
            # El espejo tampoco sirvió: se vuelve a las fuentes oficiales
            rm -f -- "${APT_SRC_TMP:?}"/sources.list "${APT_SRC_TMP:?}"/sources.list.d/*
            rmdir -- "${APT_SRC_TMP:?}/sources.list.d" "${APT_SRC_TMP:?}" 2>/dev/null
            APT_SRC_TMP="" APT_SRC_OPTS=()
        elif [ -z "${mirror:-}" ]; then
            echo -e "${YELLOW}  $(t 'No se encontró un espejo que responda')${NC}"
        fi
    fi
    UPDATE_PARTIAL=true
    log_warning "$(t 'No se pudo leer: %s— lo de esos repositorios NO se actualiza ahora (prueba más tarde)' "${failed}")"
    return 2
}
#@@ apt_update_cleanup

# Borra la copia temporal de las fuentes (si se usó un espejo)
apt_update_cleanup() {
    if [ -n "$APT_SRC_TMP" ] && [ -d "$APT_SRC_TMP" ]; then
        rm -f -- "${APT_SRC_TMP:?}"/sources.list "${APT_SRC_TMP:?}"/sources.list.d/*
        rmdir -- "${APT_SRC_TMP:?}/sources.list.d" "${APT_SRC_TMP:?}" 2>/dev/null
    fi
    APT_SRC_TMP="" APT_SRC_OPTS=() APT_NET_OPTS=()
}
