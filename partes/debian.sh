#@ partes/debian.sh — lo propio del script de Debian y el orden de todo el script.
#@ Las líneas "#@parte pieza: nombres" se reemplazan por esas funciones de partes/<pieza>.sh al correr "bash armar.sh".
#@ Las líneas "#@" no pasan al script final.
#!/bin/bash
# Si lo lanzaron con "sh script.sh" (dash, o bash en modo sh), se vuelve a abrir con bash: el script usa cosas de bash.
[ -n "${BASH_VERSION:-}" ] && ! shopt -qo posix 2>/dev/null || exec bash "$0" "$@"

# ============================================================
# Script: Linux Ultimate Tools — edición Debian (debian-ultimate-tools.sh) — VERSIÓN BETA
# Descripción: Limpia, optimiza y repara Debian (y derivadas como MX Linux o LMDE)
#              desde un solo menú. Hermano de ubuntu-ultimate-tools.sh.
# Versión: la de UT_VERSION, más abajo (también: debian-ultimate-tools.sh --version) — beta
# Autor: Oldtheone — Old The One Deluxe (@george0884), Argentina 🇦🇷 🧉
# Repositorio: https://github.com/george0884/linux-ultimate-tools
# Web: https://george0884.github.io/linux-ultimate-tools
# Copyright © 2026 Oldtheone
# Licencia: GNU AGPL v3 o posterior (ver archivo LICENSE)
# Créditos del software que instala o usa: ver CREDITOS.md
# SPDX-License-Identifier: AGPL-3.0-or-later
# ============================================================

# ============================================================
# CONFIGURACIÓN INICIAL
# ============================================================

# Opciones del menú principal, en orden (el número de cada una es su posición: ver menu_n)
MAIN_MENU_KEYS=(
    actualizar auditoria info eliminar_apps accesos software
    alacritty tema deshacer revertir configurar gpu
    kernel ram red perifericos energia arranque
    descargar apagar
)
# El registro va en la carpeta del programa (donde está el script), en registros/.
# Si ahí no se puede escribir (p. ej. el script está en /usr/local/bin), va con el estado del script.
LOG_DIR="$(dirname "$(readlink -f "$0")")/registros"
LOG_FILE="$LOG_DIR/debian-ultimate-tools.log"
SCRIPT_PATH=$(readlink -f "${BASH_SOURCE[0]}")

# Estado guardado entre ejecuciones (lo usa "Revertir")
STATE_DIR="$HOME/.local/share/debian-ultimate-tools"
REMOVED_LIST="$STATE_DIR/paquetes-eliminados.txt"
INSTALLED_LIST="$STATE_DIR/paquetes-instalados.txt"
# De dónde salió y cuándo se instaló cada programa externo: paquete|fecha|origen
INSTALL_ORIGIN="$STATE_DIR/origen-instalados.txt"
SHORTCUTS_BACKUP="$STATE_DIR/accesos-directos"

# Colores base (uniformes por menú)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'

# Variables de estado
SELECTED_APPS=()
SELECTED_OPTIONAL=()
#@parte comun: datos_version idioma tema
#@parte idiomas: datos_idiomas
#@parte origenes: datos_origenes
#@parte comun: origen
#@parte comun: log log_info log_success ut_signature ut_in_argentina ut_special_day ut_goodbye open_repo criollo_on criollo_prefix criollo_tip mate_easter_egg log_error log_warning log_title box_title

print_header() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "║              LINUX ULTIMATE TOOLS  ·  DEBIAN (BETA)              ║" "$(box_line "$(t 'Transformación y Optimización Extrema')")"
    echo -e "${NC}"
    local version
    version=$(os_release_value VERSION_ID)
    echo -e "${GREEN}🐧 $(t 'Detectado:') ${FLAVOR_NAME}${version:+ $version} · ${DESKTOP_NAME}${NC}"
    echo -e "${YELLOW}📁 $(t 'Log activo:') $LOG_FILE${NC}"
    ut_version_line
    local special
    special=$(ut_special_day)
    [ -n "$special" ] && echo -e "${BOLD}${special}${NC}"
    echo ""
}

# Modo automático (perfiles): sin pausas ni preguntas; las confirmaciones responden "no"
AUTO_MODE=false
ASSUME_YES=false
ACTIVE_PROFILE=""
#@parte comun: clear pause confirm submenu_run menu_pause run size_human freed_report show_command_errors progress_wanted progress_draw run_with_progress set_terminal_title run_visible flatpak_install system_update_menu release_upgrade_header release_upgrade_warnings menu_n boot_menu_key

# Las salidas que el script interpreta se piden en inglés: con el sistema en español,
# apt-cache escribe "Candidato:" o "Depende:" en lugar de "Candidate:" o "Depends:",
# y free escribe "Mem.:" en lugar de "Mem:".
apt-cache() { LC_ALL=C command apt-cache "$@"; }
#@parte apt: free

# Sin preguntas: ante un archivo de configuración modificado se conserva el del usuario
APT_OPTS=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
APT_LISTS_FRESH=false
#@parte apt: apt_update apt_autoremove_freed apt_autoclean_freed apt_install apt_purge apt_install_recorded repo_key_install datos_keys_renew keys_renew_setup keys_renew_register keys_renew_now forget_installed record_installed install_origin installed_pkgs purge_and_record flavor_meta_pkgs pkg_sources app_leftovers datos_apt_red apt_update_failed apt_find_mirror apt_update_checked apt_update_cleanup

SYSCTL_FILE="/etc/sysctl.d/99-debian-ultimate-tools.conf"
BBR_MODULES_FILE="/etc/modules-load.d/debian-ultimate-tools-bbr.conf"
#@parte comun: set_sysctl datos_whiptail_colors checklist_tool t_item checklist_select

# ============================================================
# SABOR DE UBUNTU Y ESCRITORIO
# ============================================================

FLAVOR=""          # kde, gnome, xfce, cinnamon, mate, lxqt, lxde, server
FLAVOR_NAME=""     # Nombre para mostrar (Debian, MX Linux...)
FLAVOR_META=""     # Meta-paquete del escritorio (task-kde-desktop...)
DESKTOP=""         # kde, gnome, xfce, lxqt, mate, budgie, cinnamon, unity, ukui, none
DESKTOP_NAME=""    # Nombre del escritorio para mostrar

# escritorio|nombre|meta-paquete|escritorio|nombre del escritorio|paquete que lo identifica si ya no está el meta-paquete
# Son las tareas que ofrece el instalador de Debian ("Selección de programas")
FLAVORS=(
    "kde|Debian|task-kde-desktop|kde|KDE Plasma|plasma-workspace"
    "gnome|Debian|task-gnome-desktop|gnome|GNOME|gnome-shell"
    "xfce|Debian|task-xfce-desktop|xfce|Xfce|xfce4-session"
    "cinnamon|Debian|task-cinnamon-desktop|cinnamon|Cinnamon|cinnamon"
    "mate|Debian|task-mate-desktop|mate|MATE|mate-session-manager"
    "lxqt|Debian|task-lxqt-desktop|lxqt|LXQt|lxqt-session"
    "lxde|Debian|task-lxde-desktop|lxde|LXDE|lxsession"
)

# Detecta el escritorio por su meta-paquete (task-*) o, si se quitó (opción 12), por el escritorio instalado
detect_flavor() {
    local entry meta marker found=""
    for entry in "${FLAVORS[@]}"; do
        IFS='|' read -r _ _ meta _ _ marker <<< "$entry"
        if installed_pkgs "$meta" | grep -qx -- "$meta"; then found=$entry; break; fi
    done
    # Si se quitó con la opción 12, queda anotado en la lista de eliminados
    if [ -z "$found" ] && [ -s "$REMOVED_LIST" ]; then
        for entry in "${FLAVORS[@]}"; do
            IFS='|' read -r _ _ meta _ _ _ <<< "$entry"
            if grep -qx -- "$meta" "$REMOVED_LIST"; then found=$entry; break; fi
        done
    fi
    if [ -z "$found" ]; then
        for entry in "${FLAVORS[@]}"; do
            IFS='|' read -r _ _ _ _ _ marker <<< "$entry"
            if installed_pkgs "$marker" | grep -qx -- "$marker"; then found=$entry; break; fi
        done
    fi
    if [ -n "$found" ]; then
        IFS='|' read -r FLAVOR FLAVOR_NAME FLAVOR_META DESKTOP DESKTOP_NAME _ <<< "$found"
    else
        FLAVOR=server FLAVOR_NAME="Debian" FLAVOR_META="" DESKTOP=none DESKTOP_NAME="$(t 'sin escritorio')"
    fi
    # En las derivadas (MX Linux, LMDE...) se muestra su nombre
    [ "$(os_release_value ID)" = debian ] || FLAVOR_NAME=$(os_release_value NAME)
}
#@parte comun: has_desktop desktop_only

# ------------------------------------------------------------
# Apps que se pueden eliminar. Salen de los meta-paquetes de cada sabor,
# SIN las piezas del escritorio (gestor de archivos, configuración, panel,
# sesión, ventanas, red, sonido, energía, notificaciones, portales...).
# Solo se muestran las que están instaladas.
# ------------------------------------------------------------

# Comunes a varios sabores
#@textos 2
APPS_COMMON=(
    "libreoffice-core|📄 LibreOffice completo (quita todas sus apps)"
    "libreoffice-writer|📝 LibreOffice Writer (textos)"
    "libreoffice-calc|📊 LibreOffice Calc (hojas de cálculo)"
    "libreoffice-impress|📽️ LibreOffice Impress (presentaciones)"
    "libreoffice-draw|✏️ LibreOffice Draw (dibujo)"
    "libreoffice-math|➗ LibreOffice Math (fórmulas)"
    "thunderbird|📧 Thunderbird (correo)"
    "evolution|📧 Evolution (correo y calendario)"
    "geary|📧 Geary (correo)"
    "transmission-gtk|📥 Transmission (torrent)"
    "transmission-qt|📥 Transmission (torrent)"
    "ktorrent|📥 KTorrent (torrent)"
    "rhythmbox|🎵 Rhythmbox (música)"
    "lollypop|🎵 Lollypop (música)"
    "gnome-music|🎵 Música de GNOME"
    "elisa|🎵 Elisa (música)"
    "juk|🎵 JuK (música)"
    "cantata|🎵 Cantata (música MPD)"
    "goodvibes|📻 Goodvibes (radio por internet)"
    "gpodder|🎙️ gPodder (podcasts)"
    "totem|🎬 Vídeos de GNOME (Totem)"
    "showtime|🎬 Showtime (vídeos)"
    "celluloid|🎬 Celluloid (vídeos)"
    "parole|🎬 Parole (vídeos)"
    "vlc|🎬 VLC (multimedia)"
    "haruna|🎬 Haruna (vídeos)"
    "dragonplayer|🎬 Dragon Player (vídeos)"
    "mpv|🎬 mpv (multimedia ligero)"
    "shotwell|🖼️ Shotwell (fotos)"
    "gthumb|🖼️ gThumb (imágenes)"
    "gimp|🎨 GIMP (editor de imágenes)"
    "drawing|🎨 Drawing (dibujo simple)"
    "kolourpaint|🎨 KolourPaint (dibujo simple)"
    "cheese|📷 Cheese (cámara web)"
    "gnome-snapshot|📷 Cámara de GNOME"
    "guvcview|📷 guvcview (cámara web)"
    "webcamoid|📷 Webcamoid (cámara web)"
    "kamoso|📷 Kamoso (cámara web)"
    "remmina|🖥️ Remmina (escritorio remoto)"
    "krdc|🖥️ KRDC (escritorio remoto)"
    "vino|🖥️ Vino (compartir el escritorio por VNC)"
    "simple-scan|🖨️ Escáner de documentos"
    "skanlite|🖨️ Skanlite (escáner)"
    "skanpage|🖨️ Skanpage (escáner multipágina)"
    "deja-dup|💾 Déjà Dup (copias de seguridad)"
    "baobab|💾 Analizador de uso del disco"
    "gnome-disk-utility|💾 Discos (formatear y crear imágenes)"
    "partitionmanager|💾 Gestor de particiones de KDE"
    "gdebi|📦 GDebi (instalar paquetes .deb)"
    "synaptic|📦 Synaptic (gestor de paquetes)"
    "usb-creator-gtk|💿 Crear un USB de arranque"
    "usb-creator-kde|💿 Crear un USB de arranque"
    "k3b|💿 K3b (grabar CD/DVD)"
    "xfburn|💿 Xfburn (grabar CD/DVD)"
    "hexchat|💬 HexChat (IRC)"
    "quassel|💬 Quassel (IRC)"
    "konversation|💬 Konversation (IRC)"
    "neochat|💬 NeoChat (chat Matrix)"
    "onboard|⌨️ Onboard (teclado en pantalla)"
    "magnus|🔍 Magnus (lupa de pantalla)"
    "kmag|🔍 KMag (lupa de pantalla)"
    "gucharmap|🔣 Mapa de caracteres"
    "gnome-characters|🔣 Caracteres de GNOME"
    "kcharselect|🔣 Mapa de caracteres de KDE"
    "gnome-font-viewer|🔤 Visor de tipografías"
    "font-manager|🔤 Gestor de tipografías"
    "gnome-calendar|📆 Calendario de GNOME"
    "gnome-clocks|⏰ Relojes de GNOME"
    "gnome-weather|🌤️ Tiempo de GNOME"
    "gnome-maps|🗺️ Mapas de GNOME"
    "gnome-contacts|📇 Contactos de GNOME"
    "gnome-dictionary|📖 Diccionario de GNOME"
    "endeavour|✅ Endeavour (tareas)"
    "gnome-logs|📋 Registros del sistema (GNOME)"
    "ksystemlog|📋 Registros del sistema (KDE)"
    "yelp|❓ Ayuda de GNOME"
    "khelpcenter|❓ Centro de ayuda de KDE"
    "apport-gtk|🐞 Reporte de errores de Ubuntu"
    "apport-kde|🐞 Reporte de errores de Ubuntu"
    "seahorse|🔐 Contraseñas y claves (Seahorse)"
    "htop|📊 htop (monitor en la terminal)"
    "stacer|📊 Stacer (optimizador y monitor)"
    "git-cola|🧰 git-cola (interfaz gráfica de Git)"
    "xterm|💻 XTerm (terminal básica adicional)"
    "tilda|💻 Tilda (terminal desplegable)"
    "catfish|🔎 Catfish (buscador de archivos)"
    "kfind|🔎 KFind (buscador de archivos)"
    "gigolo|🌐 Gigolo (carpetas remotas)"
    "mugshot|👤 Mugshot (datos del usuario)"
    "xfce4-dict|📖 Diccionario de Xfce"
    "convertall|📐 ConvertAll (conversor de unidades)"
    "aisleriot|🃏 Solitarios (AisleRiot)"
    "gnome-mines|💣 Buscaminas de GNOME"
    "gnome-sudoku|🔢 Sudoku de GNOME"
    "gnome-mahjongg|🀄 Mahjongg de GNOME"
    "gnome-2048|🎲 2048 de GNOME"
    "gnome-chess|♟️ Ajedrez de GNOME"
    "sgt-launcher|🧩 Rompecabezas de Simon Tatham"
    "2048-qt|🎲 2048"
    "kmahjongg|🀄 Mahjongg de KDE"
    "kmines|💣 Buscaminas de KDE"
    "kpat|🃏 Solitarios de KDE"
    "ksudoku|🔢 Sudoku de KDE"
)

# Por escritorio
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_KDE=(
    "akregator|📰 Akregator (lector RSS)"
    "kaddressbook|📇 KAddressBook (contactos)"
    "kalarm|⏰ KAlarm (alarmas y recordatorios)"
    "kate|📝 Kate (editor de texto avanzado)"
    "kwrite|📝 KWrite (editor de texto)"
    "kmail|📧 KMail (correo)"
    "knotes|📋 KNotes (notas adhesivas)"
    "kontact|📅 Kontact (suite de correo, agenda y contactos)"
    "korganizer|📆 KOrganizer (calendario)"
    "kmouth|🗣️ KMouth (sintetizador de voz)"
    "kdf|💾 KDiskFree (uso de disco)"
    "kgpg|🔐 KGpg (claves GPG)"
    "kdeconnect|📱 KDE Connect (sincronizar con el móvil)"
    "kdenlive|🎬 Kdenlive (editor de vídeo)"
    "kompare|📊 Kompare (comparar archivos)"
    "kremotecontrol|🎮 Control remoto"
    "kruler|📏 KRuler (regla en pantalla)"
    "kteatime|🍵 KTeaTime (temporizador para el té)"
    "ktimer|⏱️ KTimer (temporizador)"
    "kwalletmanager|👛 Gestor de la cartera de contraseñas (la cartera sigue funcionando)"
    "kcalc|🧮 KCalc (calculadora)"
    "ark|🗜️ Ark (archivos comprimidos)"
    "okular|📖 Okular (visor de PDF)"
    "gwenview|🖼️ Gwenview (visor de imágenes)"
    "kde-spectacle|📸 Spectacle (capturas de pantalla)"
    "spectacle|📸 Spectacle (capturas de pantalla)"
    "plasma-systemmonitor|📊 Monitor del sistema"
    "kinfocenter|ℹ️ Centro de información"
    "qapt-deb-installer|📦 Instalador de paquetes .deb"
    "plasma-discover|🛒 Discover (tienda de aplicaciones)"
    "plasma-welcome|👋 Bienvenida de Plasma"
    "kubuntu-docs|📚 Documentación de Kubuntu"
    "kubuntu-web-shortcuts|🌐 Accesos web de Kubuntu"
    "kio-extras|⚠️ Protocolos KIO extra (miniaturas, móvil y red en Dolphin)"
    "kscreen|⚠️ Configuración de pantallas (sin ella no podrás cambiar la resolución)"
    "konsole|⚠️ Konsole (terminal: quítala solo si usas otra, como Alacritty)"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_GNOME=(
    "eog|🖼️ Visor de imágenes (Eye of GNOME)"
    "loupe|🖼️ Visor de imágenes (Loupe)"
    "evince|📖 Visor de documentos PDF"
    "papers|📖 Visor de documentos (Papers)"
    "gnome-text-editor|📝 Editor de texto"
    "gnome-calculator|🧮 Calculadora"
    "gnome-system-monitor|📊 Monitor del sistema"
    "file-roller|🗜️ Archivos comprimidos"
    "gnome-power-manager|🔋 Estadísticas de energía"
    "gnome-bluetooth-sendto|📶 Enviar archivos por Bluetooth"
    "gnome-shell-extension-manager|🧩 Gestor de extensiones"
    "gnome-browser-connector|🧩 Extensiones de GNOME desde el navegador"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_XFCE=(
    "mousepad|📝 Mousepad (editor de texto)"
    "ristretto|🖼️ Ristretto (visor de imágenes)"
    "atril|📖 Atril (visor de PDF)"
    "engrampa|🗜️ Engrampa (archivos comprimidos)"
    "mate-calc|🧮 Calculadora"
    "xfce4-screenshooter|📸 Capturas de pantalla"
    "xfce4-taskmanager|📊 Administrador de tareas"
    "menulibre|🗂️ Editor del menú"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_LXQT=(
    "featherpad|📝 FeatherPad (editor de texto)"
    "kcalc|🧮 KCalc (calculadora)"
    "okular|📖 Okular (visor de PDF)"
    "noblenote|📋 NobleNote (notas)"
    "qps|📊 Qps (monitor de procesos)"
    "qtpass|🔐 QtPass (contraseñas)"
    "screengrab|📸 ScreenGrab (capturas de pantalla)"
    "qlipper|📋 Qlipper (historial del portapapeles)"
    "redshift-qt|🌙 Redshift (luz nocturna)"
    "lxqt-archiver|🗜️ Archivos comprimidos"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_MATE=(
    "atril|📖 Atril (visor de PDF)"
    "eom|🖼️ Eye of MATE (visor de imágenes)"
    "pluma|📝 Pluma (editor de texto)"
    "mate-calc|🧮 Calculadora"
    "engrampa|🗜️ Engrampa (archivos comprimidos)"
    "mate-system-monitor|📊 Monitor del sistema"
    "mate-utils|🧰 Utilidades de MATE (capturas, diccionario, búsqueda)"
    "mate-user-guide|❓ Guía de MATE"
    "ubuntu-mate-guide|❓ Guía de Ubuntu MATE"
    "gufw|🛡️ Gufw (cortafuegos gráfico)"
    "redshift-gtk|🌙 Redshift (luz nocturna)"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_BUDGIE=(
    "gedit|📝 Gedit (editor de texto)"
    "atril|📖 Atril (visor de PDF)"
    "mate-calc|🧮 Calculadora"
    "mate-system-monitor|📊 Monitor del sistema"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_CINNAMON=(
    "gedit|📝 Gedit (editor de texto)"
    "evince|📖 Visor de documentos PDF"
    "file-roller|🗜️ Archivos comprimidos"
    "gnome-calculator|🧮 Calculadora"
    "gnome-system-monitor|📊 Monitor del sistema"
    "gnome-screenshot|📸 Capturas de pantalla"
    "gnome-software|🛒 Centro de software"
    "gnome-power-manager|🔋 Estadísticas de energía"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
#@textos 2
APPS_UNITY=(
    "pluma|📝 Pluma (editor de texto)"
    "eom|🖼️ Eye of MATE (visor de imágenes)"
    "atril|📖 Atril (visor de PDF)"
    "file-roller|🗜️ Archivos comprimidos"
    "mate-calc|🧮 Calculadora"
    "mate-system-monitor|📊 Monitor del sistema"
    "gnome-screenshot|📸 Capturas de pantalla"
    "activity-log-manager|🕵️ Registro de actividad (privacidad)"
)

# Apps del sabor actual + comunes, sin repetir paquetes
flavor_app_list() {
    local -n desk_list
    case $DESKTOP in
        kde) desk_list=APPS_KDE ;;
        gnome) desk_list=APPS_GNOME ;;
        xfce) desk_list=APPS_XFCE ;;
        lxqt|lxde) desk_list=APPS_LXQT ;;
        mate) desk_list=APPS_MATE ;;
        budgie) desk_list=APPS_BUDGIE ;;
        cinnamon) desk_list=APPS_CINNAMON ;;
        unity) desk_list=APPS_UNITY ;;
        *) printf '%s\n' "${APPS_COMMON[@]}"; return 0 ;;
    esac
    printf '%s\n' "${desk_list[@]}" "${APPS_COMMON[@]}" | awk -F'|' '!seen[$1]++'
}


# Qué es cada paquete (así "python3-uno" o "libreoffice-core-nogui" no asustan)
pkg_summary() { dpkg-query -W -f='${binary:Summary}' "$1" 2>/dev/null; }
#@parte comun: print_pkgs_described

# Piezas sin las que el escritorio o el sistema dejan de funcionar: si quitar una app
# las arrastraría por dependencias, esa app no se quita
CORE_PKGS=(plasma-desktop plasma-workspace kwin-x11 kwin-wayland systemsettings dolphin sddm
    gnome-shell gnome-session mutter nautilus gnome-control-center gdm3
    xfce4-session xfce4-panel xfwm4 xfdesktop4 thunar lightdm
    lxqt-session lxqt-panel openbox pcmanfm-qt
    mate-session-manager mate-panel marco caja
    budgie-desktop nemo cinnamon cinnamon-session unity unity-session ukui-session-manager
    network-manager pipewire wireplumber pulseaudio xorg xserver-xorg-core xwayland
    sudo systemd policykit-1 polkitd grub-common linux-image-amd64 network-manager-gnome
    python3 python3-minimal perl perl-base bash coreutils apt dpkg libc6)
#@parte comun: desktop_file_owners

# Nunca se ofrecen: piezas del escritorio, la terminal (la que estás usando) ni paneles de configuración
DETECT_SKIP_PKGS=(konsole gnome-terminal gnome-console kgx xfce4-terminal qterminal mate-terminal lxterminal
    terminator tilix xterm kitty sudo policykit-1 polkitd)
#@parte comun: detected_app_entries flatpak_app_entries remove_flatpak_apps system_app_pkgs

select_apps_to_remove() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "$(box_line "🚮 $(t 'ELIMINAR APLICACIONES')")"
    echo -e "${NC}"

    echo -e "${CYAN}🖥️ $(t 'Apps de %s (%s) y comunes a todas las distribuciones' "${FLAVOR_NAME}" "${DESKTOP_NAME}")${NC}\n"
    local apps=()
    mapfile -t apps < <(flavor_app_list)

    # Solo se ofrecen las que están instaladas
    local installed=() entries=() app
    mapfile -t installed < <(installed_pkgs "${apps[@]%%|*}")
    for app in "${apps[@]}"; do
        printf '%s\n' "${installed[@]}" | grep -qx -- "${app%%|*}" && entries+=("$app")
    done
    local known=${#entries[@]} detected=() flatpaks=()
    echo -e "${CYAN}🔎 $(t 'Buscando el resto de las apps instaladas (las del menú y las de Flatpak)...')${NC}"
    local unowned=()
    mapfile -t detected < <(detected_app_entries "${entries[@]%%|*}" | sort -t'|' -k2,2f)
    mapfile -t unowned < <(printf '%s\n' "${detected[@]}" | sed -n 's/^-|//p')
    mapfile -t detected < <(printf '%s\n' "${detected[@]}" | grep -v '^-|' | grep -v '^$')
    if [ ${#unowned[@]} -gt 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'Estas apps del menú no vienen de ningún paquete (se instalaron a mano), así que no se')${NC}"
        echo -e "${YELLOW}  $(t 'pueden quitar desde aquí: %s' "$(printf '%s, ' "${unowned[@]}" | sed 's/, $//')")${NC}"
        sleep 3
    fi
    mapfile -t flatpaks < <(flatpak_app_entries | sort -t'|' -k2,2f)
    entries+=("${detected[@]}" "${flatpaks[@]}")
    # Herramientas del sistema o de la distro: se marcan (se pueden quitar, pero con aviso)
    local sys_pkgs=() n
    mapfile -t sys_pkgs < <(system_app_pkgs)
    for n in "${!entries[@]}"; do
        printf '%s\n' "${sys_pkgs[@]}" | grep -qx -- "${entries[$n]%%|*}" \
            && entries[n]="${entries[$n]%%|*}|SYS::${entries[$n]#*|}"
    done
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No se encontraron aplicaciones para quitar')${NC}"
        pause
        return 0
    fi

    SELECTED_APPS=()
    if checklist_select "$(t 'Eliminar aplicaciones')" "$(t 'Marca las que quieres ELIMINAR: %s conocidas, %s detectadas en el menú (🔎), %s de Flatpak (📦)' "$known" "${#detected[@]}" "${#flatpaks[@]}")" "${entries[@]}"; then
        SELECTED_APPS=("${CHOSEN[@]}")
    fi
    clear

    if [ ${#SELECTED_APPS[@]} -gt 0 ]; then
        echo ""
        echo -e "${CYAN}📋 $(t 'Se eliminarán las siguientes aplicaciones:')${NC}"
        for app in "${SELECTED_APPS[@]}"; do
            echo -e "  ${CYAN}•${NC} $app"
        done
        echo ""

        local sys_chosen=()
        mapfile -t sys_chosen < <(printf '%s\n' "${SELECTED_APPS[@]}" | grep -xF -f <(printf '%s\n' "${sys_pkgs[@]}" | grep .))
        if [ ${#sys_chosen[@]} -gt 0 ]; then
            echo -e "${RED}⚠ $(t 'Marcaste %s herramienta(s) del sistema o de tu distribución: %s' "${#sys_chosen[@]}" "${sys_chosen[*]}")${NC}"
            echo -e "${RED}  $(t 'Quítalas solo si sabes que no las usas (por ejemplo, la configuración de tu tarjeta gráfica).')${NC}\n"
        fi
        if confirm "${CYAN}⚠️ $(t '¿Confirmar eliminación de estas %s aplicaciones?' "${#SELECTED_APPS[@]}")${NC}"; then
            # Las de Flatpak se quitan con flatpak; el resto, con el gestor de paquetes
            local pkgs=() fps=()
            for app in "${SELECTED_APPS[@]}"; do
                if [[ "$app" == flatpak:* ]]; then fps+=("${app#flatpak:}"); else pkgs+=("$app"); fi
            done
            [ ${#pkgs[@]} -gt 0 ] && remove_apps_with_progress "${pkgs[@]}"
            [ ${#fps[@]} -gt 0 ] && remove_flatpak_apps "${fps[@]}"
            echo -e "${GREEN}✓ $(t 'Eliminación completada')${NC}"
        else
            echo -e "${YELLOW}ℹ $(t 'Eliminación cancelada')${NC}"
            SELECTED_APPS=()
        fi
    else
        echo -e "${YELLOW}ℹ $(t 'No seleccionaste ninguna aplicación')${NC}"
    fi

    pause
}
#@parte apt: remove_flavor_meta disable_mandb enable_mandb

# ------------------------------------------------------------
# Repositorios de Debian: contrib, non-free, non-free-firmware y backports.
# Funciona con el formato clásico (sources.list) y con el nuevo (*.sources, Debian 12+).
# Antes de tocar nada se guarda una copia; si apt update falla, se vuelve atrás.
# ------------------------------------------------------------

DEBIAN_SOURCES_BACKUP="/etc/debian-ultimate-tools/fuentes-apt-anteriores"
BACKPORTS_SOURCES="/etc/apt/sources.list.d/debian-ultimate-tools-backports.sources"

debian_codename() { os_release_value VERSION_CODENAME; }

# Testing y sid no tienen número de versión ni backports
debian_is_stable() { [ -n "$(os_release_value VERSION_ID)" ]; }

# Componentes que se pueden agregar según la versión (non-free-firmware existe desde Debian 12)
debian_extra_components() {
    case $(debian_codename) in
        buster|bullseye) echo "contrib non-free" ;;
        *) echo "contrib non-free non-free-firmware" ;;
    esac
}

# Archivos de fuentes de apt que apuntan a los repositorios oficiales de Debian
debian_source_files() {
    local f
    for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
        [ -f "$f" ] && grep -Eq 'debian\.org/debian|debian\.org/debian-security|deb\.debian\.org' "$f" && echo "$f"
    done
}

# ¿Están activos los componentes dados en todas las fuentes oficiales?
debian_components_enabled() {
    local f missing=0 comp
    for f in $(debian_source_files); do
        for comp in "$@"; do
            if [[ "$f" == *.sources ]]; then
                awk -v c="$comp" '
                    /^URIs:/ { off = ($0 !~ /debian\.org/) }
                    /^Components:/ && !off { n++; if ((" " $0 " ") ~ (" " c " ")) ok++ }
                    END { exit !(n > 0 && ok == n) }' "$f" || missing=1
            else
                # Palabra exacta: "non-free" no cuenta como presente por estar "non-free-firmware"
                awk -v c="$comp" '/^deb(-src)? / && /debian\.org/ { n++; if ((" " $0 " ") ~ (" " c " ")) ok++ }
                    END { exit !(n > 0 && ok == n) }' "$f" || missing=1
            fi
        done
    done
    return $missing
}

backup_debian_sources() {
    sudo install -d -m 755 "$UUT_ETC"
    sudo rm -rf "$DEBIAN_SOURCES_BACKUP"
    sudo mkdir -p "$DEBIAN_SOURCES_BACKUP/sources.list.d"
    [ -f /etc/apt/sources.list ] && sudo cp -p /etc/apt/sources.list "$DEBIAN_SOURCES_BACKUP/"
    sudo cp -p /etc/apt/sources.list.d/* "$DEBIAN_SOURCES_BACKUP/sources.list.d/" 2>/dev/null
    return 0
}

restore_debian_sources() {
    [ -d "$DEBIAN_SOURCES_BACKUP" ] || return 1
    [ -f "$DEBIAN_SOURCES_BACKUP/sources.list" ] && sudo cp -p "$DEBIAN_SOURCES_BACKUP/sources.list" /etc/apt/sources.list
    sudo cp -p "$DEBIAN_SOURCES_BACKUP/sources.list.d/"* /etc/apt/sources.list.d/ 2>/dev/null
    return 0
}

# Agrega contrib, non-free y non-free-firmware a las fuentes oficiales
enable_debian_components() {
    local comps files f
    read -r -a comps <<< "$(debian_extra_components)"
    if debian_components_enabled "${comps[@]}"; then
        echo -e "  ${GREEN}✓ $(t 'Ya están activos: %s' "${comps[*]}")${NC}"
        return 0
    fi
    mapfile -t files < <(debian_source_files)
    if [ ${#files[@]} -eq 0 ]; then
        log_error "$(t 'No se encontraron los repositorios oficiales de Debian en /etc/apt')"
        echo -e "${YELLOW}  $(t 'Agrégalos a mano: Programas y actualizaciones, o /etc/apt/sources.list')${NC}"
        return 1
    fi
    backup_debian_sources
    for f in "${files[@]}"; do
        if [[ "$f" == *.sources ]]; then
            # Formato nuevo: se completa la línea Components: de los bloques de Debian
            sudo awk -v add="${comps[*]}" '
                /^URIs:/ { off = ($0 !~ /debian\.org/) }
                /^Components:/ && !off {
                    n = split(add, a, " ")
                    for (i = 1; i <= n; i++) if ((" " $0 " ") !~ (" " a[i] " ")) $0 = $0 " " a[i]
                }
                { print }' "$f" | sudo tee "$f.nuevo" > /dev/null && sudo mv "$f.nuevo" "$f"
        else
            # Formato clásico: una línea por repositorio, los componentes al final
            sudo awk -v add="${comps[*]}" '
                /^deb(-src)? / && /debian\.org/ {
                    n = split(add, a, " ")
                    for (i = 1; i <= n; i++) if ((" " $0 " ") !~ (" " a[i] " ")) $0 = $0 " " a[i]
                }
                { print }' "$f" | sudo tee "$f.nuevo" > /dev/null && sudo mv "$f.nuevo" "$f"
        fi
    done
    if apt_update force; then
        log_success "$(t 'Repositorios activados: %s (drivers de NVIDIA, firmware de Wi-Fi, Steam...)' "${comps[*]}")"
    else
        log_error "$(t 'apt update falló con los cambios: se vuelve a las fuentes anteriores')"
        restore_debian_sources
        apt_update force
        return 1
    fi
}

# Líneas "deb cdrom:" que quedan tras instalar sin internet: hacen fallar apt update
debian_cdrom_sources() { grep -ls '^deb cdrom:' /etc/apt/sources.list /etc/apt/sources.list.d/*.list 2>/dev/null; }

disable_cdrom_sources() {
    local files
    mapfile -t files < <(debian_cdrom_sources)
    [ ${#files[@]} -gt 0 ] || return 0
    backup_debian_sources
    sudo sed -i 's/^deb cdrom:/# (desactivado por Debian Ultimate Tools) deb cdrom:/' "${files[@]}"
    log_success "$(t 'Se desactivó el DVD/USB de instalación como fuente de paquetes')"
}

# Backports: versiones más nuevas (kernel, Mesa, drivers...) preparadas por Debian para la estable
enable_debian_backports() {
    if ! debian_is_stable; then
        echo -e "  ${YELLOW}ℹ $(t '%s es testing/sid: no tiene backports (ya es lo más nuevo)' "$(os_release_value PRETTY_NAME)")${NC}"
        return 1
    fi
    local codename comps="main"
    codename=$(debian_codename)
    if [ -z "$codename" ]; then
        log_error "$(t 'No se pudo saber la versión de Debian (falta VERSION_CODENAME)')"
        return 1
    fi
    if grep -rqs "${codename}-backports" /etc/apt/sources.list /etc/apt/sources.list.d/; then
        echo -e "  ${GREEN}✓ $(t 'Backports ya está activo (%s-backports)' "${codename}")${NC}"
        return 0
    fi
    debian_components_enabled contrib non-free && comps="main $(debian_extra_components)"
    printf 'Types: deb\nURIs: http://deb.debian.org/debian\nSuites: %s-backports\nComponents: %s\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' \
        "$codename" "$comps" | sudo tee "$BACKPORTS_SOURCES" > /dev/null
    if apt_update force; then
        log_success "$(t 'Backports activado: los paquetes normales no cambian; solo se usa cuando lo pides')"
    else
        log_error "$(t 'apt update falló con backports: se quita')"
        sudo rm -f "$BACKPORTS_SOURCES"
        apt_update force
        return 1
    fi
}

debian_backports_enabled() {
    grep -rqs "$(debian_codename)-backports" /etc/apt/sources.list /etc/apt/sources.list.d/
}

configure_system() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "🔩 $(t 'CONFIGURAR SISTEMA')")"
    echo -e "${NC}"
    echo -e "${CYAN}🐧 $(os_release_value PRETTY_NAME)${NC}"

    echo -e "\n${GREEN}$(t '1. Repositorios contrib, non-free y non-free-firmware')${NC}"
    echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Debian trae activo solo el software 100 % libre (main)')"
    echo -e "   ${GREEN}✓ $(t 'Si los activas:')${NC} $(t 'Drivers de NVIDIA, firmware de Wi-Fi y gráficas, Steam, códecs')"
    if debian_components_enabled $(debian_extra_components); then
        echo -e "   ${GREEN}✓ $(t 'Ya están activos')${NC}"
    elif confirm "${GREEN}$(t '¿Activarlos? (recomendado en una PC de escritorio)')${NC}"; then
        enable_debian_components
    fi

    if [ -n "$(debian_cdrom_sources)" ]; then
        echo -e "\n${GREEN}$(t '1b. DVD/USB de instalación como fuente')${NC}"
        echo -e "   ${YELLOW}⚠ $(t 'apt busca paquetes en el medio de instalación y falla si no está puesto')${NC}"
        confirm "${GREEN}$(t '¿Desactivarlo? (recomendado)')${NC}" && disable_cdrom_sources && apt_update force
    fi

    echo -e "\n${GREEN}$(t '2. Backports')${NC}"
    echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Versiones más nuevas (kernel, Mesa, firmware) preparadas por Debian')"
    echo -e "   ${GREEN}✓ $(t 'Seguro:')${NC} $(t 'No cambia nada solo; se usa al elegirlo (por ejemplo, kernel de backports)')"
    if debian_backports_enabled; then
        echo -e "   ${GREEN}✓ $(t 'Ya está activo')${NC}"
    elif ! debian_is_stable; then
        echo -e "   ${YELLOW}ℹ $(t 'No aplica en testing/sid')${NC}"
    elif confirm "${GREEN}$(t '¿Activar backports?')${NC}"; then
        enable_debian_backports
    fi

    if [ -n "$FLAVOR_META" ]; then
        echo -e "\n${GREEN}$(t '3. Meta-paquete %s' "${FLAVOR_META}")${NC}"
        echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Agrupa las apps del escritorio %s' "${DESKTOP_NAME}")"
        echo -e "   ${GREEN}✓ $(t 'Si lo eliminas:')${NC} $(t 'Podrás desinstalar apps sin que se reinstalen (las apps se conservan)')"
        if confirm "${GREEN}$(t '¿Eliminar %s?' "${FLAVOR_META}")${NC}"; then
            remove_flavor_meta
        fi
    fi

    echo -e "\n${GREEN}$(t '4. Indexación de manuales (man-db)')${NC}"
    echo -e "   ${GREEN}✓ $(t 'Si la desactivas:')${NC} $(t 'Instalar y desinstalar es bastante más rápido')"
    if [ ! -e /var/lib/man-db/auto-update ]; then
        echo -e "   ${GREEN}✓ $(t 'Ya está desactivada')${NC}"
        confirm "${GREEN}$(t '¿Volver a activarla?')${NC}" && enable_mandb
    elif confirm "${GREEN}$(t '¿Desactivar la indexación de manuales? (recomendado)')${NC}"; then
        disable_mandb
    fi
    pause
}

# Pide activar non-free si hace falta para instalar algo (drivers, firmware, Steam)
need_debian_nonfree() {
    debian_components_enabled $(debian_extra_components) && return 0
    echo -e "${YELLOW}⚠ $(t '%s está en los repositorios contrib/non-free, que Debian trae apagados' "$1")${NC}"
    confirm "${YELLOW}$(t '¿Activarlos ahora?')${NC}" && enable_debian_components
}
#@parte comun: datos_nvidia optimize_gpu_menu
#@parte apt: nvidia_back_to_nouveau

# Instala los paquetes que existan en tus repositorios y avisa de los que no
install_available() {
    local want=("$@") have=() p missing=()
    mapfile -t have < <(available_pkgs "${want[@]}" | sort -u)
    for p in "${want[@]}"; do
        printf '%s\n' "${have[@]}" | grep -qx -- "$p" || missing+=("$p")
    done
    [ ${#missing[@]} -gt 0 ] && log_warning "$(t 'No están en tus repositorios (se omiten): %s' "${missing[*]}")"
    [ ${#have[@]} -gt 0 ] || return 1
    apt_install_recorded "${have[@]}"
}

# Headers del kernel en uso: los drivers de NVIDIA se compilan para él (DKMS)
kernel_headers_pkg() {
    local h="linux-headers-$(uname -r)"
    if [ -n "$(available_pkgs "$h")" ]; then
        echo "$h"
    else
        echo "linux-headers-$(dpkg --print-architecture)"
    fi
}

# Versión de Debian en la que se basa el sistema (12, 13): el repositorio de NVIDIA existe para Debian 12 y 13
debian_nvidia_repo_version() {
    local v
    v=$(cut -d. -f1 /etc/debian_version 2>/dev/null)
    case $v in
        12|bookworm*) echo 12 ;;
        13|trixie*) echo 13 ;;
    esac
}

# Versión (número mayor) del driver de NVIDIA de Debian: "" = la de tu versión, "backports" = la de backports
debian_nvidia_version() {
    local v
    if [ "${1:-}" = backports ]; then
        v=$(apt-cache policy nvidia-driver 2>/dev/null \
            | awk '/^     [^ ]/ || /^ \*\*\* / {v = ($1 == "***") ? $2 : $1} /-backports/ && v {print v; exit}')
    else
        v=$(apt-cache policy nvidia-driver 2>/dev/null | awk '/^  Candidate:/ && $2 != "(none)" {print $2}')
    fi
    v=${v#*:}
    echo "${v%%.*}"
}

nvidia_repo_active() { [ -n "$(installed_pkgs cuda-keyring)" ]; }

# Opciones de driver para esta tarjeta, una por línea: "clave|descripción|recomendado"
debian_nvidia_choices() {
    local gen v bv="" rec="" open_ok=false repo open_pkg=""
    gen=$(nvidia_generation)
    nvidia_open_supported "$gen" && open_ok=true
    [ -n "$(available_pkgs nvidia-open-kernel-dkms)" ] && open_pkg=yes
    v=$(debian_nvidia_version)
    debian_backports_enabled && bv=$(debian_nvidia_version backports)
    repo=$(debian_nvidia_repo_version)
    [ "$(dpkg --print-architecture)" = amd64 ] || repo=""
    # Qué conviene: la serie 50 necesita un driver más nuevo que el de Debian; las demás, el de Debian
    if [ "$gen" = blackwell ]; then
        if [ -n "$v" ] && [ "$v" -ge 570 ] && [ -n "$open_pkg" ]; then rec=debian-open
        elif [ -n "$bv" ] && [ "$bv" -ge 570 ]; then rec=backports
        elif [ -n "$repo" ]; then rec=nvidia-repo
        fi
    elif $open_ok && [ -n "$open_pkg" ]; then
        rec=debian-open
    else
        rec=debian
    fi
    nvidia_repo_active && rec=nvidia-repo
    if ! nvidia_repo_active; then
        if [ -n "$v" ] && { [ "$gen" != blackwell ] || [ "$v" -ge 570 ]; }; then
            [ "$gen" != blackwell ] \
                && echo "debian|$(t 'Driver de Debian %s, propietario' "$v")|$([ "$rec" = debian ] && echo 1 || echo 0)"
            $open_ok && [ -n "$open_pkg" ] \
                && echo "debian-open|$(t 'Driver de Debian %s, abierto' "$v")|$([ "$rec" = debian-open ] && echo 1 || echo 0)"
        fi
        if [ -n "$bv" ] && [ "$bv" != "$v" ] && { [ "$gen" != blackwell ] || [ "$bv" -ge 570 ]; }; then
            echo "backports|$(t 'Driver de Debian %s, de backports' "$bv")$($open_ok && [ -n "$open_pkg" ] && echo ", $(t 'abierto')")|$([ "$rec" = backports ] && echo 1 || echo 0)"
        fi
    fi
    if [ -n "$repo" ] && $open_ok; then
        echo "nvidia-repo|$(t 'Driver abierto de NVIDIA, el más nuevo (repositorio oficial de NVIDIA para Debian %s)' "$repo")|$([ "$rec" = nvidia-repo ] && echo 1 || echo 0)"
    fi
}

# Instala el driver elegido: debian, debian-open, backports o nvidia-repo
debian_install_nvidia() {
    local choice="$1" pkgs=() target="" pkg url dir ver old_nv=()
    case $choice in
        debian|debian-open|backports)
            need_debian_nonfree "$(t 'El driver de NVIDIA')" || return 1
            pkgs=("$(kernel_headers_pkg)" firmware-misc-nonfree)
            if [ "$choice" = backports ]; then
                target="--target-release=$(debian_codename)-backports"
                echo -e "${PURPLE}📦 $(t 'Driver de NVIDIA de %s-backports' "$(debian_codename)")${NC}"
            fi
            if [ "$choice" = debian ]; then
                install_available nvidia-detect > /dev/null 2>&1
                pkg=$(nvidia-detect 2>/dev/null | awk '/recommended to install the/ {getline; gsub(/^[ \t]+|[ \t]+$/, ""); print; exit}')
                pkgs+=("${pkg:-nvidia-driver}")
                echo -e "${PURPLE}📦 $(t 'Driver propietario de Debian: %s' "${pkg:-nvidia-driver}")${NC}"
            elif nvidia_open_supported "$(nvidia_generation)" && [ -n "$(available_pkgs nvidia-open-kernel-dkms)" ]; then
                pkgs+=(nvidia-driver nvidia-open-kernel-dkms)
                echo -e "${PURPLE}📦 $(t 'Driver abierto de Debian (nvidia-open-kernel-dkms)')${NC}"
            else
                pkgs+=(nvidia-driver)
            fi
            ;;
        nvidia-repo)
            ver=$(debian_nvidia_repo_version)
            echo -e "${PURPLE}📦 $(t 'Repositorio oficial de NVIDIA para Debian %s' "$ver")${NC}"
            echo -e "   $(t 'Agrega el repositorio de NVIDIA (developer.download.nvidia.com) e instala su driver abierto,')"
            echo -e "   $(t 'el más nuevo: el único que funciona con la serie RTX 50. Se actualiza con apt upgrade y se')"
            echo -e "   $(t 'quita con "Volver al driver libre" en este menú.')"
            # Los paquetes de NVIDIA de Debian y los del repositorio de NVIDIA no se mezclan: se quitan antes
            if ! nvidia_repo_active; then
                mapfile -t old_nv < <(installed_pkgs 'nvidia-*' 'libnvidia-*' 'firmware-nvidia-*' | grep -vx nvidia-detect)
                [ ${#old_nv[@]} -gt 0 ] && echo -e "   ${YELLOW}$(t 'Antes se quitan los drivers de NVIDIA de Debian: %s' "${old_nv[*]}")${NC}"
            fi
            ;;
        *) return 1 ;;
    esac
    secure_boot_enabled && echo -e "${YELLOW}🔒 $(t 'Secure Boot está activo: al terminar te pide registrar la clave que firma el módulo')${NC}"
    confirm "${PURPLE}$(t '¿Instalar?')${NC}" || return 2
    apt_update
    if [ "$choice" = nvidia-repo ]; then
        if ! nvidia_repo_active; then
            if [ ${#old_nv[@]} -gt 0 ]; then
                apt_purge "${old_nv[@]}" || return 1
                forget_installed "${old_nv[@]}"
            fi
            command -v wget &> /dev/null || apt_install wget || return 1
            dir=$(mktemp -d)
            url=$(origen nvidia.url debian="$ver" version="${ORIGEN[nvidia.version]}") || return 1
            if ! run "$(t 'No se pudo descargar la llave del repositorio de NVIDIA')" wget -q -O "$dir/cuda-keyring.deb" "$url" \
                || ! apt_install_recorded "$dir/cuda-keyring.deb"; then
                rm -rf "$dir"
                return 1
            fi
            rm -rf "$dir"
            apt_update
        fi
        pkgs=("$(kernel_headers_pkg)")
        if [ -n "$(available_pkgs nvidia-open)" ]; then
            pkgs+=(nvidia-open)
        else
            pkgs+=(nvidia-driver nvidia-kernel-open-dkms)
        fi
    fi
    if [ -n "$target" ]; then
        apt_install_recorded "$target" "${pkgs[@]}" || return 1
    else
        apt_install_recorded "${pkgs[@]}" || return 1
    fi
    nvidia_secure_boot_mok
    log_success "$(t 'Driver de NVIDIA instalado')"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para empezar a usarlo')${NC}"
}

# El driver que conviene, sin menú (lo usa "instalar los drivers recomendados")
install_nvidia_driver() {
    local rec
    apt_update
    rec=$(debian_nvidia_choices | awk -F'|' '$3 == 1 {print $1; exit}')
    if [ -z "$rec" ]; then
        log_error "$(t 'No hay un driver de NVIDIA para tu tarjeta en tus repositorios')"
        echo -e "${YELLOW}  $(t 'Míralo en el menú de GPU → NVIDIA. Si es muy vieja, el driver libre (nouveau) ya es el que corresponde.')${NC}"
        return 1
    fi
    debian_install_nvidia "$rec"
}

# Menú de NVIDIA: muestra la tarjeta y el driver en uso, y deja elegir el driver
optimize_nvidia() {
    local choices=() keys=() i n opt e mark gen
    if [ -z "$(nvidia_gpu_line)" ]; then
        log_warning "$(t 'No se encontró una tarjeta NVIDIA')"
        return 1
    fi
    echo -e "${PURPLE}🔍 $(t 'Buscando los drivers disponibles para tu tarjeta...')${NC}"
    apt_update
    gen=$(nvidia_generation)
    while true; do
        mapfile -t choices < <(debian_nvidia_choices)
        n=${#choices[@]}
        keys=()
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "$(box_line "🟢 $(t 'DRIVERS DE NVIDIA')")"
        echo -e "${NC}"
        nvidia_status
        echo ""
        if [ "$n" -eq 0 ]; then
            if [ "$gen" = blackwell ]; then
                echo -e "  ${YELLOW}$(t 'Tu tarjeta necesita el driver abierto 570 o más nuevo, que Debian no trae y el repositorio')${NC}"
                echo -e "  ${YELLOW}$(t 'de NVIDIA no tiene para tu versión. Mientras tanto sigue funcionando nouveau.')${NC}"
            else
                echo -e "  ${YELLOW}$(t 'No hay drivers de NVIDIA para tu tarjeta en tus repositorios. Si es muy vieja,')${NC}"
                echo -e "  ${YELLOW}$(t 'el driver libre (nouveau) ya es el que corresponde.')${NC}"
            fi
        else
            echo -e "${PURPLE}📋 $(t 'Drivers para tu tarjeta:')${NC}\n"
        fi
        for ((i = 0; i < n; i++)); do
            e=${choices[i]}
            keys+=("${e%%|*}")
            e=${e#*|}
            mark=""
            [ "${e##*|}" = 1 ] && mark=" ${GREEN}← $(t 'recomendado')${NC}"
            [ "${keys[i]}" = nvidia-repo ] && nvidia_repo_active && mark+=" ${CYAN}$(t '(activo)')${NC}"
            echo -e "  ${PURPLE}$((i + 1)))${NC} ${e%|*}${mark}"
        done
        if nvidia_repo_active; then
            echo -e "  ${CYAN}($(t 'los drivers de Debian se ocultan mientras esté el repositorio de NVIDIA: para volver a ellos,')${NC}"
            echo -e "  ${CYAN} $(t 'quita el repositorio con "Volver al driver libre")')${NC}"
        elif [ "$gen" = blackwell ]; then
            echo -e "  ${CYAN}$(t '(la serie RTX 50 necesita el driver abierto 570 o más nuevo: se ocultan los de Debian más viejos)')${NC}"
        fi
        echo ""
        echo -e "  ${PURPLE}$((n + 1)))${NC} 🔙 $(t 'Volver al driver libre (nouveau): quita el de NVIDIA')"
        echo -e "  ${PURPLE}$((n + 2)))${NC} 🧮 $(t 'CUDA Toolkit (varios GB, solo para desarrollo/IA)')"
        echo -e "  ${PURPLE}$((n + 3)))${NC} ⚡ $(t 'Modo persistente (la tarjeta queda lista, menos demora al abrir juegos)')"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-%s):' "$((n + 3))") " opt
        if [[ "$opt" =~ ^[0-9]+$ ]] && [ "$opt" -ge 1 ] && [ "$opt" -le "$n" ]; then
            submenu_run debian_install_nvidia "${keys[opt - 1]}"
        else
            case $opt in
                $((n + 1))) submenu_run nvidia_back_to_nouveau ;;
                $((n + 2))) submenu_run install_available nvidia-cuda-toolkit && log_success "$(t 'CUDA Toolkit instalado')" ;;
                $((n + 3))) submenu_run nvidia_persistence ;;
                0|"") return 2 ;;
                *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
            esac
        fi
        menu_pause
    done
}

optimize_amd() {
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "$(box_line "🔴 $(t 'OPTIMIZACIÓN AMD')")"
    echo -e "${NC}\n"

    # El firmware de las Radeon modernas está en non-free-firmware: sin él la pantalla va sin aceleración
    need_debian_nonfree "$(t 'El firmware de AMD (firmware-amd-graphics)')"
    apt_update
    install_available mesa-utils mesa-vulkan-drivers libgl1-mesa-dri firmware-amd-graphics || return 1

    echo -e "${PURPLE}🔧 $(t 'Activando overclocking y control de ventiladores...')${NC}"
    echo 'options amdgpu ppfeaturemask=0xffffffff' | sudo tee /etc/modprobe.d/amd_ppfeaturemask.conf > /dev/null
    run "$(t 'No se pudo regenerar initramfs')" sudo update-initramfs -u
    install_available corectrl && log_success "$(t 'CoreCtrl instalado (control gráfico de la GPU)')"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para aplicar todos los cambios')${NC}"
}

optimize_intel() {
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "$(box_line "🔵 $(t 'OPTIMIZACIÓN INTEL')")"
    echo -e "${NC}\n"

    apt_update
    # El driver de vídeo completo (H.264/H.265) está en non-free; si no, el libre de main
    local va=intel-media-va-driver
    debian_components_enabled non-free && va=intel-media-va-driver-non-free
    install_available "$va" intel-gpu-tools va-driver-all vainfo mesa-vulkan-drivers || return 1

    echo -e "${PURPLE}🔧 $(t 'Activando GuC/HuC para códecs...')${NC}"
    echo 'options i915 enable_guc=3' | sudo tee /etc/modprobe.d/i915_guc.conf > /dev/null
    run "$(t 'No se pudo regenerar initramfs')" sudo update-initramfs -u
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para aplicar todos los cambios')${NC}"
}

# Firmware y drivers que faltan: firmware de Debian + isenkram (detecta el hardware) + GPU
install_recommended_drivers() {
    echo -e "${BLUE}🔍 $(t 'Buscando firmware y drivers para tu hardware...')${NC}"
    need_debian_nonfree "$(t 'El firmware (Wi-Fi, gráficas, Bluetooth)')"
    apt_update
    install_available firmware-linux firmware-misc-nonfree
    # isenkram mira el hardware conectado e instala el firmware que le falta (Wi-Fi Broadcom, Realtek...)
    if install_available isenkram-cli > /dev/null 2>&1 && command -v isenkram-autoinstall-firmware &> /dev/null; then
        run_visible "$(t 'isenkram no pudo instalar firmware')" sudo isenkram-autoinstall-firmware
    fi
    if lspci 2>/dev/null | grep -Ei 'vga|3d controller' | grep -qi nvidia; then
        if command -v nvidia-smi &> /dev/null && nvidia-smi &> /dev/null; then
            log_success "$(t 'El driver de NVIDIA ya está funcionando')"
        elif confirm "${BLUE}$(t 'Hay una GPU NVIDIA: ¿instalar su driver?')${NC}"; then
            install_nvidia_driver
        fi
    fi
    log_success "$(t 'Firmware y drivers revisados')"
}

# lspci (pciutils) puede faltar en una instalación mínima
ensure_lspci() {
    command -v lspci &> /dev/null || apt_install pciutils
}

auto_detect_gpu() {
    echo -e "${PURPLE}🔄 $(t 'Detectando GPU...')${NC}"
    ensure_lspci
    # Solo dispositivos de vídeo: evita confundir la CPU/chipset AMD o Intel con la GPU
    local gpus
    gpus=$(lspci 2>/dev/null | grep -Ei 'vga|3d controller|display controller')
    if grep -qi nvidia <<< "$gpus"; then
        echo -e "${GREEN}🟢 $(t 'GPU NVIDIA detectada')${NC}"
        optimize_nvidia
    elif grep -Eqi 'amd|ati|radeon' <<< "$gpus"; then
        echo -e "${GREEN}🔴 $(t 'GPU AMD detectada')${NC}"
        optimize_amd
    elif grep -qi intel <<< "$gpus"; then
        echo -e "${GREEN}🔵 $(t 'GPU Intel detectada')${NC}"
        optimize_intel
    else
        echo -e "${YELLOW}⚠ $(t 'No se detectó ninguna GPU compatible')${NC}"
    fi
}

# ============================================================
# OPCIÓN 14: OPTIMIZACIÓN DE KERNEL (COLOR: AZUL)
# ============================================================

# Opción 14 → 2: kernel de backports (solo en Debian estable)
debian_backports_kernel_option() {
    if debian_is_stable; then
        debian_backports_kernel
    else
        echo -e "${YELLOW}ℹ $(t 'No aplica en testing/sid')${NC}"
    fi
}

optimize_kernel_menu() {
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "🐧 $(t 'OPTIMIZACIÓN DEL KERNEL')")"
        echo -e "${NC}"

        echo -e "${BLUE}🐧 $(t 'Kernel en uso:') ${BOLD}$(uname -r)${NC}"
        echo -e "\n${BLUE}📋 $(t 'Kernels disponibles:')${NC}\n"
        # Testing y sid no tienen backports: las demás opciones se numeran seguidas igual
        local bp=false n=1 last
        debian_is_stable && bp=true
        echo -e "  ${BLUE}1)${NC} $(t 'Kernel oficial de Debian (el de tu versión, máxima estabilidad)')"
        if $bp; then
            n=2; echo -e "  ${BLUE}2)${NC} $(t 'Kernel oficial de backports (más nuevo, para hardware reciente)')"
        fi
        echo -e "  ${BLUE}$((n + 1)))${NC} $(t 'Kernel Liquorix (basado en Zen, máximo rendimiento, gaming)')"
        echo -e "  ${BLUE}$((n + 2)))${NC} $(t 'Kernel XanMod (rendimiento balanceado, escritorio)')"
        echo -e "  ${BLUE}$((n + 3)))${NC} $(t 'Ajustes avanzados de kernel')"
        last=$((n + 3))
        echo -e "\n  ${BLUE}0)${NC} 🔙 $(t 'Volver')"
        echo -e "\n${YELLOW}ℹ $(t 'Liquorix y XanMod no están firmados: con Secure Boot activo no arrancan')${NC}"
        echo ""
        read -r -p "📌 $(t 'Opción (0-%s):' "$last") " kernel_option
        # Sin backports, lo que se ve como 2, 3 y 4 son las opciones 3, 4 y 5
        if ! $bp; then
            case $kernel_option in 2) kernel_option=3 ;; 3) kernel_option=4 ;; 4) kernel_option=5 ;; 5) kernel_option=x ;; esac
        fi

        case $kernel_option in
            1) submenu_run debian_official_kernel ;;
            2) submenu_run debian_backports_kernel_option ;;
            3) submenu_run install_liquorix_kernel ;;
            4) submenu_run install_xanmod_kernel ;;
            5) submenu_run advanced_kernel_tweaks ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
        return 0
    done
}

# Versiones de kernels oficiales de Debian instalados (sin Liquorix ni XanMod)
official_kernel_versions() {
    kernel_versions "$(dpkg --print-architecture)" | grep -vE 'liquorix|xanmod'
}

# Vuelve al kernel oficial de tu versión de Debian (y opcionalmente quita Liquorix/XanMod)
debian_official_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL OFICIAL DE DEBIAN')")"
    echo -e "${NC}\n"
    local arch codename target fam others=()
    arch=$(dpkg --print-architecture)
    codename=$(debian_codename)
    for fam in liquorix xanmod; do
        [ -n "$(kernel_versions "$fam")" ] && { [ "$fam" = xanmod ] && others+=(XanMod) || others+=(Liquorix); }
    done
    echo -e "${BLUE}📋 $(t 'Se va a hacer:')${NC}"
    echo -e "  • $(t 'Instalar el kernel oficial de tu versión de Debian (linux-image-%s). Está firmado por Debian:' "$arch")"
    echo -e "    $(t 'funciona con Secure Boot')"
    debian_is_stable && debian_backports_enabled && echo -e "  • $(t 'Con backports activo, se pide la versión de la estable (puede volver a una versión anterior)')"
    [ ${#others[@]} -gt 0 ] && echo -e "  • $(t 'Preguntar si quitas los kernels de terceros: %s' "${others[*]}")"
    echo -e "  • $(t 'Dejarlo como predeterminado en GRUB. Los demás kernels quedan de respaldo')"
    echo ""
    confirm "${BLUE}$(t '¿Cambiar al kernel oficial de Debian?')${NC}" || return 2
    apt_update
    # Con backports activo, se pide expresamente la versión de la estable
    target=("linux-image-$arch" "linux-headers-$arch")
    if debian_is_stable && debian_backports_enabled && [ -n "$codename" ]; then
        target=("linux-image-$arch/$codename" "linux-headers-$arch/$codename")
    fi
    echo -e "${BLUE}[1/3] $(t 'Instalando el kernel oficial...')${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar el kernel oficial')" --allow-downgrades "${target[@]}" \
        || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[2/3] $(t 'Kernels de terceros...')${NC}"
    for fam in liquorix xanmod; do
        if [ -n "$(kernel_versions "$fam")" ] && confirm "${BLUE}$(t '¿Quitar el kernel %s?' "$fam")${NC}"; then
            remove_kernel_family "$fam"
        fi
    done

    echo -e "${BLUE}[3/3] $(t 'Configurando GRUB...')${NC}"
    local version
    version=$(official_kernel_versions | grep -v bpo | tail -1)
    [ -n "$version" ] || version=$(official_kernel_versions | tail -1)
    if [ -z "$version" ] || ! kernel_file_ok "$version"; then
        log_error "$(t 'No quedó ningún kernel oficial instalado')"
        kernel_txn_rollback
        return 1
    fi
    kernel_default_ok || return 0
    grub_select "$version"
    log_success "$(t 'Kernel oficial: %s' "$version")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para usarlo. Los kernels viejos se quitan con '\''Actualizar sistema'\'' (opción 1).')${NC}"
}

# Kernel de backports: oficial de Debian, pero de una versión más nueva
debian_backports_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL DE BACKPORTS')")"
    echo -e "${NC}\n"
    echo -e "${BLUE}$(t 'Sirve para hardware muy nuevo (GPU, Wi-Fi, portátiles recientes). Lo prepara Debian')${NC}"
    echo -e "${BLUE}$(t 'y está firmado: funciona con Secure Boot. El kernel actual queda como respaldo.')${NC}\n"
    if ! debian_backports_enabled; then
        echo -e "${YELLOW}ℹ $(t 'Hace falta activar el repositorio backports')${NC}"
        confirm "${BLUE}$(t '¿Activarlo ahora?')${NC}" || return 0
        enable_debian_backports || return 1
    fi
    local arch codename version
    arch=$(dpkg --print-architecture)
    codename=$(debian_codename)
    confirm "${BLUE}$(t '¿Instalar el kernel de %s-backports y dejarlo como predeterminado en GRUB?' "${codename}")${NC}" || return 2
    apt_update
    echo -e "${BLUE}[1/2] $(t 'Instalando el kernel de %s-backports...' "${codename}")${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar el kernel de backports')" \
        -t "${codename}-backports" "linux-image-$arch" "linux-headers-$arch" || { kernel_txn_rollback; return 1; }
    if dpkg -l 'nvidia-driver' 2>/dev/null | grep -q '^ii'; then
        log_warning "$(t 'Tienes el driver de NVIDIA: si después no carga, instala también su versión de backports')"
        echo -e "${YELLOW}  sudo apt install -t ${codename}-backports nvidia-driver${NC}"
    fi
    echo -e "${BLUE}[2/2] $(t 'Configurando GRUB...')${NC}"
    version=$(official_kernel_versions | grep bpo | tail -1)
    if [ -z "$version" ] || ! kernel_file_ok "$version"; then
        log_error "$(t 'El kernel de backports no quedó instalado en /boot')"
        kernel_txn_rollback
        return 1
    fi
    kernel_default_ok || return 0
    grub_select "$version"
    log_success "$(t 'Kernel de backports: %s' "$version")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para usarlo. Si algo falla, elige el anterior en '\''Opciones avanzadas'\'' de GRUB')${NC}"
    echo -e "${YELLOW}  $(t 'y vuelve con la opción 1 de este menú.')${NC}"
}

LIQUORIX_KEYRING="/etc/apt/keyrings/liquorix-keyring.gpg"
LIQUORIX_LIST="/etc/apt/sources.list.d/liquorix.list"

install_liquorix_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL LIQUORIX')")"
    echo -e "${NC}\n"

    check_custom_kernel_requirements || return 1
    custom_kernel_confirm Liquorix xanmod XanMod || return 2
    local codename
    codename=$(debian_codename)
    debian_is_stable || codename=sid
    [ -n "$codename" ] || { log_error "$(t 'No se pudo saber la versión de Debian')"; return 1; }

    echo -e "${BLUE}[1/4] $(t 'Agregando el repositorio de Liquorix (liquorix.net, para %s)...' "${codename}")${NC}"
    # La clave puede venir en texto (armored) o binaria: en los dos casos queda binaria
    repo_key_install liquorix "$LIQUORIX_KEYRING" || return 1
    echo "deb [arch=amd64 signed-by=$LIQUORIX_KEYRING] $(origen liquorix.url) $codename main" \
        | sudo tee "$LIQUORIX_LIST" > /dev/null
    if ! apt_update force || [ -z "$(available_pkgs linux-image-liquorix-amd64)" ]; then
        log_error "$(t 'Liquorix no tiene paquetes para Debian %s' "$codename")"
        remove_kernel_family liquorix
        apt_update force
        return 1
    fi

    echo -e "${BLUE}[2/4] $(t 'Instalando kernel Liquorix (puede tardar varios minutos)...')${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar Liquorix')" linux-image-liquorix-amd64 linux-headers-liquorix-amd64 \
        || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/4] $(t 'Eliminando XanMod si existe...')${NC}"
    remove_kernel_family xanmod

    echo -e "${BLUE}[4/4] $(t 'Configurando GRUB...')${NC}"
    finish_custom_kernel liquorix "Liquorix" || { kernel_txn_rollback; return 1; }
}

# ------------------------------------------------------------
# Utilidades para cambiar de kernel
# ------------------------------------------------------------

# Kernels de terceros que gestiona el script
CUSTOM_KERNELS=("liquorix" "xanmod")
KERNEL_CLEANUP_FILE="$STATE_DIR/kernels-pendientes.txt"
GRUB_TEMP_PIN_FILE="$STATE_DIR/grub-fijado-temporal"
KERNEL_PENDING_CLEANUP=false
XANMOD_KEYRING="/etc/apt/keyrings/xanmod-archive-keyring.gpg"
XANMOD_LIST="/etc/apt/sources.list.d/xanmod-release.list"
#@parte apt: kernel_versions
#@parte arranque: secure_boot_enabled

#@parte apt: datos_kernel_txn kernel_pkgs_present kernel_txn_begin kernel_txn_rollback repair_broken_packages repair_broken_packages_steps apt_unmet kernel_file_ok dpkg_broken_pkgs wait_for_apt_lock kernel_install_retry kernel_default_ok
# Comprobaciones antes de instalar un kernel de terceros
check_custom_kernel_requirements() {
    if [ "$(dpkg --print-architecture)" != "amd64" ]; then
        log_error "$(t 'Este kernel solo está disponible para arquitectura amd64')"
        return 1
    fi

    if secure_boot_enabled; then
        log_error "$(t 'Secure Boot está activado')"
        echo -e "${YELLOW}  $(t 'Liquorix y XanMod no están firmados: con Secure Boot el equipo NO arrancará con ellos.')${NC}"
        echo -e "${YELLOW}  $(t 'Desactiva Secure Boot en la BIOS/UEFI o usa el kernel oficial (opción 1 o 2).')${NC}"
        return 1
    fi

    if [ -z "$(official_kernel_versions)" ]; then
        log_warning "$(t 'No hay un kernel oficial de Debian instalado como respaldo')"
        if ! confirm "${BLUE}$(t '¿Continuar de todos modos?')${NC}"; then
            return 1
        fi
    fi

    local boot_free
    boot_free=$(df --output=avail -m /boot 2>/dev/null | tail -1 | tr -d ' ')
    if [ -n "$boot_free" ] && [ "$boot_free" -lt 300 ]; then
        log_warning "$(t 'Poco espacio libre en /boot (%s MB); la instalación podría fallar' "${boot_free}")"
    fi
    return 0
}
#@parte apt: purge_kernel_pkgs custom_kernel_confirm

# Elimina por completo un kernel de terceros (imágenes, headers y su repositorio)
remove_kernel_family() {
    local family="$1" pkgs
    mapfile -t pkgs < <(installed_pkgs "linux-*${family}*")

    if [ ${#pkgs[@]} -gt 0 ]; then
        purge_kernel_pkgs "${pkgs[@]}" || return 1
        log_success "$(t 'Kernel %s eliminado' "${family}")"
    fi

    case $family in
        liquorix)
            sudo rm -f "$LIQUORIX_LIST" "$LIQUORIX_KEYRING"
            ;;
        xanmod)
            sudo rm -f "$XANMOD_LIST" "$XANMOD_KEYRING"
            ;;
    esac
    return 0
}

# Cambia GRUB_DEFAULT en /etc/default/grub
GRUB_DEFAULT_BACKUP="/etc/default/grub.debian-ultimate-tools.orig"
#@parte arranque: backup_grub_config set_grub_default grub_line_id grub_entry_path ensure_grub_saved
#@parte apt: grub_select x86_64_level

finish_custom_kernel() {
    local family="$1" label="$2" version
    version=$(kernel_versions "$family" | tail -1)
    if [ -z "$version" ] || ! kernel_file_ok "$version"; then
        log_error "$(t 'El kernel %s no quedó instalado en /boot' "$label")"
        return 1
    fi

    kernel_default_ok || return 0
    grub_select "$version"

    echo ""
    log_success "$(t 'Kernel %s instalado: %s' "$label" "$version")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para usar el nuevo kernel')${NC}"
    echo -e "${BLUE}📋 $(t 'Si no arranca, elige el kernel oficial (…-amd64) en '\''Opciones avanzadas'\'' de GRUB')${NC}"
    echo -e "${BLUE}   $(t '(mantén Shift o pulsa Esc al encender) y vuelve con la opción 1 de este menú.')${NC}"
}

# ------------------------------------------------------------
# Instalación de kernels
# ------------------------------------------------------------

install_xanmod_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL XANMOD')")"
    echo -e "${NC}\n"

    check_custom_kernel_requirements || return 1

    local level codename package
    level=$(x86_64_level)
    if [ -z "$level" ]; then
        log_error "$(t 'Tu CPU no soporta x86-64-v2, requerido por XanMod')"
        return 1
    fi
    package="linux-xanmod-x64v${level}"
    # shellcheck disable=SC1091
    codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
    echo -e "${BLUE}📋 $(t 'CPU compatible con x86-64-v%s → paquete %s' "${level}" "${package}")${NC}"
    custom_kernel_confirm XanMod liquorix Liquorix || return 2
    echo ""

    echo -e "${BLUE}[1/4] $(t 'Agregando repositorio XanMod...')${NC}"
    command -v wget &> /dev/null || apt_install wget || return 1
    repo_key_install xanmod "$XANMOD_KEYRING" || return 1
    echo "deb [signed-by=$XANMOD_KEYRING] $(origen xanmod.url) $codename main" | sudo tee "$XANMOD_LIST" > /dev/null
    apt_update force || return 1

    if ! apt-cache policy "$package" 2>/dev/null | grep -q 'Candidate: [0-9]'; then
        log_error "$(t 'XanMod no tiene el paquete %s para esta versión de Debian (%s)' "$package" "$codename")"
        remove_kernel_family xanmod
        return 1
    fi

    echo -e "${BLUE}[2/4] $(t 'Instalando kernel XanMod (puede tardar varios minutos)...')${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar XanMod')" "$package" || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/4] $(t 'Eliminando Liquorix si existe...')${NC}"
    remove_kernel_family liquorix

    echo -e "${BLUE}[4/4] $(t 'Configurando GRUB...')${NC}"
    finish_custom_kernel xanmod "XanMod" || { kernel_txn_rollback; return 1; }
}
#@parte apt: available_pkgs os_release_value cleanup_pending_kernels
#@parte comun: enable_trim
#@parte apt: advanced_kernel_tweaks
#@parte comun: datos_swapfile zram_swap_active disk_swap_active swapfile_active swap_summary ram_swappiness_auto apply_ram_tweaks suggest_swap_gb create_swapfile remove_swapfile swappiness_manual ram_status disable_zram_auto optimize_ram_menu
#@parte apt: enable_zram


# ============================================================
# OPCIÓN 1: ACTUALIZACIÓN DEL SISTEMA (COLOR: VERDE)
# ============================================================
#@parte comun: update_external_programs

do_system_update() {
    command -v fuser &> /dev/null && { wait_for_apt_lock || return 1; }
    # Tras instalar sin internet, apt busca paquetes en el DVD/USB y falla
    if [ -n "$(debian_cdrom_sources)" ]; then
        log_warning "$(t 'apt usa el DVD/USB de instalación como fuente: se desactiva para poder actualizar')"
        disable_cdrom_sources
    fi
    # Antes de apt update: una clave vencida de un repositorio externo hace fallar la actualización
    keys_renew_now

    echo -e "${GREEN}[1/6] $(t 'Actualizando lista de paquetes...')${NC}"
    apt_update_checked
    if [ $? -eq 1 ]; then
        echo -e "${YELLOW}  $(t 'Revisa tu conexión. Si el error menciona un repositorio externo, quítalo o')${NC}"
        echo -e "${YELLOW}  $(t 'corrígelo en /etc/apt/sources.list.d/ y vuelve a intentar.')${NC}"
        return 1
    fi
    APT_LISTS_FRESH=true

    echo -e "${GREEN}[2/6] $(t 'Actualizando paquetes del sistema...')${NC}"
    criollo_tip
    if ! run_visible "$(t 'Falló la actualización')" sudo env DEBIAN_FRONTEND=noninteractive \
        apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" full-upgrade; then
        # Una instalación cortada a la mitad deja dpkg a medias: se intenta terminarla
        log_warning "$(t 'Intentando reparar paquetes a medio instalar...')"
        run_visible "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a \
            && run_visible "$(t 'Falló la actualización')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install \
            && run_visible "$(t 'Falló la actualización')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" full-upgrade \
            || { apt_update_cleanup; return 1; }
    fi

    echo -e "${GREEN}[3/6] $(t 'Eliminando paquetes huérfanos...')${NC}"
    apt_autoremove_freed

    echo -e "${GREEN}[4/6] $(t 'Limpiando caché de paquetes...')${NC}"
    apt_autoclean_freed

    echo -e "${GREEN}[5/6] $(t 'Apps Flatpak...')${NC}"
    if command -v flatpak &> /dev/null; then
        run_visible "$(t 'No se pudieron actualizar las apps Flatpak')" flatpak update -y --noninteractive
    else
        echo -e "  ${GREEN}✓ $(t 'Flatpak no está instalado')${NC}"
    fi

    echo -e "${GREEN}[6/6] $(t 'Programas instalados por fuera de los repositorios...')${NC}"
    update_external_programs
    apt_update_cleanup
    if $UPDATE_PARTIAL; then
        log_warning "$(t 'Actualización a medias: los repositorios que no respondieron quedaron sin actualizar (prueba más tarde)')"
        return 2
    fi
    log_success "$(t 'Sistema actualizado')"
    [ -f /var/run/reboot-required ] && echo -e "${YELLOW}⚠ $(t 'Hay que reiniciar para terminar la actualización')${NC}"
    return 0
}

# ------------------------------------------------------------
# Subir de versión (opción 1 → 2), como indican las notas de publicación de Debian:
# sistema al día → fuentes oficiales con el nombre de la versión nueva → upgrade sin paquetes nuevos → full-upgrade.
# Solo a la versión estable siguiente (nunca a testing). Las fuentes viejas quedan respaldadas.
# ------------------------------------------------------------

# Nombre de la versión siguiente de Debian
debian_next_codename() {
    case $1 in
        buster) echo bullseye ;;
        bullseye) echo bookworm ;;
        bookworm) echo trixie ;;
        trixie) echo forky ;;
        forky) echo duke ;;
    esac
}

# Cambia el nombre de la versión en las fuentes OFICIALES de Debian (las de *.debian.org), en
# sources.list, *.list y *.sources. Las de terceros no se tocan
debian_sources_switch() {
    local from_cn="$1" to_cn="$2" f etc="${APT_ETC:-/etc/apt}"
    for f in "$etc"/sources.list "$etc"/sources.list.d/*.list; do
        [ -f "$f" ] || continue
        sudo sed -i -E "/^[[:space:]]*deb(-src)?[[:space:]].*debian\.org/ s/([[:space:]])$from_cn([-[:space:]]|\$)/\1$to_cn\2/g" "$f"
    done
    for f in "$etc"/sources.list.d/*.sources; do
        [ -f "$f" ] || continue
        sudo awk -v o="$from_cn" -v n="$to_cn" 'BEGIN { RS = ""; ORS = "\n\n" }
            /URIs:[^\n]*debian\.org/ {
                k = split($0, l, "\n"); s = ""
                for (i = 1; i <= k; i++) { if (l[i] ~ /^Suites:/) gsub(o, n, l[i]); s = s (i > 1 ? "\n" : "") l[i] }
                print s; next }
            { print }' "$f" | sudo tee "$f.nuevo" > /dev/null && sudo mv -f "$f.nuevo" "$f"
    done
}

# Repositorios de terceros (no de debian.org): se avisan
debian_third_party_sources() {
    grep -lsE '^[[:space:]]*deb|^URIs:' "${APT_ETC:-/etc/apt}"/sources.list.d/*.list "${APT_ETC:-/etc/apt}"/sources.list.d/*.sources 2>/dev/null \
        | while read -r f; do grep -q 'debian\.org' "$f" || basename "$f"; done
}

release_upgrade() {
    release_upgrade_header
    local cur stable next backup sim rm_pkgs=() third
    cur=$(debian_codename)
    if ! debian_is_stable; then
        echo -e "${CYAN}ℹ $(t 'Usas Debian testing/sid: se actualiza siempre con la opción 1 (Actualizar paquetes)')${NC}"
        return 0
    fi
    echo -e "${GREEN}🔎 $(t 'Buscando cuál es la versión estable actual de Debian...')${NC}"
    stable=$(curl -fsSL --connect-timeout 5 -m 20 "$(origen debian_estable.url)" 2>/dev/null \
        | sed -n 's/^Codename: //p' | head -n1)
    if [ -z "$stable" ]; then
        log_error "$(t 'No se pudo consultar deb.debian.org (¿sin internet?)')"
        return 1
    fi
    if [ "$cur" = "$stable" ]; then
        echo -e "${GREEN}✓ $(t 'Ya tienes la versión estable más nueva de Debian (%s)' "$cur")${NC}"
        return 0
    fi
    next=$(debian_next_codename "$cur")
    if [ -z "$next" ]; then
        log_error "$(t 'No sé cuál es la versión siguiente a %s' "$cur")"
        return 1
    fi
    echo -e "${GREEN}⬆ $(t 'Se puede subir de') ${BOLD}$cur${NC}${GREEN} a ${BOLD}$next${NC}${GREEN} ($(t 'la estable es %s; se sube de a una versión)' "$stable")${NC}\n"
    release_upgrade_warnings || return 1
    third=$(debian_third_party_sources | tr '\n' ' ')
    [ -n "$third" ] && echo -e "${YELLOW}ℹ $(t 'Repositorios de terceros que no se cambian (actualízalos cuando tengan versión para %s): %s' "$next" "$third")${NC}\n"
    confirm "${GREEN}$(t '¿Subir a Debian %s?' "$next")${NC}" || return 2

    echo -e "${GREEN}[1/5] $(t 'Poniendo el sistema al día...')${NC}"
    do_system_update || { log_error "$(t 'Primero tiene que terminar la actualización normal')"; return 1; }

    echo -e "${GREEN}[2/5] $(t 'Cambiando las fuentes oficiales a %s (respaldo de las actuales)...' "$next")${NC}"
    mkdir -p "$STATE_DIR"
    backup="$STATE_DIR/fuentes-apt-$cur-$(date '+%Y%m%d-%H%M%S').tar.gz"
    sudo tar -czf "$backup" -C /etc/apt sources.list sources.list.d 2>> "$LOG_FILE"
    sudo chown "$(id -u):$(id -g)" "$backup" 2>/dev/null
    debian_sources_switch "$cur" "$next"
    if ! run_visible "$(t 'No se pudo leer el repositorio de %s' "$next")" sudo apt-get update; then
        log_warning "$(t 'Se vuelven las fuentes a %s (no se cambió nada más)' "$cur")"
        # shellcheck disable=SC2024  # el registro es del usuario: se escribe sin sudo
        sudo tar -xzf "$backup" -C /etc/apt && sudo apt-get update >> "$LOG_FILE" 2>&1
        return 1
    fi

    echo -e "${GREEN}[3/5] $(t 'Revisando qué cambia...')${NC}"
    sim=$(LC_ALL=C apt-get -s full-upgrade 2>&1)
    mapfile -t rm_pkgs < <(awk '/^Remv / {print $2}' <<< "$sim")
    echo -e "   $(grep -E '^[0-9]+ upgraded' <<< "$sim")"
    if [ ${#rm_pkgs[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠ $(t 'Se quitan (reemplazados u obsoletos en %s): %s' "$next" "${rm_pkgs[*]}")${NC}"
    fi
    if ! confirm "${GREEN}$(t '¿Seguir con la subida?')${NC}"; then
        log_warning "$(t 'Se vuelven las fuentes a %s (no se cambió nada más)' "$cur")"
        # shellcheck disable=SC2024  # el registro es del usuario: se escribe sin sudo
        sudo tar -xzf "$backup" -C /etc/apt && sudo apt-get update >> "$LOG_FILE" 2>&1
        return 2
    fi

    echo -e "${GREEN}[4/5] $(t 'Subiendo de versión (primero sin paquetes nuevos, como indica Debian)...')${NC}"
    run_visible "$(t 'Falló la primera etapa')" sudo env DEBIAN_FRONTEND=noninteractive \
        apt-get "${APT_OPTS[@]}" upgrade --without-new-pkgs || repair_broken_packages
    echo -e "${GREEN}[5/5] $(t 'Completando la subida (full-upgrade)...')${NC}"
    if ! run_visible "$(t 'Falló la subida de versión')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" full-upgrade; then
        repair_broken_packages
        if ! run_visible "$(t 'Falló la subida de versión')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" full-upgrade; then
            log_error "$(t 'La subida quedó a medias: complétala con la opción 1 → 1 (las fuentes ya apuntan a %s)' "$next")"
            echo -e "${YELLOW}  $(t 'Fuentes anteriores en %s' "$backup")${NC}"
            return 1
        fi
    fi
    run "$(t 'Falló autoremove')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    log_success "$(t 'Subida a Debian %s terminada. Reinicia para usarla (fuentes anteriores en %s)' "$next" "$backup")"
}

system_update() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "🔄 $(t 'ACTUALIZAR SISTEMA')")"
    echo -e "${NC}"

    echo -e "\n${GREEN}📋 $(t 'Se ejecutará:')${NC}"
    [ -f "$KEYS_RENEW_LIST" ] && echo -e "  • $(t 'renovar las claves de los repositorios externos (Spotify, Brave, Edge...)')"
    echo -e "  • sudo apt update"
    echo -e "  • sudo apt full-upgrade -y"
    echo -e "  • sudo apt autoremove --purge -y ($(t 'también los kernels viejos'))"
    echo -e "  • sudo apt autoclean -y"
    echo -e "  • flatpak update $(t '(si está instalado)')"
    echo -e "  • $(t 'Proton-GE y SysMonitorPro nuevos, y SeaMonkey, Android Studio y el tema GTK, si están')"
    echo ""

    if ! confirm "${GREEN}$(t '¿Actualizar el sistema?')${NC}"; then
        return 0
    fi

    do_system_update
    echo ""
    pause
}
#@parte comun: tokyo_color_group write_tokyo_night_colors write_tokyo_night_konsole

THEME_BACKUP="$STATE_DIR/tema-anterior.txt"
#@parte comun: save_theme_value theme_value kde_color_scheme theme_session_env theme_install_pkgs tokyo_icons_ready tokyo_night_wallpaper tokyo_theme_active desktop_theme_menu apply_tokyo_night_full install_tokyo_night_theme datos_tokyo_gtk install_tokyo_night_gnome tokyo_night_qt tokyo_night_gnome_terminal gnome_dark_mode
#@parte comun: periph_available periph_installed periph_install pkgs_reinstall periph_result periph_is_apt periph_usb_list periph_detect periph_show periph_summary periph_printers periph_queue_state periph_printer_driver periph_printer_add periph_printer_fix periph_printer_ready periph_uri_name periph_scanners periph_cameras periph_bluetooth periph_gamepads periph_fingerprint periph_tablets periph_install_detected periph_reinstall datos_periph_pkgs periph_remove periph_remove_printers periph_remove_bluetooth periph_remove_fingerprints periph_remove_support peripherals_menu
#@parte comun: drivers_test install_drivers_tested reinstall_system_drivers
#@parte apt: install_custom_software

# ------------------------------------------------------------
# Desarrollo: compilar APK (SDK de Android), Android Studio y Flatpak
# ------------------------------------------------------------

ANDROID_SDK="$HOME/Android/Sdk"            # La misma carpeta que usa Android Studio
ANDROID_ENV="$HOME/.config/debian-ultimate-tools/android-sdk.sh"
ANDROID_ENV_MARK="# Debian Ultimate Tools: Android SDK"
ANDROID_STUDIO_DIR="/opt/android-studio"
ANDROID_STUDIO_STATE="$STATE_DIR/android-studio.txt"   # "google" o "snap"
ANDROID_STUDIO_DESKTOP="$HOME/.local/share/applications/android-studio.desktop"
FLATPAK_SDK_LIST="$STATE_DIR/flatpak-sdk.txt"
#@parte comun: android_tools_installed
#@parte apt: android_studio_installed
#@parte comun: enough_space check_sum

# JDK que usa Gradle: el 21 si existe en tu Debian, si no el 17
install_jdk() {
    local jdk
    jdk=$(available_pkgs openjdk-21-jdk-headless openjdk-17-jdk-headless | head -n1)
    if [ -z "$jdk" ]; then
        log_error "$(t 'No hay JDK 17 ni 21 en tus repositorios')"
        return 1
    fi
    apt_install_recorded "$jdk" || return 1
    JAVA_HOME_DIR=$(dirname "$(dirname "$(dpkg -L "$jdk" 2>/dev/null | grep -m1 '/bin/javac$')")")
    [ -x "$JAVA_HOME_DIR/bin/javac" ] || { log_error "$(t 'No se encontró el JDK instalado')"; return 1; }
}

# Variables para la terminal: ANDROID_HOME, JAVA_HOME y las herramientas en el PATH
write_android_env() {
    mkdir -p "$(dirname "$ANDROID_ENV")"
    cat > "$ANDROID_ENV" << ENV
# Creado por Debian Ultimate Tools: herramientas para compilar APK
export ANDROID_HOME="$ANDROID_SDK"
export ANDROID_SDK_ROOT="\$ANDROID_HOME"
export JAVA_HOME="\${JAVA_HOME:-$JAVA_HOME_DIR}"
_uut_bt=\$(ls -d "\$ANDROID_HOME"/build-tools/* 2>/dev/null | sort -V | tail -n1)
export PATH="\$ANDROID_HOME/cmdline-tools/latest/bin:\$ANDROID_HOME/platform-tools:\${_uut_bt:+\$_uut_bt:}\$PATH"
unset _uut_bt
ENV
    local rc
    for rc in "$HOME/.bashrc" "$HOME/.profile"; do
        [ -f "$rc" ] || continue
        grep -qF "$ANDROID_ENV_MARK" "$rc" && continue
        echo "[ -f \"$ANDROID_ENV\" ] && . \"$ANDROID_ENV\"  $ANDROID_ENV_MARK" >> "$rc"
    done
}
#@parte comun: android_sdk_packages

install_android_tools() {
    echo -e "${BLUE}🤖 $(t 'Herramientas para compilar APK (sin Android Studio)')${NC}"
    echo -e "${CYAN}  $(t 'Java (JDK) + SDK de Android de Google + adb. Unos 3 GB en %s' "$ANDROID_SDK")${NC}"
    enough_space "$HOME" 4 || return 1
    apt_update
    command -v wget &> /dev/null || apt_install wget || return 1
    install_jdk || return 1
    # Reglas para que Linux reconozca el celular por USB (adb sin sudo) y unzip para el SDK
    apt_install_recorded android-sdk-platform-tools-common unzip || return 1
    getent group plugdev > /dev/null && ! id -nG | grep -qw plugdev \
        && run "$(t 'No se pudo dar permiso al USB')" sudo usermod -aG plugdev "$USER"

    if ! android_tools_installed; then
        local xml url sum tmp
        echo -e "${BLUE}⬇ $(t 'Buscando la última versión de las herramientas de Google...')${NC}"
        # La misma lista que usa sdkmanager: dice el archivo y su suma de comprobación
        xml=$(wget -qO- "${ORIGEN[android_sdk.lista]}" 2>> "$LOG_FILE")
        read -r sum url < <(awk '
            /<remotePackage path="cmdline-tools;latest">/ { on = 1 }
            on && /<checksum/ { c = $0; gsub(/.*">|<\/checksum>.*/, "", c) }
            on && /<url>/ { u = $0; gsub(/.*<url>|<\/url>.*/, "", u); if (u ~ /linux/) { print c, u; exit } }
            on && /<\/remotePackage>/ { on = 0 }' <<< "$xml")
        if [[ ! "$url" =~ ^${ORIGEN[android_sdk.patron]}$ ]]; then
            log_error "$(t 'No se pudo consultar la versión de las herramientas de Google (¿sin internet?)')"
            return 1
        fi
        tmp=$(mktemp -d)
        echo -e "${BLUE}⬇ $(t 'Descargando %s...' "$url")${NC}"
        if ! wget -q --show-progress -O "$tmp/tools.zip" "$(origen android_sdk.base archivo="$url")" \
            || ! check_sum "$tmp/tools.zip" "$sum"; then
            log_error "$(t 'La descarga de las herramientas de Google falló o llegó dañada')"
            rm -rf "$tmp"
            return 1
        fi
        mkdir -p "$ANDROID_SDK/cmdline-tools"
        rm -rf "$ANDROID_SDK/cmdline-tools/latest"
        if ! unzip -q "$tmp/tools.zip" -d "$tmp" || ! mv "$tmp/cmdline-tools" "$ANDROID_SDK/cmdline-tools/latest"; then
            log_error "$(t 'No se pudieron descomprimir las herramientas de Google')"
            rm -rf "$tmp"
            return 1
        fi
        rm -rf "$tmp"
    fi

    export JAVA_HOME="$JAVA_HOME_DIR"
    local sdkm="$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" pkgs
    # Las licencias del SDK son de Google: las lee y las acepta el usuario, el script no lo hace por él
    if [ ! -s "$ANDROID_SDK/licenses/android-sdk-license" ]; then
        if $AUTO_MODE; then
            log_error "$(t 'Las licencias del SDK de Android deben aceptarse a mano: usa esta opción desde el menú')"
            return 1
        fi
        echo -e "${YELLOW}📜 $(t 'Licencias del SDK de Android (de Google, no de este script)')${NC}"
        echo "   $(t 'A continuación se muestra cada licencia. Léela y escribe '\''y'\'' para aceptarla')"
        echo "   $(t 'o '\''N'\'' para rechazarla. Sin aceptarlas no se puede instalar el SDK.')"
        echo "   $(t 'Texto completo: https://developer.android.com/studio/terms')"
        "$sdkm" --sdk_root="$ANDROID_SDK" --licenses < /dev/tty
        if [ ! -s "$ANDROID_SDK/licenses/android-sdk-license" ]; then
            log_error "$(t 'No se aceptaron las licencias del SDK de Android: no se instala nada')"
            return 1
        fi
        log_success "$(t 'Licencias del SDK aceptadas por ti')"
    fi
    read -r -a pkgs <<< "$(android_sdk_packages)"
    if [ ${#pkgs[@]} -lt 3 ]; then
        log_error "$(t 'No se pudo leer la lista de paquetes del SDK (detalles en %s)' "$LOG_FILE")"
        return 1
    fi
    echo -e "${BLUE}⬇ $(t 'Instalando %s...' "${pkgs[*]}")${NC}"
    run_visible "$(t 'No se pudo instalar el SDK de Android')" "$sdkm" --sdk_root="$ANDROID_SDK" "${pkgs[@]}" || return 1
    # Si ya estaba instalado, se actualiza todo lo que tenga versión nueva (también el NDK)
    echo -e "${BLUE}🔄 $(t 'Actualizando los paquetes del SDK que ya tenías...')${NC}"
    run "$(t 'No se pudo actualizar el SDK')" "$sdkm" --sdk_root="$ANDROID_SDK" --update
    write_android_env
    mkdir -p "$STATE_DIR"
    log_success "$(t 'Listo para compilar APK (Android %s, %s)' "${pkgs[1]#platforms;android-}" "${pkgs[2]}")"
    echo ""
    echo "  $(t '📖 CÓMO COMPILAR UN APK (abre una terminal NUEVA para que tome las variables)')"
    echo "     $(t 'cd carpeta-de-tu-proyecto')"
    echo '     ./gradlew assembleDebug        → app/build/outputs/apk/debug/app-debug.apk'
    echo "     $(t './gradlew assembleRelease      → APK para publicar (hay que firmarlo)')"
    echo ""
    echo "  $(t '🧩 PROYECTOS CON VARIANTES (por ejemplo, Telegram y sus derivados):')"
    echo "     $(t './gradlew tasks                → lista todo lo que se puede compilar')"
    echo "     $(t './gradlew :modulo:tasks        → solo las de un módulo (busca assemble...)')"
    echo "     $(t 'El APK queda en <módulo>/build/outputs/apk/<variante>/')"
    echo ""
    echo "  $(t '⚙️ NDK Y CMAKE (proyectos con código C/C++): no hace falta instalarlos a mano.')"
    echo "     $(t 'Como las licencias ya están aceptadas, Gradle baja solo la versión exacta')"
    echo "     $(t 'que pide el proyecto (ndkVersion) la primera vez que compilas.')"
    echo ""
    echo "  $(t '🔄 ACTUALIZAR: vuelve a usar esta opción (actualiza el SDK). Tu proyecto:')"
    echo "     $(t 'git pull  y compila de nuevo.')"
    echo ""
    echo "  $(t '🔑 FIRMAR (para compartir o publicar): crea tu clave UNA vez y guárdala bien;')"
    echo "     $(t 'si la pierdes no podrás actualizar tu app:')"
    echo '     keytool -genkey -v -keystore mi-clave.jks -alias mi-app -keyalg RSA -validity 10000'
    echo '     apksigner sign --ks mi-clave.jks app-release-unsigned.apk'
    echo ""
    echo "  $(t '📱 PROBAR EN TU CELULAR: activa "Depuración USB" (Ajustes → Opciones de')"
    echo "     $(t 'desarrollador), conéctalo y: adb install app-debug.apk')"
    echo "     $(t '(cierra sesión y vuelve a entrar la primera vez para el permiso del USB)')"
}
#@parte comun: check_kvm
#@parte apt: install_android_studio_google

install_android_studio_snap() {
    if ! command -v snap &> /dev/null || [ -f /etc/apt/preferences.d/nosnap.pref ]; then
        log_error "$(t 'Snap no está instalado (Debian no lo trae: sudo apt install snapd), o usa la versión de Google')"
        return 1
    fi
    echo -e "${BLUE}⬇ $(t 'Instalando el snap de Android Studio (más de 1 GB)...')${NC}"
    run_visible "$(t 'No se pudo instalar el snap de Android Studio')" sudo snap install android-studio --classic || return 1
    mkdir -p "$STATE_DIR"
    echo snap > "$ANDROID_STUDIO_STATE"
    log_success "$(t 'Android Studio instalado (snap: se actualiza solo)')"
}
#@parte apt: install_android_studio remove_android install_flatpak
#@parte comun: flatpak_latest_branch
#@parte apt: install_flatpak_builder
#@parte comun: remove_flatpak_sdks

# ------------------------------------------------------------
# Respaldos: antes de borrar algo que no se puede recuperar
# ------------------------------------------------------------

BACKUP_DIR="$HOME/respaldos-debian-ultimate-tools"
#@parte comun: make_backup

# ------------------------------------------------------------
# Docker: compilar con el Dockerfile de un proyecto (SDK, NDK... ya listos adentro)
# ------------------------------------------------------------

DOCKER_PKGS=(docker.io docker-buildx docker-compose)
#@parte comun: docker_installed

install_docker() {
    echo -e "${BLUE}🐳 $(t 'DOCKER - compilar con el Dockerfile de un proyecto')${NC}"
    echo -e "${CYAN}  $(t 'Un Dockerfile es una receta: Docker arma un "contenedor" con todo lo que el proyecto')${NC}"
    echo -e "${CYAN}  $(t 'necesita (SDK, NDK, versiones exactas...) sin instalarlo en tu sistema.')${NC}"
    echo -e "${CYAN}  $(t 'Sirve también en un VPS sin escritorio.')${NC}\n"

    # Otras instalaciones de Docker chocan con la de Debian
    if [ -n "$(installed_pkgs docker-ce)" ]; then
        log_info "$(t 'Ya tienes Docker de docker.com (docker-ce): no se instala el de Debian')"
    elif snap list docker &> /dev/null; then
        log_error "$(t 'Tienes Docker en snap: chocaría con el de Debian. Quítalo antes con: sudo snap remove docker')"
        return 1
    else
        # Si había configuración de un Docker anterior, se respalda antes de tocar nada
        sudo test -d /etc/docker && make_backup docker-config /etc/docker
        apt_update
        local pkgs=()
        mapfile -t pkgs < <(available_pkgs "${DOCKER_PKGS[@]}")
        if ! printf '%s\n' "${pkgs[@]}" | grep -qx docker.io; then
            log_error "$(t 'Tus repositorios no tienen el paquete docker.io')"
            return 1
        fi
        apt_install_recorded "${pkgs[@]}" || return 1
    fi
    run "$(t 'No se pudo iniciar Docker')" sudo systemctl enable --now docker.service docker.socket || return 1
    log_success "$(t 'Docker instalado y en marcha')"

    # Usar docker sin sudo: cómodo, pero ese grupo equivale a ser administrador
    if ! id -nG | grep -qw docker; then
        echo -e "\n${YELLOW}ℹ $(t 'Para usar docker sin escribir sudo, tu usuario entra al grupo '\''docker'\''.')${NC}"
        echo -e "${YELLOW}  $(t 'Ojo: quien está en ese grupo tiene poder de administrador en la PC. En tu PC o')${NC}"
        echo -e "${YELLOW}  $(t 'en tu VPS personal está bien; en un servidor compartido, mejor usar sudo docker.')${NC}"
        if confirm "${BLUE}$(t '¿Usar docker sin sudo?')${NC}"; then
            run "$(t 'No se pudo agregar al grupo docker')" sudo usermod -aG docker "$USER" \
                && log_success "$(t 'Listo (cierra sesión y vuelve a entrar, o en un VPS sal y vuelve a conectarte)')"
        fi
    fi
    echo ""
    echo "  $(t '📖 COMPILAR UN PROYECTO QUE TRAE DOCKERFILE (por ejemplo, una app de Android)')"
    echo "     $(t 'cd carpeta-del-proyecto')"
    echo "     $(t 'docker build -t mi-compilador .                    → arma el contenedor (la 1.ª vez tarda)')"
    echo "     $(t 'docker run --rm -v "$PWD":/home/source mi-compilador → compila (la ruta /home/source')"
    echo "                                                           $(t 'la indica el README del proyecto)')"
    echo "     $(t 'El APK queda en la carpeta del proyecto, como si lo hubieras compilado sin Docker.')"
    echo ""
    echo "  $(t '🔄 ACTUALIZAR: git pull y vuelve a ejecutar los 2 comandos.')"
    echo "  $(t '🧹 LIBERAR ESPACIO: docker system df  (ver)  ·  docker system prune  (borrar lo que sobra)')"
}
#@parte comun: docker_usage remove_docker
#@parte apt: docker_remove_programs docker_nuclear dev_nuclear migrate_snap_profiles install_firefox_deb firefox_mozilla_installed remove_mozilla_repo firefox_nosnap_installed install_firefox

BRAVE_KEYRING="/usr/share/keyrings/brave-browser-archive-keyring.gpg"
BRAVE_LIST="/etc/apt/sources.list.d/brave-browser-release.list"
#@parte apt: brave_installed install_brave

# Chromium sin Snap
CHROMIUM_FLATPAK=org.chromium.Chromium
#@parte apt: chromium_flatpak_installed chromium_deb_installed chromium_installed install_chromium_flatpak

install_chromium() {
    echo -e "${BLUE}🌐 $(t 'Chromium (la base libre de Chrome, sin cuenta de Google)')${NC}"
    if chromium_installed; then
        echo -e "  ${GREEN}✓ $(t 'Chromium ya está instalado')${NC}"
        return 0
    fi
    # Debian lo tiene en sus repositorios oficiales (con parches de seguridad de Debian)
    apt_update
    if apt_install_recorded chromium; then
        record_installed chromium "repositorios oficiales de Debian"
        log_success "$(t 'Chromium instalado (se actualiza con el sistema)')"
        return 0
    fi
    confirm "${BLUE}$(t '¿Instalar Chromium desde Flathub?')${NC}" && install_chromium_flatpak
}

# ============================================================
# OPCIÓN 7: SOFTWARE OPCIONAL (COLOR: AZUL)
# ============================================================

# ------------------------------------------------------------
# Más navegadores: Microsoft Edge, Tor Browser y SeaMonkey
# ------------------------------------------------------------
EDGE_KEYRING="/usr/share/keyrings/microsoft-edge.gpg"
EDGE_LIST="/etc/apt/sources.list.d/microsoft-edge.list"
#@parte apt: setup_edge_repo

# Tor Browser: torbrowser-launcher (repositorios oficiales) baja el navegador del sitio de Tor y
# verifica su firma; se actualiza solo. Si la distro no lo tiene (Debian sin contrib), desde Flathub.
TOR_FLATPAK=org.torproject.torbrowser-launcher
#@parte apt: tor_installed install_tor

# Tor, el servicio (sin navegador): del repositorio oficial de Tor Project, o el de la distribución
TOR_KEYRING="/usr/share/keyrings/torproject.gpg"
TOR_LIST="/etc/apt/sources.list.d/torproject.list"
#@parte apt: tor_service_installed setup_tor_repo install_tor_servicio
#@parte comun: tor_service_started

# SeaMonkey (navegador, correo, editor HTML y chat de la comunidad de Mozilla): no está en los
# repositorios de ninguna distribución, se baja la versión oficial a /opt/seamonkey
SEAMONKEY_DIR="/opt/seamonkey"
SEAMONKEY_PAGE=${ORIGEN[seamonkey.pagina]}
#@parte comun: seamonkey_installed install_seamonkey remove_seamonkey
#@parte apt: install_torbrowser_launcher

select_optional_software() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "📦 $(t 'SOFTWARE OPCIONAL')")"
    echo -e "${NC}"

#@textos 2
    local software=(
        "firefox|🦊 Firefox (el de Mozilla, sin Snap)"
        "google-chrome-stable|🌐 Google Chrome"
        "chromium|🌐 Chromium (Chrome libre, de los repositorios de Debian)"
        "brave|🦁 Brave (con bloqueo de anuncios)"
        "microsoft-edge-stable|🌐 Microsoft Edge (navegador de Microsoft)"
        "torbrowser-launcher|🧅 Tor Browser (navegación anónima por la red Tor)"
        "tor-servicio|🧅 Tor, el servicio (la red Tor para otros programas, sin navegador)"
        "seamonkey|🐒 SeaMonkey (navegador, correo y editor HTML)"
        "telegram-desktop|📱 Telegram"
        "discord|🎮 Discord"
        "filezilla|📁 Cliente FTP/SFTP"
        "telnet|📞 Telnet (cliente: conectarse a otros equipos o probar puertos)"
        "code|📝 Visual Studio Code"
        "virt-manager|🖥️ Máquinas virtuales (virt-manager/KVM; VirtualBox no está en Debian)"
        "python3|🐍 Python 3"
        "python3-pip|📦 PIP"
        "python3-venv|📦 Entornos virtuales"
        "git|📚 Git"
        "curl|🌐 CURL"
        "wget|⬇️ Wget"
        "htop|📊 HTOP"
        "fastfetch|🖥️ Fastfetch"
        "timeshift|⏰ Timeshift"
        "gparted|💾 GParted"
        "vim|⌨️ Vim"
        "steam|🎮 Steam (con Proton para juegos de Windows)"
        "wine|🍷 Wine + winetricks (programas y juegos de Windows fuera de Steam)"
        "proton-ge|🍷 Proton-GE (Proton de la comunidad, más compatible)"
        "spotify|🎵 Spotify"
        "obs-studio|🎥 OBS Studio"
        "emojier|😊 Selector de emojis"
        "qrca|📱 Generador de códigos QR"
        "android-tools|🤖 Compilar APK: Java + SDK Android + adb (~3 GB)"
        "android-studio|🤖 Android Studio con emulador (Google o Snap, ~10 GB)"
        "flatpak|📦 Flatpak + Flathub: instalar apps Flatpak"
        "flatpak-builder|🛠️ Compilar Flatpaks: flatpak-builder + el SDK que elijas"
        "docker|🐳 Docker + Compose (compilar con el Dockerfile)"
    )

    # Se marca lo que ya está instalado para no reinstalarlo por error
    local installed=() entries=() app pkg
    mapfile -t installed < <(installed_pkgs "${software[@]%%|*}" spotify-client kdeplasma-addons)
    steam_installed && installed+=(steam)
    [ -n "$(ls -d "$(steam_dir)"/compatibilitytools.d/GE-Proton* 2>/dev/null)" ] && installed+=(proton-ge)
    android_tools_installed && installed+=(android-tools)
    android_studio_installed && installed+=(android-studio)
    docker_installed && installed+=(docker)
    firefox_nosnap_installed && installed+=(firefox)
    brave_installed && installed+=(brave)
    tor_installed && installed+=(torbrowser-launcher)
    tor_service_installed && installed+=(tor-servicio)
    seamonkey_installed && installed+=(seamonkey)
    chromium_installed && installed+=(chromium)
    # Los que se instalaron desde Flathub porque no estaban en los repositorios
    local fb
    if command -v flatpak &> /dev/null; then
        for fb in "${FLATHUB_FALLBACK[@]}"; do
            flatpak info "${fb#*|}" &> /dev/null && installed+=("${fb%%|*}")
        done
    fi
    for app in "${software[@]}"; do
        pkg=${app%%|*}
        case $pkg in
            spotify) pkg=spotify-client ;;
            emojier) pkg=kdeplasma-addons ;;
        esac
        if printf '%s\n' "${installed[@]}" | grep -qx -- "$pkg"; then
            entries+=("${app} (ya instalado)")
        else
            entries+=("$app")
        fi
    done

    SELECTED_OPTIONAL=()
    if checklist_select "$(t 'Software opcional')" "$(t 'Marca los programas que quieres INSTALAR')" "${entries[@]}"; then
        SELECTED_OPTIONAL=("${CHOSEN[@]}")
    fi
    clear

    if [ ${#SELECTED_OPTIONAL[@]} -gt 0 ]; then
        echo -e "${BLUE}📋 $(t 'Se instalarán:')${NC}"
        printf "  ${BLUE}•${NC} %s\n" "${SELECTED_OPTIONAL[@]}"
        echo ""
    else
        echo -e "${YELLOW}ℹ $(t 'No seleccionaste ningún programa')${NC}"
    fi

    if [ ${#SELECTED_OPTIONAL[@]} -gt 0 ]; then
        echo ""
        if confirm "${BLUE}$(t '¿Instalar los %s programas seleccionados?' "${#SELECTED_OPTIONAL[@]}")${NC}"; then
            install_optional_with_progress "${SELECTED_OPTIONAL[@]}"
        fi
    fi

    pause
}
#@parte apt: core_pkgs_removed_by

# En Debian los metapaquetes del escritorio (task-kde-desktop, kde-standard, gnome-core...)
# DEPENDEN de las apps: al quitar una app se van también ellos, y después "apt autoremove"
# borraría todo lo que solo ellos sostenían (medio escritorio). Antes de quitar nada, se
# marca como instalado a mano lo que quedaría huérfano por culpa de esta eliminación.
protect_from_autoremove() {
    local before after direct orphaned=()
    before=$(LC_ALL=C apt-get -s autoremove 2>/dev/null | awk '/^Remv / {print $2}' | sort -u)
    direct=$(LC_ALL=C apt-get -s purge "$@" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' | sort -u)
    after=$(LC_ALL=C apt-get -s purge --auto-remove "$@" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' | sort -u)
    mapfile -t orphaned < <(comm -23 <(echo "$after") <(printf '%s\n%s\n' "$direct" "$before" | sort -u) | sed '/^$/d')
    [ ${#orphaned[@]} -gt 0 ] || return 0
    run "$(t 'No se pudieron proteger los paquetes del escritorio')" sudo apt-mark manual "${orphaned[@]}" \
        && echo -e "  ${CYAN}🛡 $(t 'Protegidos %s paquetes del escritorio para que no se borren solos' "${#orphaned[@]}")${NC}"
}

remove_apps_with_progress() {
    local installed=() safe=() app core extra=()

    echo ""
    echo -e "${CYAN}══════════════════════════════════════════════════════════════════${NC}"
    mapfile -t installed < <(installed_pkgs "$@")
    if ! $AUTO_MODE; then
        for app in "$@"; do
            printf '%s\n' "${installed[@]}" | grep -qx -- "$app" || echo -e "  ${YELLOW}⚠ $(t 'No instalado: %s' "$app")${NC}"
        done
    fi

    # Ninguna app se quita si arrastra el escritorio, la sesión, la red, el sonido...
    for app in "${installed[@]}"; do
        core=$(core_pkgs_removed_by "$app" | tr '\n' ' ')
        if [ -n "$core" ]; then
            echo -e "  ${RED}🛡 $(t 'No se quita %s: arrastraría piezas esenciales del sistema (%s)' "$app" "${core% }")${NC}"
        else
            safe+=("$app")
        fi
    done
    installed=("${safe[@]}")

    # Lo que apt quitaría además por dependencias
    if [ ${#installed[@]} -gt 0 ]; then
        mapfile -t extra < <(LC_ALL=C apt-get -s purge "${installed[@]}" 2>/dev/null \
            | awk '/^(Purg|Remv) / {print $2}' | grep -vxF -f <(printf '%s\n' "${installed[@]}"))
        if [ ${#extra[@]} -gt 0 ]; then
            echo -e "${YELLOW}⚠ $(t 'También se quitarán porque dependen de ellas:')${NC}"
            print_pkgs_described "${extra[@]}"
            if ! $AUTO_MODE && ! confirm "${CYAN}$(t '¿Continuar igualmente?')${NC}"; then
                echo -e "${YELLOW}ℹ $(t 'Cancelado: no se eliminó nada')${NC}"
                return 0
            fi
        fi
    fi

    # De qué programa (paquete fuente) es cada app: después se quita lo que quedó sin uso de esos programas
    local app_sources
    app_sources=$(pkg_sources "${installed[@]}")

    if [ ${#installed[@]} -gt 0 ]; then
        protect_from_autoremove "${installed[@]}"
        echo -e "${CYAN}🗑 $(t 'Eliminando %s aplicaciones en una sola operación...' "${#installed[@]}")${NC}"
        if purge_and_record "${installed[@]}"; then
            for app in "${installed[@]}"; do
                echo -e "  ${GREEN}✓ $(t 'Eliminado: %s' "$app")${NC}"
            done
        else
            log_warning "$(t 'Reintentando una por una...')"
            for app in "${installed[@]}"; do
                if purge_and_record "$app" > /dev/null; then
                    echo -e "  ${GREEN}✓ $(t 'Eliminado: %s' "$app")${NC}"
                else
                    echo -e "  ${RED}✗ $(t 'No se pudo eliminar: %s' "$app")${NC}"
                fi
            done
        fi
    fi

    # El resto de cada programa: p. ej. "vlc" es solo el ícono del menú; el programa (vlc-bin) y sus
    # complementos son otros paquetes. Se quitan solo los que son del mismo programa Y quedaron sin uso
    # (nunca lo que sostenía el escritorio: eso no es del mismo programa)
    if [ ${#installed[@]} -gt 0 ]; then
        local orphans=()
        mapfile -t orphans < <(app_leftovers "$app_sources")
        if [ ${#orphans[@]} -gt 0 ]; then
            echo -e "${CYAN}🧹 $(t 'Quedaron sin uso (eran parte de esas apps) y se quitan: %s' "${orphans[*]}")${NC}"
            purge_and_record "${orphans[@]}" > /dev/null
        fi
        # Comprobación: ¿quedó alguna instalada?
        local left=()
        mapfile -t left < <(installed_pkgs "${installed[@]}" "${orphans[@]}")
        if [ ${#left[@]} -gt 0 ]; then
            echo -e "  ${RED}✗ $(t 'Siguen instaladas: %s (motivo en %s)' "${left[*]}" "$LOG_FILE")${NC}"
        else
            echo -e "  ${GREEN}🧪 ✓ $(t 'Comprobado: ya no están instaladas')${NC}"
        fi
    fi

    echo -e "${CYAN}══════════════════════════════════════════════════════════════════${NC}"
    $AUTO_MODE || echo -e "${CYAN}ℹ $(t 'Para quitar los íconos del escritorio o del panel usa la opción %s' "$(menu_n accesos)")${NC}"
    echo ""
}
#@parte apt: setup_spotify_repo install_wine datos_flathub_fallback flathub_fallback_id install_flathub_apps

# Instala todo en una sola operación de apt. Los .deb externos (VSCode, Chrome,
# Discord) se descargan en paralelo mientras se actualiza la lista de paquetes.
install_optional_with_progress() {
    local repo=() deb_names=() deb_urls=() pids=() debs=() failed=() app i
    local repo_changed=false tmp want_steam=false want_wine=false want_ge=false want_extra=() flathub_apps=() fp
    tmp=$(mktemp -d)
    chmod 755 "$tmp"

    echo -e "${BLUE}📦 $(t 'Instalando software...')${NC}"
    command -v wget &> /dev/null || { apt_update; apt_install wget; }

    for app in "$@"; do
        case $app in
            "code") deb_names+=(code); deb_urls+=("${ORIGEN[vscode.url]}") ;;
            "fastfetch")
                # No está en los repositorios de Debian 12 y anteriores: .deb oficial del proyecto
                if [ -n "$(available_pkgs fastfetch)" ]; then
                    repo+=(fastfetch)
                else
                    local ff_arch
                    ff_arch=$(dpkg --print-architecture)
                    [ "$ff_arch" = "arm64" ] && ff_arch=aarch64
                    deb_names+=(fastfetch)
                    deb_urls+=("$(origen fastfetch.deb arch="$ff_arch")")
                fi ;;
            "google-chrome-stable") deb_names+=(google-chrome-stable); deb_urls+=("${ORIGEN[chrome.url]}") ;;
            "discord") deb_names+=(discord); deb_urls+=("${ORIGEN[discord.url]}") ;;
            "spotify")
                if setup_spotify_repo; then
                    repo+=(spotify-client)
                    repo_changed=true
                else
                    failed+=(spotify)
                fi ;;
            # Plasma 6 (KDE neon, versiones nuevas): kdeplasma-addons; Plasma 5 (Ubuntu 24.04): plasma-widgets-addons
            "emojier")
                if [ -n "$(available_pkgs kdeplasma-addons)" ]; then repo+=(kdeplasma-addons); else repo+=(plasma-widgets-addons); fi ;;
            "microsoft-edge-stable")
                if setup_edge_repo; then
                    repo+=(microsoft-edge-stable)
                    repo_changed=true
                else
                    failed+=(microsoft-edge)
                fi ;;
            # Necesitan pasos propios (32 bits, verificación): se instalan al final
            "steam") want_steam=true ;;
            "wine") want_wine=true ;;
            "proton-ge") want_ge=true ;;
            # Descargas grandes con pasos propios: van al final, en este orden
            "android-tools"|"android-studio"|"flatpak"|"flatpak-builder"|"docker"|"firefox"|"brave"|"chromium"|"torbrowser-launcher"|"tor-servicio"|"seamonkey") want_extra+=("$app") ;;
            *) repo+=("$app") ;;
        esac
    done

    for i in "${!deb_urls[@]}"; do
        echo -e "${BLUE}  ⬇ $(t 'Descargando %s...' "${deb_names[$i]}")${NC}"
        wget -qO "$tmp/${deb_names[$i]}.deb" "${deb_urls[$i]}" >> "$LOG_FILE" 2>&1 &
        pids+=($!)
    done

    if $repo_changed; then
        apt_update force
    else
        apt_update
    fi

    # Paquetes que no existen en tus repositorios: se avisan sin romper el resto
    if [ ${#repo[@]} -gt 0 ]; then
        local available=() missing
        mapfile -t available < <(available_pkgs "${repo[@]}" | sort -u)
        for app in "${repo[@]}"; do
            if ! printf '%s\n' "${available[@]}" | grep -qx -- "$app"; then
                fp=$(flathub_fallback_id "$app")
                if [ -n "$fp" ]; then
                    echo -e "${YELLOW}ℹ $(t '%s no está en tus repositorios: se instala desde Flathub (%s, versión oficial)' "$app" "$fp")${NC}"
                    flathub_apps+=("$fp")
                else
                    log_error "$(t 'No disponible en tus repositorios: %s' "$app")"
                    failed+=("$app")
                fi
            fi
        done
        repo=("${available[@]}")
    fi

    for i in "${!pids[@]}"; do
        if wait "${pids[$i]}" && [ -s "$tmp/${deb_names[$i]}.deb" ]; then
            chmod 644 "$tmp/${deb_names[$i]}.deb"
            debs+=("$tmp/${deb_names[$i]}.deb")
        else
            fp=$(flathub_fallback_id "${deb_names[$i]}")
            if [ -n "$fp" ]; then
                echo -e "${YELLOW}ℹ $(t 'No se pudo descargar %s: se instala desde Flathub (%s)' "${deb_names[$i]}" "$fp")${NC}"
                flathub_apps+=("$fp")
            else
                log_error "$(t 'No se pudo descargar %s' "${deb_names[$i]}")"
                failed+=("${deb_names[$i]}")
            fi
        fi
    done

    local all=("${repo[@]}" "${debs[@]}")
    if [ ${#all[@]} -gt 0 ]; then
        echo -e "${BLUE}📦 $(t 'Instalando %s paquetes en una sola operación...' "${#all[@]}")${NC}"
        if apt_install_recorded "${all[@]}"; then
            for app in "${all[@]}"; do
                echo -e "  ${GREEN}✓ $(t 'Instalado: %s' "$(basename "$app" .deb)")${NC}"
            done
        else
            log_warning "$(t 'Reintentando uno por uno...')"
            for app in "${all[@]}"; do
                if apt_install_recorded "$app" > /dev/null; then
                    echo -e "  ${GREEN}✓ $(t 'Instalado: %s' "$(basename "$app" .deb)")${NC}"
                else
                    failed+=("$(basename "$app" .deb)")
                fi
            done
        fi
    fi
    rm -rf "$tmp"

    if [ ${#flathub_apps[@]} -gt 0 ]; then
        install_flathub_apps "${flathub_apps[@]}" || failed+=("${flathub_apps[@]}")
    fi
    if $want_steam; then install_steam || failed+=(steam); fi
    if $want_wine; then install_wine || failed+=(wine); fi
    if $want_ge; then install_proton_ge || failed+=(proton-ge); fi
    for app in firefox brave chromium torbrowser-launcher tor-servicio seamonkey android-tools android-studio flatpak flatpak-builder docker; do
        [[ " ${want_extra[*]} " == *" $app "* ]] || continue
        # flatpak-builder ya instala Flatpak si hace falta
        [ "$app" = flatpak ] && [[ " ${want_extra[*]} " == *" flatpak-builder "* ]] && continue
        echo ""
        "install_${app//-/_}" || failed+=("$app")
    done

    if [ ${#failed[@]} -gt 0 ]; then
        log_error "$(t 'No se pudieron instalar: %s' "${failed[*]}")"
        return 1
    fi
}

# ============================================================
# OPCIÓN 11: REVERTIR CAMBIOS (COLOR: ROJO)
# ============================================================

# Instala los paquetes que falten; si el lote falla, los intenta uno a uno
install_missing_pkgs() {
    local available=() missing=() failed=() p
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t available < <(available_pkgs $(printf '%s\n' "$@" | sort -u) | sort -u)
    [ ${#available[@]} -gt 0 ] && mapfile -t missing < <(comm -23 \
        <(printf '%s\n' "${available[@]}") <(installed_pkgs "${available[@]}" | sort -u))

    if [ ${#missing[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ $(t 'Todos los paquetes de %s ya están instalados' "${FLAVOR_NAME}")${NC}"
        return 0
    fi
    echo -e "  ${RED}📦 $(t 'Instalando %s paquetes: %s' "${#missing[@]}" "${missing[*]}")${NC}"
    if apt_install "${missing[@]}"; then
        log_success "$(t 'Paquetes reinstalados')"
        return 0
    fi

    log_warning "$(t 'Reintentando los paquetes uno a uno...')"
    for p in "${missing[@]}"; do
        apt_install "$p" > /dev/null || failed+=("$p")
    done
    if [ ${#failed[@]} -gt 0 ]; then
        log_error "$(t 'No se pudieron reinstalar: %s' "${failed[*]}")"
        return 1
    fi
    log_success "$(t 'Paquetes reinstalados')"
}
#@parte comun: restore_theme

revert_changes() {
    clear
    echo -e "${RED}${BOLD}"
    box_title "$(box_line "⏪ $(t 'REVERTIR A LA INSTALACIÓN ORIGINAL')")"
    echo -e "${NC}"
    echo -e "${CYAN}🐧 $(t 'Detectado: %s (%s)' "${FLAVOR_NAME}" "${DESKTOP_NAME}")${NC}"

    local removed_count=0
    [ -f "$REMOVED_LIST" ] && removed_count=$(wc -l < "$REMOVED_LIST")

    echo -e "\n${RED}📋 $(t 'Esto hará:')${NC}"
    [ -n "$FLAVOR_META" ] && echo -e "  • $(t 'Reinstalar %s y todas las apps de tu escritorio' "${FLAVOR_META}")"
    [ "$removed_count" -gt 0 ] && echo -e "  • $(t 'Reinstalar los %s paquetes eliminados con este script' "$removed_count")"
    if has_desktop; then
        echo -e "  • $(t 'Restaurar los accesos directos del escritorio y del panel')"
        echo -e "  • $(t 'Restaurar el tema del escritorio (si el script lo cambió)')"
    fi
    echo -e "  • $(t 'Volver a los valores de fábrica los ajustes del script (RAM, DNS, ZRAM, energía...)')"
    echo -e "\n${YELLOW}ℹ $(t 'No cambia el kernel (opción %s), los repositorios (opción %s) ni el arranque (opción %s).' "$(menu_n kernel)" "$(menu_n configurar)" "$(menu_n arranque)")${NC}"
    echo -e "${YELLOW}  $(t 'Los programas que instaló el script se quitan desde la opción %s.' "$(menu_n deshacer)")${NC}\n"

    if ! confirm "${RED}⚠ $(t '¿Revertir a la instalación original?')${NC}"; then
        return 0
    fi

    echo -e "${RED}[1/3] $(t 'Reinstalando paquetes...')${NC}"
    apt_update
    local pkgs=()
    if [ -n "$FLAVOR_META" ]; then
        mapfile -t pkgs < <(flavor_meta_pkgs)
        pkgs+=("$FLAVOR_META")
    fi
    [ -f "$REMOVED_LIST" ] && mapfile -t -O "${#pkgs[@]}" pkgs < "$REMOVED_LIST"
    if [ ${#pkgs[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ $(t 'No hay paquetes que reinstalar')${NC}"
    elif install_missing_pkgs "${pkgs[@]}"; then
        rm -f "$REMOVED_LIST"
    fi

    echo -e "${RED}[2/3] $(t 'Restaurando escritorio...')${NC}"
    if has_desktop; then
        restore_desktop_shortcuts
        restore_panel_launchers
        restore_theme
    else
        echo -e "  ${GREEN}✓ $(t 'Sin escritorio: no hay accesos ni tema que restaurar')${NC}"
    fi

    echo -e "${RED}[3/3] $(t 'Restaurando ajustes y limpiando configuraciones...')${NC}"
    restore_all_tweaks
    rm -rf ~/.config/alacritty
    rm -f "$HOME/.config/environment.d/90-mangohud.conf"

    echo ""
    echo -e "${GREEN}✓ $(t '%s revertido a su estado original' "${FLAVOR_NAME}")${NC}"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para completar')${NC}"
    pause
}
#@parte arranque: datos_boot_root boot_os_value boot_has_cmd on_target boot_detect boot_find_esp boot_find_efi_id grub_available grub_required grub_uses_bls grub_update grub_set_default grub_editenv_list grub_probe grub_packages boot_pkg_supported
#@parte apt: boot_pkg_installed boot_pkg_install boot_pkg_reinstall
#@parte arranque: boot_pkg_remove boot_grubd_owned grub_install_uefi grub_install_bios is_live_session boot_option_ok boot_option_reason boot_option boot_section grub_repair_menu boot_report grub_diagnostic grub_normal_repair grub_reinstall_to_disk grub_guide_header guide_my_commands grub_prompt_guide grub_rescue_guide grub_live_guide datos_rescue_mnt linux_partitions live_chroot_run unlock_encrypted_partitions rescue_umount rescue_grub_install

grub_live_repair() {
    grub_guide_header "🚑 REPARAR GRUB DESDE LIVE USB"

    if ! is_live_session; then
        log_warning "$(t 'Esto no parece una sesión Live USB')"
        echo -e "${YELLOW}  $(t 'Esta opción es para cuando el sistema no arranca: inicia desde un USB de instalación')${NC}"
        echo -e "${YELLOW}  $(t 'de tu distribución (modo "Probar" o Live), abre una terminal y ejecuta este script.')${NC}"
        echo -e "${YELLOW}  $(t 'Si el sistema arranca, usa la opción 2 (RÁPIDA) o 3 (COMPLETA).')${NC}\n"
        if ! confirm "${PURPLE}$(t '¿Continuar de todos modos?')${NC}"; then
            return 0
        fi
    fi

    local uefi=false
    [ -d /sys/firmware/efi ] && uefi=true
    if $uefi; then
        echo -e "${PURPLE}🖥️ $(t 'Modo de arranque: UEFI')${NC}"
    else
        echo -e "${PURPLE}🖥️ $(t 'Modo de arranque: BIOS (Legacy)')${NC}"
    fi
    echo -e "${YELLOW}ℹ $(t 'El USB debe haber arrancado en el mismo modo que el sistema instalado')${NC}\n"

    unlock_encrypted_partitions

    local parts=() part i=0 choice root_dev root_fs disk label kind what systems=() idx
    echo -e "${CYAN}🔎 $(t 'Revisando qué hay en cada partición (solo lectura, no se cambia nada)...')${NC}"
    mapfile -t parts < <(linux_partitions)
    if [ ${#parts[@]} -eq 0 ]; then
        log_error "$(t 'No se encontraron particiones de Linux')"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
        read -r
        return 1
    fi
    echo -e "\033[1A\033[2K${PURPLE}💾 $(t 'Particiones de Linux encontradas:')${NC}\n"
    for part in "${parts[@]}"; do
        i=$((i + 1))
        IFS='|' read -r root_dev disk root_fs label kind what <<< "$part"
        case $kind in
            sistema) systems+=("$i"); what="${GREEN}${BOLD}🐧 $what${NC} ${GREEN}$(t '(sistema instalado)')${NC}" ;;
            home) what="${CYAN}🏠 $(t 'tus archivos (/home): %s' "${what#"$(t 'carpetas de usuario: %s' "")"}")${NC}" ;;
            datos) what="${CYAN}📁 $(t 'datos: %s' "$what")${NC}" ;;
            *) what="${YELLOW}$what${NC}" ;;
        esac
        printf "  ${PURPLE}[%s]${NC} %-18s %7s  %-6s %b %s\n" "$i" "$root_dev" "$disk" "$root_fs" "$what" "${label:+· $label}"
    done
    # La partición EFI no se elige acá (no es la raíz): se monta sola en el paso 2, según el fstab del sistema
    local esps
    esps=$(lsblk -lnpo NAME,PARTTYPE,SIZE | awk 'tolower($2) == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" || $2 == "0xef" {printf "%s%s (%s)", (n++ ? ", " : ""), $1, $3}')
    [ -n "$esps" ] && echo -e "\n  ${CYAN}🔑 $(t 'Partición EFI (FAT32): %s → no se elige acá: se monta sola en el paso 2' "$esps")${NC}"
    echo -e "\n  ${PURPLE}[0]${NC} 🔙 $(t 'Volver')"
    echo ""
    if [ ${#systems[@]} -eq 1 ]; then
        # Un solo sistema instalado: no hay nada que adivinar
        idx=${systems[0]}
        IFS='|' read -r root_dev _ _ _ _ what <<< "${parts[$((idx - 1))]}"
        echo -e "${GREEN}✅ $(t 'Se usa el único sistema instalado: %s (%s)' "$what" "$root_dev")${NC}"
        read -r -p "📌 $(t 'Enter para seguir con [%s], otro número para elegir otra, 0 para volver:' "$idx") " choice
        choice=${choice:-$idx}
    else
        [ ${#systems[@]} -eq 0 ] && log_warning "$(t 'No se reconoció ningún sistema instalado: elige la partición raíz (/) a mano')"
        [ ${#systems[@]} -gt 1 ] && echo -e "${YELLOW}ℹ $(t 'Hay %s sistemas instalados: elige el que no arranca' "${#systems[@]}")${NC}"
        read -r -p "📌 $(t '¿Cuál es la partición del sistema (la raíz /)?') " choice
    fi
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"
        return 0
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#parts[@]} ]; then
        log_error "$(t 'Opción inválida')"
        sleep 1
        return 1
    fi
    IFS='|' read -r root_dev _ root_fs _ <<< "${parts[$((choice - 1))]}"
    # Disco físico que contiene la partición (atravesando LVM/LUKS)
    disk="/dev/$(lsblk -rnso NAME,TYPE "$root_dev" | awk '$2 == "disk" {print $1; exit}')"

    echo -e "\n${PURPLE}[1/4] $(t 'Montando %s...' "$root_dev")${NC}"
    rescue_umount
    sudo mkdir -p "$RESCUE_MNT"
    if [ "$root_fs" = "btrfs" ]; then
        # Ubuntu, Debian, Arch y Manjaro usan el subvolumen @; Fedora, "root"
        sudo mount -o subvol=@ "$root_dev" "$RESCUE_MNT" 2>> "$LOG_FILE" \
            || sudo mount -o subvol=root "$root_dev" "$RESCUE_MNT" 2>> "$LOG_FILE" \
            || run "$(t 'No se pudo montar %s' "$root_dev")" sudo mount "$root_dev" "$RESCUE_MNT" || return 1
    else
        run "$(t 'No se pudo montar %s' "$root_dev")" sudo mount "$root_dev" "$RESCUE_MNT" || return 1
    fi
    if [ ! -f "$RESCUE_MNT/etc/fstab" ] || [ ! -d "$RESCUE_MNT/boot" ]; then
        log_error "$(t '%s no contiene un sistema instalado (no tiene /etc/fstab ni /boot)' "$root_dev")"
        rescue_umount
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
        read -r
        return 1
    fi

    boot_detect "$RESCUE_MNT"
    echo -e "${GREEN}🐧 $(t 'Sistema encontrado: %s' "$BOOT_DISTRO")${NC}"
    if [ "$BOOT_FAMILY" = otra ]; then
        log_warning "$(t 'No conozco esta distribución: se intentará igual con los comandos estándar de GRUB')"
    fi

    echo -e "${PURPLE}[2/4] $(t 'Montando /boot y la partición EFI...')${NC}"
    local mp spec esp
    # Particiones separadas según el fstab del sistema instalado (primero /boot)
    for mp in /boot /boot/efi /efi; do
        spec=$(awk -v m="$mp" '$1 !~ /^#/ && $2 == m {print $1; exit}' "$RESCUE_MNT/etc/fstab")
        if [ -n "$spec" ]; then
            sudo mkdir -p "$RESCUE_MNT$mp"
            run "$(t 'No se pudo montar %s (%s)' "$mp" "$spec")" sudo mount "$spec" "$RESCUE_MNT$mp" || { rescue_umount; return 1; }
            log_success "$(t '%s montado (%s)' "$mp" "$spec")"
        fi
    done
    boot_detect "$RESCUE_MNT"   # con la EFI montada se sabe qué carpeta usa la distro
    if $uefi && [ "$(findmnt -no FSTYPE "$RESCUE_MNT$ESP_DIR" 2>/dev/null)" != vfat ]; then
        esp=$(lsblk -lnpo NAME,PARTTYPE | awk 'tolower($2) == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" || $2 == "0xef" {print $1; exit}')
        if [ -z "$esp" ]; then
            log_error "$(t 'No se encontró la partición EFI (FAT32, tipo '\''EFI System'\'')')"
            rescue_umount
            return 1
        fi
        sudo mkdir -p "$RESCUE_MNT$ESP_DIR"
        run "$(t 'No se pudo montar la partición EFI %s' "$esp")" sudo mount "$esp" "$RESCUE_MNT$ESP_DIR" || { rescue_umount; return 1; }
        log_success "$(t 'Partición EFI montada en %s (%s)' "$ESP_DIR" "$esp")"
        boot_detect "$RESCUE_MNT"
    fi

    echo -e "${PURPLE}[3/4] $(t 'Preparando el entorno chroot...')${NC}"
    local d
    for d in dev dev/pts proc sys run; do
        run "$(t 'No se pudo montar /%s' "$d")" sudo mount --bind "/$d" "$RESCUE_MNT/$d" || { rescue_umount; return 1; }
    done
    $uefi && sudo mount -t efivarfs efivarfs "$RESCUE_MNT/sys/firmware/efi/efivars" 2>> "$LOG_FILE"

    if ! $uefi; then
        echo -e "\n${PURPLE}💿 $(t 'Discos:')${NC}"
        lsblk -dpno NAME,SIZE,MODEL | grep -v loop | sed 's/^/  /'
        read -r -p "📌 $(t 'Disco donde instalar GRUB [Enter = %s]:' "$disk") " d
        [ -n "$d" ] && disk="$d"
        if [ ! -b "$disk" ]; then
            log_error "$(t 'El disco %s no existe' "$disk")"
            rescue_umount
            return 1
        fi
    fi

    echo -e "\n${PURPLE}📋 $(t 'Resumen:')${NC}"
    echo -e "  • $(t 'Sistema: %s en %s (%s)' "$BOOT_DISTRO" "$root_dev" "$root_fs")"
    $uefi && echo -e "  • $(t 'Modo: UEFI (partición EFI en %s, carpeta %s)' "$ESP_DIR" "$EFI_ID")" || echo -e "  • $(t 'Modo: BIOS, GRUB en %s' "$disk")"
    echo -e "  • $(t 'Menú: %s' "${GRUB_REGEN[*]}")"
    if ! grub_available; then
        log_error "$(t 'El sistema instalado no tiene GRUB (¿usa systemd-boot?): no se puede reparar con esta opción')"
        rescue_umount
        return 1
    fi
    if ! confirm "${PURPLE}$(t '¿Reinstalar GRUB ahora?')${NC}"; then
        rescue_umount
        return 0
    fi

    echo -e "${PURPLE}[4/5] $(t 'Reinstalando GRUB...')${NC}"
    local ok=0
    if ! rescue_grub_install "$uefi" "$disk"; then
        ok=1
        local grub_pkgs
        read -r -a grub_pkgs <<< "$(grub_packages "$($uefi && echo uefi || echo bios)")"
        if [ ${#grub_pkgs[@]} -gt 0 ] \
            && confirm "${PURPLE}$(t '¿Reinstalar los paquetes de GRUB (%s) y reintentar? (necesita internet)' "${grub_pkgs[*]}")${NC}"; then
            # Sin esto, el gestor de paquetes no resuelve nombres dentro del chroot
            [ -f "$RESCUE_MNT/etc/resolv.conf" ] && [ ! -L "$RESCUE_MNT/etc/resolv.conf" ] \
                && sudo mount --bind /etc/resolv.conf "$RESCUE_MNT/etc/resolv.conf" 2>> "$LOG_FILE"
            run_visible "$(t 'No se pudieron reinstalar los paquetes de GRUB')" boot_pkg_reinstall "${grub_pkgs[@]}" \
                && rescue_grub_install "$uefi" "$disk" && ok=0
        fi
    fi

    if [ $ok -eq 0 ]; then
        run_visible "$(t 'No se pudo regenerar el menú')" grub_update
        ok=$?
    fi

    # Si GRUB arranca Windows por defecto, parece que la PC no arranca el sistema aunque GRUB esté bien
    local windows_default=false
    grub_default_is_windows && windows_default=true

    echo -e "${PURPLE}[5/5] $(t 'Desmontando...')${NC}"
    rescue_umount
    if $windows_default; then
        echo ""
        log_warning "$(t 'GRUB está bien, pero arranca WINDOWS por defecto (lo último que se eligió, o así se configuró)')"
        echo -e "${YELLOW}  $(t 'Si el menú pasa rápido, parece que la PC va directo a Windows.')${NC}"
        echo -e "${YELLOW}  $(t 'Arreglo: en este menú de arranque → 6 (sistema por defecto) → tu sistema.')${NC}"
    fi

    echo ""
    if [ $ok -eq 0 ]; then
        # Windows suele ponerse primero en la placa: sin tocar nada arrancaría Windows
        local own
        own=$(uefi_windows_first)
        if $uefi && [ -n "$own" ] && uefi_put_first "$own"; then
            log_success "$(t 'Windows estaba primero en el orden de arranque de la placa: ahora va primero %s (Boot%s)' "$BOOT_DISTRO" "$own")"
            echo -e "${CYAN}  $(t 'Si Windows vuelve a ponerse primero al actualizarse: en la BIOS, Boot Option #1 = %s' "$BOOT_DISTRO")${NC}"
        fi
        log_success "$(t 'GRUB reparado. Quita el USB y reinicia')"
        if confirm "${PURPLE}$(t '¿Reiniciar ahora?')${NC}"; then
            sudo reboot
        fi
    else
        log_error "$(t 'La reparación no terminó. Revisa: %s' "$LOG_FILE")"
    fi
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}
#@parte arranque: set_grub_var grub_menu_entries grub_default_entry_menu

GRUB_OTHERS_FIRST="/etc/grub.d/09_debian_ultimate_tools_otros_primero"
#@parte arranque: others_visible grub_os_prober_toggle uefi_boot_order_menu uefi_entries_info uefi_cleanup_menu esp_check_repair esp_fsck

# ------------------------------------------------------------
# Personalizar el menú de GRUB (sin programas externos)
# ------------------------------------------------------------

GRUB_LOOK_FILE="/etc/grub.d/42_debian_ultimate_tools_apariencia"
#@parte arranque: regen_grub grub_scripts grub_scripts_hidden grub_scripts_chmod

# --- Ocultar entradas sueltas -------------------------------------------------
# Cada script de GRUB con entradas ocultas se desactiva (sin permiso de ejecución) y
# en su lugar corre "<script>_debian_ultimate_tools", que lo ejecuta y filtra su salida con
# grub-filtro.awk según la lista de títulos ocultos.
UUT_ETC="/etc/debian-ultimate-tools"
GRUB_HIDDEN_LIST="$UUT_ETC/grub-ocultas"
GRUB_FILTER_AWK="$UUT_ETC/grub-filtro.awk"

write_grub_filter() {
    sudo install -d -m 0755 "$UUT_ETC"
    sudo tee "$GRUB_FILTER_AWK" > /dev/null << 'EOF'
# Debian Ultimate Tools: quita del menú de GRUB las entradas cuyo título está en la lista
# (líneas "script|título"). Una entrada ocupa desde su línea "menuentry" hasta la
# llave que la cierra. En su lugar queda "true" (no hace nada): si la entrada
# estaba sola dentro de un "if ... then ... fi", un bloque vacío es un error de
# sintaxis y update-grub falla.
BEGIN {
    while ((getline line < list) > 0) {
        sub(/^[^|]*\|/, "", line)
        if (line != "") hide[line] = 1
    }
    close(list)
}
skip > 0 { skip += gsub(/\{/, "{") - gsub(/\}/, "}"); next }
/^[ \t]*menuentry / {
    t = $0
    sub(/^[ \t]*menuentry[ \t]+['"]/, "", t)
    sub(/['"].*/, "", t)
    if (t in hide) {
        match($0, /^[ \t]*/)
        print substr($0, 1, RLENGTH) "true"
        skip = gsub(/\{/, "{") - gsub(/\}/, "}")
        if (skip < 0) skip = 0
        next
    }
}
{ print }
EOF
}

# Envoltorio que reemplaza a un script de GRUB y filtra sus entradas
write_grub_filter_wrapper() {
    local orig="$1"
    sudo tee "${orig}_debian_ultimate_tools" > /dev/null << EOF
#!/bin/sh
# Debian Ultimate Tools: genera las entradas de ${orig##*/} sin las ocultas (ver $GRUB_HIDDEN_LIST)
ORIG='$orig'
[ -f "\$ORIG" ] || exit 0
# Si una actualización volvió a activar el original, este filtro se aparta (sin duplicados)
[ -x "\$ORIG" ] && exit 0
sh "\$ORIG" | awk -v list='$GRUB_HIDDEN_LIST' -f '$GRUB_FILTER_AWK'
EOF
    sudo chmod +x "${orig}_debian_ultimate_tools"
    sudo chmod -x "$orig"
}

remove_grub_filter_wrapper() {
    local orig="$1"
    sudo rm -f "${orig}_debian_ultimate_tools"
    [ -f "$orig" ] && sudo chmod +x "$orig"
}
#@parte arranque: grub_cfg_entries

grub_hide_entries() {
    # Con Grub Customizer activo sus *_proxy duplican las entradas y aplican sus
    # propias reglas: hay que deshacerlo antes de filtrar
    if [ -d /etc/grub.d/proxifiedScripts ]; then
        echo -e "${YELLOW}⚠ $(t 'Grub Customizer está activo: genera cada entrada dos veces y aplica sus propias')${NC}"
        echo -e "${YELLOW}  $(t 'reglas, así que primero hay que deshacer sus cambios (se guarda una copia).')${NC}\n"
        undo_grub_customizer || return 1
        [ -d /etc/grub.d/proxifiedScripts ] && return 0
        echo ""
    fi
    local entries=() tags=() line src shown title i=0 hidden=()
    on() { if "$@"; then echo "|ON"; fi; }
    if grub_uses_bls; then
        echo -e "${YELLOW}ℹ $(t 'En %s los kernels van en formato BLS: no aparecen en esta lista y no se ocultan.' "${BOOT_DISTRO}")${NC}"
        echo -e "${YELLOW}  $(t 'Sí se pueden ocultar Windows, otros sistemas, memtest y la configuración UEFI.')${NC}\n"
    fi
    [ -f "$GRUB_HIDDEN_LIST" ] && mapfile -t hidden < "$GRUB_HIDDEN_LIST"

    # Grupos completos
    entries+=("recuperacion|[Grupo] Todos los modos de recuperación$(on grep -q '^GRUB_DISABLE_RECOVERY=true' /etc/default/grub)")
    tags+=("recuperacion|")
    if grub_scripts_hidden memtest86+; then
        entries+=("memtest|[Grupo] Toda la prueba de memoria (memtest86+)|ON"); tags+=("memtest|")
    fi
    if grub_scripts_hidden uefi-firmware; then
        entries+=("uefi|[Grupo] Configuración de la UEFI|ON"); tags+=("uefi|")
    fi

    # Cada entrada del menú actual (las de recuperación van en su grupo)
    while IFS='|' read -r src shown title; do
        [[ "$src" == *debian_ultimate_tools_otros_primero* || "$src" == *_debian_ultimate_tools ]] && src=${src%_debian_ultimate_tools}
        [[ "${title,,}" == *recovery* || "${title,,}" == *recuperaci* ]] && continue
        i=$((i + 1))
        entries+=("e$i|$shown")
        tags+=("e$i|$src|$title")
    done < <(grub_cfg_entries)
    # Y las que ya están ocultas (no salen en el menú actual)
    for line in "${hidden[@]}"; do
        [ -n "$line" ] || continue
        i=$((i + 1))
        entries+=("e$i|${line#*|} (oculta)|ON")
        tags+=("e$i|$line")
    done

    CHECKLIST_NOTAGS=true checklist_select "$(t 'Ocultar entradas')" \
        "Marca TODAS las entradas que quieres OCULTAR del menú (las ya ocultas aparecen marcadas)" \
        "${entries[@]}" || return 0
    clear
    local chosen=" ${CHOSEN[*]} " tag new_hidden=() scripts=() script title_only kubuntu_left=0 kubuntu_total=0

    if [[ "$chosen" == *" recuperacion "* ]]; then set_grub_var GRUB_DISABLE_RECOVERY true; else set_grub_var GRUB_DISABLE_RECOVERY false; fi
    [[ "$chosen" != *" memtest "* ]] && grub_scripts_hidden memtest86+ && grub_scripts_chmod +x memtest86+
    [[ "$chosen" != *" uefi "* ]] && grub_scripts_hidden uefi-firmware && grub_scripts_chmod +x uefi-firmware

    for tag in "${tags[@]}"; do
        [[ "$tag" == e* ]] || continue
        IFS='|' read -r _ script title_only <<< "$tag"
        if [[ "$script" == */10_linux ]]; then
            kubuntu_total=$((kubuntu_total + 1))
            [[ "$chosen" == *" ${tag%%|*} "* ]] || kubuntu_left=$((kubuntu_left + 1))
        fi
        [[ "$chosen" == *" ${tag%%|*} "* ]] && new_hidden+=("$script|$title_only")
    done
    if [ "$kubuntu_total" -gt 0 ] && [ "$kubuntu_left" -eq 0 ]; then
        log_error "$(t 'No puedes ocultar todas las entradas de %s: no podrías arrancarlo. No se cambió nada.' "${BOOT_DISTRO}")"
        return 1
    fi

    local previous=""
    [ -f "$GRUB_HIDDEN_LIST" ] && previous=$(cat "$GRUB_HIDDEN_LIST")
    write_grub_filter
    printf '%s\n' "${new_hidden[@]}" | sed '/^$/d' | sort -u | sudo tee "$GRUB_HIDDEN_LIST" > /dev/null
    # Filtro solo en los scripts que tienen algo oculto
    mapfile -t scripts < <(printf '%s\n' "${new_hidden[@]}" | cut -d'|' -f1 | sed '/^$/d' | sort -u)
    local wrapper orig
    for wrapper in /etc/grub.d/*_debian_ultimate_tools; do
        [ -f "$wrapper" ] || continue
        orig=${wrapper%_debian_ultimate_tools}
        printf '%s\n' "${scripts[@]}" | grep -qxF "$orig" || remove_grub_filter_wrapper "$orig"
    done
    for script in "${scripts[@]}"; do
        [[ "$script" == *debian_ultimate_tools_otros_primero ]] && continue
        [ -f "$script" ] && write_grub_filter_wrapper "$script"
    done
    # "Otros sistemas primero" llama a os-prober por su cuenta: también usa el filtro
    [ -f "$GRUB_OTHERS_FIRST" ] && write_others_first_script

    if regen_grub; then
        log_success "$(t 'Menú actualizado: %s entradas ocultas' "${#new_hidden[@]}")"
        return 0
    fi
    # Seguro: si el menú nuevo no se pudo generar, se vuelve a la lista anterior
    log_warning "$(t 'Se deshace este último cambio para que el menú siga funcionando')"
    printf '%s\n' "$previous" | sed '/^$/d' | sudo tee "$GRUB_HIDDEN_LIST" > /dev/null
    regen_grub && log_success "$(t 'Menú de arranque como estaba antes de este cambio')"
    return 1
}

write_others_first_script() {
    sudo tee "$GRUB_OTHERS_FIRST" > /dev/null << 'EOF'
#!/bin/sh
# Debian Ultimate Tools: muestra los otros sistemas (Windows, otras distros) antes que Ubuntu.
# El script de os-prober puede estar en su sitio o movido por Grub Customizer; si no
# está, no hace nada (nunca debe hacer fallar update-grub).
GRUB_DISABLE_OS_PROBER=false
export GRUB_DISABLE_OS_PROBER
for script in /etc/grub.d/30_os-prober /etc/grub.d/proxifiedScripts/os-prober; do
    if [ -f "$script" ]; then
        if [ -f /etc/debian-ultimate-tools/grub-filtro.awk ]; then
            sh "$script" | awk -v list=/etc/debian-ultimate-tools/grub-ocultas -f /etc/debian-ultimate-tools/grub-filtro.awk
        else
            sh "$script"
        fi
        exit 0
    fi
done
exit 0
EOF
    sudo chmod +x "$GRUB_OTHERS_FIRST"
}
#@parte arranque: grub_others_first_toggle grub_remember_last_toggle

# Colores del menú (nombres de color de GRUB: texto/fondo; "black" deja ver el fondo)
grub_set_colors() {
    local color_text="$1" color_selected="$2"
    sudo tee "$GRUB_LOOK_FILE" > /dev/null << EOF
#!/bin/sh
# Debian Ultimate Tools: colores del menú de GRUB
cat << 'COLORES'
set color_normal=light-gray/black
set menu_color_normal=$color_text
set menu_color_highlight=$color_selected
COLORES
EOF
    sudo chmod +x "$GRUB_LOOK_FILE"
}

grub_appearance_menu() {
    local option file ext
    echo -e "  ${PURPLE}1)${NC} $(t 'Colores Tokyo Night (azul y lila)')"
    echo -e "  ${PURPLE}2)${NC} $(t 'Colores alto contraste (blanco y negro)')"
    echo -e "  ${PURPLE}3)${NC} $(t 'Colores verde terminal')"
    echo -e "  ${PURPLE}4)${NC} $(t 'Colores originales de tu distribución')"
    echo -e "  ${PURPLE}5)${NC} $(t 'Imagen de fondo (PNG o JPG)')"
    echo -e "  ${PURPLE}6)${NC} $(t 'Quitar la imagen de fondo')"
    echo -e "  ${PURPLE}7)${NC} $(t 'Resolución del menú')"
    echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Opción:') " option
    case $option in
        1) grub_set_colors light-blue/black black/light-magenta ;;
        2) grub_set_colors white/black black/white ;;
        3) grub_set_colors light-green/black black/light-green ;;
        4) sudo rm -f "$GRUB_LOOK_FILE" ;;
        5)
            read -r -p "🖼 $(t 'Ruta de la imagen (puedes arrastrarla desde Dolphin; Enter = volver):') " file
            if [ -z "$file" ] || [ "$file" = 0 ]; then
                echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"
                return 0
            fi
            file=${file//\'/}
            file=${file/#\~/$HOME}
            ext=$(tr '[:upper:]' '[:lower:]' <<< "${file##*.}")
            if [ ! -f "$file" ] || [[ ! "$ext" =~ ^(png|jpg|jpeg|tga)$ ]]; then
                log_error "$(t 'No es una imagen PNG, JPG o TGA: %s' "$file")"
                return 1
            fi
            # Dentro de /boot/grub, donde GRUB la puede leer al arrancar
            sudo rm -f "$GRUB_DIR"/debian-ultimate-tools-fondo.*
            sudo cp "$file" "$GRUB_DIR/debian-ultimate-tools-fondo.$ext"
            set_grub_var GRUB_BACKGROUND "\"$GRUB_DIR/debian-ultimate-tools-fondo.$ext\""
            ;;
        6)
            backup_grub_config
            sudo sed -i '/^GRUB_BACKGROUND=/d' /etc/default/grub
            sudo rm -f "$GRUB_DIR"/debian-ultimate-tools-fondo.*
            ;;
        7)
            echo -e "  1) $(t 'Automática  2) 1920x1080  3) 1366x768  4) 1280x1024  5) 1024x768  0) Volver')"
            read -r -p "📌 $(t 'Resolución:') " option
            case $option in
                1) set_grub_var GRUB_GFXMODE auto ;;
                2) set_grub_var GRUB_GFXMODE 1920x1080 ;;
                3) set_grub_var GRUB_GFXMODE 1366x768 ;;
                4) set_grub_var GRUB_GFXMODE 1280x1024 ;;
                5) set_grub_var GRUB_GFXMODE 1024x768 ;;
                *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"; return 0 ;;
            esac
            ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"; return 0 ;;
    esac
    regen_grub && log_success "$(t 'Apariencia del menú actualizada (se ve al reiniciar)')"
    if grep -q '^GRUB_TIMEOUT_STYLE=hidden' /etc/default/grub; then
        echo -e "${YELLOW}ℹ $(t 'El menú está oculto al arrancar: dale unos segundos con la opción 6 para verlo')${NC}"
    fi
}
#@parte arranque: datos_boot_verbose_state boot_strip_quiet grub_effective_var boot_verbose_active grub_quote boot_verbose_on boot_verbose_off boot_verbose_menu datos_boot_video boot_cmdline_without boot_nomodeset_active boot_nomodeset_on boot_nomodeset_off boot_nvidia_gpu boot_nvidia_pkgs boot_kernels boot_initramfs_rebuild boot_nvidia_rebuild boot_nvidia_remove boot_video_menu grub_kernel_params_menu

# Deshace los cambios de Grub Customizer en /etc/grub.d sin usar el programa:
# cada script original de un paquete vuelve a su nombre (desde su copia renumerada,
# desde proxifiedScripts o reinstalando el paquete) y se quita todo lo demás.
# Antes se guarda una copia completa de /etc/grub.d.
undo_grub_customizer() {
    if [ ! -d /etc/grub.d/proxifiedScripts ]; then
        echo -e "${GREEN}✓ $(t 'Grub Customizer no modificó /etc/grub.d')${NC}"
        return 0
    fi
    echo -e "${PURPLE}$(t 'Grub Customizer cambió los scripts de GRUB: los renumeró, los movió a')${NC}"
    echo -e "${PURPLE}$(t 'proxifiedScripts y puso los suyos (*_proxy). Esto los deja como los instala %s.' "${BOOT_DISTRO}")${NC}\n"
    confirm "${PURPLE}$(t '¿Deshacer los cambios de Grub Customizer?')${NC}" || return 0

    local backup
    backup="/etc/grub.d.antes-de-deshacer-grub-customizer-$(date +%Y%m%d-%H%M%S)"
    run "$(t 'No se pudo hacer la copia de seguridad')" sudo cp -a /etc/grub.d "$backup" || return 1
    log_success "$(t 'Copia de seguridad: %s' "$backup")"

    # Scripts que instalan los paquetes (grub-common, memtest86+, fwupd...)
    local owned=() owners=() pkgs=() path name candidate missing_pkgs=()
    mapfile -t owners < <(boot_grubd_owned)
    mapfile -t owned < <(printf '%s\n' "${owners[@]}" | awk 'NF == 2 {print $2}' | sort -u)
    # Seguro: sin la lista de los originales no se toca nada (se borraría todo)
    if ! printf '%s\n' "${owned[@]}" | grep -q '/00_header$' \
        || ! printf '%s\n' "${owned[@]}" | grep -q '/10_linux$'; then
        log_error "$(t 'No se pudo saber qué scripts instalan los paquetes de %s: no se cambió nada' "${BOOT_DISTRO}")"
        return 1
    fi
    for path in "${owned[@]}"; do
        [ -f "$path" ] && continue
        name=${path##*/}
        name=${name#[0-9][0-9]_}
        candidate=""
        for candidate in /etc/grub.d/[0-9][0-9]_"$name" /etc/grub.d/proxifiedScripts/"$name"; do
            # Nunca otro original con el mismo nombre (40_custom y 41_custom son distintos)
            [ -f "$candidate" ] && ! printf '%s\n' "${owned[@]}" | grep -qxF "$candidate" && break
            candidate=""
        done
        if [ -n "$candidate" ]; then
            sudo mv "$candidate" "$path"
            sudo chmod +x "$path"
            echo -e "  ${GREEN}✓ $(t '%s vuelve a su lugar' "${path##*/}")${NC}"
        else
            mapfile -t pkgs < <(printf '%s\n' "${owners[@]}" | awk -v f="$path" '$2 == f {print $1}')
            missing_pkgs+=("${pkgs[@]}")
        fi
    done

    # Todo lo que no es de un paquete ni de este script: proxies, copias, bin/, backup/...
    local entry keep
    for entry in /etc/grub.d/* /etc/grub.d/.script_sources.txt; do
        [ -e "$entry" ] || continue
        keep=false
        printf '%s\n' "${owned[@]}" | grep -qxF "$entry" && keep=true
        [[ "${entry##*/}" == *debian_ultimate_tools* || "${entry##*/}" == README ]] && keep=true
        $keep || sudo rm -rf "$entry"
    done

    # Los que no tenían copia se recuperan reinstalando su paquete (repone los archivos que faltan)
    if [ ${#missing_pkgs[@]} -gt 0 ]; then
        mapfile -t missing_pkgs < <(printf '%s\n' "${missing_pkgs[@]}" | sort -u)
        echo -e "${PURPLE}📦 $(t 'Recuperando del paquete: %s' "${missing_pkgs[*]}")${NC}"
        run "$(t 'No se pudieron recuperar los scripts originales')" boot_pkg_reinstall "${missing_pkgs[@]}"
    fi

    if regen_grub; then
        log_success "$(t 'Cambios de Grub Customizer deshechos')"
    else
        log_error "$(t '%s sigue fallando: la copia de /etc/grub.d está en %s' "${GRUB_REGEN[0]}" "$backup")"
        return 1
    fi
    if boot_pkg_installed grub-customizer | grep -qx grub-customizer \
        && confirm "${PURPLE}$(t '¿Desinstalar Grub Customizer para que no vuelva a cambiar el menú?')${NC}"; then
        run "$(t 'No se pudo desinstalar Grub Customizer')" boot_pkg_remove grub-customizer && forget_installed grub-customizer
    fi
}

grub_restore_original() {
    if [ ! -f "$GRUB_DEFAULT_BACKUP" ] && [ ! -f "$GRUB_LOOK_FILE" ] && [ ! -f "$GRUB_OTHERS_FIRST" ] \
        && [ ! -f "$GRUB_HIDDEN_LIST" ] && ! boot_verbose_active; then
        echo -e "${GREEN}✓ $(t 'El menú de GRUB no tiene cambios del script')${NC}"
        return 0
    fi
    confirm "${PURPLE}$(t '¿Volver el menú de GRUB a como estaba antes de usar el script?')${NC}" || return 0
    # Primero se deshace el arranque detallado (incluye los parámetros de cada kernel en Fedora)
    boot_verbose_active && boot_verbose_off
    if [ -f "$GRUB_DEFAULT_BACKUP" ]; then
        sudo cp -p "$GRUB_DEFAULT_BACKUP" /etc/default/grub && sudo rm -f "$GRUB_DEFAULT_BACKUP"
    fi
    sudo rm -f "$GRUB_LOOK_FILE" "$GRUB_OTHERS_FIRST" $GRUB_DIR/debian-ultimate-tools-fondo.*
    local wrapper
    for wrapper in /etc/grub.d/*_debian_ultimate_tools; do
        [ -f "$wrapper" ] && remove_grub_filter_wrapper "${wrapper%_debian_ultimate_tools}"
    done
    sudo rm -f "$GRUB_HIDDEN_LIST" "$GRUB_FILTER_AWK"
    grub_scripts_chmod +x memtest86+
    grub_scripts_chmod +x uefi-firmware
    regen_grub && run "$(t 'No se pudo fijar el kernel por defecto')" grub_set_default 0 \
        && log_success "$(t 'Menú de GRUB restaurado')"
}
#@parte arranque: grub_customize_menu remove_refind uefi_distro_first grub_full_repair datos_rescue_card rescue_card_collect

# La tarjeta en texto plano (para guardar, imprimir o fotografiar)
rescue_card_text() {
    local mode=BIOS
    [ -d /sys/firmware/efi ] && mode=UEFI
    echo "================================================================"
    echo " $(t 'TARJETA DE RESCATE DEL ARRANQUE - %s' "$(os_release_value PRETTY_NAME)")"
    echo " $(t 'Generada el %s con Linux Ultimate Tools (Debian)' "$(date '+%d/%m/%Y')")"
    echo "================================================================"
    echo ""
    echo " $(t 'Partición de arranque: %s (%s, %s) - modo %s' "$rc_dev" "$rc_fstype" "$rc_size" "$mode")"
    $rc_crypt || echo " $(t 'GRUB la llama: (%s)%s' "$rc_drive" "$($rc_approx && echo "  (calculado: si falla, prueba hd0, hd1, hd2...)")")"
    echo " $(t 'Su UUID (identificador único): %s' "$rc_uuid")"
    echo ""
    if $rc_crypt; then
        echo " $(t 'ATENCIÓN: /boot está en un disco cifrado. Desde '\''grub>'\'' o')"
        echo " '$(t 'grub rescue>'\'' no se puede arrancar a mano: usa un Live USB y')"
        echo " $(t 'este script, opción %s -> 12 (reparación automática).' "$(menu_n arranque)")"
        echo ""
    else
        echo "----------------------------------------------------------------"
        echo " $(t 'A) SI AL ENCENDER VES  grub>')"
        echo "----------------------------------------------------------------"
        echo " $(t 'Escribe estas 2 líneas (Enter después de cada una):')"
        echo ""
        $rc_lvm && echo "    insmod lvm"
        echo "    search --no-floppy --fs-uuid --set=root $rc_uuid"
        echo "    configfile $rc_grubpath/grub.cfg"
        echo ""
        echo " $(t 'Aparece el menú de siempre: elige tu sistema.')"
        echo " $(t 'Si dice '\''no such device'\'' o no aparece el menú, arranca directo:')"
        echo ""
        echo "    search --no-floppy --fs-uuid --set=root $rc_uuid"
        echo "    linux $rc_kernel $rc_root ro"
        echo "    initrd $rc_initrd"
        echo "    boot"
        echo ""
        echo "----------------------------------------------------------------"
        echo " $(t 'B) SI VES  grub rescue>')"
        echo "----------------------------------------------------------------"
        echo " $(t 'Escribe estas 4 líneas:')"
        echo ""
        echo "    set prefix=($rc_drive)$rc_grubpath"
        echo "    set root=($rc_drive)"
        echo "    insmod normal"
        echo "    normal"
        echo ""
        echo " $(t 'Si dice '\''no such partition'\'' o '\''unknown filesystem'\'', el número')"
        echo " $(t 'cambió (por ejemplo, porque hay un USB conectado). Escribe:')"
        echo "    ls"
        echo " $(t 'y prueba con cada partición hasta que una muestre archivos:')"
        echo "    $(t 'ls (hd0,%s)%s' "${rc_drive#*,}" "$rc_grubpath")"
        echo "    $(t 'ls (hd1,%s)%s      ...y así' "${rc_drive#*,}" "$rc_grubpath")"
        echo " $(t 'Usa esa en las 4 líneas de arriba.')"
        echo ""
    fi
    echo "----------------------------------------------------------------"
    echo " $(t 'C) CUANDO VUELVAS A ENTRAR AL SISTEMA')"
    echo "----------------------------------------------------------------"
    echo " $(t 'Arréglalo de forma permanente: este script, opción %s -> 2' "$(menu_n arranque)")"
    echo " $(t '(reparación rápida) o %s -> 3 (reparación completa).' "$(menu_n arranque)")"
    echo ""
    echo "----------------------------------------------------------------"
    echo " $(t 'D) SI NADA DE ESTO FUNCIONA')"
    echo "----------------------------------------------------------------"
    echo " $(t 'Arranca con un USB de instalación de tu distribución (modo Live),')"
    echo " $(t 'abre este script desde el USB y usa la opción %s -> 12.' "$(menu_n arranque)")"
    echo "    bash /media/\$USER/<USB>/debian-ultimate-tools.sh"
    echo "================================================================"
}
#@parte arranque: rescue_card_write mounted_usb_drives

# Copia la tarjeta y el script a un USB (para usarlos desde un Live USB)
rescue_copy_to_usb() {
    local drives=() i=0 d choice dir
    mapfile -t drives < <(mounted_usb_drives)
    if [ ${#drives[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay ningún USB conectado. Conéctalo, ábrelo en el gestor de archivos')${NC}"
        echo -e "${YELLOW}  $(t '(así queda montado) y vuelve a esta opción.')${NC}"
        return 0
    fi
    echo -e "${PURPLE}💾 $(t 'USB conectados:')${NC}"
    for d in "${drives[@]}"; do
        i=$((i + 1))
        echo -e "  ${PURPLE}$i)${NC} ${d%%|*} (${d#*|})"
    done
    echo -e "  ${PURPLE}0)${NC} 🔙 $(t 'No copiar')"
    read -r -p "📌 $(t '¿En cuál copiar?') " choice
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#drives[@]} ]; then
        echo -e "${YELLOW}ℹ $(t 'No se copió nada')${NC}"
        return 0
    fi
    dir=${drives[$((choice - 1))]%%|*}
    if cp "$RESCUE_CARD" "$dir/" 2>> "$LOG_FILE" && cp "$SCRIPT_PATH" "$dir/debian-ultimate-tools.sh" 2>> "$LOG_FILE"; then
        sync
        log_success "$(t 'Copiados en %s: el script y la tarjeta de rescate' "$dir")"
        echo -e "${CYAN}ℹ $(t 'Desde el Live USB: bash /media/$USER/%s/debian-ultimate-tools.sh → %s → 12' "$(basename "$dir")" "$(menu_n arranque)")${NC}"
    else
        log_error "$(t 'No se pudo copiar al USB (¿está lleno o protegido contra escritura?)')"
    fi
}
#@parte arranque: rescue_card_menu rescue_card_refresh

# ------------------------------------------------------------
# Arranque de respaldo UEFI: \EFI\BOOT\BOOTX64.EFI es la ruta que el firmware
# prueba cuando no tiene (o perdió) la entrada de Ubuntu. Con el "fallback" de
# shim (fbx64.efi), además vuelve a crear la entrada de Ubuntu solo.
# ------------------------------------------------------------

UEFI_FALLBACK_MARK="$UUT_ETC/arranque-respaldo"
UEFI_FALLBACK_HOOK="/etc/apt/apt.conf.d/99debian-ultimate-tools-arranque-respaldo"
UEFI_FALLBACK_HOOK_PACMAN="/etc/pacman.d/hooks/99-debian-ultimate-tools-arranque-respaldo.hook"
UEFI_FALLBACK_TOOL="/usr/local/sbin/debian-ultimate-tools-arranque-respaldo"
UEFI_FALLBACK_BACKUP="$UUT_ETC/efi-boot-anterior"

# El programa que copia los archivos: lo usa el script y lo llama el gestor de paquetes
# (apt o pacman) después de cada actualización, para que la copia nunca quede vieja.
write_uefi_fallback_tool() {
    sudo install -d -m 755 "$UUT_ETC" /usr/local/sbin
    sed -e "s|__ESP__|$ESP_DIR|" -e "s|__ID__|$EFI_ID|" << 'TOOL' | sudo tee "$UEFI_FALLBACK_TOOL" > /dev/null
#!/bin/sh
# Debian Ultimate Tools: mantiene el arranque de respaldo UEFI (\EFI\BOOT) igual al de
# la distribución (\EFI\__ID__). Solo toca \EFI\BOOT si lo puso el script.
MARK=/etc/debian-ultimate-tools/arranque-respaldo
ESP="__ESP__"
[ -d /sys/firmware/efi ] && [ -f "$MARK" ] && mountpoint -q "$ESP" || exit 0
SRC=$(find "$ESP/EFI" -maxdepth 1 -iname "__ID__" | head -n1)
DST=$(find "$ESP/EFI" -maxdepth 1 -iname boot | head -n1)
[ -n "$SRC" ] || exit 0
[ -n "$DST" ] || { DST="$ESP/EFI/BOOT"; mkdir -p "$DST"; }
CUR=$(find "$DST" -maxdepth 1 -iname bootx64.efi | head -n1)
# Si otro sistema reemplazó el archivo, no se toca
if [ -n "$CUR" ] && [ "$(sha256sum < "$CUR" | cut -d' ' -f1)" != "$(cat "$MARK")" ]; then
    [ "${1:-}" = "--forzar" ] || exit 0
fi
if [ -f "$SRC/shimx64.efi" ]; then
    # Con Secure Boot: shim firmado, GRUB y MokManager
    cp "$SRC/shimx64.efi" "$DST/BOOTX64.EFI" || exit 0
    for f in grubx64.efi mmx64.efi; do [ -f "$SRC/$f" ] && cp "$SRC/$f" "$DST/$f"; done
    # fbx64.efi vuelve a crear la entrada de la distro en el firmware si se borró
    for f in /usr/lib/shim/fbx64.efi.signed /usr/lib/shim/fbx64.efi; do
        [ -f "$f" ] && { cp "$f" "$DST/fbx64.efi"; break; }
    done
elif [ -f "$SRC/grubx64.efi" ]; then
    # Sin shim (Arch, Manjaro): GRUB solo, que sabe dónde está su menú
    cp "$SRC/grubx64.efi" "$DST/BOOTX64.EFI" || exit 0
else
    exit 0
fi
[ -f "$SRC/grub.cfg" ] && cp "$SRC/grub.cfg" "$DST/grub.cfg"
sha256sum < "$DST/BOOTX64.EFI" | cut -d' ' -f1 > "$MARK"
exit 0
TOOL
    sudo chmod 755 "$UEFI_FALLBACK_TOOL"
    case $BOOT_FAMILY in
        debian)
            echo "DPkg::Post-Invoke { \"$UEFI_FALLBACK_TOOL || true\"; };" | sudo tee "$UEFI_FALLBACK_HOOK" > /dev/null ;;
        arch)
            sudo install -d -m 755 "$(dirname "$UEFI_FALLBACK_HOOK_PACMAN")"
            sudo tee "$UEFI_FALLBACK_HOOK_PACMAN" > /dev/null << HOOK
# Debian Ultimate Tools: actualiza el arranque de respaldo UEFI cuando cambia GRUB
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = grub
Target = shim*

[Action]
Description = Actualizando el arranque de respaldo UEFI...
When = PostTransaction
Exec = $UEFI_FALLBACK_TOOL
HOOK
            ;;
    esac
}
#@parte arranque: uefi_fallback_state install_uefi_fallback remove_uefi_fallback uefi_fallback_menu
#@parte comun: shutdown_menu datos_plasma_appletsrc desktop_dir stop_plasmashell start_plasmashell taskmanager_applets remove_desktop_shortcuts

GNOME_FAVORITES_BACKUP="$SHORTCUTS_BACKUP/gnome-favoritas"
#@parte comun: remove_gnome_favorites restore_gnome_favorites remove_panel_launchers restore_desktop_shortcuts restore_panel_launchers restore_all_shortcuts remove_shortcuts_menu

# ============================================================
# OPCIÓN 16: RED, DNS Y DRIVERS (COLOR: AZUL)
# ============================================================

RESOLVED_DNS_CONF="/etc/systemd/resolved.conf.d/99-debian-ultimate-tools-dns.conf"
NM_WIFI_CONF="/etc/NetworkManager/conf.d/99-debian-ultimate-tools-wifi.conf"

# nombre|servidores (IPv4 e IPv6, con el nombre para DNS cifrado)|descripción
#@textos 3
DNS_PROVIDERS=(
    "cloudflare|1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com 2606:4700:4700::1111#cloudflare-dns.com 2606:4700:4700::1001#cloudflare-dns.com|Cloudflare: el más rápido en casi todo el mundo, privado"
    "cloudflare-seguro|1.1.1.2#security.cloudflare-dns.com 1.0.0.2#security.cloudflare-dns.com 2606:4700:4700::1112#security.cloudflare-dns.com 2606:4700:4700::1002#security.cloudflare-dns.com|Cloudflare + bloqueo de malware"
    "google|8.8.8.8#dns.google 8.8.4.4#dns.google 2001:4860:4860::8888#dns.google 2001:4860:4860::8844#dns.google|Google Public DNS: muy estable"
    "quad9|9.9.9.9#dns.quad9.net 149.112.112.112#dns.quad9.net 2620:fe::fe#dns.quad9.net 2620:fe::9#dns.quad9.net|Quad9: bloquea dominios maliciosos, sin registros"
    "adguard|94.140.14.14#dns.adguard-dns.com 94.140.15.15#dns.adguard-dns.com 2a10:50c0::ad1:ff#dns.adguard-dns.com 2a10:50c0::ad2:ff#dns.adguard-dns.com|AdGuard: bloquea anuncios y rastreadores"
)
#@parte comun: dns_provider_field

NM_DNS_CONF="/etc/NetworkManager/conf.d/99-debian-ultimate-tools-dns.conf"

current_dns() {
    if [ -f "$RESOLVED_DNS_CONF" ]; then
        sed -n 's/^# Proveedor: //p' "$RESOLVED_DNS_CONF"
    elif [ -f "$NM_DNS_CONF" ]; then
        sed -n 's/^# Proveedor: //p' "$NM_DNS_CONF"
    else
        echo "$(t 'automático (el del router)')"
    fi
}

# Aplica el DNS para todo el sistema. Con systemd-resolved, además cifrado (DNS over TLS)
# cuando el servidor lo permite. Si no está (lo normal en Debian y Arch), se usa
# NetworkManager. Si después no se resuelven nombres, se deshace solo.
set_dns() {
    local name="$1" servers plain
    servers=$(dns_provider_field "$name" 2) || { log_error "$(t 'Proveedor DNS desconocido: %s' "$name")"; return 1; }
    if systemctl is-active --quiet systemd-resolved; then
        sudo rm -f "$NM_DNS_CONF"
        sudo install -d -m 0755 /etc/systemd/resolved.conf.d
        # Domains=~. hace que se use este DNS para todo, en lugar del que da el router
        printf '# Proveedor: %s\n[Resolve]\nDNS=%s\nDomains=~.\nDNSOverTLS=opportunistic\n' "$name" "$servers" \
            | sudo tee "$RESOLVED_DNS_CONF" > /dev/null
        run "$(t 'No se pudo reiniciar systemd-resolved')" sudo systemctl restart systemd-resolved || return 1
    elif systemctl is-active --quiet NetworkManager; then
        # Sin resolved: DNS global de NetworkManager (sin cifrado: eso lo da resolved)
        plain=$(tr ' ' '\n' <<< "$servers" | cut -d'#' -f1 | paste -sd, -)
        sudo install -d -m 0755 /etc/NetworkManager/conf.d
        printf '# Proveedor: %s\n[global-dns-domain-*]\nservers=%s\n' "$name" "$plain" | sudo tee "$NM_DNS_CONF" > /dev/null
        run "$(t 'No se pudo recargar NetworkManager')" sudo systemctl reload NetworkManager || return 1
        log_info "$(t 'Sin systemd-resolved el DNS no va cifrado (sí más rápido y con el filtro del proveedor)')"
    else
        log_error "$(t 'No hay systemd-resolved ni NetworkManager: el DNS se cambia en la configuración de tu red')"
        return 1
    fi

    sleep 2
    if getent hosts debian.org > /dev/null || getent hosts archlinux.org > /dev/null; then
        log_success "$(t 'DNS cambiado a %s' "$name")"
    else
        log_error "$(t 'Con %s no se resuelven nombres: se vuelve al DNS automático' "$name")"
        reset_dns
        return 1
    fi
}

reset_dns() {
    if [ -f "$RESOLVED_DNS_CONF" ]; then
        sudo rm -f "$RESOLVED_DNS_CONF"
        run "$(t 'No se pudo reiniciar systemd-resolved')" sudo systemctl restart systemd-resolved
    fi
    if [ -f "$NM_DNS_CONF" ]; then
        sudo rm -f "$NM_DNS_CONF"
        run "$(t 'No se pudo recargar NetworkManager')" sudo systemctl reload NetworkManager
    fi
    log_success "$(t 'DNS automático restaurado')"
}
#@parte comun: measure_dns set_fastest_dns bbr_algorithm enable_bbr disable_bbr disable_wifi_powersave enable_wifi_powersave
#@parte apt: update_firmware
#@parte comun: toggle_bbr toggle_wifi_powersave network_menu is_laptop current_power_profile power_profiles_available set_gaming_power
#@parte apt: set_power_profile install_tlp
#@parte comun: enable_power_saving baloo_cmd disable_baloo gnome_indexer_unit indexer_disabled disable_indexer enable_indexer enable_baloo
#@parte apt: install_gaming_tools

MANGOHUD_CONF="$HOME/.config/MangoHud/MangoHud.conf"
MANGOHUD_ENV="$HOME/.config/environment.d/90-mangohud.conf"

# Deja MangoHud mostrando y grabando los FPS (SysMonitorPro lee esos registros).
# Sin configuración, MangoHud no graba nada y solo actúa en juegos lanzados con 'mangohud'.
configure_mangohud() {
    mkdir -p "$(dirname "$MANGOHUD_CONF")" "$HOME/mangohud-logs"
    if [ ! -f "$MANGOHUD_CONF" ]; then
        cat > "$MANGOHUD_CONF" << EOF
# Creado por Debian Ultimate Tools
fps
frametime
cpu_stats
cpu_temp
gpu_stats
gpu_temp
toggle_hud=Shift_R+F12
toggle_logging=Shift_L+F2
output_folder=$HOME/mangohud-logs
autostart_log=1
EOF
        log_success "$(t 'MangoHud configurado: %s' "$MANGOHUD_CONF")"
    else
        # Configuración propia: solo se añade lo necesario para grabar los FPS
        local key value added=false
        cp "$MANGOHUD_CONF" "$MANGOHUD_CONF.bak"
        for key in output_folder autostart_log toggle_logging; do
            grep -q "^${key}=" "$MANGOHUD_CONF" && continue
            case $key in
                output_folder) value="$HOME/mangohud-logs" ;;
                autostart_log) value=1 ;;
                toggle_logging) value="Shift_L+F2" ;;
            esac
            echo "${key}=${value}" >> "$MANGOHUD_CONF"
            added=true
        done
        if $added; then
            log_success "$(t 'MangoHud: registro de FPS activado (copia en %s.bak)' "$MANGOHUD_CONF")"
        else
            rm -f "$MANGOHUD_CONF.bak"
        fi
    fi

    # Global: todos los juegos Vulkan y Proton/DXVK usan MangoHud sin tocar Steam.
    # En el perfil 'gaming' se activa directamente; en el menú se pregunta.
    if [ -f "$MANGOHUD_ENV" ]; then
        log_info "$(t 'MangoHud ya está activo en todos los juegos Vulkan/Proton')"
    elif [[ "$ACTIVE_PROFILE" == gaming* ]] || confirm "${YELLOW}$(t '¿Activar MangoHud en todos los juegos Vulkan/Proton (sin configurar cada juego)?')${NC}"; then
        mkdir -p "$(dirname "$MANGOHUD_ENV")"
        echo "MANGOHUD=1" > "$MANGOHUD_ENV"
        log_success "$(t 'MangoHud activo en todos los juegos Vulkan/Proton (tras cerrar sesión y volver a entrar)')"
    fi
    log_info "$(t 'Juegos OpenGL o nativos sin Vulkan: abrirlos con '\''mangohud juego'\'' o en Steam '\''mangohud %command%'\''')"
    log_info "$(t 'Shift derecho + F12 oculta el panel en el juego · Shift izquierdo + F2 pausa/reanuda la grabación')"
}

# ------------------------------------------------------------
# Steam y Proton
# ------------------------------------------------------------

# Instalador oficial de Valve (si no se descarga, se usa el de Debian)
STEAM_DEB_URLS=(
    "${ORIGEN[steam.url]}"
    "${ORIGEN[steam.espejo]}"
)
PROTON_GE_LIST="$STATE_DIR/proton-ge.txt"
#@parte apt: steam_installed steam_dir steam_supported steam_i386_libs

install_steam() {
    steam_supported || return 1
    if steam_installed; then
        echo -e "  ${GREEN}✓ $(t 'Steam ya está instalado')${NC}"
        enable_steam_play
        return 0
    fi

    echo -e "${BLUE}🎮 $(t 'Instalando Steam...')${NC}"
    # Steam y los juegos de Windows usan librerías de 32 bits
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        run "$(t 'No se pudo activar la arquitectura de 32 bits')" sudo dpkg --add-architecture i386 || return 1
        log_success "$(t 'Arquitectura de 32 bits (i386) activada')"
    fi
    command -v wget &> /dev/null || { apt_update; apt_install wget; }

    local tmp url deb=""
    tmp=$(mktemp -d)
    chmod 755 "$tmp"
    for url in "${STEAM_DEB_URLS[@]}"; do
        if wget -qO "$tmp/steam.deb" "$url" >> "$LOG_FILE" 2>&1 \
            && [ "$(dpkg-deb -f "$tmp/steam.deb" Package 2>/dev/null)" = steam-launcher ]; then
            chmod 644 "$tmp/steam.deb"
            deb="$tmp/steam.deb"
            break
        fi
    done

    apt_update force
    if [ -n "$deb" ]; then
        apt_install_recorded "$deb" || { rm -rf "$tmp"; return 1; }
        # El instalador agrega el repositorio de Valve: de ahí salen sus librerías
        apt_update force
    elif need_debian_nonfree "$(t 'steam-installer')" && [ -n "$(available_pkgs steam-installer)" ]; then
        log_warning "$(t 'No se pudo descargar el instalador de Valve: se usa el paquete de Debian')"
        apt_install_recorded steam-installer || { rm -rf "$tmp"; return 1; }
    else
        log_error "$(t 'No se pudo descargar Steam y no está steam-installer (activa contrib/non-free en la opción %s)' "$(menu_n configurar)")"
        rm -rf "$tmp"
        return 1
    fi
    rm -rf "$tmp"
    steam_i386_libs || log_warning "$(t 'Faltan librerías de 32 bits: Steam las pedirá al abrirlo')"
    log_success "$(t 'Steam instalado (Proton viene incluido)')"
    enable_steam_play
}
#@parte comun: enable_steam_play steam_play_vdf
#@parte apt: install_proton_ge
#@parte comun: remove_proton_ge install_tlp_confirm toggle_indexer install_gaming_set power_menu

# ============================================================
# OPCIÓN 10: DESHACER OPTIMIZACIONES (COLOR: ROJO)
# ============================================================

# Programas que el script puede instalar. Sirve para ofrecer también los que se
# instalaron antes de que existiera el registro. No incluye paquetes del sistema
# que Ubuntu ya trae (python3, curl, wget): quitarlos podría romper otras cosas.
SCRIPT_PROGRAMS=(microsoft-edge-stable torbrowser-launcher tor telnet filezilla code virtualbox google-chrome-stable telegram-desktop python3-pip
    python3-venv git htop fastfetch timeshift gparted vim discord spotify-client obs-studio
    qrca build-essential alacritty gamemode mangohud steam-launcher steam-installer flatpak flatpak-builder
    openjdk-21-jdk-headless openjdk-17-jdk-headless android-sdk-platform-tools-common docker.io docker-buildx docker-compose-v2 brave-browser tlp tlp-rdw zram-tools corectrl
    nvidia-cuda-toolkit grub-customizer boot-repair refind)
#@parte apt: remove_installed_programs
#@parte comun: sysctl_default restore_sysctl_defaults
#@parte apt: disable_zram remove_tlp

# Muestra qué ajustes del script están activos. Devuelve 1 si no hay ninguno.
show_tweaks_status() {
    local changed=0 cmd
    changed_line() { echo -e "  ${YELLOW}⚙ $1${NC}"; changed=$((changed + 1)); }
    factory_line() { echo -e "  ${GREEN}✓ $1${NC}"; }

    echo -e "${YELLOW}📋 $(t 'Estado actual de los ajustes:')${NC}\n"
    if [ -s "$SYSCTL_FILE" ]; then
        changed_line "$(t 'Ajustes del sistema cambiados:')"
        sed 's/^/      /' "$SYSCTL_FILE"
    else
        factory_line "$(t 'Ajustes del sistema (RAM, inotify, BBR): de fábrica')"
    fi
    if [ -f "$RESOLVED_DNS_CONF" ] || [ -f "$NM_DNS_CONF" ]; then changed_line "$(t 'DNS: %s' "$(current_dns)")"; else factory_line "$(t 'DNS: automático (el del router)')"; fi
    if [ -f "$NM_WIFI_CONF" ]; then changed_line "$(t 'Wi-Fi: ahorro de energía desactivado')"; else factory_line "$(t 'Wi-Fi: de fábrica')"; fi
    if installed_pkgs zram-tools | grep -qx zram-tools; then changed_line "$(t 'ZRAM: instalado')"; else factory_line "$(t 'ZRAM: no instalado')"; fi
    if installed_pkgs tlp | grep -qx tlp; then
        changed_line "$(t 'Energía: TLP instalado')"
    elif command -v powerprofilesctl &> /dev/null && [ "$(powerprofilesctl get 2>/dev/null)" != "balanced" ]; then
        changed_line "$(t 'Energía: perfil %s' "$(powerprofilesctl get 2>/dev/null)")"
    else
        factory_line "$(t 'Energía: equilibrado')"
    fi
    if indexer_disabled; then
        changed_line "$(t 'Indexador de archivos: desactivado')"
    else
        factory_line "$(t 'Indexador de archivos: activo (o no hay)')"
    fi
    if [ -e /var/lib/man-db/auto-update ]; then factory_line "$(t 'Indexación de manuales: activa')"; else changed_line "$(t 'Indexación de manuales: desactivada')"; fi
    echo ""
    [ "$changed" -gt 0 ]
}

# Todo lo que el script cambia en la configuración, sin desinstalar programas
restore_all_tweaks() {
    echo -e "${YELLOW}🔧 $(t 'Ajustes del sistema (RAM, inotify, BBR...)')${NC}"
    restore_sysctl_defaults
    echo -e "${YELLOW}🌐 $(t 'DNS y Wi-Fi')${NC}"
    if [ -f "$RESOLVED_DNS_CONF" ] || [ -f "$NM_DNS_CONF" ]; then reset_dns; else echo -e "  ${GREEN}✓ $(t 'El DNS ya es el automático')${NC}"; fi
    if [ -f "$NM_WIFI_CONF" ]; then enable_wifi_powersave; else echo -e "  ${GREEN}✓ $(t 'El ahorro del Wi-Fi ya está como de fábrica')${NC}"; fi
    echo -e "${YELLOW}💾 ZRAM${NC}"
    disable_zram
    echo -e "${YELLOW}🔋 $(t 'Energía')${NC}"
    if installed_pkgs tlp | grep -qx tlp; then
        confirm "${YELLOW}$(t '¿Quitar TLP y volver al selector de energía del escritorio?')${NC}" && remove_tlp
    elif command -v powerprofilesctl &> /dev/null; then
        set_power_profile balanced
    fi
    echo -e "${YELLOW}🔎 $(t 'Indexadores')${NC}"
    local cmd
    if indexer_disabled; then
        enable_indexer
    else
        echo -e "  ${GREEN}✓ $(t 'El indexador de archivos ya está activo (o no hay)')${NC}"
    fi
    if [ -e /var/lib/man-db/auto-update ]; then
        echo -e "  ${GREEN}✓ $(t 'La indexación de manuales ya está activa')${NC}"
    else
        enable_mandb
    fi
}

# Deshacer → 5: muestra qué ajustes están cambiados y ofrece restaurarlos todos
restore_all_tweaks_menu() {
    if ! show_tweaks_status; then
        echo -e "${GREEN}✓ $(t 'No hay ajustes cambiados: todo está como de fábrica')${NC}"
    elif confirm "${RED}$(t '¿Restaurar a fábrica los ajustes marcados con ⚙?')${NC}"; then
        restore_all_tweaks
    else
        echo -e "${YELLOW}ℹ $(t 'Cancelado: no se cambió nada')${NC}"
    fi
}

undo_menu() {
    while true; do
        clear
        echo -e "${RED}${BOLD}"
        box_title "$(box_line "🩹 $(t 'DESHACER OPTIMIZACIONES')")"
        echo -e "${NC}"

        echo -e "  ${RED} 1)${NC} 📦 $(t 'Ver y quitar PROGRAMAS instalados por el script')"
        echo -e "  ${RED} 2)${NC} 🔧 $(t 'Restaurar ajustes del sistema (RAM, inotify, BBR...) a sus valores de fábrica')"
        echo -e "  ${RED} 3)${NC} 💾 $(t 'Desactivar ZRAM')"
        echo -e "  ${RED} 4)${NC} 🔋 $(t 'Quitar TLP y volver al selector de energía del escritorio')"
        echo -e "  ${RED} 5)${NC} 📋 $(t 'Ver qué AJUSTES están cambiados y restaurarlos todos (no toca programas)')"
        echo -e "  ${RED} 6)${NC} 🍷 $(t 'Quitar Proton-GE')"
        echo -e "  ${RED} 7)${NC} 🤖 $(t 'Quitar Android Studio y/o el SDK de Android')"
        echo -e "  ${RED} 8)${NC} 📦 $(t 'Quitar los SDK de Flatpak (KDE, GNOME, Freedesktop)')"
        echo -e "  ${RED} 9)${NC} 🐳 $(t 'Quitar Docker (conservando tus datos, o eliminación nuclear)')"
        echo -e "  ${RED}10)${NC} 💥 $(t 'ELIMINACIÓN NUCLEAR de todo lo de desarrollo (Android, Flatpak SDK, Docker)')"
        echo -e "         $(t 'con respaldos antes de borrar')"
        echo -e "  ${RED}11)${NC} 📝 $(t 'Quitar el registro de auditoría (auditd)')"
        echo -e "\n  ${RED} 0)${NC} 🔙 $(t 'Volver')"
        echo -e "\n${YELLOW}ℹ $(t 'Otros cambios se deshacen en su menú: kernel (%s), distribución original (%s),' "$(menu_n kernel)" "$(menu_n revertir)")${NC}"
        echo -e "${YELLOW}  $(t 'accesos directos (%s), DNS/BBR/Wi-Fi (%s), energía e indexador (%s)' "$(menu_n accesos)" "$(menu_n red)" "$(menu_n energia)")${NC}\n"
        read -r -p "📌 $(t 'Opción (0-11):') " undo_option

        case $undo_option in
            1) submenu_run remove_installed_programs ;;
            2) submenu_run restore_sysctl_defaults ;;
            3) submenu_run disable_zram ;;
            4) submenu_run remove_tlp ;;
            6) submenu_run remove_proton_ge ;;
            7) submenu_run remove_android ;;
            8) submenu_run remove_flatpak_sdks ;;
            9) submenu_run remove_docker ;;
            10) submenu_run dev_nuclear ;;
            11) submenu_run disable_audit ;;
            5) submenu_run restore_all_tweaks_menu ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@parte comun: datos_info_quiet info_title cpu_temperature info_summary
#@parte apt: info_fastfetch

# Ejecuta inxi: el instalado o el paquete oficial de Debian, usado sin instalar
info_inxi() {
    local flags="$1" tmp
    if command -v inxi &> /dev/null; then
        # shellcheck disable=SC2086  # varias opciones
        inxi $flags
        return
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ $(t 'inxi no está instalado. Se puede ver sin instalar: se descarga el paquete oficial de')${NC}"
    echo -e "${CYAN}  $(t 'Debian (~350 KB) a una carpeta temporal y se borra al terminar.')${NC}"
    confirm "${CYAN}$(t '¿Verlo sin instalar?')${NC}" || return 0
    tmp=$(mktemp -d)
    apt_update
    if (cd "$tmp" && run "$(t 'No se pudo descargar inxi')" apt-get download inxi) \
        && dpkg-deb -x "$tmp"/inxi_*.deb "$tmp/x"; then
        # shellcheck disable=SC2086  # varias opciones
        perl "$tmp/x/usr/bin/inxi" $flags
    fi
    rm -rf "$tmp"
}
#@parte comun: info_cpu_ram info_gpu
#@parte apt: info_disks
#@parte comun: info_temps info_network info_battery info_usb info_diagnostics
#@parte apt: info_script_changes

# Informe completo en texto, sin preguntas ni descargas
info_full_report() {
    local was=$INFO_QUIET
    INFO_QUIET=true
    echo "$(t 'Informe de Linux Ultimate Tools (%s) · %s' Debian "$(date '+%Y-%m-%d %H:%M')")"
    info_summary
    info_cpu_ram
    info_gpu
    info_disks
    info_temps
    info_network
    info_battery
    info_usb
    info_diagnostics
    info_script_changes
    if command -v inxi &> /dev/null; then
        info_title "INXI"
        inxi -Fxxz -c 0 2>/dev/null | sed 's/^/  /'
    fi
    INFO_QUIET=$was
}
#@parte comun: privacy_filter info_search info_save_report

# Prueba rápida: velocidad del disco del usuario y de internet
info_benchmark() {
    local file free out
    info_title "$(t 'VELOCIDAD DEL DISCO (carpeta personal)')"
    free=$(df -Pm "$HOME" | awk 'NR == 2 {print $4}')
    if [ "${free:-0}" -lt 2048 ]; then
        echo "  $(t 'No hay espacio libre suficiente para la prueba (hace falta 2 GB)')"
    else
        file="$HOME/.prueba-velocidad-uut"
        out=$(LC_ALL=C dd if=/dev/zero of="$file" bs=1M count=1024 oflag=direct conv=fdatasync 2>&1 | tail -1)
        echo "  $(t 'Escritura: %s' "${out##*, }")"
        out=$(LC_ALL=C dd if="$file" of=/dev/null bs=1M iflag=direct 2>&1 | tail -1)
        echo "  $(t 'Lectura:   %s' "${out##*, }")"
        rm -f "$file"
    fi

    info_title "$(t 'INTERNET')"
    local avg start end bytes=50000000
    avg=$(LC_ALL=C ping -c 4 -q 1.1.1.1 2>/dev/null | awk -F'/' '/^rtt/ {print $5}')
    echo "  $(t 'Latencia (ping a 1.1.1.1): %s%s' "${avg:+$avg ms}" "${avg:-$(t 'sin respuesta')}")"
    start=$(date +%s.%N)
    if command -v wget &> /dev/null && wget -qO /dev/null "https://speed.cloudflare.com/__down?bytes=$bytes" 2>> "$LOG_FILE"; then
        end=$(date +%s.%N)
        awk -v fmt="$(t 'Descarga: %.0f Mb/s (50 MB desde Cloudflare)')" -v b="$bytes" -v t="$(awk -v a="$start" -v z="$end" 'BEGIN {print z - a}')" \
            'BEGIN {printf "  " fmt "\n", b * 8 / t / 1000000}'
    else
        echo "  $(t 'Descarga: no se pudo medir (¿hay conexión a internet?)')"
    fi
    echo "  $(t '(Valores aproximados: repítela si el equipo estaba ocupado)')"
}

# ------------------------------------------------------------
# Auditoría de seguridad
# - Lynis (CISOfy, GPL-3.0): revisa la seguridad del sistema y da un puntaje con sugerencias.
#   Se puede usar sin instalar: se baja el paquete oficial de la distro (firmado) a una carpeta
#   temporal y se borra al terminar.
# - auditd (Linux Audit, GPL-2.0): registra cambios en usuarios, sudo, SSH, hora, módulos...
#   Las reglas son propias de este script, sin "-e 2" (no se bloquean) y se quitan cuando quieras.
# Idea inspirada en Linux-Security-Policy de Jeff Starke (Starke427): no se usa su código
# porque su repositorio no tiene licencia.
# ------------------------------------------------------------
AUDIT_RULES_FILE="/etc/audit/rules.d/60-ultimate-tools.rules"
SECURITY_DIR="$HOME/auditoria-seguridad"
#@parte auditoria: lynis_summary
#@parte apt: security_audit_lynis
#@parte auditoria: audit_rules_active

# Reglas del script: solo vigila rutas que existen y llamadas que existen en este procesador
build_audit_rules() {
    local p arch
    echo "## Debian Ultimate Tools: registro de auditoría (se quita desde el menú 2 → 5)"
    echo "## Reglas propias del script (AGPL-3.0-or-later). Sin -e 2: no se bloquean hasta reiniciar."
    for p in "/etc/passwd:identidad" "/etc/group:identidad" "/etc/shadow:identidad" "/etc/gshadow:identidad" \
        "/etc/security/opasswd:identidad" "/etc/sudoers:sudo" "/etc/sudoers.d:sudo" \
        "/etc/ssh/sshd_config:ssh" "/etc/ssh/sshd_config.d:ssh" "/etc/localtime:hora" \
        "/etc/hosts:red" "/etc/hostname:red" "/etc/netplan:red" "/etc/crontab:tareas" "/etc/cron.d:tareas" \
        "/var/spool/cron:tareas" "/etc/systemd/system:servicios" "/etc/apt/sources.list:repositorios" \
        "/etc/apt/sources.list.d:repositorios" "/etc/pacman.conf:repositorios" "/etc/pacman.d:repositorios" "/var/log/faillog:sesiones" "/var/log/lastlog:sesiones"; do
        [ -e "${p%%:*}" ] && echo "-w ${p%%:*} -p wa -k ${p#*:}"
    done
    for p in /usr/bin/kmod /usr/sbin/insmod /usr/sbin/rmmod /usr/sbin/modprobe; do
        [ -e "$p" ] && [ ! -L "$p" ] && echo "-w $p -p x -k modulos"
    done
    arch=$(uname -m)
    if [ "$arch" = x86_64 ] || [ "$arch" = aarch64 ]; then
        echo "-a always,exit -F arch=b64 -S init_module -S finit_module -S delete_module -k modulos"
        echo "-a always,exit -F arch=b64 -S mount -S umount2 -F auid>=1000 -F auid!=4294967295 -k montajes"
        echo "-a always,exit -F arch=b64 -S adjtimex -S settimeofday -S clock_settime -k hora"
    fi
}
#@parte apt: enable_audit
#@parte auditoria: show_audit_events
#@parte apt: disable_audit
#@parte auditoria: datos_linaudit_git linaudit_cleanup
LINAUDIT_BIN="/usr/local/bin/linaudit"
LINAUDIT_STATE="$STATE_DIR/linaudit.txt"
LINAUDIT_MIN_RUST="1.85"
#@parte auditoria: version_ge linaudit_need_cc linaudit_get_cargo linaudit_build linaudit_run security_audit_linaudit remove_linaudit security_menu
#@parte comun: info_htop datos_sysmon sysmon_installed sysmon_psutil_pkg sysmon_download sysmon_temp_psutil install_sysmonitor remove_sysmonitor info_sysmonitor

sysinfo_menu() {
    $INFO_QUIET || ensure_lspci > /dev/null 2>&1
    local option level
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "$(box_line "📊 $(t 'INFORMACIÓN DEL SISTEMA')")"
        echo -e "${NC}"
        echo -e "${CYAN}👀 $(t 'Vistas rápidas:')${NC}"
        echo -e "  ${CYAN} 1)${NC} $(t 'Resumen rápido (sin internet ni instalar nada)')"
        echo -e "  ${CYAN} 2)${NC} $(t 'Fastfetch (el instalado o uno temporal)')"
        echo -e "  ${CYAN} 3)${NC} $(t 'inxi: informe completo (el instalado o uno temporal)')"
        echo -e "  ${CYAN} 4)${NC} $(t 'htop: procesos en vivo (qué consume CPU y memoria)')"
        echo -e "  ${CYAN} 5)${NC} $(t 'SysMonitorPro: todo en vivo, con temperaturas, GPU y FPS (temporal o instalado)')"
        echo -e "\n${CYAN}🔩 $(t 'Hardware en detalle:')${NC}"
        echo -e "  ${CYAN} 6)${NC} $(t 'CPU y memoria RAM (cada módulo y ranuras libres)')"
        echo -e "  ${CYAN} 7)${NC} $(t 'Tarjeta gráfica y driver en uso')"
        echo -e "  ${CYAN} 8)${NC} $(t 'Discos, espacio y salud (SMART)')"
        echo -e "  ${CYAN} 9)${NC} $(t 'Temperaturas y ventiladores')"
        echo -e "  ${CYAN}10)${NC} $(t 'Red: IP, Wi-Fi, velocidad del enlace y DNS')"
        echo -e "  ${CYAN}11)${NC} $(t 'Batería: salud y ciclos')"
        echo -e "  ${CYAN}12)${NC} $(t 'USB y periféricos')"
        echo -e "\n${CYAN}🩺 $(t 'Estado del sistema:')${NC}"
        echo -e "  ${CYAN}13)${NC} $(t 'Diagnóstico: servicios fallidos, errores, arranque y procesos')"
        echo -e "  ${CYAN}14)${NC} $(t 'Qué cambió este script')"
        echo -e "\n${CYAN}🧰 $(t 'Herramientas:')${NC}"
        echo -e "  ${CYAN}15)${NC} $(t 'Buscar en toda la información')"
        echo -e "  ${CYAN}16)${NC} $(t 'Guardar informe completo para compartir (sin datos personales)')"
        echo -e "  ${CYAN}17)${NC} $(t 'Prueba de rendimiento (disco e internet)')"
        echo -e "\n  ${CYAN} 0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-17):') " option
        case $option in
            1) submenu_run info_summary ;;
            2) submenu_run info_fastfetch ;;
            3)
                read -r -p "  $(t 'Nivel: 1) normal  2) muy detallado [1]:') " level
                if [ "$level" = 2 ]; then info_inxi "-Fxxx"; else info_inxi "-F"; fi ;;
            4) submenu_run info_htop ;;
            5) submenu_run info_sysmonitor ;;
            6) submenu_run info_cpu_ram ;;
            7) submenu_run info_gpu ;;
            8) submenu_run info_disks ;;
            9) submenu_run info_temps ;;
            10) submenu_run info_network ;;
            11) submenu_run info_battery ;;
            12) submenu_run info_usb ;;
            13) submenu_run info_diagnostics ;;
            14) submenu_run info_script_changes ;;
            15) submenu_run info_search ;;
            16) submenu_run info_save_report ;;
            17) submenu_run info_benchmark ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# ============================================================
# MIGRACIÓN DESDE "KUBUNTU LITE"
# ============================================================

# ============================================================
# MENÚ PRINCIPAL (COLOR: CIAN)
# ============================================================

# Debian y sus derivadas (MX Linux, LMDE, Kali, Raspberry Pi OS...). Las basadas en
# Ubuntu tienen su propio script (ubuntu-ultimate-tools.sh); en cualquier otra
# distribución solo está el menú de arranque, que sirve en todas.
debian_based() {
    local ids=" $(os_release_value ID) $(os_release_value ID_LIKE) "
    [[ "$ids" == *" debian "* && "$ids" != *" ubuntu "* ]]
}

ubuntu_based() {
    [[ " $(os_release_value ID) $(os_release_value ID_LIKE) " == *" ubuntu "* ]]
}

BOOT_ONLY=false

boot_only_menu() {
    while true; do
        print_header
        if ubuntu_based; then
            echo -e "${CYAN}ℹ $(t '%s está basado en Ubuntu: usa ubuntu-ultimate-tools.sh, que tiene todo.' "$BOOT_DISTRO")${NC}"
            echo -e "${CYAN}  $(t 'Aquí está disponible el menú de arranque (GRUB y EFI), que sirve en cualquier Linux.')${NC}\n"
        else
            echo -e "${CYAN}ℹ $(t 'En %s está disponible el menú de arranque (GRUB y EFI), que sirve en' "$BOOT_DISTRO")${NC}"
            echo -e "${CYAN}  $(t 'Ubuntu, Debian, Arch, Manjaro, Fedora y openSUSE. El resto del script es para Debian.')${NC}\n"
        fi
        echo -e "${CYAN}📌 $(t '¿Qué deseas hacer?')${NC}\n"
        echo -e "  ${CYAN} 1)${NC} $(t '🔧 ARRANQUE: reparar GRUB/EFI, orden y sistema por defecto, rescate desde USB')"
        echo ""
        echo -e "  ${CYAN} 2)${NC} $(t '💿 SISTEMAS Y USB: descargar ISOs, crear USB de instalación, Ventoy y Tails')"
        echo ""
        echo -e "  ${CYAN} 3)${NC} $(t '🔌 Apagar / Reiniciar sistema')"
        echo -e "\n  ${CYAN} L)${NC} 🌐 Idioma / Language"
        echo -e "  ${CYAN} T)${NC} $(t '🎨 Colores del script')"
        echo -e "  ${CYAN} 0)${NC} $(t '❌ Salir')"
        echo ""
        read -r -p "🔢 $(t 'Opción (0-%s): ' 3)" option
        case $option in
            1|18) ( MENU_SUBSHELL=1; grub_repair_menu ) ;;
            2|19) ( MENU_SUBSHELL=1; create_usb_menu ) ;;
            3|21) ( MENU_SUBSHELL=1; shutdown_menu ) ;;
            l|L) language_menu ;;
            t|T) theme_menu ;;
            0) ut_goodbye; exit 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1 ;;
        esac
    done
}
#@parte usb: datos_usb_distros usb_download_dir usb_norm_sums usb_pick_from_sums usb_first_hash usb_hash_of usb_hash_name usb_check_signature usb_get usb_index_names usb_sorted usb_windows_sum usb_resolve_download usb_choose_distro usb_download_iso usb_write_sum_file usb_pick_local_iso usb_entry_pattern usb_official_sum_for usb_sum_lookup usb_known_sum usb_verify_local_iso usb_check_iso usb_candidates usb_pick_device usb_unmount_dev create_usb_menu tails_update datos_ventoy_dir ventoy_get_tool ventoy_has ventoy_need_partitioner ventoy_part_label ventoy_find_part ventoy_run ventoy_candidates ventoy_pick_and_mount ventoy_list_images ventoy_write_json ventoy_conf_set ventoy_alias_for ventoy_install ventoy_add ventoy_guess_name ventoy_manage ventoy_persistence_kind ventoy_persistence ventoy_update ventoy_menu

main_menu() {
    $BOOT_ONLY && boot_only_menu
    while true; do
        print_header
        echo -e "${CYAN}📌 $(t '¿Qué deseas hacer?')${NC}\n"
        echo -e "  ${CYAN} 1)${NC} $(t '🔄 ACTUALIZAR SISTEMA (actualizar paquetes o subir de versión)')"
        echo -e "  ${CYAN} 2)${NC} $(t '🛡️ AUDITORÍA DE SEGURIDAD (Lynis, linaudit y registro)')"
        echo -e "  ${CYAN} 3)${NC} $(t '📊 Información del sistema y hardware')"
        echo ""
        echo -e "  ${CYAN} 4)${NC} $(t '🚮 Eliminar aplicaciones preinstaladas')"
        echo -e "  ${CYAN} 5)${NC} $(t '🧹 Quitar accesos directos (escritorio y panel)')"
        echo ""
        echo -e "  ${CYAN} 6)${NC} $(t '📦 Instalar software opcional')"
        echo -e "  ${CYAN} 7)${NC} $(t '💻 Instalar Alacritty (terminal GPU, con colores Tokyo Night)')"
        echo -e "  ${CYAN} 8)${NC} $(t '🎨 TEMA DEL ESCRITORIO: Tokyo Night completo (Plasma o GNOME)')"
        echo -e "  ${CYAN} 9)${NC} $(t '🩹 Deshacer optimizaciones / quitar programas')"
        echo -e "  ${CYAN}10)${NC} $(t '⏪ Revertir a la instalación original')"
        echo ""
        echo -e "  ${CYAN}11)${NC} $(t '🔩 Configurar sistema (contrib/non-free, backports, manuales)')"
        echo -e "  ${CYAN}12)${NC} $(t '🎮 GPU y drivers (NVIDIA/AMD/Intel)')"
        echo -e "  ${CYAN}13)${NC} $(t '🐧 Kernel (oficial, backports, Liquorix, XanMod)')"
        echo -e "  ${CYAN}14)${NC} $(t '💾 Optimizar Memoria RAM (automático)')"
        echo -e "  ${CYAN}15)${NC} $(t '🌐 Red, DNS y firmware')"
        echo -e "  ${CYAN}16)${NC} $(t '🔌 Periféricos: impresoras, escáneres, cámaras, Bluetooth, mandos...')"
        echo -e "  ${CYAN}17)${NC} $(t '🔋 Energía y rendimiento')"
        echo -e "  ${CYAN}18)${NC} $(t '🔧 ARRANQUE: reparar GRUB/EFI, orden y sistema por defecto, rescate desde USB')"
        echo ""
        echo -e "  ${CYAN}19)${NC} $(t '💿 SISTEMAS Y USB: descargar ISOs, crear USB de instalación, Ventoy y Tails')"
        echo ""
        echo -e "  ${CYAN}20)${NC} $(t '🌐 Web del proyecto y repositorio (abre la web en el navegador)')"
        echo -e "  ${CYAN}21)${NC} $(t '🔌 Apagar / Reiniciar sistema')"
        echo -e "\n  ${CYAN} L)${NC} 🌐 Idioma / Language"
        echo -e "  ${CYAN} T)${NC} $(t '🎨 Colores del script')"
        echo -e "  ${CYAN} 0)${NC} $(t '❌ Salir')"
        echo -e "\n${YELLOW}ℹ $(t 'Versión beta: los perfiles automáticos llegan en una próxima versión.')${NC}"
        echo ""
        ut_signature
        read -r -p "🔢 $(t 'Opción (0-%s): ' 21)" option

        case $option in
            1) ( MENU_SUBSHELL=1; system_update_menu ) ;;
            2) ( MENU_SUBSHELL=1; security_menu ) ;;
            3) ( MENU_SUBSHELL=1; sysinfo_menu ) ;;
            4) ( MENU_SUBSHELL=1; select_apps_to_remove ) ;;
            5) ( MENU_SUBSHELL=1; remove_shortcuts_menu ) ;;
            6) ( MENU_SUBSHELL=1; select_optional_software ) ;;
            7) ( MENU_SUBSHELL=1; install_custom_software ) ;;
            9) ( MENU_SUBSHELL=1; undo_menu ) ;;
            10) ( MENU_SUBSHELL=1; revert_changes ) ;;
            11) ( MENU_SUBSHELL=1; configure_system ) ;;
            12) ( MENU_SUBSHELL=1; optimize_gpu_menu ) ;;
            13) ( MENU_SUBSHELL=1; optimize_kernel_menu ) ;;
            14) ( MENU_SUBSHELL=1; optimize_ram_menu ) ;;
            15) ( MENU_SUBSHELL=1; network_menu ) ;;
            17) ( MENU_SUBSHELL=1; power_menu ) ;;
            18) ( MENU_SUBSHELL=1; grub_repair_menu ) ;;
            19) ( MENU_SUBSHELL=1; create_usb_menu ) ;;
            20) ( MENU_SUBSHELL=1; open_repo ) ;;
            21) ( MENU_SUBSHELL=1; shutdown_menu ) ;;
            8) ( MENU_SUBSHELL=1; desktop_theme_menu ) ;;
            16) ( MENU_SUBSHELL=1; peripherals_menu ) ;;
            0)
                ut_goodbye
                exit 0
                ;;
            mate|🧉) ( MENU_SUBSHELL=1; mate_easter_egg ) ;;
            l|L) language_menu ;;
            t|T) theme_menu ;;
            *)
                echo -e "${RED}❌ $(t 'Opción inválida')${NC}"
                sleep 1
                ;;
        esac
    done
}
#@parte comun: datos_notice_version

first_run_notice() {
    [ "$(sed -n 's/^version=//p' "$NOTICE_FILE" 2>/dev/null)" = "$NOTICE_VERSION" ] && return 0
    $NOTICE_OK && { notice_save; return 0; }
    echo -e "${CYAN}${BOLD}📜 $(t 'AVISO ANTES DEL PRIMER USO')${NC}\n"
    echo -e "${BOLD}$(t 'Linux Ultimate Tools · Debian (beta)')${NC} $(t 'es software libre bajo la licencia') ${BOLD}$(t 'GNU AGPL-3.0')${NC} ($(t 'archivo LICENSE).')"
    echo -e "  • $(t 'Puedes usarlo, estudiarlo, modificarlo y compartirlo. Si distribuyes una versión modificada,')"
    echo -e "    $(t 'o la ofreces como servicio en red, debes publicar su código con la misma licencia.')"
    echo -e "  • $(t 'Se ofrece') ${BOLD}$(t 'SIN GARANTÍA')${NC} $(t 'de ningún tipo (secciones 15 y 16 de la licencia).')"
    echo -e "  • ${YELLOW}⚠ $(t 'Este script MODIFICA TU SISTEMA:')${NC} $(t 'quita programas, cambia el arranque (GRUB),')"
    echo -e "    $(t 'instala kernels y drivers... Casi todo se puede deshacer (opciones %s y %s del menú),' "$(menu_n deshacer)" "$(menu_n revertir)")"
    echo -e "    $(t 'pero conviene tener una copia de seguridad de tus archivos.')"
    echo -e "  • $(t 'Créditos y licencias de todo el software que usa: CREDITOS.md')"
    echo -e "\n${CYAN}$(t 'No necesitas aceptar la licencia para usar el script: esto solo confirma que entiendes lo que hace.')${NC}"
    echo -e "${CYAN}$(t 'Este aviso aparece una sola vez.')${NC}\n"
    if [ ! -t 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'Para usarlo sin terminal interactiva (por ejemplo en servidores o tareas programadas),')${NC}"
        echo -e "${YELLOW}  $(t 'agrega --entiendo después de leer este aviso.')${NC}"
        exit 1
    fi
    local answer
    read -r -p "$(t '¿Entiendes y quieres continuar? (s/n):') " answer
    if [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
        notice_save
        echo ""
    else
        echo -e "\n${YELLOW}$(t 'De acuerdo: no se cambió nada. Puedes volver cuando quieras.')${NC}"
        exit 0
    fi
}
#@parte comun: notice_save

SCRIPT_FAMILY=debian
#@parte comun: right_script_family datos_update update_version_newer update_notice_packaged update_check update_with_git offer_right_script

# ============================================================
# INICIO
# ============================================================

# Carpeta del registro. Los registros que dejaban las versiones anteriores en la carpeta personal
# (de cualquiera de los tres scripts) se mueven ahí. Como root no se toca nada: el script no corre así,
# salvo abierto desde un Live USB sobre el sistema del disco (UT_EN_CHROOT): ahí va a /root
if [ "${UT_EN_CHROOT:-}" = 1 ] || [ "$EUID" -eq 0 ]; then
    LOG_DIR="$HOME/registros"
    mkdir -p "$LOG_DIR"
    LOG_FILE="$LOG_DIR/$(basename "$LOG_FILE")"
elif [ "$EUID" -ne 0 ]; then
    if ! mkdir -p "$LOG_DIR" 2> /dev/null || ! [ -w "$LOG_DIR" ]; then
        LOG_DIR="$STATE_DIR/registros"
        mkdir -p "$LOG_DIR"
    fi
    LOG_FILE="$LOG_DIR/debian-ultimate-tools.log"
    for old in ubuntu debian arch; do
        [ -f "$HOME/$old-ultimate-tools.log" ] \
            && mv -f "$HOME/$old-ultimate-tools.log" "$LOG_DIR/$old-ultimate-tools-anterior.log" 2> /dev/null
    done
fi

# La versión se puede ver siempre (también como root)
case ${1:-} in
    -v|--version) echo "Linux Ultimate Tools ${UT_VERSION} (${UT_VERSION_DATE}) · $(basename "$0") (beta)"
        echo "$(t 'Hecho en Argentina 🇦🇷 por Oldtheone') · https://github.com/george0884/linux-ultimate-tools"
        echo "Web: https://george0884.github.io/linux-ultimate-tools"
        echo "© 2026 Oldtheone. $(t 'Software libre con licencia GNU AGPL v3 o posterior, sin ninguna garantía.')"; exit 0 ;;
    # Prueba que se encuentren las ISOs de la opción de crear USB (sin bajarlas). La usa el control semanal
    --probar-descargas) usb_test_all; exit $? ;;
esac
# Como root solo desde un Live USB (el de Arch y el de Manjaro entran como root) o dentro del sistema montado
if [ "$EUID" -eq 0 ] && [ "${UT_EN_CHROOT:-}" != 1 ] && ! is_live_session; then
    echo -e "${RED}❌ $(t 'No ejecutes este script como root (no uses sudo)')${NC}"
    exit 1
fi
UT_ARGS=("$@")   # para volver a abrirse igual después de actualizarse
# El idioma va primero, para que hasta la ayuda y los errores salgan en el elegido
for ((i = 1; i < $#; i++)); do [[ "${!i}" == --idioma || "${!i}" == --lang ]] && { j=$((i + 1)); UT_LANG_ARG=${!j}; }; done
ut_language_init
ut_theme_init
NOTICE_OK=false
case ${1:-} in
    -h|--ayuda) echo "$(t 'Uso: %s [--entiendo]   (menú interactivo; versión beta para Debian y derivadas)' "${UT_COMANDO:-$0}")"
                echo "  --entiendo   $(t 'No mostrar el aviso del primer uso (si ya lo leíste)')"
                echo "  --idioma XX  $(t 'Idioma: es, en... (--lang en también sirve)')"
                echo "  --version    $(t 'Muestra la versión')"; exit 0 ;;
    --entiendo) NOTICE_OK=true ;;
    --idioma|--lang) shift ;;   # ya se leyó antes, en ut_language_init
    "") ;;
    *) echo -e "${RED}❌ $(t 'Opción desconocida: %s' "$1")${NC} ($(t 'en la beta no hay perfiles automáticos'))"; exit 1 ;;
esac

set_terminal_title "Linux Ultimate Tools · Debian (beta) · $(os_release_value PRETTY_NAME)"

# Antes de pedir la contraseña o tocar nada
first_run_notice
update_check
[ "${UT_EN_CHROOT:-}" = 1 ] || offer_right_script
# Como root en un Live USB sin sudo instalado: los comandos se ejecutan directo
if [ "$EUID" -eq 0 ] && ! command -v sudo &> /dev/null; then
    UT_SUDO_DIR=$(mktemp -d)
    printf '%s\n' '#!/bin/bash' 'while [[ "${1:-}" == -* ]]; do shift; done' '[ $# -eq 0 ] || exec "$@"' > "$UT_SUDO_DIR/sudo"
    chmod +x "$UT_SUDO_DIR/sudo"
    PATH="$UT_SUDO_DIR:$PATH"
fi

if ! command -v sudo &> /dev/null; then
    echo -e "${RED}❌ $(t 'Falta sudo. Instálalo como root (su -c '\''apt install sudo'\'') y agrega tu usuario:')${NC}"
    echo -e "${RED}   $(t 'su -c '\''usermod -aG sudo %s'\''  (después cierra sesión y vuelve a entrar)' "$USER")${NC}"
    exit 1
fi

echo "=== Linux Ultimate Tools · Debian (beta) ${UT_VERSION} - $(date) ===" > "$LOG_FILE"

# Pide la contraseña una sola vez y la mantiene activa mientras corre el script
echo -e "${YELLOW}🔑 $(t 'Se necesitan permisos de administrador')${NC}"
# En un Live USB el usuario no tiene contraseña: si la pide igual, se sigue con Enter
if is_live_session && [ "$EUID" -ne 0 ]; then
    echo -e "${CYAN}   💿 $(t 'Estás en un Live USB: no hay contraseña. Si te la pide, presiona Enter (vacía)')${NC}"
fi
if ! sudo -v; then
    echo -e "${RED}❌ $(t 'No se pudo obtener sudo. En Debian, si instalaste con contraseña de root,')${NC}"
    echo -e "${RED}   $(t 'tu usuario no está en el grupo sudo: su -c '\''usermod -aG sudo %s'\'' y vuelve a entrar.' "$USER")${NC}"
    exit 1
fi
while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 60; done 2>/dev/null &

# Abierto desde un Live USB sobre el sistema del disco (live_chroot_run): solo el menú de arranque
if [ "${UT_EN_CHROOT:-}" = 1 ]; then
    boot_detect
    grub_repair_menu
    exit 0
fi

boot_detect
if debian_based; then
    detect_flavor
    boot_detect   # otra vez, ahora con el nombre detectado
    repair_broken_packages
    cleanup_pending_kernels
    if [ "$(os_release_value ID)" != debian ]; then
        echo -e "${YELLOW}⚠ $(t 'Este script está probado en Debian; en %s algunas opciones pueden variar' "$(os_release_value NAME)")${NC}"
        sleep 2
    fi
else
    BOOT_ONLY=true
    FLAVOR_NAME="$BOOT_DISTRO" DESKTOP_NAME="$(t 'modo arranque')"
fi

main_menu
