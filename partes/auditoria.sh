#@ partes/auditoria.sh — Opción 2: auditoría de seguridad con Lynis, registro de auditoría (auditd) y linaudit.
#@ Pieza para armar los scripts: no se ejecuta sola. Después de editarla corre "bash armar.sh".
#@ Cada "#@@ nombre" empieza una función o un bloque; las líneas "#@" no pasan a los scripts.
#@@ lynis_summary

# Resumen en castellano del informe de Lynis
lynis_summary() {
    local report="$1" index warnings suggestions
    index=$(sed -n 's/^hardening_index=//p' "$report")
    warnings=$(grep -c '^warning\[\]=' "$report")
    suggestions=$(grep -c '^suggestion\[\]=' "$report")
    echo -e "\n${CYAN}══════════════════ 🛡️ $(t 'RESUMEN DE LA AUDITORÍA ══════════════════')${NC}"
    if [ -n "$index" ]; then
        if [ "$index" -ge 75 ]; then
            echo -e "  $(t 'Puntaje de seguridad:') ${GREEN}${BOLD}$index/100${NC} $(t '(bueno)')"
        elif [ "$index" -ge 60 ]; then
            echo -e "  $(t 'Puntaje de seguridad:') ${YELLOW}${BOLD}$index/100${NC} $(t '(aceptable)')"
        else
            echo -e "  $(t 'Puntaje de seguridad:') ${RED}${BOLD}$index/100${NC} $(t '(mejorable)')"
        fi
    fi
    echo -e "  ${RED}⚠ $(t 'Advertencias: %s' "$warnings")${NC}   ${YELLOW}💡 $(t 'Sugerencias: %s' "$suggestions")${NC}"
    if [ "$warnings" -gt 0 ]; then
        echo -e "\n${RED}$(t 'Advertencias (lo más importante):')${NC}"
        grep '^warning\[\]=' "$report" | cut -d'|' -f1,2 | sed 's/^warning\[\]=/  • [/; s/|/] /'
    fi
    if [ "$suggestions" -gt 0 ]; then
        echo -e "\n${YELLOW}$(t 'Primeras sugerencias (en inglés, como las da Lynis):')${NC}"
        grep '^suggestion\[\]=' "$report" | grep -v '^suggestion\[\]=LYNIS|' | head -12 \
            | cut -d'|' -f1,2 | sed 's/^suggestion\[\]=/  • [/; s/|/] /' | cut -c1-96
    fi
    echo -e "\n${CYAN}ℹ $(t 'Cada código (por ejemplo SSH-7408) se explica en https://cisofy.com/lynis/controls/')${NC}"
    echo -e "${CYAN}  $(t 'Lynis solo revisa: no cambia nada del sistema.')${NC}"
}
#@@ audit_rules_active

# ------------------------------------------------------------
# auditd con reglas propias
# ------------------------------------------------------------
audit_rules_active() { [ -f "$AUDIT_RULES_FILE" ]; }
#@@ show_audit_events

show_audit_events() {
    if ! command -v aureport &> /dev/null; then
        echo -e "${YELLOW}ℹ $(t 'El registro de auditoría no está activo')${NC}"
        return 0
    fi
    echo -e "${CYAN}📝 $(t 'Cambios registrados por categoría (desde que se activó):')${NC}\n"
    sudo aureport -k --summary -i 2>/dev/null | sed 's/^/  /'
    echo -e "\n${CYAN}$(t 'Últimos cambios en usuarios, sudo y SSH:')${NC}"
    local k
    for k in identidad sudo ssh; do sudo ausearch -k "$k" -i 2>/dev/null; done \
        | awk '/^type=SYSCALL/ {
            t = $0; sub(/.*msg=audit\(/, "", t); sub(/\).*/, "", t); c = ""; a = ""; key = ""
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^comm=/) c = substr($i, 6)
                if ($i ~ /^auid=/) a = substr($i, 6)
                if ($i ~ /^key=/) key = substr($i, 5)
            }
            print "  " t "  " key "  " c " (usuario " a ")" }' | tail -10
    echo -e "\n${CYAN}ℹ $(t 'Detalle completo: sudo ausearch -k identidad -i   (categorías: identidad, sudo, ssh,')${NC}"
    echo -e "${CYAN}  $(t 'hora, red, tareas, servicios, repositorios, modulos, montajes, sesiones)')${NC}"
}
#@@ datos_linaudit_git

# ------------------------------------------------------------
# linaudit (Alexia Michelle, AGPL-3.0-or-later, https://lexiworks.dev/linaudit):
# auditoría de solo lectura, en castellano, con puntaje de 1 a 10.
# Todavía no publica binarios ni está en los repositorios, así que se compila desde su código
# oficial en una carpeta temporal (con Rust temporal si el del sistema es viejo) y se borra todo
# al terminar. Opcionalmente queda instalado en /usr/local/bin, con su opción para quitarlo.
# Si algún día está en los repositorios de la distro, se usa ese paquete.
# ------------------------------------------------------------
LINAUDIT_GIT=${ORIGEN[linaudit.git]}
LINAUDIT_SRC_URL=${ORIGEN[linaudit.tgz]}
LINAUDIT_COMMIT=""
#@@ linaudit_cleanup

# Borra la carpeta temporal de compilación (solo si es una de las creadas en /var/tmp/linaudit.*)
linaudit_cleanup() {
    case "$1" in
        /var/tmp/linaudit.?*) [ -d "$1" ] && rm -rf -- "$1" ;;
    esac
}
#@@ version_ge

# ¿La versión $1 es igual o más nueva que $2?
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }
#@@ linaudit_need_cc

# Compilador de C (Rust lo necesita para enlazar): se instala y queda registrado si falta
linaudit_need_cc() {
    command -v cc &> /dev/null && return 0
    echo -e "${YELLOW}ℹ $(t 'Para compilar hace falta un compilador de C (gcc, ~40 MB; se quita en %s → 1)' "$(menu_n deshacer)")${NC}"
    confirm "${CYAN}$(t '¿Instalar gcc?')${NC}" || return 1
    if declare -F apt_install_recorded > /dev/null; then
        apt_update
        apt_install_recorded gcc libc6-dev
    else
        pkg_install_recorded gcc
    fi
}
#@@ linaudit_get_cargo

# Deja en LINAUDIT_CARGO un cargo >= 1.85: el del sistema o uno temporal dentro de $1
linaudit_get_cargo() {
    local tmp="$1" v triple url
    if command -v cargo &> /dev/null; then
        v=$(cargo --version 2>/dev/null | awk '{print $2}')
        if version_ge "${v%%-*}" "$LINAUDIT_MIN_RUST"; then
            LINAUDIT_CARGO=(cargo)
            return 0
        fi
    fi
    triple="$(uname -m)-unknown-linux-gnu"
    url=$(origen rustup.url triple="$triple") || return 1
    echo -e "${BLUE}⬇ $(t 'Bajando Rust temporal (rustup oficial, se borra al terminar)...')${NC}"
    if ! curl -sSfL -o "$tmp/rustup-init" "$url" || ! curl -sSfL -o "$tmp/rustup-init.sha256" "$url.sha256"; then
        log_error "$(t 'No se pudo descargar Rust (static.rust-lang.org)')"
        return 1
    fi
    if [ "$(sha256sum "$tmp/rustup-init" | awk '{print $1}')" != "$(awk '{print $1}' "$tmp/rustup-init.sha256")" ]; then
        log_error "$(t 'La descarga de Rust no coincide con su suma de comprobación: no se usa')"
        return 1
    fi
    chmod +x "$tmp/rustup-init"
    export RUSTUP_HOME="$tmp/rustup" CARGO_HOME="$tmp/cargo"
    run_visible "$(t 'No se pudo preparar Rust')" "$tmp/rustup-init" -y --quiet --profile minimal \
        --default-toolchain stable --no-modify-path || return 1
    LINAUDIT_CARGO=("$tmp/cargo/bin/cargo")
}
#@@ linaudit_build

# Compila linaudit en $1; deja el programa en $1/src/target/release/linaudit
linaudit_build() {
    local tmp="$1" free_mb
    free_mb=$(df -Pm "$tmp" | awk 'NR == 2 {print $4}')
    if [ "$free_mb" -lt 3000 ]; then
        log_error "$(t 'Hacen falta ~3 GB libres en %s para compilar (hay %s MB)' "$(dirname "$tmp")" "${free_mb}")"
        return 1
    fi
    command -v curl &> /dev/null || { log_error "$(t 'Falta curl')"; return 1; }
    linaudit_need_cc || return 1
    linaudit_get_cargo "$tmp" || return 1
    echo -e "${BLUE}⬇ $(t 'Bajando el código de linaudit (github.com/alexiarstein/linaudit)...')${NC}"
    LINAUDIT_COMMIT=""
    if command -v git &> /dev/null && git clone -q --depth 1 "$LINAUDIT_GIT" "$tmp/src" >> "$LOG_FILE" 2>&1; then
        LINAUDIT_COMMIT=$(git -C "$tmp/src" rev-parse --short HEAD)
    else
        [ -d "$tmp/src/.git" ] && rm -rf -- "$tmp/src"
        mkdir -p "$tmp/src"
        if ! curl -sSfL "$LINAUDIT_SRC_URL" | tar -xz -C "$tmp/src" --strip-components=1; then
            log_error "$(t 'No se pudo descargar el código de linaudit')"
            return 1
        fi
    fi
    echo -e "${BLUE}🔨 $(t 'Compilando (varios minutos la primera vez)...')${NC}"
    export CARGO_HOME="${CARGO_HOME:-$tmp/cargo}" CARGO_TARGET_DIR="$tmp/src/target"
    (cd "$tmp/src" && run_visible "$(t 'No se pudo compilar linaudit')" "${LINAUDIT_CARGO[@]}" build --release --locked -p linaudit) \
        || return 1
    [ -x "$tmp/src/target/release/linaudit" ]
}
#@@ linaudit_run

linaudit_run() {
    local bin="$1"
    echo -e "\n${CYAN}ℹ $(t 'linaudit solo mira: no cambia nada. Pregunta qué tipo de equipo es (servidor, escritorio')${NC}"
    echo -e "${CYAN}  $(t 'o contenedor). En la pantalla final: ? muestra los atajos, y copia el arreglo, q sale.')${NC}"
    pause
    sudo "$bin" --lang es
}
#@@ security_audit_linaudit

security_audit_linaudit() {
    clear
    echo -e "${CYAN}${BOLD}🔎 $(t 'AUDITORÍA CON LINAUDIT')${NC}\n"
    echo -e "$(t 'linaudit, de') ${BOLD}$(t 'Alexia Michelle')${NC} $(t '(licencia AGPL-3.0, https://lexiworks.dev/linaudit), revisa más de')"
    echo -e "$(t '100 puntos en castellano: cuentas y sudo, SSH, permisos, contraseñas guardadas en texto, red y')"
    echo -e "$(t 'cortafuegos, actualizaciones, indicios de intrusión y apps de servidor. Da un puntaje de 1 a 10')"
    echo -e "$(t 'y explica cómo arreglar cada cosa.') ${GREEN}$(t 'Solo mira: no cambia nada.')${NC}\n"

    if command -v linaudit &> /dev/null; then
        linaudit_run "$(command -v linaudit)"
        return
    fi
    # Cuando esté en los repositorios de la distro, se usa el paquete oficial
    if declare -F available_pkgs > /dev/null && [ -n "$(available_pkgs linaudit)" ]; then
        confirm "${CYAN}$(t 'linaudit está en los repositorios oficiales. ¿Instalarlo? (se quita en %s → 1)' "$(menu_n deshacer)")${NC}" || return 0
        apt_install_recorded linaudit || return 1
        record_installed linaudit "repositorios oficiales de la distro"
        linaudit_run "$(command -v linaudit)"
        return
    fi

    echo -e "${YELLOW}ℹ $(t 'linaudit todavía no publica programas listos ni está en los repositorios: hay que compilarlo.')${NC}"
    echo -e "   • $(t 'Se baja su código oficial y se compila en una carpeta temporal (5 a 15 minutos, ~3 GB).')"
    echo -e "   • $(t 'Si tu Rust es viejo o no lo tienes, se usa uno temporal. Todo se borra al terminar.')"
    echo -e "   • $(t 'Al final puedes dejarlo instalado para la próxima vez (se quita en 2 → 6).')\n"
    confirm "${CYAN}$(t '¿Compilar y ejecutar linaudit?')${NC}" || return 0

    local tmp
    tmp=$(mktemp -d /var/tmp/linaudit.XXXXXX) || return 1
    if ! linaudit_build "$tmp"; then
        linaudit_cleanup "$tmp"
        unset RUSTUP_HOME CARGO_HOME CARGO_TARGET_DIR
        return 1
    fi
    unset RUSTUP_HOME CARGO_HOME CARGO_TARGET_DIR
    log_success "$(t 'linaudit compilado')"
    linaudit_run "$tmp/src/target/release/linaudit"

    echo ""
    if confirm "${CYAN}$(t '¿Dejar linaudit instalado para usarlo cuando quieras (sudo linaudit)? (se quita en 2 → 6)')${NC}"; then
        sudo install -m 0755 "$tmp/src/target/release/linaudit" "$LINAUDIT_BIN" \
            && sudo install -D -m 0644 "$tmp/src/doc/linaudit.1" /usr/local/share/man/man1/linaudit.1 \
            && sudo install -D -m 0644 "$tmp/src/doc/linaudit.es.1" /usr/local/share/man/es/man1/linaudit.1 \
            && { mkdir -p "$STATE_DIR"; echo "$(date '+%Y-%m-%d %H:%M')|compilado de github.com/alexiarstein/linaudit (rama main${LINAUDIT_COMMIT:+, commit $LINAUDIT_COMMIT})" > "$LINAUDIT_STATE"; } \
            && log_success "$(t 'linaudit instalado en %s' "$LINAUDIT_BIN")"
    fi
    linaudit_cleanup "$tmp"
    echo -e "${GREEN}✓ $(t 'Carpeta temporal de compilación borrada (código, Rust temporal y archivos intermedios)')${NC}"
}
#@@ remove_linaudit

remove_linaudit() {
    if [ ! -f "$LINAUDIT_STATE" ] && [ ! -x "$LINAUDIT_BIN" ]; then
        if grep -qx linaudit "$INSTALLED_LIST" 2>/dev/null; then
            echo -e "${YELLOW}ℹ $(t 'linaudit vino de los repositorios: se quita en %s → 1' "$(menu_n deshacer)")${NC}"
        else
            echo -e "${YELLOW}ℹ $(t 'El script no instaló linaudit')${NC}"
        fi
        return 0
    fi
    echo -e "$(t 'linaudit instalado: %s (%s)' "$(cut -d'|' -f1 "$LINAUDIT_STATE" 2>/dev/null)" "$(cut -d'|' -f2 "$LINAUDIT_STATE" 2>/dev/null)")"
    confirm "${RED}$(t '¿Quitar linaudit?')${NC}" || return 0
    sudo rm -f "$LINAUDIT_BIN" /usr/local/share/man/man1/linaudit.1 /usr/local/share/man/es/man1/linaudit.1
    rm -f "$LINAUDIT_STATE"
    log_success "$(t 'linaudit quitado (tu elección de idioma en ~/.config/linaudit no se toca)')"
}
#@@ security_menu

security_menu() {
    local option
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "$(box_line "🔒 $(t 'AUDITORÍA DE SEGURIDAD')")"
        echo -e "${NC}"
        echo -e "${CYAN}🔍 $(t 'Revisar:')${NC}"
        echo -e "  ${CYAN}1)${NC} $(t 'Revisar la seguridad con Lynis (puntaje y consejos; solo mira, no cambia nada)')"
        echo -e "  ${CYAN}2)${NC} $(t 'Revisar con linaudit, de Alexia Michelle (en castellano, puntaje de 1 a 10)')"
        echo -e "\n${CYAN}📝 $(t 'Registro de auditoría (auditd): quién y cuándo cambió usuarios, sudo, SSH...')${NC}"
        if audit_rules_active; then
            echo -e "     $(t 'Estado:') ${GREEN}$(t 'activo')${NC} $(t '(reglas del script en %s)' "$AUDIT_RULES_FILE")"
        else
            echo -e "     $(t 'Estado:') ${YELLOW}$(t 'no activado')${NC}"
        fi
        echo -e "  ${CYAN}3)${NC} $(t 'Activar (o actualizar las reglas)')"
        echo -e "  ${CYAN}4)${NC} $(t 'Ver qué se registró')"
        echo -e "  ${CYAN}5)${NC} $(t 'Quitar (reglas y, si lo instaló el script, auditd)')"
        echo -e "\n${CYAN}🧹 $(t 'Herramientas:')${NC}"
        echo -e "  ${CYAN}6)${NC} $(t 'Quitar linaudit (si lo dejaste instalado)')"
        echo -e "\n  ${CYAN}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-6):') " option
        case $option in
            1) submenu_run security_audit_lynis ;;
            2) submenu_run security_audit_linaudit ;;
            3) submenu_run enable_audit ;;
            4) submenu_run show_audit_events ;;
            5) submenu_run disable_audit ;;
            6) submenu_run remove_linaudit ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
