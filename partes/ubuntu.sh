#@ partes/ubuntu.sh — lo propio del script de Ubuntu y el orden de todo el script.
#@ Las líneas "#@parte pieza: nombres" se reemplazan por esas funciones de partes/<pieza>.sh al correr "bash armar.sh".
#@ Las líneas "#@" no pasan al script final.
#!/bin/bash
# Si lo lanzaron con "sh script.sh" (dash, o bash en modo sh), se vuelve a abrir con bash: el script usa cosas de bash.
[ -n "${BASH_VERSION:-}" ] && ! shopt -qo posix 2>/dev/null || exec bash "$0" "$@"

# ============================================================
# Script: Linux Ultimate Tools — edición Ubuntu (ubuntu-ultimate-tools.sh)
# Descripción: Limpia, optimiza y repara Ubuntu y sus derivadas desde un solo menú
# Versión: la de UT_VERSION, más abajo (también: ubuntu-ultimate-tools.sh --version)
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
    actualizar origenes auditoria info eliminar_apps snap_nuclear accesos
    software alacritty tema reinstalar_snap deshacer revertir
    configurar gpu kernel ram red perifericos
    energia perfiles arranque descargar repositorio apagar
)
# El registro va en la carpeta del programa (donde está el script), en registros/.
# Si ahí no se puede escribir (p. ej. el script está en /usr/local/bin), va con el estado del script.
LOG_DIR="$(dirname "$(readlink -f "$0")")/registros"
LOG_FILE="$LOG_DIR/ubuntu-ultimate-tools.log"
SCRIPT_PATH=$(readlink -f "${BASH_SOURCE[0]}")

# Estado guardado entre ejecuciones (lo usa "Revertir")
STATE_DIR="$HOME/.local/share/ubuntu-ultimate-tools"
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
    box_title "║                       LINUX ULTIMATE TOOLS                       ║" "$(box_line "$(t 'Transformación y Optimización Extrema')")"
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

SYSCTL_FILE="/etc/sysctl.d/99-ubuntu-ultimate-tools.conf"
BBR_MODULES_FILE="/etc/modules-load.d/ubuntu-ultimate-tools-bbr.conf"
#@parte comun: set_sysctl datos_whiptail_colors checklist_tool t_item checklist_select

# ============================================================
# SABOR DE UBUNTU Y ESCRITORIO
# ============================================================

FLAVOR=""          # kubuntu, ubuntu, xubuntu, lubuntu, mate, budgie, cinnamon, unity, studio, edubuntu, kylin, server
FLAVOR_NAME=""     # Nombre para mostrar (Kubuntu, Xubuntu...)
FLAVOR_META=""     # Meta-paquete del sabor (kubuntu-desktop...)
DESKTOP=""         # kde, gnome, xfce, lxqt, mate, budgie, cinnamon, unity, ukui, none
DESKTOP_NAME=""    # Nombre del escritorio para mostrar

# sabor|nombre|meta-paquete|escritorio|nombre del escritorio|paquete que lo identifica si ya no está el meta-paquete
# El orden importa: Ubuntu Studio y Edubuntu instalan también otros meta-paquetes.
FLAVORS=(
    "studio|Ubuntu Studio|ubuntustudio-desktop|kde|KDE Plasma|ubuntustudio-default-settings"
    "edubuntu|Edubuntu|edubuntu-desktop|gnome|GNOME|edubuntu-default-settings"
    "kubuntu|Kubuntu|kubuntu-desktop|kde|KDE Plasma|plasma-workspace"
    "xubuntu|Xubuntu|xubuntu-desktop|xfce|Xfce|xfce4-session"
    "lubuntu|Lubuntu|lubuntu-desktop|lxqt|LXQt|lxqt-session"
    "mate|Ubuntu MATE|ubuntu-mate-desktop|mate|MATE|mate-session-manager"
    "budgie|Ubuntu Budgie|ubuntu-budgie-desktop|budgie|Budgie|budgie-desktop"
    "cinnamon|Ubuntu Cinnamon|ubuntucinnamon-desktop|cinnamon|Cinnamon|cinnamon"
    "unity|Ubuntu Unity|ubuntu-unity-desktop|unity|Unity|unity"
    "kylin|Ubuntu Kylin|ubuntukylin-desktop|ukui|UKUI|ukui-session-manager"
    "ubuntu|Ubuntu|ubuntu-desktop|gnome|GNOME|gnome-shell"
    "ubuntu|Ubuntu|ubuntu-desktop-minimal|gnome|GNOME|gnome-shell"
)

# Detecta el sabor por su meta-paquete o, si se quitó ("Revertir a distribución original"), por su escritorio
detect_flavor() {
    local entry meta marker found=""
    for entry in "${FLAVORS[@]}"; do
        IFS='|' read -r _ _ meta _ _ marker <<< "$entry"
        if installed_pkgs "$meta" | grep -qx -- "$meta"; then found=$entry; break; fi
    done
    # Si se quitó con "Revertir a distribución original", queda anotado: así un Ubuntu mínimo no se confunde con el completo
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
        FLAVOR=server FLAVOR_NAME="Ubuntu Server" FLAVOR_META="" DESKTOP=none DESKTOP_NAME="$(t 'sin escritorio')"
    fi
    # KDE neon tiene Plasma como Kubuntu, pero no es Kubuntu: sus propios repositorios (sin el PPA
    # de Kubuntu), su meta-paquete (neon-desktop) y se actualiza con apt full-upgrade (su documentación)
    if [ "$(os_release_value ID)" = neon ]; then
        local variant
        variant=$(os_release_value VARIANT)   # "User Edition", "Testing Edition"...
        FLAVOR=neon FLAVOR_META=""
        FLAVOR_NAME="KDE neon${variant:+ $variant}"
        installed_pkgs neon-desktop | grep -qx neon-desktop && FLAVOR_META=neon-desktop
        [ "$DESKTOP" = none ] && DESKTOP=kde DESKTOP_NAME="KDE Plasma"
    fi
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
        lxqt) desk_list=APPS_LXQT ;;
        mate) desk_list=APPS_MATE ;;
        budgie) desk_list=APPS_BUDGIE ;;
        cinnamon) desk_list=APPS_CINNAMON ;;
        unity) desk_list=APPS_UNITY ;;
        *) printf '%s\n' "${APPS_COMMON[@]}"; return 0 ;;
    esac
    printf '%s\n' "${desk_list[@]}" "${APPS_COMMON[@]}" | awk -F'|' '!seen[$1]++'
}

# Juegos (perfil productividad) y extras que sobran en un sistema mínimo (perfil minimalista).
# Solo se quitan los que estén instalados.
GAME_PKGS=(aisleriot gnome-mines gnome-sudoku gnome-mahjongg gnome-2048 gnome-chess sgt-launcher
    2048-qt kmahjongg kmines kpat ksudoku)
MINIMAL_PKGS=("${GAME_PKGS[@]}" kmail kontact korganizer kaddressbook kalarm knotes akregator
    konversation hexchat quassel neochat ktorrent transmission-gtk transmission-qt k3b xfburn
    dragonplayer juk kmouth kteatime ktimer mugshot plasma-welcome kubuntu-docs kubuntu-web-shortcuts
    mate-user-guide ubuntu-mate-guide goodvibes gpodder)

remove_games() { remove_apps_with_progress "${GAME_PKGS[@]}"; }
remove_minimal_extras() { remove_apps_with_progress "${MINIMAL_PKGS[@]}"; }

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
    sudo systemd policykit-1 polkitd ubuntu-minimal ubuntu-standard grub-common linux-generic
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

    echo -e "${CYAN}🖥️ $(t 'Apps de %s (%s) y comunes a todos los Ubuntu' "${FLAVOR_NAME}" "${DESKTOP_NAME}")${NC}\n"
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
#@parte apt: remove_flavor_meta

enable_backports() {
    # El PPA de backports es de Kubuntu: en los demás sabores no existe
    if [ "$FLAVOR" != kubuntu ]; then
        log_warning "$(t 'KDE Rolling Release es solo para Kubuntu (este sistema es %s)' "${FLAVOR_NAME}")"
        return 0
    fi
    if grep -rqs 'kubuntu-ppa/backports' /etc/apt/sources.list /etc/apt/sources.list.d/; then
        echo -e "  ${GREEN}✓ $(t 'KDE Rolling Release (backports) ya está activo')${NC}"
        return 0
    fi
    run "$(t 'No se pudo agregar ppa:kubuntu-ppa/backports')" sudo add-apt-repository -y ppa:kubuntu-ppa/backports \
        && apt_update force && log_success "$(t 'Se cambió a KDE Rolling Release (actualiza el sistema para aplicarlo)')"
}
#@parte apt: disable_mandb enable_mandb

configure_system() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "🔩 $(t 'CONFIGURAR SISTEMA')")"
    echo -e "${NC}"

    if [ -z "$FLAVOR_META" ]; then
        echo -e "\n${YELLOW}ℹ $(t '%s: no hay meta-paquete de escritorio' "${FLAVOR_NAME}")${NC}"
    else
    echo -e "\n${GREEN}$(t '1. Meta-paquete %s' "${FLAVOR_META}")${NC}"
    echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Es el paquete que agrupa todas las apps de %s' "${FLAVOR_NAME}")"
    echo -e "   ${GREEN}✓ $(t 'Si lo eliminas:')${NC} $(t 'Podrás desinstalar apps sin que se reinstalen')"
    echo ""
    if confirm "${GREEN}$(t '¿Eliminar %s? (recomendado)' "${FLAVOR_META}")${NC}"; then
        remove_flavor_meta
    else
        echo -e "${YELLOW}ℹ $(t 'Se mantiene %s' "${FLAVOR_META}")${NC}"
    fi
    fi

    if [ "$FLAVOR" = kubuntu ]; then
    echo ""
    echo -e "${GREEN}$(t '2. Cambio a KDE Rolling Release (solo para Kubuntu)')${NC}"
    echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Cambia los repositorios a versión Rolling Release')"
    echo -e "   ${GREEN}✓ $(t 'Beneficio:')${NC} $(t 'Te dará las últimas versiones de KDE Plasma')"
    echo ""
    if confirm "${GREEN}$(t '¿Cambiar a KDE Rolling Release? (recomendado)')${NC}"; then
        enable_backports
    else
        echo -e "${YELLOW}ℹ $(t 'Se mantienen repositorios estándar')${NC}"
    fi
    fi

    echo ""
    echo -e "${GREEN}$(t '3. Indexación de manuales (man-db)')${NC}"
    echo -e "   ${GREEN}📝 $(t 'Descripción:')${NC} $(t 'Tras cada instalación se reindexan los manuales de terminal')"
    echo -e "   ${GREEN}✓ $(t 'Si la desactivas:')${NC} $(t 'Instalar y desinstalar es bastante más rápido')"
    echo ""
    if [ ! -e /var/lib/man-db/auto-update ]; then
        echo -e "${GREEN}✓ $(t 'Ya está desactivada')${NC}"
        if confirm "${GREEN}$(t '¿Volver a activarla?')${NC}"; then
            enable_mandb
        fi
    elif confirm "${GREEN}$(t '¿Desactivar la indexación de manuales? (recomendado)')${NC}"; then
        disable_mandb
    fi

    pause
}
#@parte comun: datos_nvidia optimize_gpu_menu
#@parte apt: nvidia_back_to_nouveau

# Drivers de NVIDIA que Ubuntu ofrece para esta tarjeta, uno por línea: "paquete|módulo precompilado|recomendado"
# (el módulo precompilado viene firmado por Ubuntu: funciona con Secure Boot sin pasos extra)
ubuntu_nvidia_drivers() {
    local rec line drv mods
    rec=$(ubuntu-drivers devices 2>/dev/null | awk '/^driver *: nvidia-driver-/ && /recommended/ {print $3; exit}')
    while IFS= read -r line; do
        drv=${line%%,*}
        drv=${drv%% *}
        [[ "$drv" =~ ^nvidia-driver-[0-9]+(-open)?$ ]] || continue
        mods=$(sed -n 's/.*provided by \([^)]*\)).*/\1/p' <<< "$line")
        echo "$drv|$mods|$([ "$drv" = "$rec" ] && echo 1 || echo 0)"
    done < <(ubuntu-drivers list 2>/dev/null) | sort -t'|' -k1,1 -V -r | awk -F'|' '!visto[$1]++'
}

# ¿Este driver sirve para esta generación? (la serie 50 solo con el abierto 570+; las viejas, sin el abierto)
nvidia_driver_fits() {
    local drv="$1" gen="$2" v
    v=${drv#nvidia-driver-}
    v=${v%%-*}
    case $gen in
        blackwell) [[ "$drv" == *-open ]] && [ "$v" -ge 570 ] ;;
        vieja) [[ "$drv" != *-open ]] ;;
        *) return 0 ;;
    esac
}

ubuntu_install_nvidia() {
    local drv="$1" mods="$2" pkgs old
    old=$(installed_pkgs 'nvidia-driver-*' | grep -vx -- "$drv" | head -n1)
    echo -e "${PURPLE}📦 $(t 'Se va a instalar') ${BOLD}$drv${NC}"
    if [[ "$drv" == *-open ]]; then
        echo -e "   $(t 'Driver abierto de NVIDIA (el que NVIDIA recomienda desde la serie RTX 20)')"
    else
        echo -e "   $(t 'Driver propietario de NVIDIA')"
    fi
    if [ -n "$mods" ] && [ -n "$(available_pkgs "$mods")" ]; then
        echo -e "   $(t 'Con el módulo ya compilado y firmado por Ubuntu (%s): funciona con Secure Boot' "$mods")"
        pkgs=("$drv" "$mods")
    else
        echo -e "   $(t 'El módulo se compila en tu PC (DKMS) para cada kernel')"
        pkgs=("$drv")
    fi
    [ -n "$old" ] && echo -e "   ${YELLOW}$(t 'Reemplaza al que tienes ahora (%s)' "$old")${NC}"
    confirm "${PURPLE}$(t '¿Instalar?')${NC}" || return 2
    apt_install_recorded "${pkgs[@]}" || return 1
    [ "${#pkgs[@]}" -eq 1 ] && nvidia_secure_boot_mok
    log_success "$(t 'Driver %s instalado' "$drv")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para empezar a usarlo')${NC}"
}

# Menú de NVIDIA: muestra la tarjeta y el driver en uso, y deja elegir entre los que ofrece Ubuntu
optimize_nvidia() {
    local gen all=() drivers=() mods=() recs=() e drv hidden=0 i n opt mark
    if [ -z "$(nvidia_gpu_line)" ]; then
        log_warning "$(t 'No se encontró una tarjeta NVIDIA')"
        return 1
    fi
    echo -e "${PURPLE}🔍 $(t 'Buscando los drivers que ofrece Ubuntu para tu tarjeta...')${NC}"
    apt_update
    command -v ubuntu-drivers &> /dev/null || apt_install ubuntu-drivers-common || return 1
    gen=$(nvidia_generation)
    mapfile -t all < <(ubuntu_nvidia_drivers)
    for e in "${all[@]}"; do
        drv=${e%%|*}
        if nvidia_driver_fits "$drv" "$gen"; then
            drivers+=("$drv")
            e=${e#*|}
            mods+=("${e%%|*}")
            recs+=("${e#*|}")
        else
            hidden=$((hidden + 1))
        fi
    done
    n=${#drivers[@]}
    while true; do
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "$(box_line "🟢 $(t 'DRIVERS DE NVIDIA')")"
        echo -e "${NC}"
        nvidia_status
        echo ""
        if [ "$n" -eq 0 ]; then
            echo -e "  ${YELLOW}$(t 'Ubuntu no ofrece drivers de NVIDIA para tu tarjeta en tus repositorios.')${NC}"
            echo -e "  ${YELLOW}$(t 'Prueba después de actualizar el sistema (opción %s).' "$(menu_n actualizar)")${NC}"
        else
            echo -e "${PURPLE}📋 $(t 'Drivers que ofrece Ubuntu para tu tarjeta:')${NC}\n"
        fi
        for ((i = 0; i < n; i++)); do
            mark=""
            [ "${recs[i]}" = 1 ] && mark=" ${GREEN}← $(t 'recomendado por Ubuntu')${NC}"
            [ -n "$(installed_pkgs "${drivers[i]}")" ] && mark+=" ${CYAN}$(t '(instalado)')${NC}"
            if [[ "${drivers[i]}" == *-open ]]; then
                echo -e "  ${PURPLE}$((i + 1)))${NC} $(t '%s  · abierto%s' "${drivers[i]}" "${mark}")"
            else
                echo -e "  ${PURPLE}$((i + 1)))${NC} $(t '%s  · propietario%s' "${drivers[i]}" "${mark}")"
            fi
        done
        [ "$hidden" -gt 0 ] && echo -e "  ${CYAN}$(t '(se ocultan %s que no funcionan con tu tarjeta)' "$hidden")${NC}"
        echo ""
        echo -e "  ${PURPLE}$((n + 1)))${NC} 🔙 $(t 'Volver al driver libre (nouveau): quita el de NVIDIA')"
        echo -e "  ${PURPLE}$((n + 2)))${NC} 🧮 $(t 'CUDA Toolkit (varios GB, solo para desarrollo/IA)')"
        echo -e "  ${PURPLE}$((n + 3)))${NC} ⚡ $(t 'Modo persistente (la tarjeta queda lista, menos demora al abrir juegos)')"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-%s):' "$((n + 3))") " opt
        if [[ "$opt" =~ ^[0-9]+$ ]] && [ "$opt" -ge 1 ] && [ "$opt" -le "$n" ]; then
            submenu_run ubuntu_install_nvidia "${drivers[opt - 1]}" "${mods[opt - 1]}"
        else
            case $opt in
                $((n + 1))) submenu_run nvidia_back_to_nouveau ;;
                $((n + 2))) submenu_run apt_install_recorded nvidia-cuda-toolkit && log_success "$(t 'CUDA Toolkit instalado')" ;;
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

    echo -e "${PURPLE}🔧 $(t 'Actualizando drivers AMD...')${NC}"
    apt_update
    apt_install mesa-utils mesa-vulkan-drivers libgl1-mesa-dri || return 1

    echo -e "${PURPLE}🔧 $(t 'Activando overclocking y control de fans...')${NC}"
    echo 'options amdgpu ppfeaturemask=0xffffffff' | sudo tee /etc/modprobe.d/amd_ppfeaturemask.conf > /dev/null
    run "$(t 'No se pudo regenerar initramfs')" sudo update-initramfs -u

    echo -e "${PURPLE}🔧 $(t 'Instalando CoreCtrl para control gráfico...')${NC}"
    apt_install_recorded corectrl

    echo ""
    echo -e "${GREEN}✓ $(t '¡OPTIMIZACIÓN AMD COMPLETADA!')${NC}"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para aplicar todos los cambios')${NC}"
}

optimize_intel() {
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "$(box_line "🔵 $(t 'OPTIMIZACIÓN INTEL')")"
    echo -e "${NC}\n"

    echo -e "${PURPLE}🔧 $(t 'Actualizando driver Intel...')${NC}"
    apt_update
    apt_install intel-media-va-driver intel-gpu-tools va-driver-all vainfo || return 1

    echo -e "${PURPLE}🔧 $(t 'Activando GuC/HuC para códecs...')${NC}"
    echo 'options i915 enable_guc=3' | sudo tee /etc/modprobe.d/i915_guc.conf > /dev/null
    run "$(t 'No se pudo regenerar initramfs')" sudo update-initramfs -u

    echo ""
    echo -e "${GREEN}✓ $(t '¡OPTIMIZACIÓN INTEL COMPLETADA!')${NC}"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para aplicar todos los cambios')${NC}"
}

auto_detect_gpu() {
    echo -e "${PURPLE}🔄 $(t 'Detectando GPU...')${NC}"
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

optimize_kernel_menu() {
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "🐧 $(t 'OPTIMIZACIÓN DEL KERNEL')")"
        echo -e "${NC}"

        echo -e "${BLUE}🐧 $(t 'Kernel en uso:') ${BOLD}$(uname -r)${NC}"
        echo -e "\n${BLUE}📋 $(t 'Opciones de optimización del kernel:')${NC}\n"
        echo -e "  ${BLUE}1)${NC} $(t 'Kernel Liquorix (basado en Zen, máximo rendimiento, gaming)')"
        echo -e "  ${BLUE}2)${NC} $(t 'Kernel XanMod (rendimiento balanceado, desktop)')"
        echo -e "  ${BLUE}3)${NC} $(t 'Kernel oficial Ubuntu: LTS, HWE o versión específica (recomendado)')"
        echo -e "  ${BLUE}4)${NC} $(t 'Kernel oficial + Livepatch (Ubuntu Pro)')"
        echo -e "  ${BLUE}5)${NC} $(t 'Ajustes avanzados de kernel')"
        echo -e "  ${BLUE}6)${NC} $(t 'Kernel de kernel.org, el más nuevo: los 3 estables más recientes y el de prueba (rc)')"
        echo -e "\n  ${BLUE}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-6):') " kernel_option

        case $kernel_option in
            1) submenu_run install_liquorix_kernel ;;
            2) submenu_run install_xanmod_kernel ;;
            3) submenu_run optimize_standard_kernel ;;
            4) submenu_run install_standard_livepatch_kernel ;;
            5) submenu_run advanced_kernel_tweaks ;;
            6) submenu_run kernel_org_menu ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
        return 0
    done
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
        echo -e "${YELLOW}  $(t 'Liquorix, XanMod y los de kernel.org no están firmados: con Secure Boot el equipo NO arrancará con ellos.')${NC}"
        echo -e "${YELLOW}  $(t 'Desactiva Secure Boot en la BIOS/UEFI o usa el kernel oficial (opción 3).')${NC}"
        return 1
    fi

    if [ -z "$(kernel_versions generic)" ]; then
        log_warning "$(t 'No hay un kernel oficial (generic) instalado como respaldo')"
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
            if ls /etc/apt/sources.list.d/*damentz*liquorix* &> /dev/null; then
                run "$(t 'No se pudo quitar el PPA de Liquorix')" sudo add-apt-repository --remove -y ppa:damentz/liquorix
            fi
            ;;
        xanmod)
            sudo rm -f "$XANMOD_LIST" "$XANMOD_KEYRING"
            ;;
    esac
    return 0
}

# Cambia GRUB_DEFAULT en /etc/default/grub
GRUB_DEFAULT_BACKUP="/etc/default/grub.ubuntu-ultimate-tools.orig"
#@parte arranque: backup_grub_config set_grub_default grub_line_id grub_entry_path ensure_grub_saved
#@parte apt: grub_select x86_64_level

finish_custom_kernel() {
    local family="$1" label="$2" version
    version=$(kernel_versions "$family" | tail -1)
    if [ -z "$version" ] || [ ! -e "/boot/vmlinuz-$version" ]; then
        log_error "$(t 'El kernel %s no quedó instalado en /boot' "$label")"
        return 1
    fi

    kernel_default_ok || return 0
    grub_select "$version"

    echo ""
    log_success "$(t 'Kernel %s instalado: %s' "$label" "$version")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para usar el nuevo kernel')${NC}"
    echo -e "${BLUE}📋 $(t 'Si no arranca, elige el kernel '\''generic'\'' en '\''Opciones avanzadas'\'' de GRUB')${NC}"
    echo -e "${BLUE}   $(t '(mantén Shift o pulsa Esc al encender) y vuelve con la opción 3.')${NC}"
}

# ------------------------------------------------------------
# Instalación de kernels
# ------------------------------------------------------------

install_liquorix_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL LIQUORIX')")"
    echo -e "${NC}\n"

    check_custom_kernel_requirements || return 1
    custom_kernel_confirm Liquorix xanmod XanMod || return 2

    echo -e "${BLUE}[1/4] $(t 'Agregando repositorio Liquorix...')${NC}"
    run "$(t 'No se pudo agregar el PPA de Liquorix')" sudo add-apt-repository -y ppa:damentz/liquorix || return 1
    apt_update force || return 1

    echo -e "${BLUE}[2/4] $(t 'Instalando kernel Liquorix (puede tardar varios minutos)...')${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar Liquorix')" linux-image-liquorix-amd64 linux-headers-liquorix-amd64 \
        || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/4] $(t 'Eliminando XanMod si existe...')${NC}"
    remove_kernel_family xanmod

    echo -e "${BLUE}[4/4] $(t 'Configurando GRUB...')${NC}"
    finish_custom_kernel liquorix "Liquorix" || { kernel_txn_rollback; return 1; }
}

install_xanmod_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL XANMOD')")"
    echo -e "${NC}\n"

    echo -e "${YELLOW}ℹ $(t 'El kernel Zen no existe para Ubuntu; XanMod es la alternativa equivalente')${NC}\n"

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

    echo -e "${BLUE}[1/5] $(t 'Agregando repositorio XanMod...')${NC}"
    command -v wget &> /dev/null || apt_install wget || return 1
    repo_key_install xanmod "$XANMOD_KEYRING" || return 1
    echo "deb [signed-by=$XANMOD_KEYRING] $(origen xanmod.url) $codename main" | sudo tee "$XANMOD_LIST" > /dev/null
    apt_update force || return 1

    if ! apt-cache policy "$package" 2>/dev/null | grep -q 'Candidate: [0-9]'; then
        log_error "$(t 'XanMod no tiene el paquete %s para esta versión de Ubuntu (%s)' "$package" "$codename")"
        remove_kernel_family xanmod
        return 1
    fi

    echo -e "${BLUE}[2/5] $(t 'Instalando kernel XanMod (puede tardar varios minutos)...')${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar XanMod')" "$package" || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/5] $(t 'Eliminando Liquorix si existe...')${NC}"
    remove_kernel_family liquorix

    echo -e "${BLUE}[4/5] $(t 'Eliminando kernel Zen antiguo si existe...')${NC}"
    local zen_pkgs
    mapfile -t zen_pkgs < <(installed_pkgs 'linux-*zen*')
    [ ${#zen_pkgs[@]} -gt 0 ] && apt_purge "${zen_pkgs[@]}"

    echo -e "${BLUE}[5/5] $(t 'Configurando GRUB...')${NC}"
    finish_custom_kernel xanmod "XanMod" || { kernel_txn_rollback; return 1; }
}

# ------------------------------------------------------------
# Kernel de kernel.org: los 3 estables más nuevos y el de prueba (rc), como en la portada de kernel.org.
# Se instalan las compilaciones de Ubuntu (kernel.ubuntu.com/mainline), comprobadas con sus sumas SHA-256.
# ------------------------------------------------------------

KERNEL_ORG_JSON=${ORIGEN[kernel_org.lista]}
MAINLINE_URL=${ORIGEN[mainline.url]}

# Ordena versiones del kernel: 7.4-rc4 va antes de 7.4, y 7.4 antes de 7.4.1
kernel_sort() {
    awk -F'[.-]' '{ rc = 999; p = 0
        for (i = 3; i <= NF; i++) { if ($i ~ /^rc[0-9]+$/) rc = substr($i, 3); else p = $i }
        printf "%d.%d.%d.%d %s\n", $1, $2, p, rc, $0 }' | sort -V -k1,1 | cut -d' ' -f2
}

# Versiones compiladas para Ubuntu (carpetas de kernel.ubuntu.com), de la más vieja a la más nueva
mainline_index() {
    curl -fsSL --connect-timeout 5 -m 30 "$MAINLINE_URL/" 2>/dev/null \
        | grep -oE 'href="v[0-9]+\.[0-9]+(\.[0-9]+)?(-rc[0-9]+)?/"' | sed -E 's/^href="v//; s/\/"$//' | kernel_sort
}

# Lo que muestra kernel.org: "tipo|versión" (prueba, estable o largo plazo).
# Si kernel.org no responde, lo mismo calculado con las versiones compiladas para Ubuntu (MAINLINE_ALL).
kernel_org_list() {
    local json v series seen_series=" " n=0 i
    json=$(curl -fsSL --connect-timeout 5 -m 20 "$KERNEL_ORG_JSON" 2>/dev/null)
    if [ -n "$json" ] && command -v python3 &> /dev/null && python3 -c '
import json, sys
r = json.load(sys.stdin).get("releases", [])
for x in r:
    if x.get("moniker") == "mainline":
        print(("prueba" if "-rc" in x["version"] else "recién salido") + "|" + x["version"])
        break
n = 0
for x in r:
    if x.get("moniker") in ("stable", "longterm") and n < 3:
        print(("estable" if x["moniker"] == "stable" else "largo plazo") + "|" + x["version"])
        n += 1
' <<< "$json" 2>/dev/null; then
        return 0
    fi
    [ ${#MAINLINE_ALL[@]} -gt 0 ] || return 1
    v=${MAINLINE_ALL[${#MAINLINE_ALL[@]}-1]}
    [[ "$v" == *-rc* ]] && echo "prueba|$v"
    for ((i = ${#MAINLINE_ALL[@]} - 1; i >= 0 && n < 3; i--)); do
        v=${MAINLINE_ALL[i]}
        [[ "$v" == *-rc* ]] && continue
        series=$(cut -d. -f1,2 <<< "$v")
        [[ "$seen_series" == *" $series "* ]] && continue
        seen_series+="$series "
        echo "estable|$v"
        n=$((n + 1))
    done
}

# La compilación de Ubuntu para una versión de kernel.org: la misma o, si Ubuntu todavía
# no la compiló, la más nueva de esa serie (sin pasar de una estable a una rc)
mainline_build_for() {
    local want="$1" series v best=""
    series=$(cut -d. -f1,2 <<< "${want%%-*}")
    for v in "${MAINLINE_ALL[@]}"; do
        [ "$v" = "$want" ] && { echo "$v"; return 0; }
        [[ "$want" != *-rc* && "$v" == *-rc* ]] && continue
        [ "$(cut -d. -f1,2 <<< "${v%%-*}")" = "$series" ] && best=$v
    done
    [ -n "$best" ] && echo "$best"
}

# Paquetes .deb de amd64 de una compilación (vacío si falló o no existe)
mainline_debs() {
    curl -fsSL --connect-timeout 5 -m 30 "$MAINLINE_URL/v$1/amd64/" 2>/dev/null \
        | grep -oE 'href="linux-(headers|image-unsigned|modules)-[^"/]*-generic_[^"/]*_amd64\.deb"|href="linux-headers-[^"/]*_all\.deb"' \
        | sed 's/^href="//; s/"$//' | sort -u
}

# Versión del kernel que deja instalada una compilación (p. ej. 7.3.6-070306-generic)
mainline_kver() {
    printf '%s\n' "$@" | sed -n 's/^linux-image-unsigned-\(.*-generic\)_.*/\1/p' | head -n1
}

# Kernels de kernel.org instalados: "versión-generic"
mainline_installed() {
    installed_pkgs 'linux-image-unsigned-*' | sed 's/^linux-image-unsigned-//' | grep -E -- '-[0-9]{6}(rc[0-9]+)?-generic$' | sort -V
}

# ------------------------------------------------------------
# Los kernels de kernel.org de ahora se compilan para la Ubuntu más nueva: sus scripts llaman a run-parts
# con dos carpetas (/etc/kernel/X.d y /usr/share/kernel/X.d), y el run-parts de versiones anteriores
# solo acepta una ("missing operand"): la instalación falla antes de copiar nada.
# Mientras se instala o se quita uno de esos kernels se pone un run-parts de transición que acepta
# varias carpetas; al terminar se corrigen los scripts ya instalados de esos kernels y se saca.
# ------------------------------------------------------------

RUNPARTS_SHIM="/usr/local/sbin/run-parts"
RUNPARTS_SHIM_MARK="run-parts de transición (Linux Ultimate Tools)"

# ¿El run-parts del sistema acepta varias carpetas?
runparts_multi_ok() {
    ! LC_ALL=C /usr/bin/run-parts --list /nonexistent-a /nonexistent-b 2>&1 | grep -q 'missing operand'
}

runparts_shim_on() {
    runparts_multi_ok && return 0
    [ -e "$RUNPARTS_SHIM" ] && return 0
    sudo tee "$RUNPARTS_SHIM" > /dev/null << 'EOF_SHIM'
#!/bin/bash
# run-parts de transición (Linux Ultimate Tools): acepta varias carpetas, como el de Ubuntu más nueva,
# y las recorre de a una con el run-parts del sistema. Se quita al terminar de instalar el kernel.
real=/usr/bin/run-parts
[ -x "$real" ] || real=/bin/run-parts
opts=() dirs=()
for a in "$@"; do
    case $a in
        -*) opts+=("$a") ;;
        /*) dirs+=("$a") ;;
        *) exec "$real" "$@" ;;
    esac
done
[ ${#dirs[@]} -le 1 ] && exec "$real" "$@"
for d in "${dirs[@]}"; do
    [ -d "$d" ] || continue
    "$real" "${opts[@]}" "$d" || exit $?
done
exit 0
EOF_SHIM
    sudo chmod 755 "$RUNPARTS_SHIM"
    echo -e "${CYAN}ℹ $(t 'Este kernel se armó para una Ubuntu más nueva: se adapta su instalación a tu sistema')${NC}"
}

# Corrige los scripts instalados de los kernels de kernel.org (para quitarlos o actualizarlos sin
# el run-parts de transición) y lo saca
runparts_shim_off() {
    local f
    for f in /var/lib/dpkg/info/linux-image-unsigned-*.preinst /var/lib/dpkg/info/linux-image-unsigned-*.postinst \
             /var/lib/dpkg/info/linux-image-unsigned-*.prerm /var/lib/dpkg/info/linux-image-unsigned-*.postrm \
             /var/lib/dpkg/info/linux-modules-*.postinst /var/lib/dpkg/info/linux-modules-*.postrm /usr/lib/linux/triggers/*; do
        [ -f "$f" ] || continue
        grep -q '/usr/share/kernel/[a-z]*\.d' "$f" || continue
        # Sin /usr/share/kernel (como en Ubuntu 24.04) queda solo /etc/kernel/X.d, que es lo que usa el sistema
        [ -d /usr/share/kernel ] && continue
        sudo sed -i -E 's#(/etc/kernel/[a-z]+\.d) /usr/share/kernel/[a-z]+\.d#\1#g' "$f"
    done
    if [ -f "$RUNPARTS_SHIM" ] && grep -q "$RUNPARTS_SHIM_MARK" "$RUNPARTS_SHIM"; then
        sudo rm -f "$RUNPARTS_SHIM"
    fi
}

# Controladores que se compilan con DKMS (nvidia, virtualbox...)
dkms_modules() {
    command -v dkms &> /dev/null || return 0
    dkms status 2>/dev/null | sed -n 's|^\([^/,]*\)[/,].*|\1|p' | sort -u
}

# Paquetes de un kernel de kernel.org que quedaron a medio instalar (un intento que falló)
kernel_org_broken() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-image-unsigned-*' 'linux-modules-*' 'linux-headers-*' 2>/dev/null \
        | awk 'substr($1, 2, 1) ~ /[UFHWt]/ && $2 ~ /-[0-9][0-9][0-9][0-9][0-9][0-9](rc[0-9]+)?(-generic)?$/ { print $2 }'
}

# Quita esos paquetes: mientras estén, apt intenta terminarlos en cada instalación y falla (código 100)
kernel_org_clean_broken() {
    local broken=()
    mapfile -t broken < <(kernel_org_broken | grep -v -- "$(uname -r)")
    [ ${#broken[@]} -gt 0 ] || return 0
    echo -e "${YELLOW}🧹 $(t 'Quedó a medio instalar un kernel de kernel.org (de un intento que falló): se quita')${NC}"
    echo -e "   ${broken[*]}"
    # Sin DKMS mientras se quita: fue lo que lo dejó a medias
    local madeflag=false
    if [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    # --force-remove-reinstreq: si dpkg lo marcó "necesita ser reinstalado", sin esto se niega a quitarlo
    runparts_shim_on
    run "$(t 'No se pudo quitar el kernel a medio instalar')" sudo env DEBIAN_FRONTEND=noninteractive \
        dpkg --purge --force-remove-reinstreq --force-depends "${broken[@]}"
    runparts_shim_off
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    run "$(t 'dpkg no pudo terminar la configuración')" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
    if [ -n "$(kernel_org_broken)" ]; then
        log_error "$(t 'Siguen paquetes a medio instalar: corre  sudo dpkg --purge %s' "${broken[*]}")"
        return 1
    fi
    log_success "$(t 'Listo: apt vuelve a funcionar normal')"
}

# Borra la carpeta temporal de la descarga
kernel_org_cleanup() {
    rm -rf -- "${1:?}/adaptar"
    rm -f -- "${1:?}"/*.deb "${1:?}/CHECKSUMS"
    rmdir -- "${1:?}" 2>/dev/null
}

# Adapta los scripts de los paquetes al run-parts de este sistema: donde llaman a run-parts con
# /etc/kernel/X.d y /usr/share/kernel/X.d queda solo /etc/kernel/X.d (la que usa Ubuntu 24.04).
# Solo cambian esos scripts; el kernel y los módulos no se tocan (ya se comprobaron con SHA-256).
kernel_org_adapt_debs() {
    local tmp="$1" d f w
    shift
    w="$tmp/adaptar"
    for d in "$@"; do
        rm -rf -- "${w:?}"
        dpkg-deb -R "$d" "$w" 2>> "$LOG_FILE" || return 1
        if grep -qs '/usr/share/kernel/[a-z]*\.d' "$w"/DEBIAN/*; then
            for f in "$w"/DEBIAN/preinst "$w"/DEBIAN/postinst "$w"/DEBIAN/prerm "$w"/DEBIAN/postrm; do
                [ -f "$f" ] && sed -i -E 's#(/etc/kernel/[a-z]+\.d) /usr/share/kernel/[a-z]+\.d#\1#g' "$f"
            done
            dpkg-deb --root-owner-group -Zzstd -z1 -b "$w" "$d.nuevo" >> "$LOG_FILE" 2>&1 || return 1
            mv -f "$d.nuevo" "$d"
            echo -e "  ${GREEN}✓ $(t 'Adaptado: %s' "$(basename "$d")")${NC}"
        fi
    done
    rm -rf -- "${w:?}"
}

kernel_org_menu() {
    local items=() builds=() debs_of=() entry kind ver build debs kver mark label i choice running
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL DE KERNEL.ORG (ESTABLES Y PRUEBA)')")"
    echo -e "${NC}"
    running=$(uname -r)
    echo -e "${BLUE}🐧 $(t 'Kernel en uso:') ${BOLD}$running${NC}\n"
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_error "$(t 'Las compilaciones de kernel.org para Ubuntu que instala el script son solo para amd64')"
        return 1
    fi
    echo -e "${CYAN}🔎 $(t 'Buscando las versiones en kernel.org y las compilaciones para Ubuntu...')${NC}"
    mapfile -t MAINLINE_ALL < <(mainline_index)
    if [ ${#MAINLINE_ALL[@]} -eq 0 ]; then
        log_error "$(t 'No se pudo leer %s (¿sin internet?)' "$MAINLINE_URL")"
        return 1
    fi
    mapfile -t items < <(kernel_org_list)
    echo -e "\033[1A\033[2K${BLUE}📋 $(t 'Versiones de kernel.org (como en su portada):')${NC}\n"
    i=0
    for entry in "${items[@]}"; do
        kind=${entry%%|*}; ver=${entry#*|}
        build=$(mainline_build_for "$ver")
        debs=""
        [ -n "$build" ] && debs=$(mainline_debs "$build")
        i=$((i + 1))
        case $kind in
            prueba) label="${YELLOW}$(t 'de prueba (rc)')${NC}" ;;
            "recién salido") label="${YELLOW}$(t 'recién salido')${NC}" ;;
            estable) label="${GREEN}$(t 'estable')${NC}" ;;
            *) label="${GREEN}$(t 'estable, largo plazo')${NC}" ;;
        esac
        mark=""
        if ! grep -q '^linux-image-unsigned' <<< "$debs"; then
            mark=" ${RED}$(t '(Ubuntu aún no lo compiló)')${NC}"
            build=""
        else
            [ "$build" != "$ver" ] && mark=" ${YELLOW}→ $(t 'se instala %s (Ubuntu aún no compiló %s)' "$build" "$ver")${NC}"
            # shellcheck disable=SC2086
            kver=$(mainline_kver $debs)
            [ -e "/boot/vmlinuz-$kver" ] && mark+=" ${GREEN}$(t '(instalado)')${NC}"
            [ "$kver" = "$running" ] && mark+=" ${GREEN}$(t '(en uso)')${NC}"
        fi
        builds+=("$build"); debs_of+=("$debs")
        echo -e "  ${BLUE}$i)${NC} ${BOLD}$ver${NC}  $label$mark"
    done
    echo -e "\n  ${BLUE}$((i + 1)))${NC} 🗑 $(t 'Quitar un kernel de kernel.org instalado')"
    echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')\n"
    echo -e "${YELLOW}ℹ $(t 'No reciben actualizaciones automáticas ni están firmados (con Secure Boot no arrancan).')${NC}"
    echo -e "${YELLOW}  $(t 'El de prueba es para probar: puede tener errores. El kernel oficial queda de respaldo en GRUB.')${NC}\n"
    read -r -p "📌 $(t 'Opción:') " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        return 2
    fi
    if [ "$choice" = "$((i + 1))" ]; then
        kernel_org_remove
        return
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$i" ]; then
        log_error "$(t 'Opción inválida')"
        return 1
    fi
    build=${builds[choice - 1]}
    if [ -z "$build" ]; then
        log_error "$(t 'Esa versión todavía no tiene compilación para Ubuntu: prueba en unos días')"
        return 1
    fi
    # shellcheck disable=SC2086
    kernel_org_install "$build" ${debs_of[choice - 1]}
}

# Baja, comprueba e instala una compilación: kernel_org_install VERSIÓN DEBS...
# (con el run-parts de transición puesto mientras dura, si el sistema lo necesita)
kernel_org_install() {
    local rc
    runparts_shim_on
    kernel_org_install_steps "$@"
    rc=$?
    runparts_shim_off
    return $rc
}

kernel_org_install_steps() {
    local build="$1" tmp d want got kver files=() noheaders=()
    shift
    kver=$(mainline_kver "$@")
    if [ -e "/boot/vmlinuz-$kver" ]; then
        echo -e "${YELLOW}ℹ $(t 'El kernel %s ya está instalado' "$kver")${NC}"
        confirm "${BLUE}$(t '¿Dejarlo como predeterminado en GRUB?')${NC}" || return 2
        grub_select "$kver"
        return
    fi
    [[ "$build" == *-rc* ]] && echo -e "${YELLOW}⚠ $(t '%s es de PRUEBA: úsalo para probar, no en un equipo del que dependes' "$build")${NC}"
    if lsmod 2>/dev/null | grep -q '^nvidia'; then
        echo -e "${YELLOW}⚠ $(t 'Usas el controlador de NVIDIA: con kernels muy nuevos a veces no compila y arranca sin él')${NC}"
    fi
    confirm "${BLUE}$(t '¿Instalar el kernel %s?' "$build")${NC}" || return 2
    check_custom_kernel_requirements || return 1

    tmp=$(mktemp -d) || return 1
    chmod 755 "$tmp"
    echo -e "${BLUE}[1/4] $(t 'Descargando las sumas SHA-256...')${NC}"
    if ! curl -fsSL --connect-timeout 5 -m 30 -o "$tmp/CHECKSUMS" "$MAINLINE_URL/v$build/amd64/CHECKSUMS"; then
        log_error "$(t 'No se pudieron bajar las sumas: no se instala nada')"
        kernel_org_cleanup "$tmp"
        return 1
    fi
    echo -e "${BLUE}[2/4] $(t 'Descargando y comprobando el kernel %s...' "$build")${NC}"
    for d in "$@"; do
        want=$(awk -v f="$d" '$2 == f && length($1) == 64 { print $1 }' "$tmp/CHECKSUMS")
        if [ -z "$want" ] || ! curl -fL --progress-bar --connect-timeout 5 -o "$tmp/$d" "$MAINLINE_URL/v$build/amd64/$d"; then
            log_error "$(t 'No se pudo bajar %s (o no tiene suma publicada): no se instala nada' "$d")"
            kernel_org_cleanup "$tmp"
            return 1
        fi
        got=$(sha256sum "$tmp/$d" | cut -d' ' -f1)
        if [ "$got" != "$want" ]; then
            log_error "$(t 'La suma SHA-256 de %s no coincide: no se instala nada' "$d")"
            kernel_org_cleanup "$tmp"
            return 1
        fi
        echo -e "  ${GREEN}✓ $d${NC}"
        files+=("$tmp/$d")
        [[ "$d" == linux-headers-* ]] || noheaders+=("$tmp/$d")
    done

    # Se simula antes (sin tocar nada): los headers de las compilaciones nuevas suelen pedir bibliotecas
    # de una versión de Ubuntu más nueva (p. ej. libssl4), y sin headers DKMS no puede compilar
    # controladores (NVIDIA, VirtualBox...): en ese caso dkms corta y toda la instalación falla
    local sim need mods=() nodkms=false madeflag=false rc
    # Compilado para una Ubuntu más nueva: sus scripts usan run-parts con dos carpetas
    if ! runparts_multi_ok; then
        echo -e "${CYAN}ℹ $(t 'Este kernel se armó para una Ubuntu más nueva: se adaptan sus scripts de instalación a tu sistema')${NC}"
        if ! kernel_org_adapt_debs "$tmp" "${files[@]}"; then
            log_error "$(t 'No se pudieron adaptar los paquetes: no se instala nada')"
            kernel_org_cleanup "$tmp"
            return 1
        fi
    fi
    # apt tiene que estar sano antes de simular (si no, todo da "unmet dependencies")
    if ! repair_broken_packages; then
        log_error "$(t 'apt tiene paquetes rotos que no se pudieron reparar: no se instala nada')"
        kernel_org_cleanup "$tmp"
        return 1
    fi
    if ! sim=$(LC_ALL=C apt-get install -s "${files[@]}" 2>&1); then
        need=$(grep -oE 'Depends: [^ ]+ .*(not installable|not going to be installed)' <<< "$sim" | head -n1 | awk '{print $2}')
        if ! sim=$(LC_ALL=C apt-get install -s "${noheaders[@]}" 2>&1); then
            log_error "$(t 'El kernel %s no se puede instalar en tu sistema (no se tocó nada):' "$build")"
            grep -A4 'unmet dependencies' <<< "$sim" | sed 's/^/     /'
            kernel_org_cleanup "$tmp"
            return 1
        fi
        files=("${noheaders[@]}")
        echo -e "${YELLOW}ℹ $(t 'Sus headers piden %s de una versión de Ubuntu más nueva que la tuya: se instala sin headers' "${need:-bibliotecas}")${NC}"
        mapfile -t mods < <(dkms_modules)
        if [ ${#mods[@]} -gt 0 ]; then
            echo -e "${YELLOW}⚠ $(t 'Tienes controladores que se compilan con DKMS:') ${BOLD}${mods[*]}${NC}"
            echo -e "${YELLOW}  $(t 'Sin headers no se pueden compilar para %s y harían fallar toda la instalación.' "$build")${NC}"
            echo -e "${YELLOW}  $(t 'Se puede instalar igual salteando DKMS solo para este kernel: arranca, pero con %s' "$build")${NC}"
            echo -e "${YELLOW}  $(t 'no van a funcionar %s (con tu kernel actual siguen igual).' "${mods[*]}")${NC}"
            confirm "${BLUE}$(t '¿Instalar %s sin esos controladores?' "$build")${NC}" || { kernel_org_cleanup "$tmp"; return 2; }
            nodkms=true
        fi
    fi

    echo -e "${BLUE}[3/4] $(t 'Instalando...')${NC}"
    kernel_txn_begin || { kernel_org_cleanup "$tmp"; return 1; }
    if $nodkms && [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    kernel_install_retry "$(t 'No se pudo instalar el kernel %s' "$build")" "${files[@]}"
    rc=$?
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    kernel_org_cleanup "$tmp"
    if [ $rc -ne 0 ] || ! kernel_file_ok "$kver" || [ -n "$(kernel_org_broken)" ]; then
        log_error "$(t 'El kernel %s no se pudo instalar' "$build")"
        # Nunca dejarlo a medio instalar: si no, cada instalación con apt vuelve a fallar
        kernel_txn_rollback
        return 1
    fi

    echo -e "${BLUE}[4/4] $(t 'Configurando GRUB...')${NC}"
    kernel_default_ok || return 0
    grub_select "$kver"
    echo ""
    log_success "$(t 'Kernel de kernel.org instalado: %s' "$kver")"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para usarlo. Si no arranca, elige el kernel oficial en '\''Opciones avanzadas'\'' de GRUB')${NC}"
    echo -e "${YELLOW}  $(t '(mantén Shift o pulsa Esc al encender) y quítalo con %s → 6.' "$(menu_n kernel)")${NC}"
}

# Quita un kernel de kernel.org instalado (nunca el que está en uso)
kernel_org_remove() {
    local list=() v i=0 choice running
    running=$(uname -r)
    mapfile -t list < <(mainline_installed)
    if [ ${#list[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay kernels de kernel.org instalados')${NC}"
        return 0
    fi
    echo -e "\n${BLUE}📋 $(t 'Kernels de kernel.org instalados:')${NC}\n"
    for v in "${list[@]}"; do
        i=$((i + 1))
        if [ "$v" = "$running" ]; then
            echo -e "  ${BLUE}$i)${NC} $v ${GREEN}$(t '(en uso: reinicia con otro para quitarlo)')${NC}"
        else
            echo -e "  ${BLUE}$i)${NC} $v"
        fi
    done
    echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')\n"
    read -r -p "📌 $(t '¿Cuál quitas?:') " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        return 2
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$i" ]; then
        log_error "$(t 'Opción inválida')"
        return 1
    fi
    v=${list[choice - 1]}
    if [ "$v" = "$running" ]; then
        log_error "$(t '%s está en uso: reinicia con otro kernel y vuelve' "$v")"
        return 1
    fi
    confirm "${YELLOW}$(t '¿Quitar el kernel %s?' "$v")${NC}" || return 2
    runparts_shim_on
    purge_official_kernel_version "$v"
    local prc=$?
    runparts_shim_off
    [ $prc -eq 0 ] || return 1
    if [ -e "/boot/vmlinuz-$v" ]; then
        log_error "$(t '%s sigue en /boot' "$v")"
        return 1
    fi
    # GRUB vuelve a arrancar el más reciente que quede
    grub_select 0
    log_success "$(t 'Kernel %s quitado' "$v")"
}
#@parte apt: available_pkgs

# Versión del kernel a la que apunta un metapaquete instalado (p. ej. linux-image-generic)
meta_kernel_version() {
    dpkg-query -W -f='${Depends}' "$1" 2>/dev/null | grep -oE 'linux-image-(unsigned-)?[0-9][^ ,]*' | head -1 \
        | sed -E 's/^linux-image-(unsigned-)?//'
}
#@parte apt: os_release_value

# Borra todos los paquetes de una versión concreta del kernel oficial
purge_official_kernel_version() {
    local base="${1%-generic}" pkgs
    mapfile -t pkgs < <(installed_pkgs "linux-*-${base}" "linux-*-${base}-*")
    [ ${#pkgs[@]} -gt 0 ] && purge_kernel_pkgs "${pkgs[@]}"
}

# "tu versión LTS de Ubuntu" o "tu versión de Ubuntu", sin el número (que cambia con los años)
ubuntu_release_label() {
    if [[ "$(os_release_value VERSION_ID)" =~ ^[0-9]*[02468]\.04$ ]]; then
        echo "$(t 'tu versión LTS de Ubuntu')"
    else
        echo "$(t 'tu versión de Ubuntu')"
    fi
}

# Muestra los kernels oficiales disponibles y deja la elección en OFFICIAL_VERSION
choose_specific_kernel_version() {
    local versions v i=0 mark choice running
    running=$(uname -r)
    mapfile -t versions < <(apt-cache pkgnames linux-image- 2>/dev/null \
        | grep -E '^linux-image-[0-9]+\.[0-9]+\.[0-9]+-[0-9]+-generic$' \
        | sed 's/^linux-image-//' | sort -V | tail -15)
    if [ ${#versions[@]} -eq 0 ]; then
        log_error "$(t 'No se encontraron versiones del kernel oficial en los repositorios')"
        return 1
    fi

    echo -e "\n${BLUE}📋 $(t 'Versiones disponibles (las 15 más recientes):')${NC}\n"
    for v in "${versions[@]}"; do
        i=$((i + 1))
        mark=""
        [ -e "/boot/vmlinuz-$v" ] && mark=" ${GREEN}$(t '(instalado)')${NC}"
        [ "$v" = "$running" ] && mark=" ${GREEN}$(t '(en uso)')${NC}"
        echo -e "  ${BLUE}[$(printf '%2s' "$i")]${NC} $v$mark"
    done
    echo -e "\n${CYAN}ℹ $(t 'Estas son las que publica Ubuntu para %s. Las más nuevas de kernel.org' "$(ubuntu_release_label)")${NC}"
    echo -e "${CYAN}  $(t '(estables y de prueba) están en el menú del kernel, opción 6.')${NC}"
    echo -e "\n  ${BLUE}[ 0]${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Número de versión:') " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"
        return 1
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#versions[@]} ]; then
        log_error "$(t 'Opción inválida')"
        return 1
    fi
    OFFICIAL_VERSION="${versions[$((choice - 1))]}"
}

# Pregunta qué kernel oficial usar; deja el resultado en OFFICIAL_KIND (ga|hwe|specific)
choose_official_kernel() {
    local allow_specific="$1" release hwe_available=false option
    release=$(os_release_value VERSION_ID)
    [ -n "$(available_pkgs "linux-generic-hwe-$release")" ] && hwe_available=true

    echo -e "${BLUE}📋 $(t '¿Qué kernel oficial quieres usar?')${NC}\n"
    echo -e "  ${BLUE}1)${NC} $(t 'LTS / GA (linux-generic): el kernel con el que salió %s, máxima estabilidad' "$(ubuntu_release_label)")"
    if $hwe_available; then
        echo -e "  ${BLUE}2)${NC} $(t 'HWE: el más reciente que Ubuntu publica para %s, mejor soporte para hardware nuevo' "$(ubuntu_release_label)")"
    else
        echo -e "  ${BLUE}2)${NC} HWE ${YELLOW}$(t '(no disponible: solo existe en versiones LTS)')${NC}"
    fi
    $allow_specific && echo -e "  ${BLUE}3)${NC} $(t 'Versión específica (elegir de la lista)')"
    echo -e "\n  ${BLUE}0)${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Opción:') " option

    OFFICIAL_VERSION=""
    case $option in
        0) return 1 ;;
        1) OFFICIAL_KIND="ga" ;;
        2)
            if ! $hwe_available; then
                log_error "$(t 'El kernel HWE no está disponible en esta versión')"
                return 1
            fi
            OFFICIAL_KIND="hwe" ;;
        3)
            $allow_specific || { log_error "$(t 'Opción inválida')"; return 1; }
            OFFICIAL_KIND="specific"
            choose_specific_kernel_version || return 1 ;;
        *) log_error "$(t 'Opción inválida')"; return 1 ;;
    esac
}

# Resumen de lo que hará switch_to_official_kernel y confirmación
official_kernel_confirm() {
    local kind="$1" version="$2" release what fam others=() metas=()
    release=$(os_release_value VERSION_ID)
    case $kind in
        ga) what="LTS / GA (linux-generic)" ;;
        hwe) what="HWE (linux-generic-hwe-$release)" ;;
        *) what="$version" ;;
    esac
    for fam in "${CUSTOM_KERNELS[@]}"; do
        [ -n "$(kernel_versions "$fam")" ] && { [ "$fam" = xanmod ] && others+=(XanMod) || others+=(Liquorix); }
    done
    case $kind in
        ga) mapfile -t metas < <(installed_pkgs 'linux-*generic-hwe-*') ;;
        hwe) mapfile -t metas < <(installed_pkgs linux-generic linux-image-generic linux-headers-generic) ;;
    esac
    echo -e "\n${BLUE}📋 $(t 'Se va a hacer:')${NC}"
    echo -e "  • $(t 'Instalar el kernel oficial') ${BOLD}$what${NC}. $(t 'Está firmado por Ubuntu: funciona con Secure Boot')"
    [ ${#others[@]} -gt 0 ] && echo -e "  • ${YELLOW}$(t 'Quitar los kernels de terceros:')${NC} ${others[*]}"
    [ ${#metas[@]} -gt 0 ] && echo -e "  • ${YELLOW}$(t 'Quitar la otra línea oficial (LTS/HWE):')${NC} ${metas[*]}"
    echo -e "  • $(t 'Antes de borrar las demás versiones oficiales, se pregunta')"
    echo -e "  • $(t 'El kernel en uso (%s) nunca se borra en caliente: si hay que quitarlo, se quita al reiniciar' "$(uname -r)")"
    if [ "$kind" = specific ]; then
        echo -e "  • $(t 'GRUB queda fijo en %s: las actualizaciones no cambian el kernel con el que arranca' "$version")"
    else
        echo -e "  • $(t 'GRUB arranca el más nuevo de esa línea, que se actualiza con el sistema')"
    fi
    echo ""
    confirm "${BLUE}$(t '¿Cambiar al kernel oficial %s?' "$what")${NC}"
}

# Instala el kernel oficial elegido y elimina los de terceros. Devuelve 1 si falla.
switch_to_official_kernel() {
    local kind="$1" version="$2" release pkgs=() family v
    release=$(os_release_value VERSION_ID)
    KERNEL_PENDING_CLEANUP=false

    echo -e "\n${BLUE}[1/5] $(t 'Instalando kernel oficial...')${NC}"
    apt_update || return 1
    case $kind in
        ga) pkgs=(linux-generic) ;;
        hwe) pkgs=("linux-generic-hwe-$release") ;;
        specific)
            mapfile -t pkgs < <(available_pkgs "linux-image-$version" "linux-headers-$version" "linux-modules-extra-$version")
            if [ ${#pkgs[@]} -eq 0 ]; then
                log_error "$(t 'La versión %s no está disponible' "$version")"
                return 1
            fi ;;
    esac
    kernel_txn_begin || return 1
    kernel_install_retry "$(t 'No se pudo instalar el kernel oficial')" "${pkgs[@]}" || { kernel_txn_rollback; return 1; }

    case $kind in
        ga) version=$(meta_kernel_version linux-image-generic) ;;
        hwe) version=$(meta_kernel_version "linux-image-generic-hwe-$release") ;;
    esac
    if [ -z "$version" ] || [ ! -e "/boot/vmlinuz-$version" ]; then
        log_error "$(t 'No se encontró el kernel oficial en /boot; no se eliminarán los demás kernels')"
        kernel_txn_rollback
        return 1
    fi
    log_success "$(t 'Kernel oficial disponible: %s' "$version")"

    echo -e "${BLUE}[2/5] $(t 'Eliminando kernels de terceros (Liquorix/XanMod)...')${NC}"
    for family in "${CUSTOM_KERNELS[@]}"; do
        remove_kernel_family "$family" || return 1
    done

    echo -e "${BLUE}[3/5] $(t 'Quitando la otra línea de kernel oficial (LTS/HWE)...')${NC}"
    local metas=()
    case $kind in
        ga) mapfile -t metas < <(installed_pkgs 'linux-*generic-hwe-*') ;;
        hwe) mapfile -t metas < <(installed_pkgs linux-generic linux-image-generic linux-headers-generic) ;;
    esac
    [ ${#metas[@]} -gt 0 ] && apt_purge "${metas[@]}"
    if [ "$kind" != "specific" ]; then
        # Versiones de otra serie (p. ej. 6.14 de HWE si se eligió la 6.8 LTS)
        for v in $(kernel_versions generic); do
            [ "${v%%-*}" != "${version%%-*}" ] && purge_official_kernel_version "$v"
        done
    fi

    echo -e "${BLUE}[4/5] $(t 'Limpiando kernels antiguos...')${NC}"
    # Si el nuevo quedó sin algún controlador, los anteriores se conservan como respaldo
    if [ -z "$KERNEL_DKMS_SKIPPED" ] && confirm "${BLUE}$(t '¿Dejar SOLO el kernel %s y borrar las demás versiones oficiales?' "$version")${NC}"; then
        for v in $(kernel_versions generic); do
            [ "$v" != "$version" ] && purge_official_kernel_version "$v"
        done
    fi
    run "$(t 'Falló la limpieza de kernels antiguos')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    echo -e "${BLUE}[5/5] $(t 'Configurando GRUB...')${NC}"
    kernel_default_ok || return 0
    rm -f "$GRUB_TEMP_PIN_FILE"
    if [ "$kind" = "specific" ]; then
        grub_select "$version" || return 1
        echo -e "${YELLOW}ℹ $(t 'Las actualizaciones pueden instalar kernels nuevos, pero GRUB seguirá arrancando %s' "$version")${NC}"
    elif $KERNEL_PENDING_CLEANUP; then
        # El kernel anterior sigue instalado hasta reiniciar: fijar el elegido mientras tanto
        grub_select "$version" || return 1
        mkdir -p "$STATE_DIR"
        touch "$GRUB_TEMP_PIN_FILE"
    else
        grub_select 0 || return 1
    fi
    return 0
}
#@parte apt: cleanup_pending_kernels

optimize_standard_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🐧 $(t 'KERNEL OFICIAL UBUNTU')")"
    echo -e "${NC}\n"

    choose_official_kernel true || return 1
    official_kernel_confirm "$OFFICIAL_KIND" "$OFFICIAL_VERSION" || return 2
    switch_to_official_kernel "$OFFICIAL_KIND" "$OFFICIAL_VERSION" || return 1

    echo -e "${BLUE}🔧 $(t 'Aplicando optimizaciones de rendimiento...')${NC}"
    set_sysctl vm.swappiness 10
    set_sysctl vm.vfs_cache_pressure 50

    echo ""
    log_success "$(t 'Kernel oficial de Ubuntu configurado')"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para usar el nuevo kernel')${NC}"
    echo -e "${BLUE}📋 $(t 'Para verificar: uname -r')${NC}"
}

install_standard_livepatch_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "$(box_line "🔰 $(t 'KERNEL CON LIVEPATCH')")"
    echo -e "${NC}\n"

    if ! grep -q 'LTS' /etc/os-release; then
        log_warning "$(t 'Livepatch solo funciona en versiones LTS de Ubuntu')"
    fi
    if ! command -v snap &> /dev/null; then
        log_warning "$(t 'Livepatch necesita Snap; reinstálalo con la opción %s del menú principal' "$(menu_n reinstalar_snap)")"
    fi

    # Livepatch solo da soporte a los kernels oficiales LTS (GA) y HWE
    choose_official_kernel false || return 1
    official_kernel_confirm "$OFFICIAL_KIND" || return 2
    switch_to_official_kernel "$OFFICIAL_KIND" || return 1

    echo -e "${BLUE}🔧 $(t 'Instalando Ubuntu Pro client...')${NC}"
    local pro_pkg="ubuntu-pro-client"
    apt-cache show "$pro_pkg" &> /dev/null || pro_pkg="ubuntu-advantage-tools"
    apt_install "$pro_pkg" || return 1

    set_sysctl vm.swappiness 10

    if command -v pro &> /dev/null; then
        echo -e "${YELLOW}📋 $(t 'Para habilitar Livepatch, necesitas un token de Ubuntu Pro')${NC}"
        echo -e "${BLUE}🔑 $(t 'Obtén tu token gratuito en: https://ubuntu.com/pro/dashboard')${NC}"
        if confirm "$(t '¿Tienes un token para habilitar Livepatch ahora?')"; then
            local pro_token
            read -r -p "🔑 $(t 'Ingresa tu token (Enter = omitir):') " pro_token
            if [ -n "$pro_token" ]; then
                if run "$(t 'No se pudo vincular Ubuntu Pro')" sudo pro attach "$pro_token"; then
                    # 'pro attach' suele activar Livepatch por sí solo
                    if pro status 2>/dev/null | grep -Eq '^livepatch +yes +enabled' || \
                       run "$(t 'No se pudo habilitar Livepatch')" sudo pro enable livepatch; then
                        log_success "$(t 'Livepatch habilitado correctamente')"
                    fi
                fi
            fi
        else
            echo -e "${YELLOW}⚠ $(t 'Livepatch no habilitado. Configúralo después con: sudo pro attach [token]')${NC}"
        fi
    fi

    echo ""
    log_success "$(t 'Kernel oficial configurado')"
    echo -e "${YELLOW}⚠ $(t 'Reinicia el sistema para usar el nuevo kernel')${NC}"
}
#@parte comun: enable_trim
#@parte apt: advanced_kernel_tweaks
#@parte comun: datos_swapfile zram_swap_active disk_swap_active swapfile_active swap_summary ram_swappiness_auto apply_ram_tweaks suggest_swap_gb create_swapfile remove_swapfile swappiness_manual ram_status disable_zram_auto optimize_ram_menu
#@parte apt: enable_zram


# ============================================================
# OPCIÓN 1: ACTUALIZACIÓN DEL SISTEMA (COLOR: VERDE)
# ============================================================

is_kde_neon() { [ "$(os_release_value ID)" = neon ]; }

# KDE neon, como indica su documentación (neon.kde.org/faq): "sudo apt update" y "sudo apt full-upgrade"
# (nunca "apt upgrade"). Antes se muestra qué se quita o vuelve a la versión que neon fija, y se pide
# confirmación; solo entonces se permite volver atrás un paquete (--allow-downgrades).
neon_apt_upgrade() {
    local sim removed=() downgraded=() opts=()
    apt_update_checked; [ $? -eq 1 ] && return 1
    APT_LISTS_FRESH=true
    sim=$(LC_ALL=C apt-get "${APT_SRC_OPTS[@]}" -s full-upgrade 2>&1)
    mapfile -t removed < <(awk '/^The following packages will be REMOVED:/ {f=1; next} /^[^ ]/ {f=0} f' <<< "$sim" | tr ' ' '\n' | sed '/^$/d; s/\*$//')
    mapfile -t downgraded < <(awk '/^The following packages will be DOWNGRADED:/ {f=1; next} /^[^ ]/ {f=0} f' <<< "$sim" | tr ' ' '\n' | sed '/^$/d')
    if [ ${#removed[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠ $(t 'Para completar la actualización se QUITAN: %s' "${removed[*]}")${NC}"
    fi
    if [ ${#downgraded[@]} -gt 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'Vuelven a la versión de KDE neon (neon las fija a propósito): %s' "${downgraded[*]}")${NC}"
        opts=(--allow-downgrades)
    fi
    if [ ${#removed[@]} -gt 0 ] || [ ${#downgraded[@]} -gt 0 ]; then
        confirm "${GREEN}$(t '¿Seguir con la actualización?')${NC}" || return 1
    fi
    run_visible "$(t 'Falló la actualización (apt full-upgrade)')" \
        sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" "${opts[@]}" full-upgrade
}

#@parte comun: update_external_programs
do_system_update() {
    # Antes de apt update: una clave vencida de un repositorio externo hace fallar la actualización
    keys_renew_now
    if is_kde_neon; then
        echo -e "${GREEN}[1-2/6] $(t 'KDE neon: apt update y apt full-upgrade (como indica su documentación)...')${NC}"
        neon_apt_upgrade || { apt_update_cleanup; return 1; }
    else
        echo -e "${GREEN}[1/6] $(t 'Actualizando lista de paquetes...')${NC}"
        apt_update_checked; [ $? -eq 1 ] && return 1
        APT_LISTS_FRESH=true

        echo -e "${GREEN}[2/6] $(t 'Actualizando paquetes del sistema...')${NC}"
        criollo_tip
        run_visible "$(t 'Falló la actualización')" sudo env DEBIAN_FRONTEND=noninteractive \
            apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" full-upgrade || { apt_update_cleanup; return 1; }
    fi

    echo -e "${GREEN}[3/6] $(t 'Eliminando paquetes huérfanos...')${NC}"
    apt_autoremove_freed

    echo -e "${GREEN}[4/6] $(t 'Limpiando caché de paquetes...')${NC}"
    apt_autoclean_freed

    # Las apps de Flathub se actualizan desde Flathub, no con apt (como en Debian y Arch)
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
        log_warning "$(t 'Actualización a medias: los repositorios que no respondieron quedaron sin actualizar')"
        return 2
    fi
    log_success "$(t 'Sistema actualizado')"
}

# ------------------------------------------------------------
# Subir de versión (opción 1 → 2) con la herramienta oficial de cada sistema:
# Ubuntu y KDE neon: do-release-upgrade (neon trae la suya); Linux Mint: mintupgrade; Pop!_OS: pop-upgrade
# ------------------------------------------------------------

RELEASE_UPGRADES_CONF="/etc/update-manager/release-upgrades"

# ¿Hay versión nueva? Se pregunta como root, igual que la subida: root y tu usuario guardan copias
# distintas de la lista de versiones, y la de root puede estar vieja (pasó en KDE neon: el usuario veía
# 26.04.1 y la subida decía que no había nada). Si root no ve nada, se borra su copia y se pregunta de nuevo
release_upgrade_check() {
    local out user_out uri user_cache v
    # sudo no pasa el proxy del usuario: sin él, root no puede bajar la lista de versiones
    local -a proxy_env=()
    for v in http_proxy https_proxy HTTP_PROXY HTTPS_PROXY no_proxy NO_PROXY; do
        [ -n "${!v:-}" ] && proxy_env+=("$v=${!v}")
    done
    out=$(LC_ALL=C sudo "${proxy_env[@]}" do-release-upgrade -c 2>&1)
    if ! grep -q "^New release '" <<< "$out"; then
        # ¿Responde el servidor de la lista de versiones? (si no, no se puede saber nada ahora)
        uri=$(sed -n 's/^URI_LTS *= *//p' /etc/update-manager/meta-release 2>/dev/null | head -n1)
        uri=${uri:-${ORIGEN[ubuntu_lts.url]}}
        if ! curl -fsI --connect-timeout 8 -m 15 "$uri" > /dev/null 2>&1 \
            && ! curl -4 -fsI --connect-timeout 8 -m 15 "$uri" > /dev/null 2>&1; then
            echo "$out" >> "$LOG_FILE"
            echo "SERVIDOR-CAIDO $uri"
            return 0
        fi
        # Responde: la copia de root puede estar vieja. Se borra (es una caché; se vuelve a bajar) y se pregunta de nuevo
        sudo find /var/lib/update-manager /root/.cache/update-manager-core -maxdepth 1 -name 'meta-release*' \
            -type f -delete 2> /dev/null
        out=$(LC_ALL=C sudo "${proxy_env[@]}" do-release-upgrade -c 2>&1)
        if ! grep -q "^New release '" <<< "$out"; then
            user_out=$(LC_ALL=C do-release-upgrade -c 2>&1)
            if grep -q "^New release '" <<< "$user_out"; then
                # Root bajó la lista recién y no la ve; el usuario sí. O la copia del usuario es vieja
                # (el servidor contesta "no cambió" y se usa la guardada), o root no logra bajarla.
                # 1) Se borra la copia del usuario y se pregunta de nuevo: si ya no aparece, el aviso era viejo
                user_cache="${XDG_CACHE_HOME:-$HOME/.cache}/update-manager-core"
                {
                    echo "--- Diagnóstico de la lista de versiones (root) ---"
                    LC_ALL=C sudo "${proxy_env[@]}" DEBUG_UPDATE_MANAGER=1 do-release-upgrade -c 2>&1 | tail -n 25
                    echo "--- Copia del usuario antes de renovarla ---"
                    ls -l --time-style=full-iso "$user_cache" 2> /dev/null
                } >> "$LOG_FILE"
                find "$user_cache" -maxdepth 1 -name 'meta-release*' -type f -delete 2> /dev/null
                user_out=$(LC_ALL=C do-release-upgrade -c 2>&1)
                if ! grep -q "^New release '" <<< "$user_out"; then
                    { echo "$out"; echo "(como usuario, con la lista renovada: tampoco hay versión nueva)"; } >> "$LOG_FILE"
                    echo "AVISO-VIEJO"
                    return 0
                fi
                # 2) La lista nueva del usuario sí la tiene: se le da a root esa misma lista (recién bajada,
                #    así el servidor contesta "no cambió" y root usa esta copia) y se pregunta de nuevo
                local f
                for f in "$user_cache"/meta-release*; do
                    [ -s "$f" ] && sudo install -m 644 "$f" "/var/lib/update-manager/$(basename "$f")"
                done
                out=$(LC_ALL=C sudo "${proxy_env[@]}" do-release-upgrade -c 2>&1)
                if ! grep -q "^New release '" <<< "$out"; then
                    {
                        echo "$out"
                        echo "(como usuario: $(grep "^New release '" <<< "$user_out"))"
                    } >> "$LOG_FILE"
                    echo "SOLO-USUARIO $(grep "^New release '" <<< "$user_out")"
                    return 0
                fi
                echo "(root no veía la versión nueva; se le pasó la lista que bajó tu usuario)" >> "$LOG_FILE"
            fi
        fi
    fi
    echo "$out" >> "$LOG_FILE"
    echo "$out"
}

release_upgrade() {
    release_upgrade_header
    local id tool
    id=$(os_release_value ID)
    case $id in
        linuxmint) tool=mintupgrade ;;
        pop) tool=pop-upgrade ;;
        *) tool=do-release-upgrade ;;
    esac
    if is_live_session; then
        log_warning "$(t 'Esto es un Live USB: se sube de versión el sistema instalado')"
        return 0
    fi
    release_upgrade_warnings || return 1

    # 1. El sistema tiene que estar al día y sano antes de subir
    echo -e "${GREEN}[1/3] $(t 'Poniendo el sistema al día (la herramienta de subida lo exige)...')${NC}"
    if ! do_system_update; then
        log_error "$(t 'Primero tiene que terminar la actualización normal: lee el error de arriba')"
        return 1
    fi
    if [ -f /var/run/reboot-required ]; then
        log_warning "$(t 'La actualización pide reiniciar: reinicia y vuelve a esta opción para subir de versión')"
        return 0
    fi

    echo -e "${GREEN}[2/3] $(t 'Buscando la versión nueva...')${NC}"
    case $tool in
        mintupgrade)
            # Linux Mint: su herramienta oficial (gráfica) guía todo el proceso
            [ -n "$(installed_pkgs mintupgrade)" ] || apt_install mintupgrade || return 1
            echo -e "${CYAN}ℹ $(t 'Se abre la herramienta oficial de Linux Mint: ella revisa si hay versión nueva y guía cada paso')${NC}"
            confirm "${GREEN}$(t '¿Abrir mintupgrade?')${NC}" || return 2
            echo -e "${GREEN}[3/3] $(t 'Subiendo de versión con mintupgrade...')${NC}"
            mintupgrade
            return
            ;;
        pop-upgrade)
            command -v pop-upgrade &> /dev/null || apt_install pop-upgrade || return 1
            if ! run_visible "$(t 'No se pudo buscar la versión nueva')" pop-upgrade release check; then
                return 1
            fi
            confirm "${GREEN}$(t '¿Subir de versión ahora?')${NC}" || return 2
            echo -e "${GREEN}[3/3] $(t 'Subiendo de versión con pop-upgrade...')${NC}"
            run_visible "$(t 'pop-upgrade no pudo subir de versión')" pop-upgrade release upgrade || return 1
            log_success "$(t 'Listo: reinicia para entrar a la versión nueva')"
            return 0
            ;;
    esac

    # Ubuntu y derivadas (KDE neon trae su propio do-release-upgrade)
    command -v do-release-upgrade &> /dev/null || apt_install ubuntu-release-upgrader-core || return 1
    local prompt check
    prompt=$(sed -n 's/^Prompt=//p' "$RELEASE_UPGRADES_CONF" 2>/dev/null)
    if [ "$prompt" = never ]; then
        echo -e "${YELLOW}ℹ $(t 'Tu sistema está configurado para no ofrecer versiones nuevas (Prompt=never)')${NC}"
        confirm "${GREEN}$(t '¿Permitir subir a la próxima versión LTS (la de soporte largo)?')${NC}" || return 2
        sudo sed -i 's/^Prompt=.*/Prompt=lts/' "$RELEASE_UPGRADES_CONF"
        prompt=lts
    fi
    check=$(release_upgrade_check)
    if grep -q '^SERVIDOR-CAIDO' <<< "$check"; then
        log_warning "$(t 'El servidor de versiones de Ubuntu no responde (%s): no se puede saber ahora' "$(cut -d' ' -f2 <<< "$check")")"
        echo -e "${YELLOW}  $(t 'si hay una versión nueva ni bajarla. Prueba de nuevo más tarde.')${NC}"
        return 1
    fi
    # KDE neon publica primero su versión nueva como vista previa (la que ofrece su aviso con UseDevel, en la
    # lista "-development"). Si la normal no la tiene, se mira esa lista
    local -a devel_opt=()
    if is_kde_neon && ! grep -q "^New release '" <<< "$check"; then
        local devel_check
        devel_check=$(LC_ALL=C sudo do-release-upgrade -c -d 2>&1)
        echo "$devel_check" >> "$LOG_FILE"
        if grep -q "^New release '" <<< "$devel_check"; then
            echo -e "${YELLOW}⚠ $(t 'KDE neon tiene la versión nueva solo como VISTA PREVIA (todavía no la publicó para todos):')${NC}"
            echo -e "${YELLOW}  $(grep "^New release '" <<< "$devel_check" | sed "s/New release '\(.*\)' available\./\1/")${NC}"
            echo -e "${YELLOW}  $(t 'Puede tener fallos. Lo seguro es esperar a que neon la publique (entonces aparece sola aquí).')${NC}"
            if confirm "${YELLOW}$(t '¿Subir igual a la vista previa?')${NC}"; then
                check=$devel_check
                devel_opt=(-d)
            else
                return 2
            fi
        fi
    fi
    if [ ${#devel_opt[@]} -eq 0 ] && grep -q '^AVISO-VIEJO' <<< "$check"; then
        # El aviso salía de una copia vieja de la lista guardada por tu usuario; renovada, ya no hay versión nueva
        echo -e "${GREEN}✓ $(t 'No hay una versión nueva publicada para tu sistema todavía')${NC}"
        echo -e "${CYAN}ℹ $(t 'El aviso de versión nueva venía de una lista vieja guardada en tu usuario: ya se renovó.')${NC}"
        echo -e "${CYAN}  $(t 'Cuando la versión nueva se publique de verdad, esta opción la va a encontrar.')${NC}"
        return 0
    fi
    if [ ${#devel_opt[@]} -eq 0 ] && grep -q '^SOLO-USUARIO' <<< "$check"; then
        # Ni con la lista renovada y copiada la ve root: la herramienta de subida (también la del aviso de neon,
        # que pasa a administrador con pkexec) fallaría con "No hay una versión de desarrollo de una LTS"
        echo -e "${GREEN}⬆ $(t 'Versión nueva vista por tu usuario: %s' "$(sed -n "s/^SOLO-USUARIO New release '\(.*\)' available\./\1/p" <<< "$check" | head -n1)")${NC}"
        log_warning "$(t 'Como administrador no se logra bajar la lista de versiones: la subida fallaría (también desde el aviso)')"
        echo -e "${YELLOW}  $(t 'El diagnóstico quedó en el registro: %s' "$LOG_FILE")${NC}"
        echo -e "${YELLOW}  $(t 'Pásame ese registro para ver por qué; mientras tanto no subas de versión.')${NC}"
        return 1
    fi
    if ! grep -q "^New release '" <<< "$check"; then
        echo -e "${GREEN}✓ $(t 'No hay una versión nueva para subir: ya tienes la última que corresponde')${NC}"
        # KDE neon solo sale sobre versiones LTS de Ubuntu: las intermedias no existen para neon
        if [ "$prompt" = lts ] && ! is_kde_neon; then
            echo -e "${CYAN}ℹ $(t 'Tu sistema sigue solo las versiones LTS (soporte de 5 años). La próxima LTS se ofrece cuando')${NC}"
            echo -e "${CYAN}  $(t 'sale su primera corrección (.1). Las versiones intermedias tienen 9 meses de soporte.')${NC}"
            if confirm "${GREEN}$(t '¿Ofrecer también las versiones intermedias (no LTS)?')${NC}"; then
                sudo sed -i 's/^Prompt=.*/Prompt=normal/' "$RELEASE_UPGRADES_CONF"
                check=$(release_upgrade_check)
                grep -q "^New release '" <<< "$check" || { echo -e "${GREEN}✓ $(t 'Tampoco hay una intermedia nueva')${NC}"; return 0; }
            else
                return 0
            fi
        else
            return 0
        fi
    fi
    echo -e "${GREEN}⬆ $(t 'Hay una versión nueva: %s' "$(grep "^New release '" <<< "$check" | head -n1 | sed "s/New release '\(.*\)' available\./\1/")")${NC}"
    confirm "${GREEN}$(t '¿Subir de versión ahora? (tarda, y al final pide reiniciar)')${NC}" || return 2

    echo -e "${GREEN}[3/3] $(t 'Subiendo de versión con do-release-upgrade...')${NC}"
    echo -e "${CYAN}ℹ $(t 'La herramienta oficial va a hacer preguntas: lee cada una (Enter acepta lo recomendado)')${NC}\n"
    # Modo escritorio (como el aviso de actualización de KDE neon); sin -m usa el modo servidor
    local mode=desktop
    has_desktop || mode=server
    echo "[$(date '+%H:%M:%S')] \$ sudo do-release-upgrade -m $mode ${devel_opt[*]}" >> "$LOG_FILE"
    if sudo do-release-upgrade -m "$mode" "${devel_opt[@]}"; then
        log_success "$(t 'Subida de versión terminada: reinicia para usar la versión nueva')"
    else
        log_error "$(t 'do-release-upgrade no terminó. Sus registros están en /var/log/dist-upgrade/')"
        echo -e "${YELLOW}  $(t 'Si quedó a medias, al abrir de nuevo este script se reparan los paquetes pendientes.')${NC}"
        return 1
    fi
}

system_update() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "🔄 $(t 'ACTUALIZAR SISTEMA')")"
    echo -e "${NC}"

    echo -e "\n${GREEN}📋 $(t 'Se ejecutará:')${NC}"
    [ -f "$KEYS_RENEW_LIST" ] && echo -e "  • $(t 'renovar las claves de los repositorios externos (Spotify, Brave, Edge...)')"
    if is_kde_neon; then
        echo -e "  • sudo apt update"
        echo -e "  • sudo apt full-upgrade  ${CYAN}($(t 'lo que indica KDE neon; antes muestra qué se quita o vuelve atrás)')${NC}"
    else
        echo -e "  • sudo apt update"
        echo -e "  • sudo apt full-upgrade -y"
    fi
    echo -e "  • sudo apt autoremove -y"
    echo -e "  • sudo apt autoclean -y"
    echo -e "  • flatpak update $(t '(si está instalado)')"
    echo -e "  • $(t 'Proton-GE y SysMonitorPro nuevos; SeaMonkey, Android Studio, tema GTK y kernels de kernel.org, si están')"
    echo -e "  ${CYAN}($(t 'los Snap se actualizan solos: snapd los revisa varias veces por día)')${NC}"
    echo ""

    if ! confirm "${GREEN}$(t '¿Actualizar el sistema?')${NC}"; then
        return 0
    fi

    echo ""
    local urc
    do_system_update
    urc=$?
    if [ $urc -eq 2 ]; then
        echo ""
        echo -e "${YELLOW}⚠ $(t 'Se actualizó lo que se pudo: algunos repositorios no respondieron. Prueba de nuevo más tarde.')${NC}"
    elif [ $urc -eq 0 ]; then
        echo ""
        echo -e "${GREEN}✓ $(t '¡SISTEMA ACTUALIZADO COMPLETAMENTE!')${NC}"
        [ -f /var/run/reboot-required ] && echo -e "${YELLOW}⚠ $(t 'Hay que reiniciar para terminar la actualización')${NC}"
    else
        echo ""
        echo -e "${RED}✗ $(t 'La actualización NO terminó: el sistema quedó sin actualizar (o a medias).')${NC}"
        echo -e "${YELLOW}  $(t 'Lee el error de arriba; el detalle completo está en %s' "$LOG_FILE")${NC}"
    fi
    pause
}

# ============================================================
# ORÍGENES DEL SOFTWARE: los repositorios oficiales de Ubuntu (main, universe, restricted, multiverse),
# el código fuente y el servidor de descarga, como la ventana "Orígenes del software".
# Solo en Ubuntu y sus sabores oficiales (ID=ubuntu): KDE neon, Linux Mint, Pop!_OS y las demás derivadas
# manejan sus repositorios a su manera, y tocarlos puede romperlas. Aun en Ubuntu solo toca las entradas
# oficiales (las de PPAs y terceros quedan como están). Lee y escribe los dos formatos:
# una línea por repositorio (sources.list, *.list) y el de Ubuntu 24.04 en adelante (*.sources)
# ============================================================
SRC_APT_ETC="${SRC_APT_ETC:-/etc/apt}"
ORIGINS_BACKUP_DIR="$STATE_DIR/origenes-copias"
UBUNTU_COMPONENTS=(main universe restricted multiverse)
# Las actualizaciones que se pueden prender y apagar (security queda siempre)
UBUNTU_POCKETS=(updates backports proposed)

# Solo Ubuntu y sus sabores oficiales de Canonical (Kubuntu, Xubuntu, Lubuntu...: todos dicen ID=ubuntu)
origins_supported() { [ "$(os_release_value ID)" = ubuntu ]; }

origins_distro_name() {
    case $(os_release_value ID) in
        neon) echo "KDE neon" ;;
        linuxmint) echo "Linux Mint" ;;
        pop) echo "Pop!_OS" ;;
        *) os_release_value NAME ;;
    esac
}

origins_component_desc() {
    case $1 in
        main) echo "$(t 'Software libre y abierto mantenido por Canonical')" ;;
        universe) echo "$(t 'Software libre y abierto mantenido por la comunidad')" ;;
        restricted) echo "$(t 'Controladores privativos para dispositivos')" ;;
        multiverse) echo "$(t 'Software restringido por copyright o cuestiones legales')" ;;
    esac
}

origins_pocket_desc() {
    case $1 in
        updates) echo "$(t 'Actualizaciones recomendadas')" ;;
        backports) echo "$(t 'Versiones más nuevas de algunos programas')" ;;
        proposed) echo "$(t 'Actualizaciones en pruebas ⚠')" ;;
    esac
}

origins_codename() {
    local cn
    cn=$(os_release_value UBUNTU_CODENAME)
    [ -n "$cn" ] || cn=$(os_release_value VERSION_CODENAME)
    echo "$cn"
}

origins_files() {
    local f
    for f in "$SRC_APT_ETC/sources.list" "$SRC_APT_ETC"/sources.list.d/*.list "$SRC_APT_ETC"/sources.list.d/*.sources; do
        [ -f "$f" ] && echo "$f"
    done
}

# Reglas comunes de los dos programas awk: qué es una entrada oficial de Ubuntu
ORIGINS_AWK_COMMON='
function okuri(u) { return u ~ /^https?:\/\/[^ ]+\/ubuntu(-ports)?\/?$/ && u !~ /ppa\.launchpad(content)?\.net/ }
function oksuites(s,   n, a, i) {
    n = split(s, a, " "); if (!n) return 0
    for (i = 1; i <= n; i++) if (a[i] !~ ("^" cn "(-(updates|security|backports|proposed))?$")) return 0
    return 1
}
function okcomps(c,   n, a, i) {
    n = split(c, a, " "); if (!n) return 0
    for (i = 1; i <= n; i++) if (a[i] !~ /^(main|restricted|universe|multiverse)$/) return 0
    return 1
}
function okuris(us,   n, a, i) { n = split(us, a, " "); if (!n) return 0; for (i = 1; i <= n; i++) if (!okuri(a[i])) return 0; return 1 }
function keyval(line) { sub(/^[^:]*:[ \t]*/, "", line); sub(/[ \t]+$/, "", line); return line }
'

# Entradas oficiales de Ubuntu activas: "tipos|uri|suites|componentes" (una por URI)
origins_read() {
    local cn="$1" f
    for f in $(origins_files); do
        origins_read_file "$cn" "$f"
    done
}

# Lo mismo, de un solo archivo de fuentes
origins_read_file() {
    local cn="$1" f="$2"
        awk -v cn="$cn" "$ORIGINS_AWK_COMMON"'
        function flush(   n, a, i) {
            if (types != "" && tolower(enabled) != "no" && okuris(uris) && oksuites(suites) && okcomps(comps)) {
                n = split(uris, a, " "); for (i = 1; i <= n; i++) print types "|" a[i] "|" suites "|" comps
            }
            types = uris = suites = comps = enabled = ""
        }
        FILENAME ~ /\.sources$/ {
            if ($0 ~ /^[ \t]*$/) { flush(); next }
            if ($0 ~ /^#/ || $0 ~ /^[ \t]/) next
            k = tolower($0); sub(/:.*/, "", k)
            if (k == "types") types = keyval($0); else if (k == "uris") uris = keyval($0)
            else if (k == "suites") suites = keyval($0); else if (k == "components") comps = keyval($0)
            else if (k == "enabled") enabled = keyval($0)
            next
        }
        /^[ \t]*deb(-src)?[ \t]/ {
            line = $0; sub(/#.*/, "", line); n = split(line, t, /[ \t]+/); i = 1; if (t[1] == "") i = 2
            typ = t[i++]
            if (t[i] ~ /^\[/) { while (i <= n && t[i] !~ /\]$/) i++; i++ }
            uri = t[i++]; suite = t[i++]; c = ""
            for (; i <= n; i++) if (t[i] != "") c = c (c == "" ? "" : " ") t[i]
            if (okuri(uri) && oksuites(suite) && okcomps(c)) print typ "|" uri "|" suite "|" c
        }
        END { flush() }' "$f"
}

# Escribe una copia de un archivo de fuentes con los componentes, el código fuente (0/1) y el servidor
# nuevos (vacío = el mismo). El servidor de seguridad (security.ubuntu.com) y el de ports no cambian.
# Actualizaciones: addp son las suites que se agregan (p. ej. "resolute-backports"), junto a la principal
# ($cn) de este archivo si addhere es 1; delp, las que se quitan de donde estén
origins_rewrite() {
    local f="$1" cn="$2" comps="$3" src="$4" newuri="$5" addp="${6:-}" delp="${7:-}" addhere="${8:-0}"
    awk -v cn="$cn" -v comps="$comps" -v src="$src" -v newuri="$newuri" \
        -v addp="$addp" -v delp="$delp" -v addhere="$addhere" "$ORIGINS_AWK_COMMON"'
    function moveuri(u) { return newuri != "" && u !~ /security\.ubuntu\.com/ && u !~ /ubuntu-ports\/?$/ }
    function indel(x,   n, a, i) { n = split(delp, a, " "); for (i = 1; i <= n; i++) if (a[i] == x) return 1; return 0 }
    # Las suites que quedan en una entrada: sin las que se quitan y, en la principal, con las que se agregan
    function newsuites(s,   n, a, i, out, base, m, b, j) {
        n = split(s, a, " "); out = ""; base = 0
        for (i = 1; i <= n; i++) {
            if (a[i] == cn) base = 1
            if (!indel(a[i])) out = out (out == "" ? "" : " ") a[i]
        }
        if (base && addhere == 1 && !added) {
            m = split(addp, b, " ")
            for (j = 1; j <= m; j++) if ((" " out " ") !~ (" " b[j] " ")) out = out " " b[j]
            added = 1
        }
        return out
    }
    function flush(   i, k, n, a, out, ns) {
        if (nl == 0) return
        if (types != "" && tolower(enabled) != "no" && okuris(uris) && oksuites(suites) && okcomps(comps_old)) {
            ns = newsuites(suites)
            for (i = 1; i <= nl; i++) {
                k = tolower(L[i]); sub(/:.*/, "", k)
                if (L[i] ~ /^#/ || L[i] ~ /^[ \t]/) { print L[i]; continue }
                # Si no le queda ninguna suite, la entrada queda apagada (Enabled: no) tal como estaba
                if (k == "enabled" && ns == "") continue
                if (k == "suites") { print (ns == "" ? L[i] "\nEnabled: no" : "Suites: " ns); continue }
                if (k == "types") print "Types: " (src == 1 ? "deb deb-src" : "deb")
                else if (k == "components") print "Components: " comps
                else if (k == "uris") {
                    n = split(uris, a, " "); out = ""
                    for (j = 1; j <= n; j++) out = out (out == "" ? "" : " ") (moveuri(a[j]) ? newuri : a[j])
                    print "URIs: " out
                } else print L[i]
            }
        } else for (i = 1; i <= nl; i++) print L[i]
        nl = 0; types = uris = suites = comps_old = enabled = ""
    }
    FILENAME ~ /\.sources$/ {
        if ($0 ~ /^[ \t]*$/) { flush(); print; next }
        L[++nl] = $0
        if ($0 ~ /^#/ || $0 ~ /^[ \t]/) next
        k = tolower($0); sub(/:.*/, "", k)
        if (k == "types") types = keyval($0); else if (k == "uris") uris = keyval($0)
        else if (k == "suites") suites = keyval($0); else if (k == "components") comps_old = keyval($0)
        else if (k == "enabled") enabled = keyval($0)
        next
    }
    /^[ \t]*deb(-src)?[ \t]/ {
        line = $0; sub(/#.*/, "", line); n = split(line, t, /[ \t]+/); i = 1; if (t[1] == "") i = 2
        typ = t[i++]; opts = ""
        if (t[i] ~ /^\[/) { while (i <= n && t[i] !~ /\]$/) opts = opts t[i++] " "; opts = opts t[i++] " " }
        uri = t[i++]; suite = t[i++]; c = ""
        for (; i <= n; i++) if (t[i] != "") c = c (c == "" ? "" : " ") t[i]
        if (okuri(uri) && oksuites(suite) && okcomps(c)) {
            # Las deb-src se vuelven a escribir junto a cada deb (o se quitan si no se quiere el código fuente)
            if (typ == "deb-src") next
            if (indel(suite)) next
            if (moveuri(uri)) uri = newuri
            # En el formato viejo cada componente puede ir en su línea: queda una sola por servidor y versión
            if ((uri " " suite) in done) next
            done[uri " " suite] = 1
            print "deb " opts uri " " suite " " comps
            if (src == 1) print "deb-src " opts uri " " suite " " comps
            # Las actualizaciones que se agregan van justo después de la principal
            if (suite == cn && addhere == 1 && !added) {
                m = split(addp, b, " ")
                for (j = 1; j <= m; j++) {
                    done[uri " " b[j]] = 1
                    print "deb " opts uri " " b[j] " " comps
                    if (src == 1) print "deb-src " opts uri " " b[j] " " comps
                }
                added = 1
            }
            next
        }
    }
    { print }
    END { flush() }' "$f"
}

# Nombre del servidor para mostrar
origins_server_name() {
    local host
    host=$(sed -E 's#^https?://([^/]+).*#\1#' <<< "$1")
    case $host in
        archive.ubuntu.com) echo "$(t 'Servidor principal')" ;;
        [a-z][a-z].archive.ubuntu.com) echo "$(t 'Servidor de %s (del país)' "$(tr 'a-z' 'A-Z' <<< "${host%%.*}")")" ;;
        apt.pop-os.org) echo "$(t 'Servidor de Pop!_OS')" ;;
        *) echo "$(t 'Espejo: %s' "$host")" ;;
    esac
}

# Comprueba en el servidor que exista cada repositorio que quedaría: su lista (InRelease) y, en ella,
# cada componente (y el código fuente, si se pide). Devuelve 1 si falta algo
origins_verify() {
    local to_check="$1" src="$2" line uri suite c rel ok=0 want_comps
    declare -A seen=()
    while IFS='|' read -r _ uri suite want_comps; do
        uri=${uri%/}
        for suite in $suite; do
            [ -n "${seen[$uri $suite]:-}" ] && continue
            seen[$uri $suite]=1
            rel=$(curl -fsSL --connect-timeout 10 -m 30 "$uri/dists/$suite/InRelease" 2>/dev/null) \
                || rel=$(curl -fsSL --connect-timeout 10 -m 30 "$uri/dists/$suite/Release" 2>/dev/null)
            if [ -z "$rel" ]; then
                echo -e "  ${RED}✗${NC} $(t '%s %s: no existe o no responde' "$uri" "$suite")"
                ok=1
                continue
            fi
            line=$(grep -m1 '^Components:' <<< "$rel")
            for c in $want_comps; do
                if [[ " ${line#Components:} " != *" $c "* ]]; then
                    echo -e "  ${RED}✗${NC} $(t '%s %s: no tiene el componente %s' "$uri" "$suite" "$c")"
                    ok=1
                elif [ "$src" = 1 ] && ! grep -q " $c/source/Sources" <<< "$rel"; then
                    echo -e "  ${RED}✗${NC} $(t '%s %s: no tiene el código fuente de %s' "$uri" "$suite" "$c")"
                    ok=1
                fi
            done
            [ $ok -eq 0 ] && echo -e "  ${GREEN}✓${NC} $uri $suite"
        done
    done <<< "$to_check"
    return $ok
}

# Cambia el servidor: el principal, el del país (por tu idioma) o un espejo que escribas. Deja ORIGINS_NEW_URI
origins_pick_server() {
    local cur="$1" cn="$2" cc choice url
    ORIGINS_NEW_URI=""
    if [[ "$cur" == *ubuntu-ports* ]]; then
        log_warning "$(t 'Este equipo usa el servidor de ports (ARM y otros): no se cambia desde aquí')"
        return 1
    fi
    cc=$(echo "${LANG:-}" | sed -n 's/^[a-z][a-z]_\([A-Z][A-Z]\).*/\1/p' | tr 'A-Z' 'a-z')
    echo -e "\n${CYAN}🌐 $(t 'Servidor de descarga')${NC} $(t '(ahora: %s)' "$(origins_server_name "$cur")")\n"
    echo -e "  ${CYAN}1)${NC} $(t 'Servidor principal (archive.ubuntu.com)')"
    if [ -n "$cc" ]; then
        echo -e "  ${CYAN}2)${NC} $(t 'Servidor de tu país (%s.archive.ubuntu.com)' "$cc")"
        echo -e "  ${CYAN}3)${NC} $(t 'Otro espejo (escribes su dirección)')"
    else
        echo -e "  ${CYAN}2)${NC} $(t 'Otro espejo (escribes su dirección)')"
    fi
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
    [ -z "$cc" ] && [ "$choice" = 2 ] && choice=3
    case $choice in
        1) url=http://archive.ubuntu.com/ubuntu/ ;;
        2) url=http://$cc.archive.ubuntu.com/ubuntu/ ;;
        3)
            read -r -p "🔗 $(t 'Dirección del espejo (p. ej. https://mirror.ejemplo.org/ubuntu/):') " url
            url=$(tr -d ' ' <<< "$url")
            [[ "$url" =~ ^https?://[^/]+/.*ubuntu/?$ ]] || { log_error "$(t 'Tiene que ser una dirección http(s) que termine en /ubuntu')"; return 1; }
            [[ "$url" == */ ]] || url="$url/" ;;
        *) return 2 ;;
    esac
    echo -e "${BLUE}🔍 $(t 'Comprobando que el servidor tenga %s...' "$cn")${NC}"
    if ! curl -fsSI --connect-timeout 10 -m 20 "${url}dists/$cn/InRelease" > /dev/null 2>&1; then
        log_error "$(t 'Ese servidor no responde o no tiene %s: no se cambia' "$cn")"
        return 1
    fi
    echo -e "${GREEN}✓ $(t 'Responde y tiene %s' "$cn")${NC}"
    ORIGINS_NEW_URI=$url
}

# Escribe los cambios con copia de seguridad, actualiza la lista de paquetes y, si apt falla con
# los repositorios de Ubuntu, vuelve a la copia
origins_apply() {
    local cn="$1" comps="$2" src="$3" newuri="$4" addp="${5:-}" delp="${6:-}" tmp f files_changed=() backup start failed
    local target=""
    tmp=$(mktemp -d)
    # Las actualizaciones nuevas se agregan en el archivo de la entrada principal ($cn)
    if [ -n "$addp" ]; then
        for f in $(origins_files); do
            origins_read_file "$cn" "$f" | awk -F'|' -v cn="$cn" '$1 ~ /(^| )deb( |$)/ && (" " $3 " ") ~ (" " cn " ") {ok = 1} END {exit !ok}' \
                && { target=$f; break; }
        done
    fi
    for f in $(origins_files); do
        origins_rewrite "$f" "$cn" "$comps" "$src" "$newuri" "$addp" "$delp" "$([ "$f" = "$target" ] && echo 1 || echo 0)" > "$tmp/$(basename "$f")"
        cmp -s "$f" "$tmp/$(basename "$f")" || files_changed+=("$f")
    done
    if [ ${#files_changed[@]} -eq 0 ]; then
        echo -e "${GREEN}✓ $(t 'No hay nada que cambiar')${NC}"
        rm -rf "$tmp"
        return 0
    fi
    echo -e "\n${CYAN}📝 $(t 'Se cambian:')${NC}"
    for f in "${files_changed[@]}"; do
        echo "   $f"
        diff -u "$f" "$tmp/$(basename "$f")" | grep '^[-+][^-+]' | sed 's/^/     /'
    done
    confirm "${GREEN}$(t '¿Guardar los cambios? (se guarda una copia para volver atrás)')${NC}" || { rm -rf "$tmp"; return 2; }
    backup="$ORIGINS_BACKUP_DIR/$(date '+%Y%m%d-%H%M%S')"
    mkdir -p "$backup"
    for f in "${files_changed[@]}"; do
        cp -p "$f" "$backup/" && echo "$f" >> "$backup/archivos.txt"
    done
    for f in "${files_changed[@]}"; do
        sudo cp "$tmp/$(basename "$f")" "$f" && sudo chmod 644 "$f"
    done
    rm -rf "$tmp"
    log_success "$(t 'Fuentes guardadas (copia en %s)' "$backup")"
    echo -e "${BLUE}🔄 $(t 'Actualizando la lista de paquetes...')${NC}"
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
    failed=$(apt_update_failed "$start")
    if [ -n "$failed" ] && grep -qE 'ubuntu|pop-os|'"$(sed -E 's#^https?://([^/]+).*#\1#' <<< "${newuri:-x}")" <<< "$failed"; then
        log_error "$(t 'Los repositorios de Ubuntu no respondieron con el cambio (%s): se vuelve a como estaba' "${failed% }")"
        origins_restore "$backup"
        return 1
    fi
    log_success "$(t 'Orígenes del software actualizados')"
}

# Lo instalado que tiene una versión más nueva en backports: la lista y, si se quiere, se actualiza.
# Lo que viene de backports después se sigue actualizando desde ahí con las actualizaciones normales
origins_backports_upgrade() {
    local cn="$1" list pkgs
    echo -e "\n${BLUE}🔍 $(t 'Buscando en %s-backports versiones más nuevas de lo que tienes instalado...' "${cn}")${NC}"
    run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
    list=$(LC_ALL=C apt-get -s -t "${cn}-backports" full-upgrade 2>/dev/null \
        | awk -v bp="${cn}-backports" '/^Inst / && index($0, bp) {
            old = $3; gsub(/[][]/, "", old); new = $4; sub(/^\(/, "", new)
            if (old ~ /^\(/) { new = old; sub(/^\(/, "", new); old = "nuevo" }
            print $2 "|" old "|" new }')
    if [ -z "$list" ]; then
        echo -e "${GREEN}✓ $(t 'Backports no tiene versiones más nuevas de lo que tienes instalado')${NC}"
        echo -e "${CYAN}ℹ $(t 'Para instalar un programa desde backports:') ${BOLD}sudo apt install -t ${cn}-backports programa${NC}"
        return 0
    fi
    echo -e "\n${CYAN}⬆ $(t 'Con versión más nueva en backports:')${NC}"
    while IFS='|' read -r p o n; do
        if [ "$o" = nuevo ]; then printf "   %-32s ${GREEN}%s${NC} %s\n" "$p" "$n" "$(t '(nuevo: lo necesita lo de arriba)')"
        else printf "   %-32s %s → ${GREEN}%s${NC}\n" "$p" "$o" "$n"; fi
    done <<< "$list"
    echo -e "\n${YELLOW}ℹ $(t 'Son versiones preparadas por Ubuntu para tu versión, pero con menos pruebas que las normales.')${NC}"
    confirm "${GREEN}$(t '¿Instalarlas?')${NC}" || return 0
    # Solo lo que ya está instalado: lo nuevo que haga falta lo agrega apt (y queda como dependencia)
    pkgs=$(awk -F'|' '$2 != "nuevo" {print $1}' <<< "$list" | tr '\n' ' ')
    # shellcheck disable=SC2086
    if run_visible "$(t 'No se pudo instalar desde backports')" sudo apt-get install -y -t "${cn}-backports" $pkgs; then
        log_success "$(t 'Instalado desde backports: %s' "${pkgs% }")"
    fi
}

origins_restore() {
    local backup="$1" f
    [ -f "$backup/archivos.txt" ] || { log_error "$(t 'La copia %s está incompleta' "$backup")"; return 1; }
    while IFS= read -r f; do
        sudo cp "$backup/$(basename "$f")" "$f" && sudo chmod 644 "$f"
    done < "$backup/archivos.txt"
    log_success "$(t 'Fuentes restauradas desde %s' "$backup")"
    run_visible "$(t 'Falló '\''apt update'\''')" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
}

origins_menu() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "$(box_line "🗂️  $(t 'ORÍGENES DEL SOFTWARE (REPOSITORIOS)')")"
    echo -e "${NC}"
    local cn entries main cur_uri cur_comps cur_src sel_uri sel_comps sel_src c i option last pending
    local cur_pockets sel_pockets security p
    if ! origins_supported; then
        echo -e "${YELLOW}ℹ $(t 'Esta opción es solo para Ubuntu y sus sabores oficiales (Kubuntu, Xubuntu, Lubuntu, Ubuntu MATE...).')${NC}"
        echo -e "${YELLOW}  $(t '%s maneja sus repositorios a su manera: para no romperlo, aquí no se toca nada.' "$(origins_distro_name)")${NC}"
        case $(os_release_value ID) in
            neon) echo -e "${CYAN}  $(t 'Sus repositorios se ven en Discover → Configuración.')${NC}" ;;
            linuxmint) echo -e "${CYAN}  $(t 'Usa "Fuentes de software" del menú de Linux Mint.')${NC}" ;;
            pop) echo -e "${CYAN}  $(t 'Usa Pop!_Shop → Configuración → Repositorios.')${NC}" ;;
            *) echo -e "${CYAN}  $(t 'Usa la herramienta de repositorios de tu distribución.')${NC}" ;;
        esac
        pause
        return 0
    fi
    cn=$(origins_codename)
    [ -n "$cn" ] || { log_error "$(t 'No se pudo saber la versión de Ubuntu de este sistema')"; pause; return 1; }
    entries=$(origins_read "$cn")
    if [ -z "$entries" ]; then
        log_warning "$(t 'No encontré los repositorios oficiales de Ubuntu (%s) en tus fuentes de apt' "$cn")"
        pause
        return 1
    fi
    # El repositorio principal ($cn): de ahí salen los componentes y el servidor que se muestran
    main=$(awk -F'|' -v cn="$cn" '$1 ~ /(^| )deb( |$)/ && (" " $3 " ") ~ (" " cn " ") {print; exit}' <<< "$entries")
    [ -n "$main" ] || main=$(head -1 <<< "$entries")
    cur_uri=$(cut -d'|' -f2 <<< "$main")
    # Los componentes activos: los de todas las entradas (en el formato viejo van en líneas separadas)
    cur_comps=" "
    for c in "${UBUNTU_COMPONENTS[@]}"; do
        awk -F'|' '$1 ~ /(^| )deb( |$)/ {print " " $4 " "}' <<< "$entries" | grep -q " $c " && cur_comps="$cur_comps$c "
    done
    cur_src=0
    cut -d'|' -f1 <<< "$entries" | grep -q 'deb-src' && cur_src=1
    # Las actualizaciones activas (updates, backports, proposed) y si está la de seguridad
    cur_pockets=" "
    for p in "${UBUNTU_POCKETS[@]}"; do
        awk -F'|' '$1 ~ /(^| )deb( |$)/ {print " " $3 " "}' <<< "$entries" | grep -q " $cn-$p " && cur_pockets="$cur_pockets$p "
    done
    security=0
    awk -F'|' '$1 ~ /(^| )deb( |$)/ {print " " $3 " "}' <<< "$entries" | grep -q " $cn-security " && security=1
    sel_uri=$cur_uri sel_comps=$cur_comps sel_src=$cur_src sel_pockets=$cur_pockets
    echo -e "$(t 'Los repositorios oficiales de Ubuntu') ${BOLD}$cn${NC} $(t 'de tu sistema (como la ventana "Orígenes del software").')"
    echo -e "$(t 'Los PPAs y los repositorios de terceros no se tocan.')"
    while true; do
        pending=""
        [ "$sel_uri$sel_comps$sel_src$sel_pockets" != "$cur_uri$cur_comps$cur_src$cur_pockets" ] && pending=" ${YELLOW}$(t '(hay cambios sin guardar)')${NC}"
        echo -e "\n${CYAN}📦 $(t 'Descargable desde Internet')${NC}$pending"
        i=1
        for c in "${UBUNTU_COMPONENTS[@]}"; do
            printf "  ${CYAN}%d)${NC} [%s] %s (%s)\n" "$i" "$([[ "$sel_comps" == *" $c "* ]] && echo x || echo ' ')" "$(origins_component_desc "$c")" "$c"
            i=$((i + 1))
        done
        printf "  ${CYAN}%d)${NC} [%s] %s\n" 5 "$([ "$sel_src" = 1 ] && echo x || echo ' ')" "$(t 'Código fuente')"
        echo -e "\n${CYAN}🔄 $(t 'Actualizaciones')${NC}"
        if [ "$security" = 1 ]; then
            echo -e "      [$(t 'x] Actualizaciones de seguridad (%s-security): siempre activas' "${cn}")"
        else
            echo -e "      ${YELLOW}[ ] $(t 'Actualizaciones de seguridad (%s-security): no están en tus fuentes' "${cn}")${NC}"
        fi
        i=6
        for p in "${UBUNTU_POCKETS[@]}"; do
            printf "  ${CYAN}%d)${NC} [%s] %s (%s)\n" "$i" "$([[ "$sel_pockets" == *" $p "* ]] && echo x || echo ' ')" "$(origins_pocket_desc "$p")" "$cn-$p"
            i=$((i + 1))
        done
        echo ""
        echo -e "  ${CYAN}9)${NC} 🌐 $(t 'Descargar desde:') ${BOLD}$(origins_server_name "$sel_uri")${NC} ($sel_uri)"
        echo -e "  ${CYAN}10)${NC} ✅ $(t 'Guardar los cambios (comprueba que existan y actualiza la lista de paquetes)')"
        [[ "$cur_pockets" == *" backports "* ]] \
            && echo -e "  ${CYAN}11)${NC} ⬆ $(t 'Instalar desde backports las versiones más nuevas de lo que tienes instalado')"
        last=$(ls -1d "$ORIGINS_BACKUP_DIR"/*/ 2>/dev/null | tail -1)
        [ -n "$last" ] && echo -e "  ${CYAN}12)${NC} ⏪ $(t 'Volver a como estaba antes del último cambio (%s)' "$(basename "$last")")"
        echo -e "  ${CYAN}0)${NC} 🔙 $(t 'Volver')"
        read -r -p "🔢 $(t 'Opción:') " option
        case $option in
            1) log_warning "$(t 'main no se puede quitar: ahí está el sistema base')" ;;
            2|3|4)
                c=${UBUNTU_COMPONENTS[$((option - 1))]}
                if [[ "$sel_comps" == *" $c "* ]]; then sel_comps=${sel_comps/ $c / }; else sel_comps="$sel_comps$c "; fi ;;
            5) sel_src=$((1 - sel_src)) ;;
            6|7|8)
                p=${UBUNTU_POCKETS[$((option - 6))]}
                if [[ "$sel_pockets" == *" $p "* ]]; then
                    if [ "$p" = updates ]; then
                        echo -e "${YELLOW}⚠ $(t 'Sin %s-updates no te llegan los arreglos de errores de los programas (solo los de seguridad).' "${cn}")${NC}"
                        confirm "${YELLOW}$(t '¿Quitarlas igual?')${NC}" || continue
                    fi
                    sel_pockets=${sel_pockets/ $p / }
                else
                    if [ "$p" = proposed ]; then
                        echo -e "${YELLOW}⚠ $(t 'proposed son actualizaciones que todavía se están probando: pueden romper el sistema.')${NC}"
                        echo -e "${YELLOW}  $(t 'Ubuntu la recomienda solo para ayudar a probarlas. Para estar más al día conviene backports.')${NC}"
                        confirm "${YELLOW}$(t '¿Activarla igual?')${NC}" || continue
                    fi
                    sel_pockets="$sel_pockets$p "
                fi ;;
            9) origins_pick_server "$sel_uri" "$cn" && sel_uri=$ORIGINS_NEW_URI ;;
            10)
                local comps="" new_entries addp="" delp=""
                for c in "${UBUNTU_COMPONENTS[@]}"; do [[ "$sel_comps" == *" $c "* ]] && comps="$comps $c"; done
                comps=${comps# }
                # Sin cambios en los componentes, quedan escritos como estaban (mismo orden)
                [ "$sel_comps" = "$cur_comps" ] && comps=$(cut -d'|' -f4 <<< "$main")
                for p in "${UBUNTU_POCKETS[@]}"; do
                    if [[ "$sel_pockets" == *" $p "* && "$cur_pockets" != *" $p "* ]]; then addp="$addp $cn-$p"
                    elif [[ "$sel_pockets" != *" $p "* && "$cur_pockets" == *" $p "* ]]; then delp="$delp $cn-$p"; fi
                done
                addp=${addp# } delp=${delp# }
                # Lo que quedaría, para comprobarlo en el servidor antes de tocar nada
                new_entries=$(while IFS='|' read -r t u s _; do
                        [ "$t" = deb-src ] && continue
                        if [ "$sel_uri" != "$cur_uri" ] && [[ "$u" != *security.ubuntu.com* && "$u" != *ubuntu-ports* ]]; then u=$sel_uri; fi
                        local ns="" x
                        for x in $s; do [[ " $delp " == *" $x "* ]] || ns="$ns $x"; done
                        [[ " $s " == *" $cn "* ]] && ns="$ns $addp"
                        ns=$(xargs <<< "$ns")
                        [ -n "$ns" ] && echo "deb|$u|$ns|$comps"
                    done <<< "$entries")
                echo -e "\n${BLUE}🔍 $(t 'Comprobando en el servidor que existan los repositorios...')${NC}"
                if ! origins_verify "$new_entries" "$sel_src"; then
                    log_error "$(t 'Falta algo en el servidor: no se cambió nada')"
                    continue
                fi
                origins_apply "$cn" "$comps" "$sel_src" "$([ "$sel_uri" != "$cur_uri" ] && echo "$sel_uri")" "$addp" "$delp"
                pause
                return
                ;;
            11)
                [[ "$cur_pockets" == *" backports "* ]] || { echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; continue; }
                origins_backports_upgrade "$cn"
                pause
                return ;;
            12)
                [ -n "$last" ] || { echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; continue; }
                confirm "${YELLOW}$(t '¿Volver las fuentes a como estaban el %s?' "$(basename "$last")")${NC}" && origins_restore "${last%/}"
                pause
                return ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}" ;;
        esac
    done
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
ANDROID_ENV="$HOME/.config/ubuntu-ultimate-tools/android-sdk.sh"
ANDROID_ENV_MARK="# Ubuntu Ultimate Tools: Android SDK"
ANDROID_STUDIO_DIR="/opt/android-studio"
ANDROID_STUDIO_STATE="$STATE_DIR/android-studio.txt"   # "google" o "snap"
ANDROID_STUDIO_DESKTOP="$HOME/.local/share/applications/android-studio.desktop"
FLATPAK_SDK_LIST="$STATE_DIR/flatpak-sdk.txt"
#@parte comun: android_tools_installed
#@parte apt: android_studio_installed
#@parte comun: enough_space check_sum

# JDK que usa Gradle: el 21 si existe en tu Ubuntu, si no el 17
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
# Creado por Ubuntu Ultimate Tools: herramientas para compilar APK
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
        log_error "$(t 'Snap no está instalado en este sistema (opción %s para reinstalarlo, o usa la versión de Google)' "$(menu_n reinstalar_snap)")"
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

BACKUP_DIR="$HOME/respaldos-ubuntu-ultimate-tools"
#@parte comun: make_backup

# ------------------------------------------------------------
# Docker: compilar con el Dockerfile de un proyecto (SDK, NDK... ya listos adentro)
# ------------------------------------------------------------

DOCKER_PKGS=(docker.io docker-buildx docker-compose-v2)
#@parte comun: docker_installed

install_docker() {
    echo -e "${BLUE}🐳 $(t 'DOCKER - compilar con el Dockerfile de un proyecto')${NC}"
    echo -e "${CYAN}  $(t 'Un Dockerfile es una receta: Docker arma un "contenedor" con todo lo que el proyecto')${NC}"
    echo -e "${CYAN}  $(t 'necesita (SDK, NDK, versiones exactas...) sin instalarlo en tu sistema.')${NC}"
    echo -e "${CYAN}  $(t 'Sirve también en un VPS sin escritorio.')${NC}\n"

    # Otras instalaciones de Docker chocan con la de Ubuntu
    if [ -n "$(installed_pkgs docker-ce)" ]; then
        log_info "$(t 'Ya tienes Docker de docker.com (docker-ce): no se instala el de Ubuntu')"
    elif snap list docker &> /dev/null; then
        log_error "$(t 'Tienes Docker en snap: chocaría con el de Ubuntu. Quítalo antes con: sudo snap remove docker')"
        return 1
    else
        # Si había configuración de un Docker anterior, se respalda antes de tocar nada
        sudo test -d /etc/docker && make_backup docker-config /etc/docker
        apt_update
        local pkgs=()
        mapfile -t pkgs < <(available_pkgs "${DOCKER_PKGS[@]}")
        if ! printf '%s\n' "${pkgs[@]}" | grep -qx docker.io; then
            log_error "$(t 'Tu Ubuntu no tiene el paquete docker.io')"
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
#@parte apt: docker_remove_programs docker_nuclear dev_nuclear

# ------------------------------------------------------------
# Instalar un escritorio (como tasksel), a prueba de errores:
# - solo en Ubuntu (no en derivadas como Mint, Pop!_OS o Zorin, cuyo escritorio es parte de la distro)
# - se simula antes con apt: si fuera a QUITAR un solo paquete, no se instala nada
# - si ya hay un escritorio, se conserva su gestor de inicio de sesión
# - queda anotado lo que se instaló para poder quitarlo ("Deshacer optimizaciones / quitar programas")
# ------------------------------------------------------------
DESKTOP_STATE="$STATE_DIR/escritorio-instalado.txt"
DESKTOP_PKGS_LIST="$STATE_DIR/escritorio-paquetes.txt"
NETPLAN_NM_FILE="/etc/netplan/90-ultimate-tools-networkmanager.yaml"

# clave|nombre|paquetes (alternativas con /)|sin recomendados|gestor de sesión|sesión que instala|RAM mínima (MB)
#@textos 2
DESKTOP_CHOICES=(
    "kde|KDE Plasma completo (como Kubuntu)|kubuntu-desktop||sddm|plasma|2048"
    "kde-min|KDE Plasma mínimo (liviano: Plasma, Dolphin, Konsole y red)|plasma-desktop sddm sddm-theme-breeze konsole dolphin plasma-nm plasma-pa kscreen network-manager|norec|sddm|plasma|1536"
    "gnome|GNOME (como Ubuntu)|ubuntu-desktop-minimal||gdm3|ubuntu|2048"
    "xfce|Xfce (como Xubuntu, liviano)|xubuntu-desktop-minimal/xubuntu-core||lightdm|xfce|1024"
    "lxqt|LXQt (como Lubuntu, el más liviano)|lubuntu-desktop||sddm|lxqt|1024"
    "mate|MATE (clásico)|ubuntu-mate-core/ubuntu-mate-desktop||lightdm|mate|1024"
    "budgie|Budgie|ubuntu-budgie-desktop-minimal/ubuntu-budgie-desktop||lightdm|budgie-desktop|1536"
    "cinnamon|Cinnamon (estilo Windows)|ubuntucinnamon-desktop-minimal/ubuntucinnamon-desktop||lightdm|cinnamon|1536"
)

# Sesiones gráficas ya instaladas (nombres de archivo sin .desktop)
installed_sessions() {
    local f
    for f in /usr/share/xsessions/*.desktop /usr/share/wayland-sessions/*.desktop; do
        [ -e "$f" ] && basename "$f" .desktop
    done | sort -u
}

# Gestor de inicio de sesión configurado (gdm3, sddm, lightdm...), vacío si no hay
current_display_manager() {
    local dm
    [ -s /etc/X11/default-display-manager ] && dm=$(basename "$(cat /etc/X11/default-display-manager)")
    if [ -z "$dm" ] && [ -e /etc/systemd/system/display-manager.service ]; then
        dm=$(basename "$(readlink -f /etc/systemd/system/display-manager.service)" .service)
    fi
    echo "$dm"
}

# Convierte "1.234 kB", "567 MB" o "2,5 GB" (salida de apt) a MB
apt_size_to_mb() {
    awk '{n = $1; gsub(/,/, "", n); u = $2
          if (u == "kB") n /= 1024; else if (u == "GB") n *= 1024; else if (u == "B") n /= 1048576
          printf "%d\n", n + 0.5}' <<< "$1"
}

# Red: en Server la maneja systemd-networkd y el escritorio la ve "no administrada"
netplan_uses_networkd() {
    command -v netplan &> /dev/null || return 1
    [ -e "$NETPLAN_NM_FILE" ] && return 1
    ! sudo grep -rqs 'renderer: *NetworkManager' /etc/netplan/
}

switch_netplan_to_nm() {
    echo -e "\n${BLUE}🌐 $(t 'Red: Ubuntu Server usa systemd-networkd; el escritorio necesita NetworkManager')${NC}"
    echo -e "${CYAN}   $(t 'Sin el cambio internet sigue andando, pero el ícono de red y el Wi-Fi no se pueden manejar.')${NC}"
    if [ -n "$SSH_CONNECTION" ]; then
        echo -e "${YELLOW}⚠ $(t 'Estás conectado por SSH: no se cambia la red desde aquí (podrías perder la conexión).')${NC}"
        echo -e "${YELLOW}  $(t 'Hazlo desde el equipo mismo: opción %s → Instalar un ESCRITORIO de nuevo, o en la terminal:' "$(menu_n software)")${NC}"
        echo -e "${YELLOW}  sudo netplan try   ($(t 'tras crear %s con %s' "$NETPLAN_NM_FILE" "'renderer: NetworkManager'"))${NC}"
        return 0
    fi
    confirm "${BLUE}$(t '¿Pasar la red a NetworkManager? (se prueba 60 s y vuelve atrás sola si algo falla)')${NC}" || return 0
    local backup
    backup="/etc/netplan.antes-escritorio-$(date +%Y%m%d-%H%M%S)"
    sudo cp -a /etc/netplan "$backup" && log_info "$(t 'Copia de la red en %s' "$backup")"
    printf 'network:\n  version: 2\n  renderer: NetworkManager\n' | sudo tee "$NETPLAN_NM_FILE" > /dev/null
    sudo chmod 600 "$NETPLAN_NM_FILE"
    if ! sudo netplan generate >> "$LOG_FILE" 2>&1; then
        sudo rm -f "$NETPLAN_NM_FILE"
        log_error "$(t 'La configuración de red no es válida: no se cambió nada')"
        return 1
    fi
    echo -e "${YELLOW}👉 $(t 'Si sigues teniendo internet, pulsa ENTER antes de 60 s para confirmar.')${NC}"
    echo -e "${YELLOW}   $(t 'Si no pulsas nada, la red vuelve sola a como estaba.')${NC}"
    if sudo netplan try --timeout 60; then
        echo "netplan=$NETPLAN_NM_FILE" >> "$DESKTOP_STATE"
        log_success "$(t 'La red ahora la maneja NetworkManager')"
    else
        sudo rm -f "$NETPLAN_NM_FILE"
        sudo netplan apply >> "$LOG_FILE" 2>&1
        log_warning "$(t 'No se confirmó el cambio: la red sigue como estaba')"
    fi
}

install_escritorio() { install_desktop; }

install_desktop() {
    clear
    echo -e "${BLUE}${BOLD}🖥️ $(t 'INSTALAR UN ESCRITORIO')${NC}\n"

    # 1. Solo Ubuntu de verdad: en las derivadas el escritorio es parte de la distro
    if [ "$(os_release_value ID)" != ubuntu ]; then
        log_warning "$(t '%s es una distro derivada: su escritorio es parte de ella.' "$(os_release_value NAME)")"
        echo -e "${YELLOW}  $(t 'Instalar otro podría romperla, así que el script no lo hace.')${NC}"
        return 1
    fi
    if is_live_session; then
        log_warning "$(t 'Esto es un Live USB: el escritorio se instala en el sistema ya instalado')"
        return 1
    fi
    if [ -s "$DESKTOP_STATE" ]; then
        echo -e "${YELLOW}ℹ $(t 'Ya instalaste un escritorio con el script: %s' "$(grep '^nombre=' "$DESKTOP_STATE" | cut -d= -f2-)")${NC}"
        echo -e "${YELLOW}  $(t 'Para cambiarlo, primero quítalo en la opción %s → Quitar el escritorio.' "$(menu_n deshacer)")${NC}"
        netplan_uses_networkd && switch_netplan_to_nm
        return 0
    fi

    # 2. El sistema de paquetes tiene que estar sano antes de tocar nada
    if [ -n "$(sudo dpkg --audit 2>/dev/null)" ] || ! sudo apt-get check >> "$LOG_FILE" 2>&1; then
        log_error "$(t 'Hay paquetes a medio instalar o rotos: arréglalo antes con la opción %s (Actualizar)' "$(menu_n actualizar)")"
        return 1
    fi

    # 3. ¿Ya hay escritorio?
    local sessions old_dm
    sessions=$(installed_sessions | tr '\n' ' ')
    old_dm=$(current_display_manager)
    if [ -n "$sessions" ]; then
        echo -e "${YELLOW}⚠ $(t 'Este sistema YA tiene escritorio (sesiones: %s).' "${sessions% }")${NC}"
        echo -e "${YELLOW}  $(t 'Se puede agregar otro al lado, pero no se quita ni se cambia nada del actual:')${NC}"
        echo -e "${YELLOW}  $(t 'si apt quisiera quitar algo, se cancela.')${NC}"
        [ -n "$old_dm" ] && echo -e "${YELLOW}  $(t 'Se mantiene tu pantalla de inicio de sesión (%s).' "$old_dm")${NC}"
        confirm "${YELLOW}$(t '¿Agregar otro escritorio igualmente?')${NC}" || return 0
    fi

    # 4. Elegir
    local entry key name pkgs norec dm session minram entries=() ram
    ram=$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)
    for entry in "${DESKTOP_CHOICES[@]}"; do
        IFS='|' read -r key name _ _ _ session _ <<< "$entry"
        if [[ " $sessions " == *" $session "* ]]; then
            entries+=("$key|$name (ya instalado)")
        else
            entries+=("$key|$name")
        fi
    done
    echo -e "${CYAN}$(t 'Tu equipo tiene %s MB de RAM.' "${ram}")${NC}"
    echo -e "${GREEN}🛡 $(t 'Antes de instalar se simula: si apt quisiera quitar algo, no se instala nada.')${NC}"
    echo -e "${GREEN}   $(t 'Se quita en la opción %s → 11 (solo lo que trajo).' "$(menu_n deshacer)")${NC}\n"
    local i=1 choice
    for entry in "${entries[@]}"; do
        printf "  ${CYAN}%d)${NC} %s\n" "$i" "$(t_item "${entry#*|}")"
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Escritorio (0-%s):' "${#entries[@]}") " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#entries[@]} ] || return 0
    entry=${DESKTOP_CHOICES[$((choice - 1))]}
    IFS='|' read -r key name pkgs norec dm session minram <<< "$entry"
    if [[ " $sessions " == *" $session "* ]]; then
        echo -e "${GREEN}✓ $(t '%s ya está instalado' "$name")${NC}"
        return 0
    fi
    if [ "$ram" -lt "$minram" ]; then
        log_warning "$(t '%s pide al menos %s MB de RAM y tienes %s MB: irá lento (mejor Xfce o LXQt)' "$name" "$minram" "$ram")"
        confirm "${YELLOW}$(t '¿Seguir igualmente?')${NC}" || return 0
    fi

    # 5. Paquetes: se usa la primera alternativa que existe en esta versión de Ubuntu
    apt_update
    local list=() p alt
    for p in $pkgs; do
        if [[ "$p" == */* ]]; then
            alt=""
            for alt in ${p//\// }; do [ -n "$(available_pkgs "$alt")" ] && break; alt=""; done
            [ -n "$alt" ] || { log_error "$(t 'Esta versión de Ubuntu no tiene %s' "${p//\// ni }")"; return 1; }
            list+=("$alt")
        else
            [ -n "$(available_pkgs "$p")" ] || { log_error "$(t 'Esta versión de Ubuntu no tiene %s' "$p")"; return 1; }
            list+=("$p")
        fi
    done
    local opts=()
    [ "$norec" = norec ] && opts+=(--no-install-recommends)

    # 6. Simulación: nada de quitar paquetes, y tiene que entrar en el disco
    local sim removed new size_mb free_mb
    if ! sim=$(LC_ALL=C apt-get -s install "${opts[@]}" "${list[@]}" 2>&1); then
        log_error "$(t 'apt no puede instalar %s sin conflictos (detalles en %s)' "$name" "$LOG_FILE")"
        echo "$sim" >> "$LOG_FILE"
        return 1
    fi
    removed=$(awk '/^Remv / {print $2}' <<< "$sim")
    if [ -n "$removed" ]; then
        log_error "$(t 'Instalar %s quitaría estos paquetes, así que NO se instala nada:' "$name")"
        printf "  ${RED}•${NC} %s\n" $removed
        return 1
    fi
    new=$(awk '/^Inst / {print $2}' <<< "$sim")
    size_mb=$(LC_ALL=C sudo apt-get install --assume-no "${opts[@]}" "${list[@]}" 2>/dev/null \
        | sed -n 's/^After this operation, \(.*\) of additional disk space.*/\1/p')
    size_mb=$(apt_size_to_mb "${size_mb:-0 MB}")
    free_mb=$(df -Pm / | awk 'NR == 2 {print $4}')
    echo -e "\n${BLUE}📋 $name${NC}"
    echo -e "   $(t 'Paquetes nuevos: %s   Espacio: ~%s MB   Libre en /: %s MB' "$(wc -w <<< "$new")" "$size_mb" "$free_mb")"
    echo -e "   ${GREEN}✓ $(t 'No se quita ningún paquete del sistema')${NC}"
    if [ "$free_mb" -lt $((size_mb + 1024)) ]; then
        log_error "$(t 'No hay espacio suficiente (hace falta ~%s MB contando un margen de 1 GB)' "$((size_mb + 1024))")"
        return 1
    fi
    [ -n "$SSH_CONNECTION" ] && echo -e "${YELLOW}ℹ $(t 'Estás por SSH: si se corta, la instalación se interrumpe. Mejor usar tmux o screen.')${NC}"
    confirm "${BLUE}$(t '¿Instalar %s?' "$name")${NC}" || return 0

    # 7. Si ya había pantalla de inicio de sesión, se queda la misma
    [ -n "$old_dm" ] && echo "$old_dm shared/default-x-display-manager select $old_dm" | sudo debconf-set-selections

    mkdir -p "$STATE_DIR"
    run_visible "$(t 'No se pudo instalar %s' "$name")" sudo env DEBIAN_FRONTEND=noninteractive \
        apt-get install "${APT_OPTS[@]}" "${opts[@]}" "${list[@]}" || {
        echo "$new" > "$DESKTOP_PKGS_LIST.parcial"
        log_error "$(t 'Quedó a medias: vuelve a intentarlo o usa la opción %s para reparar' "$(menu_n actualizar)")"
        return 1
    }
    echo "$new" > "$DESKTOP_PKGS_LIST"
    {
        echo "clave=$key"
        echo "nombre=$name"
        echo "fecha=$(date '+%Y-%m-%d %H:%M')"
        echo "arranque_anterior=$(systemctl get-default 2>/dev/null)"
        echo "gestor_anterior=$old_dm"
    } > "$DESKTOP_STATE"

    # 8. Inicio gráfico (solo si antes no había escritorio)
    if [ -z "$old_dm" ]; then
        run "$(t 'No se pudo activar el inicio gráfico')" sudo systemctl set-default graphical.target
        [ -n "$dm" ] && sudo systemctl enable "$dm" >> "$LOG_FILE" 2>&1
    fi
    netplan_uses_networkd && switch_netplan_to_nm
    log_success "$(t '%s instalado. Reinicia para entrar al escritorio (opción %s).' "$name" "$(menu_n apagar)")"
    echo -e "${CYAN}ℹ $(t 'Al reiniciar, el script lo detecta y muestra las opciones de escritorio.')${NC}"
    echo -e "${CYAN}  $(t 'Se quita en la opción %s → Quitar el escritorio instalado por el script.' "$(menu_n deshacer)")${NC}"
}

# Quita solo los paquetes que trajo el escritorio, y vuelve el arranque y la red a como estaban
remove_installed_desktop() {
    if [ ! -s "$DESKTOP_STATE" ] || [ ! -s "$DESKTOP_PKGS_LIST" ]; then
        echo -e "${YELLOW}ℹ $(t 'El script no instaló ningún escritorio')${NC}"
        return 0
    fi
    local name prev_target netplan_file pkgs=() sim removed extra
    name=$(grep '^nombre=' "$DESKTOP_STATE" | cut -d= -f2-)
    prev_target=$(grep '^arranque_anterior=' "$DESKTOP_STATE" | cut -d= -f2-)
    netplan_file=$(grep '^netplan=' "$DESKTOP_STATE" | cut -d= -f2-)
    # shellcheck disable=SC2046  # lista de paquetes: se separa a propósito
    mapfile -t pkgs < <(installed_pkgs $(cat "$DESKTOP_PKGS_LIST"))
    echo -e "${RED}🖥️ $(t 'Quitar %s (%s): %s paquetes que trajo el script' "$name" "$(grep '^fecha=' "$DESKTOP_STATE" | cut -d= -f2-)" "${#pkgs[@]}")${NC}"
    if [ -n "$XDG_CURRENT_DESKTOP" ]; then
        echo -e "${YELLOW}⚠ $(t 'Estás dentro de un escritorio: lo más seguro es hacerlo desde una terminal de texto (Ctrl+Alt+F3)')${NC}"
    fi
    if [ ${#pkgs[@]} -gt 0 ]; then
        sim=$(LC_ALL=C apt-get -s purge "${pkgs[@]}" 2>/dev/null)
        removed=$(awk '/^(Purg|Remv) / {print $2}' <<< "$sim")
        extra=$(grep -vxF -f <(printf '%s\n' "${pkgs[@]}") <<< "$removed")
        if [ -n "$extra" ]; then
            log_error "$(t 'Quitarlo arrastraría paquetes que ya tenías antes, así que no se quita:')"
            printf "  ${RED}•${NC} %s\n" $extra
            return 1
        fi
    fi
    confirm "${RED}$(t '¿Quitar %s? (tus archivos y configuraciones personales no se tocan)' "$name")${NC}" || return 0
    if [ ${#pkgs[@]} -gt 0 ]; then
        apt_purge "${pkgs[@]}" || return 1
    fi
    [ -n "$prev_target" ] && run "$(t 'No se pudo restaurar el modo de arranque')" sudo systemctl set-default "$prev_target"
    if [ -n "$netplan_file" ] && [ -e "$netplan_file" ]; then
        sudo rm -f "$netplan_file"
        if [ -n "$SSH_CONNECTION" ]; then
            log_warning "$(t 'La red vuelve a systemd-networkd al reiniciar (no se aplica ahora por estar en SSH)')"
        else
            run "$(t 'No se pudo aplicar la red')" sudo netplan apply && log_success "$(t 'La red vuelve a systemd-networkd')"
        fi
    fi
    rm -f "$DESKTOP_STATE" "$DESKTOP_PKGS_LIST"
    log_success "$(t '%s quitado. Reinicia para terminar (opción %s).' "$name" "$(menu_n apagar)")"
}

# ------------------------------------------------------------
# Quitar escritorios EXTRA (los que no instaló el script), a prueba de errores:
# - nunca el escritorio original del sabor ni el que está abierto
# - solo se quita lo que ese escritorio dejó de usar (no lo que ya sobraba antes)
# - si se llevara algo que usa otro escritorio, la red, el sonido o la pantalla de inicio, no se quita nada
# ------------------------------------------------------------
REMOVED_DESKTOPS_LIST="$STATE_DIR/escritorios-quitados.txt"

# clave|nombre|proceso cuando está abierto|paquetes principales (el primero instalado lo identifica)
EXTRA_DESKTOPS=(
    "kde|KDE Plasma|plasmashell|plasma-workspace kubuntu-desktop plasma-desktop kwin-x11 kwin-wayland"
    "gnome|GNOME|gnome-shell|gnome-shell ubuntu-desktop ubuntu-desktop-minimal gnome-session mutter"
    "xfce|Xfce|xfce4-session|xfce4-session xubuntu-desktop xubuntu-desktop-minimal xubuntu-core xfce4-panel xfwm4 xfdesktop4"
    "lxqt|LXQt|lxqt-session|lxqt-session lubuntu-desktop lxqt-panel"
    "mate|MATE|mate-session|mate-session-manager ubuntu-mate-desktop ubuntu-mate-core mate-panel marco"
    "budgie|Budgie|budgie-panel|budgie-desktop ubuntu-budgie-desktop ubuntu-budgie-desktop-minimal budgie-core"
    "cinnamon|Cinnamon|cinnamon|cinnamon ubuntucinnamon-desktop ubuntucinnamon-desktop-minimal cinnamon-session cinnamon-core"
)

# Lo que nunca se quita al sacar un escritorio
DESKTOP_KEEP_PKGS=(network-manager pipewire wireplumber pulseaudio xorg xserver-xorg-core xwayland
    sudo systemd dbus policykit-1 polkitd ubuntu-minimal ubuntu-standard grub-common linux-generic)

remove_extra_desktop() {
    clear
    echo -e "${RED}${BOLD}🖥️ $(t 'QUITAR OTROS ESCRITORIOS')${NC}\n"
    echo -e "${CYAN}$(t 'Solo se ofrecen escritorios extra: nunca el original de %s ni el que está abierto.' "${FLAVOR_NAME}")${NC}"
    echo -e "${CYAN}$(t 'Se simula antes: si se llevara algo que usa otro escritorio, no se quita nada.')${NC}\n"

    local entry key name proc pkgs main script_key offer=() kept=() p
    script_key=$(grep '^clave=' "$DESKTOP_STATE" 2>/dev/null | cut -d= -f2-)
    script_key=${script_key%-min}
    for entry in "${EXTRA_DESKTOPS[@]}"; do
        IFS='|' read -r key name proc pkgs <<< "$entry"
        main=${pkgs%% *}
        installed_pkgs "$main" | grep -qx -- "$main" || continue
        if [ "$key" = "$DESKTOP" ]; then
            echo -e "  ${GREEN}🔒 $(t '%s: es el escritorio original de %s' "$name" "${FLAVOR_NAME}")${NC}"
            kept+=("$entry")
        elif pgrep -x "$proc" &> /dev/null; then
            echo -e "  ${GREEN}🔒 $(t '%s: está abierto ahora (ciérralo o entra en otro escritorio)' "$name")${NC}"
            kept+=("$entry")
        elif [ "$key" = "$script_key" ]; then
            echo -e "  ${YELLOW}ℹ $(t '%s: lo instaló el script, se quita en %s → 11' "$name" "$(menu_n deshacer)")${NC}"
            kept+=("$entry")
        else
            offer+=("$entry")
        fi
    done
    if [ ${#offer[@]} -eq 0 ]; then
        echo -e "\n${YELLOW}ℹ $(t 'No hay escritorios extra para quitar')${NC}"
        return 0
    fi

    echo ""
    local i=1 choice
    for entry in "${offer[@]}"; do
        IFS='|' read -r _ name _ _ <<< "$entry"
        printf "  ${RED}%d)${NC} %s\n" "$i" "$name"
        i=$((i + 1))
    done
    echo -e "  ${RED}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Escritorio a quitar (0-%s):' "${#offer[@]}") " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#offer[@]} ] || return 0
    IFS='|' read -r key name proc pkgs <<< "${offer[$((choice - 1))]}"

    # Paquetes principales que están instalados
    local targets=() before=() after=() rm_set=() dm protect=() hit=() extra=()
    # shellcheck disable=SC2086  # lista de paquetes: se separa a propósito
    mapfile -t targets < <(installed_pkgs $pkgs)
    # Lo que ya sobraba antes no es de este escritorio: no se toca
    mapfile -t before < <(LC_ALL=C apt-get -s autoremove 2>/dev/null | awk '/^(Purg|Remv) / {print $2}')
    if ! mapfile -t after < <(LC_ALL=C apt-get -s purge --autoremove "${targets[@]}" 2>/dev/null \
        | awk '/^(Purg|Remv) / {print $2}') || [ ${#after[@]} -eq 0 ]; then
        log_error "$(t 'apt no puede calcular cómo quitar %s: no se cambió nada' "$name")"
        return 1
    fi
    dm=$(current_display_manager)
    for p in "${after[@]}"; do
        printf '%s\n' "${before[@]}" | grep -qx -- "$p" && continue
        [ -n "$dm" ] && [ "$p" = "$dm" ] && continue    # la pantalla de inicio en uso se queda
        rm_set+=("$p")
    done

    # Lo que no se puede llevar: red, sonido, gráficos, sistema y los demás escritorios
    protect=("${DESKTOP_KEEP_PKGS[@]}")
    for entry in "${kept[@]}"; do
        IFS='|' read -r _ _ _ p <<< "$entry"
        # shellcheck disable=SC2206  # lista de paquetes: se separa a propósito
        protect+=($p)
    done
    mapfile -t hit < <(printf '%s\n' "${rm_set[@]}" | grep -xF -f <(printf '%s\n' "${protect[@]}"))
    if [ ${#hit[@]} -gt 0 ]; then
        log_error "$(t 'Quitar %s se llevaría piezas que usa el sistema u otro escritorio, así que no se quita nada:' "$name")"
        printf "  ${RED}•${NC} %s\n" "${hit[@]}"
        return 1
    fi
    # Comprobación final: apt no puede quitar nada fuera de la lista
    mapfile -t extra < <(LC_ALL=C apt-get -s purge "${rm_set[@]}" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' \
        | grep -vxF -f <(printf '%s\n' "${rm_set[@]}"))
    if [ ${#extra[@]} -gt 0 ]; then
        log_error "$(t 'Quitar %s arrastraría programas que ya tenías, así que no se quita nada:' "$name")"
        printf "  ${RED}•${NC} %s\n" "${extra[@]}"
        return 1
    fi

    echo -e "\n${RED}📋 $(t 'Se quitarán %s paquetes de %s:' "${#rm_set[@]}" "$name")${NC}"
    printf '%s\n' "${rm_set[@]}" | head -40 | tr '\n' ' ' | fold -s -w 94 | sed 's/^/   /'; echo
    [ ${#rm_set[@]} -gt 40 ] && echo -e "   ${YELLOW}... $(t 'y %s más (lista completa en %s)' "$(( ${#rm_set[@]} - 40 ))" "$LOG_FILE")${NC}"
    printf '%s\n' "${rm_set[@]}" >> "$LOG_FILE"
    [ -n "$dm" ] && echo -e "   ${GREEN}✓ $(t 'Se mantiene tu pantalla de inicio de sesión (%s)' "$dm")${NC}"
    echo -e "   ${GREEN}✓ $(t 'Tus archivos y configuraciones personales no se tocan')${NC}"
    confirm "${RED}$(t '¿Quitar %s?' "$name")${NC}" || { echo -e "${YELLOW}ℹ $(t 'Cancelado: no se quitó nada')${NC}"; return 0; }

    apt_purge "${rm_set[@]}" || return 1
    mkdir -p "$STATE_DIR"
    echo "$(date '+%Y-%m-%d %H:%M')|$name|${rm_set[*]}" >> "$REMOVED_DESKTOPS_LIST"
    log_success "$(t '%s quitado (%s paquetes). Para volver a tenerlo: opción %s → Instalar un ESCRITORIO.' "$name" "${#rm_set[@]}" "$(menu_n software)")"
}
#@parte apt: migrate_snap_profiles install_firefox_deb firefox_mozilla_installed remove_mozilla_repo firefox_nosnap_installed install_firefox

BRAVE_KEYRING="/usr/share/keyrings/brave-browser-archive-keyring.gpg"
BRAVE_LIST="/etc/apt/sources.list.d/brave-browser-release.list"
#@parte apt: brave_installed install_brave

# Chromium sin Snap
CHROMIUM_FLATPAK=org.chromium.Chromium
#@parte apt: chromium_flatpak_installed chromium_deb_installed chromium_installed install_chromium_flatpak

install_chromium() {
    echo -e "${BLUE}🌐 $(t 'Chromium (la base libre de Chrome, sin cuenta de Google ni Snap)')${NC}"
    if chromium_installed; then
        echo -e "  ${GREEN}✓ $(t 'Chromium ya está instalado')${NC}"
        return 0
    fi
    # En Ubuntu el paquete chromium de apt solo instala el snap: se usa Flathub
    echo -e "${CYAN}ℹ $(t 'En Ubuntu, apt solo trae Chromium como Snap: se instala desde Flathub')${NC}"
    install_chromium_flatpak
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
        "escritorio|🖥️ Instalar un ESCRITORIO (KDE Plasma, GNOME, Xfce, LXQt...)"
        "firefox|🦊 Firefox (el de Mozilla, sin Snap)"
        "google-chrome-stable|🌐 Google Chrome"
        "chromium|🌐 Chromium (Chrome libre, desde Flathub, sin Snap)"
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
        "virtualbox|🖥️ VirtualBox"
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
    [ -s "$DESKTOP_STATE" ] && installed+=(escritorio)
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
                # No está en los repositorios de Ubuntu 24.04 y anteriores: .deb oficial del proyecto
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
            "android-tools"|"android-studio"|"flatpak"|"flatpak-builder"|"docker"|"firefox"|"brave"|"chromium"|"torbrowser-launcher"|"tor-servicio"|"seamonkey"|"escritorio") want_extra+=("$app") ;;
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
    for app in escritorio firefox brave chromium torbrowser-launcher tor-servicio seamonkey android-tools android-studio flatpak flatpak-builder docker; do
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

# Vuelve a las versiones de los repositorios oficiales los paquetes que vinieron
# de un PPA ya eliminado (quitar el PPA no baja las versiones por sí solo)
downgrade_orphaned_ppa_pkgs() {
    local targets=() line pkg inst cand
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    while read -r line; do
        read -r pkg inst cand <<< "$line"
        dpkg --compare-versions "$inst" gt "$cand" && targets+=("$pkg=$cand")
    done < <(apt-cache policy $(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 ~ /^.i/ {print $2}') 2>/dev/null \
        | awk '/^[^ ]/ {p = $1; sub(/:$/, "", p)}
               /^  Installed:/ {i = $2}
               /^  Candidate:/ && $2 != "(none)" && $2 != i {print p, i, $2}')

    if [ ${#targets[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ $(t 'No hay paquetes que bajar de versión')${NC}"
        return 0
    fi
    echo -e "  ${RED}↓ $(t 'Bajando %s paquetes a la versión oficial (puede tardar)...' "${#targets[@]}")${NC}"
    apt_install --allow-downgrades "${targets[@]}" && log_success "$(t 'Paquetes de backports revertidos')"
}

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

# Quita el repositorio de Mozilla (Firefox .deb) y vuelve al Firefox de Ubuntu
restore_ubuntu_firefox() {
    sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla \
        /etc/apt/keyrings/packages.mozilla.org.asc
    forget_installed firefox
    apt_update force
    # El paquete de Ubuntu instala el snap; los marcadores de ~/.mozilla se importan al abrirlo
    if installed_pkgs firefox | grep -qx firefox; then
        apt_install --allow-downgrades firefox && log_success "$(t 'Firefox de Ubuntu reinstalado')"
    fi
}

revert_changes() {
    clear
    echo -e "${RED}${BOLD}"
    box_title "$(box_line "⏪ $(t 'REVERTIR A DISTRIBUCIÓN ORIGINAL')")"
    echo -e "${NC}"
    echo -e "${CYAN}🐧 $(t 'Distribución detectada: %s (%s)' "${FLAVOR_NAME}" "${DESKTOP_NAME}")${NC}"

    local removed_count=0 backports=false mozilla=false keep_firefox=false
    [ -f "$REMOVED_LIST" ] && removed_count=$(wc -l < "$REMOVED_LIST")
    grep -rqs 'kubuntu-ppa/backports' /etc/apt/sources.list /etc/apt/sources.list.d/ && backports=true
    [ -f /etc/apt/sources.list.d/mozilla.list ] && mozilla=true

    echo -e "\n${RED}📋 $(t 'Esto hará:')${NC}"
    $backports && echo -e "  • $(t 'Quitar KDE Rolling Release (PPA backports) y volver Plasma a la versión oficial')"
    echo -e "  • $(t 'Desbloquear y reinstalar Snap y las apps snap que se quitaron')"
    $mozilla && echo -e "  • $(t 'Volver al Firefox de Ubuntu (se pregunta antes)')"
    if [ -n "$FLAVOR_META" ]; then
        echo -e "  • $(t 'Reinstalar %s y todas las apps de %s' "${FLAVOR_META}" "${FLAVOR_NAME}")"
    fi
    [ "$removed_count" -gt 0 ] && echo -e "  • $(t 'Reinstalar los %s paquetes eliminados con este script' "$removed_count")"
    if has_desktop; then
        echo -e "  • $(t 'Restaurar los accesos directos del escritorio y del panel')"
        echo -e "  • $(t 'Restaurar el tema del escritorio (si el script lo cambió)')"
    fi
    echo -e "  • $(t 'Volver a los valores de fábrica los ajustes del script (RAM, DNS, ZRAM, energía...)')"
    echo -e "\n${YELLOW}ℹ $(t 'No cambia el kernel (opción %s) ni el arranque (opción %s). Los programas que instaló' "$(menu_n kernel)" "$(menu_n arranque)")${NC}"
    echo -e "${YELLOW}  $(t 'el script se quitan desde la opción %s.' "$(menu_n deshacer)")${NC}"
    echo ""

    if ! confirm "${RED}⚠ $(t '¿Revertir a la distribución original (%s)?' "${FLAVOR_NAME}")${NC}"; then
        return 0
    fi
    if $mozilla && ! confirm "${YELLOW}$(t '¿Volver al Firefox de Ubuntu (snap)? Si dices que no, sigues con el de Mozilla (.deb)')${NC}"; then
        keep_firefox=true
    fi

    echo -e "${RED}[1/6] $(t 'Repositorios...')${NC}"
    if $backports; then
        run "$(t 'No se pudo quitar el PPA backports')" sudo add-apt-repository --remove -y ppa:kubuntu-ppa/backports
        apt_update force
        downgrade_orphaned_ppa_pkgs
    else
        echo -e "  ${GREEN}✓ $(t 'KDE Rolling Release no está activo')${NC}"
        apt_update
    fi

    echo -e "${RED}[2/6] $(t 'Desbloqueando Snap...')${NC}"
    # La ELIMINACIÓN NUCLEAR DE SNAP bloquea snapd; hay que desbloquearlo antes
    sudo apt-mark unhold snapd >> "$LOG_FILE" 2>&1
    sudo rm -f /etc/apt/preferences.d/nosnap.pref
    if $mozilla && ! $keep_firefox; then
        restore_ubuntu_firefox
    fi

    echo -e "${RED}[3/6] $(t 'Reinstalando paquetes de %s...' "${FLAVOR_NAME}")${NC}"
    local pkgs=()
    if [ -n "$FLAVOR_META" ]; then
        mapfile -t pkgs < <(flavor_meta_pkgs)
        pkgs+=("$FLAVOR_META")
    fi
    pkgs+=(snapd)
    [ -f "$REMOVED_LIST" ] && mapfile -t -O "${#pkgs[@]}" pkgs < "$REMOVED_LIST"
    # Con el Firefox de Mozilla, no se reinstala el de Ubuntu (que lo cambiaría por el snap)
    if $keep_firefox; then
        mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | grep -vx firefox)
    fi
    if install_missing_pkgs "${pkgs[@]}"; then
        rm -f "$REMOVED_LIST"
    fi
    run "$(t 'No se pudo iniciar snapd')" sudo systemctl enable --now snapd.socket

    echo -e "${RED}[4/6] $(t 'Reinstalando apps snap...')${NC}"
    if $keep_firefox; then restore_removed_snaps firefox; else restore_removed_snaps; fi

    echo -e "${RED}[5/6] $(t 'Restaurando escritorio...')${NC}"
    if has_desktop; then
        restore_desktop_shortcuts
        restore_panel_launchers
        restore_theme
    else
        echo -e "  ${GREEN}✓ $(t 'Sin escritorio: no hay accesos ni tema que restaurar')${NC}"
    fi

    echo -e "${RED}[6/6] $(t 'Restaurando ajustes y limpiando configuraciones...')${NC}"
    restore_all_tweaks
    rm -rf ~/.config/alacritty
    rm -f "$HOME/.config/environment.d/90-mangohud.conf"

    echo ""
    echo -e "${GREEN}✓ $(t '%s revertido a su estado original' "${FLAVOR_NAME}")${NC}"
    echo -e "${YELLOW}⚠ $(t 'Reinicia para completar')${NC}"
    pause
}

# ============================================================
# OPCIÓN 5: ELIMINACIÓN NUCLEAR DE SNAP (COLOR: ROJO)
# ============================================================

REMOVED_SNAPS="$STATE_DIR/snaps-eliminados.txt"

# Anota las apps snap instaladas ("nombre" o "nombre classic") para poder reinstalarlas
record_removed_snaps() {
    local list
    # Solo apps: los runtimes (temas, bibliotecas de GNOME/KDE, mesa...) llegan solos con ellas
    list=$(snap list 2>/dev/null | awk 'NR>1 && $NF !~ /base|core|snapd/ && $1 !~ /^(gtk-common-themes|gtk2-common-themes|gnome-[0-9]|kf[56]-|mesa-|bare$)/ {
        print $1 ($NF ~ /classic/ ? " classic" : "")}')
    [ -n "$list" ] || return 0
    mkdir -p "$STATE_DIR"
    echo "$list" >> "$REMOVED_SNAPS"
    sort -u -o "$REMOVED_SNAPS" "$REMOVED_SNAPS"
}

# Reinstala las apps snap que quitó la eliminación nuclear (opción 5 o perfil minimalista).
# Los argumentos son snaps que no se reinstalan (p. ej. firefox si se queda el de Mozilla).
restore_removed_snaps() {
    local name mode failed=() wanted=() skip=" $* "
    if [ -s "$REMOVED_SNAPS" ]; then
        mapfile -t wanted < "$REMOVED_SNAPS"
    elif [[ "$FLAVOR" == ubuntu || "$FLAVOR" == edubuntu ]]; then
        # Versiones anteriores del script no las anotaban: las que trae Ubuntu de fábrica
        wanted=(snap-store firmware-updater snapd-desktop-integration)
    fi
    if [ ${#wanted[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ $(t 'No hay apps snap que reinstalar')${NC}"
        return 0
    fi
    command -v snap &> /dev/null || { log_warning "$(t 'Snap no está instalado: no se reinstalan sus apps')"; return 1; }
    sudo snap wait system seed.loaded >> "$LOG_FILE" 2>&1
    for name in "${wanted[@]}"; do
        read -r name mode <<< "$name"
        [[ "$skip" == *" $name "* ]] && continue
        if snap list "$name" &> /dev/null; then
            echo -e "  ${GREEN}✓ $(t '%s ya está instalado' "$name")${NC}"
        elif sudo snap install "$name" ${mode:+--classic} >> "$LOG_FILE" 2>&1; then
            echo -e "  ${GREEN}✓ $(t 'Reinstalado: %s' "$name")${NC}"
        else
            failed+=("$name")
        fi
    done
    if [ ${#failed[@]} -gt 0 ]; then
        log_error "$(t 'No se pudieron reinstalar los snaps: %s' "${failed[*]}")"
        return 1
    fi
    rm -f "$REMOVED_SNAPS"
}

# ¿Firefox ya es el .deb de verdad (no el "puente" de Ubuntu que instala el snap)?
firefox_deb_installed() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' firefox 2>/dev/null)
    [[ "$status" == ?i* ]] && [[ "$status" != *snap* ]]
}

# Espacio que ocupan los snaps descargados (en MB)
snap_space_mb() {
    sudo du -smc /var/lib/snapd/snaps /var/lib/snapd/cache 2>/dev/null | awk 'END {print $1+0}'
}

# Muestra qué hay de Snap en el sistema. Devuelve 1 si no hay nada que eliminar.
snap_detect_report() {
    local apps=() bases=() pkgs=() line name ver notes found=false
    echo -e "${CYAN}🔎 $(t 'Snap en este sistema:')${NC}"
    mapfile -t pkgs < <(installed_pkgs snapd gnome-software-plugin-snap snapd-xdg-open plasma-discover-backend-snap)
    if [ ${#pkgs[@]} -gt 0 ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} $(t 'Paquetes del sistema: %s' "${pkgs[*]}")"
        if systemctl is-active --quiet snapd.service 2>/dev/null || systemctl is-active --quiet snapd.socket 2>/dev/null; then
            echo -e "  ${YELLOW}•${NC} $(t 'Servicio snapd:') ${GREEN}$(t 'activo')${NC}"
        else
            echo -e "  ${YELLOW}•${NC} $(t 'Servicio snapd: detenido')"
        fi
    else
        echo -e "  ${GREEN}✓${NC} $(t 'El paquete snapd no está instalado')"
    fi
    if command -v snap &> /dev/null; then
        while read -r name ver _ _ _ notes; do
            [ -n "$name" ] || continue
            if [[ "$notes" =~ base|core|snapd ]] || [[ "$name" =~ ^(gtk-common-themes|gtk2-common-themes|gnome-[0-9]|kf[56]-|mesa-|bare$) ]]; then
                bases+=("$name")
            else
                apps+=("$name ($ver)")
            fi
        done < <(snap list 2>/dev/null | awk 'NR>1')
    fi
    if [ ${#apps[@]} -gt 0 ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} $(t 'Apps snap (%s): se anotan para poder reinstalarlas con la opción %s' "${#apps[@]}" "$(menu_n reinstalar_snap)")"
        printf '      %s\n' "${apps[@]}"
    elif [ ${#pkgs[@]} -gt 0 ]; then
        echo -e "  ${GREEN}✓${NC} $(t 'No hay apps snap instaladas')"
    fi
    if [ ${#bases[@]} -gt 0 ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} $(t 'Bases y bibliotecas snap (%s): %s' "${#bases[@]}" "${bases[*]}")"
    fi
    if [ -d /var/lib/snapd ] || [ -d /snap ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} $(t 'Espacio que ocupa: %s MB (/var/lib/snapd, /snap)' "$(snap_space_mb)")"
    fi
    if [ -f /etc/apt/preferences.d/nosnap.pref ]; then
        echo -e "  ${GREEN}✓${NC} $(t 'La reinstalación de snapd ya está bloqueada')"
    fi
    if firefox_deb_installed; then
        echo -e "  ${GREEN}✓${NC} $(t 'Firefox es .deb (no depende de Snap)')"
    elif snap list firefox &> /dev/null; then
        echo -e "  ${YELLOW}•${NC} $(t 'Firefox es snap: al quitar Snap se ofrece el .deb de Mozilla (se copian tus marcadores)')"
    fi
    echo ""
    $found
}

do_snap_removal() {
    echo -e "${RED}☢️ $(t 'Iniciando eliminación nuclear de Snap...')${NC}\n"

    # Al borrar el snap se pierden marcadores y contraseñas: se copian antes a la ruta normal
    migrate_snap_profiles

    # Los snaps se eliminan mientras snapd sigue activo: sin el demonio 'snap remove' no funciona
    echo -e "${RED}[1/11] $(t 'Eliminando paquetes snap de aplicaciones...')${NC}"
    record_removed_snaps
    local snap_name
    for snap_name in $(snap list 2>/dev/null | awk 'NR>1 && $NF !~ /base|core|snapd/ {print $1}'); do
        if run "$(t 'No se pudo eliminar el snap %s' "$snap_name")" sudo snap remove --purge "$snap_name"; then
            echo -e "  ${GREEN}✓ $snap_name${NC}"
        fi
    done

    echo -e "${RED}[2/11] $(t 'Eliminando snaps del sistema (bases y runtimes)...')${NC}"
    # Se repite porque unas bases dependen de otras (p. ej. gtk-common-themes → core)
    local _
    for _ in 1 2 3; do
        for snap_name in $(snap list 2>/dev/null | awk 'NR>1 && $1 != "snapd" {print $1}'); do
            sudo snap remove --purge "$snap_name" >> "$LOG_FILE" 2>&1 && echo -e "  ${GREEN}✓ $snap_name${NC}"
        done
    done
    sudo snap remove --purge snapd >> "$LOG_FILE" 2>&1

    echo -e "${RED}[3/11] $(t 'Deteniendo servicios snap...')${NC}"
    sudo systemctl stop snapd.socket snapd.service >> "$LOG_FILE" 2>&1
    sudo systemctl disable snapd.socket snapd.service >> "$LOG_FILE" 2>&1

    echo -e "${RED}[4/11] $(t 'Terminando procesos snap...')${NC}"
    sudo pkill -x snapd 2>/dev/null

    echo -e "${RED}[5/11] $(t 'Desmontando directorios loop...')${NC}"
    for mnt in $(mount | grep -E 'snap|/snap/' | awk '{print $3}'); do
        sudo umount "$mnt" 2>/dev/null
    done

    echo -e "${RED}[6/11] $(t 'Eliminando paquetes snapd...')${NC}"
    local snap_pkgs
    mapfile -t snap_pkgs < <(installed_pkgs snapd gnome-software-plugin-snap snapd-xdg-open plasma-discover-backend-snap)
    if [ ${#snap_pkgs[@]} -gt 0 ]; then
        echo -e "  ${snap_pkgs[*]}"
        purge_and_record "${snap_pkgs[@]}"
    else
        echo -e "  ${GREEN}✓ $(t 'No estaban instalados')${NC}"
    fi
    run "$(t 'Falló autoremove')" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    echo -e "${RED}[7/11] $(t 'Bloqueando reinstalación...')${NC}"
    echo 'Package: snapd
Pin: release *
Pin-Priority: -1' | sudo tee /etc/apt/preferences.d/nosnap.pref > /dev/null

    echo -e "${RED}[8/11] $(t 'Eliminando directorios de Snap...')${NC}"
    sudo rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null
    sudo rm -rf /etc/systemd/system/snapd.* 2>/dev/null

    echo -e "${RED}[9/11] $(t 'Eliminando configuraciones de usuario...')${NC}"
    for user_home in /home/*; do
        if [ -d "$user_home" ]; then
            sudo rm -rf "$user_home/snap" "$user_home/.cache/snap" "$user_home/.config/snap" 2>/dev/null
        fi
    done
    sudo rm -rf ~/snap 2>/dev/null

    echo -e "${RED}[10/11] $(t 'Eliminando binarios residuales...')${NC}"
    sudo rm -rf /usr/bin/snap /usr/bin/snapctl /usr/lib/snapd 2>/dev/null

    echo -e "${RED}[11/11] $(t 'Limpieza final...')${NC}"
    run "$(t 'Falló autoclean')" sudo apt-get autoclean -y

}

nuclear_snap_removal() {
    clear
    echo -e "${RED}${BOLD}"
    box_title "$(box_line "💥 $(t 'ELIMINACIÓN NUCLEAR DE SNAP')")"
    echo -e "${NC}"

    local before
    if ! snap_detect_report; then
        echo -e "${GREEN}✓ $(t 'Snap no está instalado: no hay nada que eliminar')${NC}"
        if [ ! -f /etc/apt/preferences.d/nosnap.pref ] && confirm "${BLUE}$(t '¿Bloquear que se instale snapd en el futuro?')${NC}"; then
            printf 'Package: snapd\nPin: release *\nPin-Priority: -1\n' | sudo tee /etc/apt/preferences.d/nosnap.pref > /dev/null
            log_success "$(t 'Reinstalación de snapd bloqueada (la opción %s lo desbloquea)' "$(menu_n reinstalar_snap)")"
        fi
        pause
        return 0
    fi
    before=$(snap_space_mb)

    echo -e "${RED}${BOLD}⚠️ ⚠️ ⚠️  $(t 'ADVERTENCIA  ⚠️ ⚠️ ⚠️')${NC}"
    echo -e "${RED}$(t 'Esta acción es IRREVERSIBLE y eliminará COMPLETAMENTE Snap')${NC}\n"
    echo -e "${RED}📋 $(t 'Lo que se eliminará:')${NC}"
    echo -e "  • $(t 'Todos los paquetes snap instalados')"
    echo -e "  • $(t 'El servicio snapd y su demonio')"
    echo -e "  • $(t 'Todos los directorios de Snap')"
    echo -e "  • $(t 'Configuraciones y cachés')"
    echo ""

    if ! confirm "${RED}$(t '¿Estás ABSOLUTAMENTE seguro de eliminar Snap para siempre?')${NC}"; then
        echo -e "${YELLOW}❌ $(t 'Eliminación nuclear cancelada')${NC}"
        pause
        return 1
    fi

    if ! confirm "${RED}$(t 'ÚLTIMA ADVERTENCIA: ¿Confirmar eliminación TOTAL de Snap?')${NC}"; then
        echo -e "${YELLOW}❌ $(t 'Eliminación nuclear cancelada')${NC}"
        pause
        return 1
    fi

    do_snap_removal

    if firefox_deb_installed; then
        echo -e "${GREEN}✓ $(t 'Firefox ya es .deb: no depende de Snap')${NC}"
    else
        echo -e "${CYAN}ℹ $(t 'Sin Snap no queda Firefox. Puedes instalarlo como .deb del repositorio de Mozilla.')${NC}"
        echo -e "${CYAN}  $(t 'Si lo instalas y después no lo quieres: opción %s → Quitar programas.' "$(menu_n deshacer)")${NC}"
        if confirm "${BLUE}$(t '¿Instalar Firefox .deb (repositorio oficial de Mozilla)?')${NC}"; then
            install_firefox_deb
        fi
    fi
    echo ""
    echo -e "${CYAN}📋 $(t 'Resultado:')${NC}"
    if command -v snap &> /dev/null || installed_pkgs snapd | grep -qx snapd; then
        echo -e "  ${RED}✗ $(t 'snapd sigue instalado (revisa %s)' "$LOG_FILE")${NC}"
    else
        echo -e "  ${GREEN}✓ $(t 'snapd quitado y bloqueado')${NC}"
    fi
    [ -d /var/lib/snapd ] || [ -d /snap ] \
        && echo -e "  ${YELLOW}⚠ $(t 'Quedaron carpetas de Snap')${NC}" \
        || echo -e "  ${GREEN}✓ $(t 'Carpetas de Snap borradas: %s MB liberados' "${before:-0}")${NC}"
    [ -s "$REMOVED_SNAPS" ] && echo -e "  ${GREEN}✓ $(t 'Apps anotadas para reinstalar con la opción %s: %s' "$(menu_n reinstalar_snap)" "$(cut -d' ' -f1 "$REMOVED_SNAPS" | tr '\n' ' ')")${NC}"
    echo ""
    echo -e "${GREEN}✓ $(t '¡ELIMINACIÓN NUCLEAR DE SNAP COMPLETADA!')${NC}"
    echo -e "${YELLOW}⚠ $(t 'Snap ha sido borrado y bloqueado (la opción %s permite reinstalarlo)' "$(menu_n reinstalar_snap)")${NC}"
    pause
}

# ============================================================
# OPCIÓN 9: REINSTALAR SNAP (COLOR: VERDE)
# ============================================================

reinstall_snap() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "🔄 $(t 'REINSTALAR SNAP')")"
    echo -e "${NC}"

    echo -e "\n${YELLOW}⚠ $(t 'Esta opción reinstalará Snap en el sistema')${NC}\n"
    echo -e "${GREEN}📋 $(t 'Lo que se reinstalará:')${NC}"
    echo -e "  • $(t 'snapd (servicio de Snap)')"
    echo -e "  • $(t 'ubuntu-advantage-tools (Ubuntu Pro)')"
    echo -e "  • $(t 'Directorios necesarios')"
    echo ""

    if ! confirm "$(t '¿Reinstalar Snap?')"; then
        return 0
    fi

    echo -e "${GREEN}🔄 $(t 'Reinstalando Snap...')${NC}\n"

    echo -e "${GREEN}[1/5] $(t 'Eliminando bloqueos previos...')${NC}"
    sudo apt-mark unhold snapd 2>/dev/null
    sudo rm -f /etc/apt/preferences.d/nosnap.pref 2>/dev/null

    echo -e "${GREEN}[2/5] $(t 'Instalando snapd...')${NC}"
    apt_update
    if ! apt_install snapd; then
        pause
        return 1
    fi

    echo -e "${GREEN}[3/5] $(t 'Instalando Ubuntu Pro client...')${NC}"
    apt_install ubuntu-advantage-tools

    echo -e "${GREEN}[4/5] $(t 'Creando directorios necesarios...')${NC}"
    sudo mkdir -p /snap /var/snap /var/lib/snapd

    echo -e "${GREEN}[5/5] $(t 'Iniciando servicios...')${NC}"
    run "$(t 'No se pudo iniciar snapd')" sudo systemctl enable --now snapd.socket snapd.service
    if [ -s "$REMOVED_SNAPS" ] && confirm "${GREEN}$(t '¿Reinstalar también las apps snap que se quitaron (%s)?' "$(wc -l < "$REMOVED_SNAPS")")${NC}"; then
        restore_removed_snaps
    fi

    echo ""
    echo -e "${GREEN}✓ $(t 'Snap reinstalado correctamente')${NC}"
    echo -e "${BLUE}📦 $(t 'Para instalar Firefox Snap: sudo snap install firefox')${NC}"
    echo -e "${BLUE}🔑 $(t 'Para Ubuntu Pro: sudo pro attach [token] (gratuito en ubuntu.com/pro/dashboard)')${NC}"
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

    echo -e "\n${PURPLE}[1/5] $(t 'Montando %s...' "$root_dev")${NC}"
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

    echo -e "${PURPLE}[2/5] $(t 'Montando /boot y la partición EFI...')${NC}"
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

    echo -e "${PURPLE}[3/5] $(t 'Preparando el entorno chroot...')${NC}"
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

GRUB_OTHERS_FIRST="/etc/grub.d/09_ubuntu_ultimate_tools_otros_primero"
#@parte arranque: others_visible grub_os_prober_toggle uefi_boot_order_menu uefi_entries_info uefi_cleanup_menu esp_check_repair esp_fsck

# ------------------------------------------------------------
# Personalizar el menú de GRUB (sin programas externos)
# ------------------------------------------------------------

GRUB_LOOK_FILE="/etc/grub.d/42_ubuntu_ultimate_tools_apariencia"
#@parte arranque: regen_grub grub_scripts grub_scripts_hidden grub_scripts_chmod

# --- Ocultar entradas sueltas -------------------------------------------------
# Cada script de GRUB con entradas ocultas se desactiva (sin permiso de ejecución) y
# en su lugar corre "<script>_ubuntu_ultimate_tools", que lo ejecuta y filtra su salida con
# grub-filtro.awk según la lista de títulos ocultos.
UUT_ETC="/etc/ubuntu-ultimate-tools"
GRUB_HIDDEN_LIST="$UUT_ETC/grub-ocultas"
GRUB_FILTER_AWK="$UUT_ETC/grub-filtro.awk"

write_grub_filter() {
    sudo install -d -m 0755 "$UUT_ETC"
    sudo tee "$GRUB_FILTER_AWK" > /dev/null << 'EOF'
# Ubuntu Ultimate Tools: quita del menú de GRUB las entradas cuyo título está en la lista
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
    sudo tee "${orig}_ubuntu_ultimate_tools" > /dev/null << EOF
#!/bin/sh
# Ubuntu Ultimate Tools: genera las entradas de ${orig##*/} sin las ocultas (ver $GRUB_HIDDEN_LIST)
ORIG='$orig'
[ -f "\$ORIG" ] || exit 0
# Si una actualización volvió a activar el original, este filtro se aparta (sin duplicados)
[ -x "\$ORIG" ] && exit 0
sh "\$ORIG" | awk -v list='$GRUB_HIDDEN_LIST' -f '$GRUB_FILTER_AWK'
EOF
    sudo chmod +x "${orig}_ubuntu_ultimate_tools"
    sudo chmod -x "$orig"
}

remove_grub_filter_wrapper() {
    local orig="$1"
    sudo rm -f "${orig}_ubuntu_ultimate_tools"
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
        [[ "$src" == *ubuntu_ultimate_tools_otros_primero* || "$src" == *_ubuntu_ultimate_tools ]] && src=${src%_ubuntu_ultimate_tools}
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
    for wrapper in /etc/grub.d/*_ubuntu_ultimate_tools; do
        [ -f "$wrapper" ] || continue
        orig=${wrapper%_ubuntu_ultimate_tools}
        printf '%s\n' "${scripts[@]}" | grep -qxF "$orig" || remove_grub_filter_wrapper "$orig"
    done
    for script in "${scripts[@]}"; do
        [[ "$script" == *ubuntu_ultimate_tools_otros_primero ]] && continue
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
# Ubuntu Ultimate Tools: muestra los otros sistemas (Windows, otras distros) antes que Ubuntu.
# El script de os-prober puede estar en su sitio o movido por Grub Customizer; si no
# está, no hace nada (nunca debe hacer fallar update-grub).
GRUB_DISABLE_OS_PROBER=false
export GRUB_DISABLE_OS_PROBER
for script in /etc/grub.d/30_os-prober /etc/grub.d/proxifiedScripts/os-prober; do
    if [ -f "$script" ]; then
        if [ -f /etc/ubuntu-ultimate-tools/grub-filtro.awk ]; then
            sh "$script" | awk -v list=/etc/ubuntu-ultimate-tools/grub-ocultas -f /etc/ubuntu-ultimate-tools/grub-filtro.awk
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
# Ubuntu Ultimate Tools: colores del menú de GRUB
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
            sudo rm -f "$GRUB_DIR"/ubuntu-ultimate-tools-fondo.*
            sudo cp "$file" "$GRUB_DIR/ubuntu-ultimate-tools-fondo.$ext"
            set_grub_var GRUB_BACKGROUND "\"$GRUB_DIR/ubuntu-ultimate-tools-fondo.$ext\""
            ;;
        6)
            backup_grub_config
            sudo sed -i '/^GRUB_BACKGROUND=/d' /etc/default/grub
            sudo rm -f "$GRUB_DIR"/ubuntu-ultimate-tools-fondo.*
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
        [[ "${entry##*/}" == *ubuntu_ultimate_tools* || "${entry##*/}" == README ]] && keep=true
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
    sudo rm -f "$GRUB_LOOK_FILE" "$GRUB_OTHERS_FIRST" $GRUB_DIR/ubuntu-ultimate-tools-fondo.*
    local wrapper
    for wrapper in /etc/grub.d/*_ubuntu_ultimate_tools; do
        [ -f "$wrapper" ] && remove_grub_filter_wrapper "${wrapper%_ubuntu_ultimate_tools}"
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
    echo " $(t 'Generada el %s con Linux Ultimate Tools' "$(date '+%d/%m/%Y')")"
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
    echo "    bash /media/\$USER/<USB>/ubuntu-ultimate-tools.sh"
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
    if cp "$RESCUE_CARD" "$dir/" 2>> "$LOG_FILE" && cp "$SCRIPT_PATH" "$dir/ubuntu-ultimate-tools.sh" 2>> "$LOG_FILE"; then
        sync
        log_success "$(t 'Copiados en %s: el script y la tarjeta de rescate' "$dir")"
        echo -e "${CYAN}ℹ $(t 'Desde el Live USB: bash /media/$USER/%s/ubuntu-ultimate-tools.sh → %s → 12' "$(basename "$dir")" "$(menu_n arranque)")${NC}"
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
UEFI_FALLBACK_HOOK="/etc/apt/apt.conf.d/99ubuntu-ultimate-tools-arranque-respaldo"
UEFI_FALLBACK_HOOK_PACMAN="/etc/pacman.d/hooks/99-ubuntu-ultimate-tools-arranque-respaldo.hook"
UEFI_FALLBACK_TOOL="/usr/local/sbin/ubuntu-ultimate-tools-arranque-respaldo"
UEFI_FALLBACK_BACKUP="$UUT_ETC/efi-boot-anterior"

# El programa que copia los archivos: lo usa el script y lo llama el gestor de paquetes
# (apt o pacman) después de cada actualización, para que la copia nunca quede vieja.
write_uefi_fallback_tool() {
    sudo install -d -m 755 "$UUT_ETC" /usr/local/sbin
    sed -e "s|__ESP__|$ESP_DIR|" -e "s|__ID__|$EFI_ID|" << 'TOOL' | sudo tee "$UEFI_FALLBACK_TOOL" > /dev/null
#!/bin/sh
# Ubuntu Ultimate Tools: mantiene el arranque de respaldo UEFI (\EFI\BOOT) igual al de
# la distribución (\EFI\__ID__). Solo toca \EFI\BOOT si lo puso el script.
MARK=/etc/ubuntu-ultimate-tools/arranque-respaldo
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
# Ubuntu Ultimate Tools: actualiza el arranque de respaldo UEFI cuando cambia GRUB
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

RESOLVED_DNS_CONF="/etc/systemd/resolved.conf.d/99-ubuntu-ultimate-tools-dns.conf"
NM_WIFI_CONF="/etc/NetworkManager/conf.d/99-ubuntu-ultimate-tools-wifi.conf"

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

current_dns() {
    if [ -f "$RESOLVED_DNS_CONF" ]; then
        sed -n 's/^# Proveedor: //p' "$RESOLVED_DNS_CONF"
    else
        echo "$(t 'automático (el del router)')"
    fi
}

# Aplica el DNS globalmente con systemd-resolved (usado por Ubuntu) y DNS cifrado
# cuando el servidor lo permite. Si después no resuelve nombres, se deshace solo.
set_dns() {
    local name="$1" servers
    servers=$(dns_provider_field "$name" 2) || { log_error "$(t 'Proveedor DNS desconocido: %s' "$name")"; return 1; }
    if ! systemctl is-active --quiet systemd-resolved; then
        log_error "$(t 'systemd-resolved no está activo; no se puede cambiar el DNS de forma segura')"
        return 1
    fi

    sudo install -d -m 0755 /etc/systemd/resolved.conf.d
    # Domains=~. hace que se use este DNS para todo, en lugar del que da el router
    printf '# Proveedor: %s\n[Resolve]\nDNS=%s\nDomains=~.\nDNSOverTLS=opportunistic\n' "$name" "$servers" \
        | sudo tee "$RESOLVED_DNS_CONF" > /dev/null
    run "$(t 'No se pudo reiniciar systemd-resolved')" sudo systemctl restart systemd-resolved || return 1

    sleep 1
    if getent hosts ubuntu.com > /dev/null; then
        log_success "$(t 'DNS cambiado a %s (cifrado si el servidor lo permite)' "$name")"
    else
        log_error "$(t 'Con %s no se resuelven nombres: se vuelve al DNS automático' "$name")"
        reset_dns
        return 1
    fi
}

reset_dns() {
    sudo rm -f "$RESOLVED_DNS_CONF"
    run "$(t 'No se pudo reiniciar systemd-resolved')" sudo systemctl restart systemd-resolved \
        && log_success "$(t 'DNS automático restaurado')"
}
#@parte comun: measure_dns set_fastest_dns bbr_algorithm enable_bbr disable_bbr disable_wifi_powersave enable_wifi_powersave

# Drivers privados recomendados por Ubuntu (NVIDIA, Wi-Fi Broadcom, etc.)
install_recommended_drivers() {
    echo -e "${BLUE}🔍 $(t 'Buscando drivers recomendados para tu hardware...')${NC}"
    apt_update
    apt_install ubuntu-drivers-common || return 1
    local list
    list=$(ubuntu-drivers list 2>/dev/null)
    if [ -z "$list" ]; then
        log_success "$(t 'Tu hardware no necesita drivers adicionales')"
        return 0
    fi
    echo -e "${BLUE}📋 $(t 'Drivers disponibles:')${NC}"
    sed 's/^/  • /' <<< "$list"
    run_visible "$(t 'No se pudieron instalar los drivers')" sudo ubuntu-drivers install \
        && log_success "$(t 'Drivers recomendados instalados (requiere reinicio)')"
}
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
# Creado por Ubuntu Ultimate Tools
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

# Instalador oficial de Valve (si no se descarga, se usa el de Ubuntu)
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
    elif [ -n "$(available_pkgs steam-installer)" ]; then
        log_warning "$(t 'No se pudo descargar el instalador de Valve: se usa el paquete de Ubuntu')"
        apt_install_recorded steam-installer || { rm -rf "$tmp"; return 1; }
    else
        log_error "$(t 'No se pudo descargar Steam y tu Ubuntu no tiene el paquete (activa el repositorio multiverse)')"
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
# OPCIÓN 18: PERFILES AUTOMÁTICOS (COLOR: PÚRPURA)
# ============================================================

# ============================================================
# GAMING EXTREMO, AL ESTILO CACHYOS (perfil "gaming-extremo")
# Se acerca a cómo viene CachyOS para jugar, sin ser lo mismo: CachyOS además recompila todo el
# sistema para tu procesador, y eso no se puede copiar en Ubuntu. El perfil "gaming" no cambia.
# Cada ajuste se deshace en 10 → 14 (o en 10 → 5, junto con el resto)
# ============================================================
EXTREME_IOSCHED_RULES="/etc/udev/rules.d/60-ultimate-tools-ioschedulers.rules"
EXTREME_NTSYNC_CONF="/etc/modules-load.d/ultimate-tools-ntsync.conf"
EXTREME_SCX_UNIT="/etc/systemd/system/ultimate-tools-scx.service"
EXTREME_GAMEMODE_INI="/etc/gamemode.ini"
EXTREME_ANANICY_DIR="/etc/ananicy.d"
EXTREME_ANANICY_BACKUP="/etc/ananicy.d.antes-de-ultimate-tools"
EXTREME_SYSCTL_KEYS=(vm.max_map_count kernel.split_lock_mitigate vm.compaction_proactiveness vm.page-cluster kernel.nmi_watchdog)
# Reglas de prioridades de CachyOS para ananicy-cpp (GPL-3.0): se bajan de su repositorio oficial
ANANICY_RULES_GIT=${ORIGEN[ananicy_rules.git]}
ANANICY_RULES_TGZ=${ORIGEN[ananicy_rules.tgz]}

# Baja las reglas de CachyOS y las copia a /etc/ananicy.d (guarda una copia de las que hubiera)
install_cachyos_ananicy_rules() {
    local tmp ok=1
    tmp=$(mktemp -d)
    if command -v git &> /dev/null; then
        git clone -q --depth 1 "$ANANICY_RULES_GIT" "$tmp/src" >> "$LOG_FILE" 2>&1
    fi
    if ! [ -f "$tmp/src/ananicy.conf" ]; then
        mkdir -p "$tmp/src"
        curl -sSfL -m 120 "$ANANICY_RULES_TGZ" 2>>"$LOG_FILE" | tar -xz --strip-components=1 -C "$tmp/src" 2>>"$LOG_FILE"
    fi
    if [ -f "$tmp/src/ananicy.conf" ] && [ -d "$tmp/src/00-default" ]; then
        if [ -d "$EXTREME_ANANICY_DIR" ] && ! [ -e "$EXTREME_ANANICY_BACKUP" ]; then
            sudo cp -a "$EXTREME_ANANICY_DIR" "$EXTREME_ANANICY_BACKUP"
        fi
        sudo mkdir -p "$EXTREME_ANANICY_DIR" \
            && ( cd "$tmp/src" && sudo cp -R ./*.cgroups ./*.types ananicy.conf 00-default "$EXTREME_ANANICY_DIR/" ) \
            && { mkdir -p "$STATE_DIR"; touch "$STATE_DIR/ananicy-cachyos"; ok=0; }
    fi
    rm -rf -- "$tmp"
    return $ok
}

# GameMode con más prioridad para el juego mientras corre (si no hay ananicy-cpp)
gamemode_high_priority() {
    if [ -f "$EXTREME_GAMEMODE_INI" ] && ! [ -f "$STATE_DIR/gamemode-ini" ] && ! [ -e "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools" ]; then
        sudo cp -a "$EXTREME_GAMEMODE_INI" "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools"
    fi
    sudo tee "$EXTREME_GAMEMODE_INI" > /dev/null << 'INI'
; Linux Ultimate Tools (perfil gaming-extremo): más prioridad para el juego mientras usa GameMode.
; Se deshace en "Deshacer optimizaciones" → 14 (vuelve el archivo que había, o se borra)
[general]
renice=10
ioprio=0
softrealtime=auto
inhibit_screensaver=1
INI
    mkdir -p "$STATE_DIR"
    touch "$STATE_DIR/gamemode-ini"
    # Subir la prioridad requiere estar en el grupo gamemode (vale desde el próximo inicio de sesión)
    getent group gamemode > /dev/null && ! id -nG "$USER" | grep -qw gamemode \
        && run "$(t 'No se pudo agregar tu usuario al grupo gamemode')" sudo usermod -aG gamemode "$USER"
    log_success "$(t 'GameMode da prioridad alta al juego (en Steam: opciones de lanzamiento "gamemoderun %command%")')"
}

# Prioridad automática para los juegos: ananicy-cpp con las reglas de CachyOS si está en los
# repositorios de tu Ubuntu; si no, GameMode con prioridad alta
enable_game_priority() {
    if [ -n "$(available_pkgs ananicy-cpp)" ]; then
        apt_install_recorded ananicy-cpp || return 1
        if install_cachyos_ananicy_rules; then
            run "$(t 'No se pudo activar ananicy-cpp')" sudo systemctl enable --now ananicy-cpp
            log_success "$(t 'ananicy-cpp con las reglas de CachyOS: los juegos tienen prioridad sobre lo de fondo')"
            return 0
        fi
        log_warning "$(t 'No se pudieron bajar las reglas de CachyOS: se usa GameMode')"
    else
        echo -e "${YELLOW}ℹ $(t 'ananicy-cpp no está en los repositorios de tu Ubuntu: se usa GameMode con prioridad alta')${NC}"
    fi
    command -v gamemoded &> /dev/null || install_gaming_tools || return 1
    gamemode_high_priority
}

# Ajustes de memoria y kernel que usan SteamOS y CachyOS para juegos
gaming_sysctl_extreme() {
    # Algunos juegos (Counter-Strike 2, Hogwarts Legacy...) se cierran si es bajo
    set_sysctl vm.max_map_count 2147483642
    # Sin la penalización de "split lock": algunos juegos pierden mucho rendimiento con ella
    [ -e /proc/sys/kernel/split_lock_mitigate ] && set_sysctl kernel.split_lock_mitigate 0
    # Menos pausas por compactar memoria en segundo plano
    [ -e /proc/sys/vm/compaction_proactiveness ] && set_sysctl vm.compaction_proactiveness 0
    # Con ZRAM conviene leer de a una página
    zram_swap_active && set_sysctl vm.page-cluster 0
    # Sin el vigilante NMI: menos interrupciones
    [ -e /proc/sys/kernel/nmi_watchdog ] && set_sysctl kernel.nmi_watchdog 0
    log_success "$(t 'Ajustes de memoria y kernel para juegos aplicados')"
}

# Planificador de disco según el tipo, como CachyOS: disco rígido → BFQ, SSD → mq-deadline, NVMe → ninguno
enable_io_schedulers() {
    sudo tee "$EXTREME_IOSCHED_RULES" > /dev/null << 'RULES'
# Linux Ultimate Tools (perfil gaming-extremo): planificador de disco según el tipo.
# Se deshace en 10 → 14 (o borrando este archivo y reiniciando)
ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/scheduler}="none"
RULES
    sudo udevadm control --reload 2>/dev/null
    sudo udevadm trigger --subsystem-match=block --action=change 2>/dev/null
    log_success "$(t 'Planificador de disco según el tipo (NVMe, SSD o disco rígido)')"
}

# ntsync: Wine y Proton sincronizan más rápido (módulo de kernels 6.14 o más nuevos)
enable_ntsync() {
    if ! find /lib/modules/ -name 'ntsync.ko*' 2>/dev/null | grep -q .; then
        echo -e "${YELLOW}ℹ $(t 'Tus kernels no traen ntsync (llega con el 6.14 o más nuevo): se omite')${NC}"
        return 0
    fi
    echo ntsync | sudo tee "$EXTREME_NTSYNC_CONF" > /dev/null
    sudo modprobe ntsync 2>/dev/null
    log_success "$(t 'ntsync activado%s' "$([ -e /dev/ntsync ] || echo " (desde el próximo reinicio)")")"
}

# Planificador de CPU para juegos (sched-ext, scx_lavd), solo si algún kernel instalado lo permite y
# los planificadores están en los repositorios oficiales. Si falla, el kernel vuelve solo al suyo
enable_scx_lavd() {
    local bin
    if ! [ -d /sys/kernel/sched_ext ] && ! grep -qs '^CONFIG_SCHED_CLASS_EXT=y' /boot/config-*; then
        echo -e "${YELLOW}ℹ $(t 'Tus kernels no permiten sched-ext: se omite')${NC}"
        return 0
    fi
    if ! command -v scx_lavd &> /dev/null; then
        if [ -n "$(available_pkgs scx)" ]; then
            apt_install_recorded scx || return 1
        else
            echo -e "${YELLOW}ℹ $(t 'Los planificadores sched-ext no están en los repositorios oficiales de tu Ubuntu: se omite')${NC}"
            return 0
        fi
    fi
    bin=$(command -v scx_lavd) || { echo -e "${YELLOW}ℹ $(t 'No se encontró scx_lavd: se omite')${NC}"; return 0; }
    sudo tee "$EXTREME_SCX_UNIT" > /dev/null << UNIT
# Linux Ultimate Tools (perfil gaming-extremo). Se deshace en 10 → 14
[Unit]
Description=Planificador de CPU para juegos scx_lavd (sched-ext)
ConditionPathIsDirectory=/sys/kernel/sched_ext

[Service]
ExecStart=$bin
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
    sudo systemctl daemon-reload
    run "$(t 'No se pudo activar scx_lavd')" sudo systemctl enable --now "$(basename "$EXTREME_SCX_UNIT")" || return 1
    log_success "$(t 'scx_lavd activado%s' "$([ -d /sys/kernel/sched_ext ] || echo " (desde que arranques con un kernel que lo permita)")")"
}

# ¿Hay algún ajuste del perfil gaming-extremo aplicado?
extreme_gaming_active() {
    [ -f "$EXTREME_IOSCHED_RULES" ] || [ -f "$EXTREME_NTSYNC_CONF" ] || [ -f "$EXTREME_SCX_UNIT" ] \
        || [ -f "$STATE_DIR/ananicy-cachyos" ] || [ -f "$STATE_DIR/gamemode-ini" ]
}

# Deshace los ajustes del perfil gaming-extremo (los programas se quitan en 10 → 1)
remove_extreme_gaming() {
    local key changed=false sysctl_changed=false
    if [ -f "$EXTREME_SCX_UNIT" ]; then
        sudo systemctl disable --now "$(basename "$EXTREME_SCX_UNIT")" 2>/dev/null
        sudo rm -f "$EXTREME_SCX_UNIT"
        sudo systemctl daemon-reload
        echo -e "  ${GREEN}✓ $(t 'scx_lavd desactivado (vuelve el planificador del kernel)')${NC}"
        changed=true
    fi
    if [ -f "$EXTREME_IOSCHED_RULES" ]; then
        sudo rm -f "$EXTREME_IOSCHED_RULES"
        sudo udevadm control --reload 2>/dev/null
        echo -e "  ${GREEN}✓ $(t 'Planificador de disco: vuelve el de fábrica (al reiniciar)')${NC}"
        changed=true
    fi
    if [ -f "$EXTREME_NTSYNC_CONF" ]; then
        sudo rm -f "$EXTREME_NTSYNC_CONF"
        echo -e "  ${GREEN}✓ $(t 'ntsync ya no se carga al iniciar')${NC}"
        changed=true
    fi
    if [ -f "$STATE_DIR/ananicy-cachyos" ]; then
        sudo systemctl disable --now ananicy-cpp 2>/dev/null
        sudo rm -rf "$EXTREME_ANANICY_DIR"
        [ -d "$EXTREME_ANANICY_BACKUP" ] && sudo mv "$EXTREME_ANANICY_BACKUP" "$EXTREME_ANANICY_DIR"
        rm -f "$STATE_DIR/ananicy-cachyos"
        echo -e "  ${GREEN}✓ $(t 'ananicy-cpp desactivado y reglas de CachyOS quitadas (el programa se quita en %s → 1)' "$(menu_n deshacer)")${NC}"
        changed=true
    fi
    if [ -f "$STATE_DIR/gamemode-ini" ]; then
        if [ -f "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools" ]; then
            sudo mv -f "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools" "$EXTREME_GAMEMODE_INI"
        else
            sudo rm -f "$EXTREME_GAMEMODE_INI"
        fi
        rm -f "$STATE_DIR/gamemode-ini"
        echo -e "  ${GREEN}✓ $(t 'GameMode vuelve a su configuración de antes')${NC}"
        changed=true
    fi
    if [ -f "$SYSCTL_FILE" ]; then
        for key in "${EXTREME_SYSCTL_KEYS[@]}"; do
            if grep -q "^${key//./\\.} *=" "$SYSCTL_FILE"; then
                sudo sed -i "/^${key//./\\.} *=/d" "$SYSCTL_FILE"
                changed=true sysctl_changed=true
            fi
        done
        $sysctl_changed && echo -e "  ${GREEN}✓ $(t 'Ajustes de memoria y kernel para juegos quitados (vuelven los de fábrica al reiniciar)')${NC}"
    fi
    $changed || echo -e "  ${GREEN}✓ $(t 'No hay ajustes del perfil gaming-extremo aplicados')${NC}"
    return 0
}

#@textos 2
PROFILES=(
    "productividad|Oficina y uso diario: herramientas, RAM, DNS rápido, sin juegos"
    "gaming|Juegos: Steam + Proton, drivers, kernel Liquorix, GameMode, red de baja latencia"
    "gaming-extremo|Al estilo CachyOS (parecido, no idéntico): gaming + kernel para tu CPU y más"
    "ahorro|Ahorro de energía: TLP en portátiles, sin indexador, ZRAM"
    "desarrollo|Programación: git, compiladores, Python, VSCode, SDK de Android para APK"
    "minimalista|Mínimo: sin meta-paquete, apps extra ni Snap; Firefox .deb de Mozilla"
)

# Pasos de cada perfil: "Descripción|función [argumentos]"
#@textos 1
profile_steps() {
    case $1 in
        productividad) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Quitar juegos preinstalados|remove_games
Instalar herramientas (git, htop, fastfetch, timeshift, vim...)|install_optional_with_progress git curl wget htop fastfetch timeshift vim
Optimizar RAM (swappiness y caché)|apply_ram_tweaks
Activar ZRAM|enable_zram
Activar TRIM semanal para SSD|enable_trim
Usar el DNS más rápido (medido)|set_fastest_dns
Activar TCP BBR|enable_bbr
EOF
        ;;
        gaming) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Instalar drivers recomendados (GPU, Wi-Fi...)|install_recommended_drivers
Kernel Liquorix (se omite si Secure Boot está activo)|install_liquorix_kernel
Instalar GameMode y MangoHud|install_gaming_tools
Instalar Steam y activar Proton para todos los juegos|install_steam
Instalar Proton-GE (más compatible con algunos juegos)|install_proton_ge
Optimizar RAM (swappiness y caché)|apply_ram_tweaks
Activar ZRAM|enable_zram
Perfil de energía: rendimiento máximo (o GameMode al jugar)|set_gaming_power
Desactivar el indexador de archivos|disable_indexer
Wi-Fi sin ahorro de energía (menos latencia)|disable_wifi_powersave
Activar TCP BBR|enable_bbr
Usar el DNS más rápido (medido)|set_fastest_dns
EOF
        ;;
        gaming-extremo) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Instalar drivers recomendados (GPU, Wi-Fi...)|install_recommended_drivers
Kernel XanMod compilado para tu procesador (se omite si Secure Boot está activo)|install_xanmod_kernel
Instalar GameMode y MangoHud|install_gaming_tools
Prioridad para los juegos (ananicy-cpp con reglas de CachyOS, o GameMode)|enable_game_priority
Instalar Steam y activar Proton para todos los juegos|install_steam
Instalar Proton-GE (más compatible con algunos juegos)|install_proton_ge
Instalar Wine y winetricks (juegos y programas de Windows fuera de Steam)|install_wine
Optimizar RAM (swappiness y caché)|apply_ram_tweaks
Activar ZRAM|enable_zram
Ajustes de memoria y kernel para juegos (como SteamOS y CachyOS)|gaming_sysctl_extreme
Planificador de disco según el tipo (NVMe, SSD o disco rígido)|enable_io_schedulers
ntsync: Wine y Proton más rápidos (si tu kernel lo trae)|enable_ntsync
Planificador de CPU para juegos sched-ext (si tu kernel y tu Ubuntu lo traen)|enable_scx_lavd
Perfil de energía: rendimiento máximo (o GameMode al jugar)|set_gaming_power
Desactivar el indexador de archivos|disable_indexer
Wi-Fi sin ahorro de energía (menos latencia)|disable_wifi_powersave
Activar TCP BBR|enable_bbr
Usar el DNS más rápido (medido)|set_fastest_dns
EOF
        ;;
        ahorro) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Ahorro de energía (TLP en portátil, perfil de ahorro en PC)|enable_power_saving
Desactivar el indexador de archivos|disable_indexer
Activar ZRAM (menos escrituras en disco)|enable_zram
Optimizar RAM (swappiness y caché)|apply_ram_tweaks
Activar TRIM semanal para SSD|enable_trim
EOF
        ;;
        desarrollo) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Instalar herramientas (git, build-essential, Python, VSCode...)|install_optional_with_progress git curl wget vim htop build-essential python3-pip python3-venv code
Herramientas para compilar APK (Java, SDK de Android, adb)|install_android_tools
Más archivos vigilados para IDEs (inotify)|set_sysctl fs.inotify.max_user_watches 524288
Optimizar RAM (swappiness y caché)|apply_ram_tweaks
Activar ZRAM|enable_zram
Activar TRIM semanal para SSD|enable_trim
Activar TCP BBR|enable_bbr
Usar el DNS más rápido (medido)|set_fastest_dns
EOF
        ;;
        minimalista) cat << 'EOF'
Desactivar indexación de manuales (apt más rápido)|disable_mandb
Actualizar el sistema|do_system_update
Quitar el meta-paquete del sabor (las apps se conservan)|remove_flavor_meta
Quitar apps preinstaladas (juegos, correo y agenda, IRC, torrent...)|remove_minimal_extras
Eliminar Snap por completo (se conservan los perfiles de Firefox)|do_snap_removal
Instalar Firefox .deb de Mozilla|install_firefox_deb
Activar KDE Rolling Release (solo para Kubuntu)|enable_backports
Actualizar con los paquetes más nuevos|do_system_update
Desactivar el indexador de archivos|disable_indexer
Activar ZRAM|enable_zram
EOF
        ;;
    esac
}

list_profiles() {
    local entry
    echo -e "${PURPLE}📋 $(t 'Perfiles disponibles:')${NC}\n"
    for entry in "${PROFILES[@]}"; do
        printf "  ${PURPLE}%-14s${NC} %s\n" "${entry%%|*}" "$(t_item "${entry#*|}")"
    done
}

run_profile() {
    local name="$1" steps=() line desc cmd i=0 ok=0 results=() start
    mapfile -t steps < <(profile_steps "$name")
    if [ ${#steps[@]} -eq 0 ]; then
        log_error "$(t 'Perfil desconocido: %s' "$name")"
        list_profiles
        return 1
    fi

    clear
    echo -e "${PURPLE}${BOLD}"
    local box_line
    printf -v box_line "║                    🚀 %-43s║" "$(t 'PERFIL: %s' "${name^^}")"
    box_title "$box_line"
    echo -e "${NC}"
    echo -e "${PURPLE}📋 $(t 'Se aplicará lo siguiente:')${NC}\n"
    for line in "${steps[@]}"; do
        i=$((i + 1))
        echo -e "  ${PURPLE}$(printf '%2s' "$i").${NC} $(t_item "${line%%|*}")"
    done
    echo ""

    if ! $ASSUME_YES; then
        local response
        echo -e -n "${PURPLE}$(t '¿Aplicar el perfil %s? Puede tardar varios minutos (s/n):' "$name") ${NC}"
        read -r response
        [[ "$response" =~ ^([sSyY]|[sS][iI]|[sS]í|[sS]Í|[yY][eE][sS])$ ]] || return 0
    fi

    # Durante el perfil no hay preguntas: las confirmaciones internas responden "no"
    local was_auto=$AUTO_MODE
    AUTO_MODE=true
    ACTIVE_PROFILE="$name"
    start=$(date +%s)
    i=0
    for line in "${steps[@]}"; do
        i=$((i + 1))
        desc=$(t_item "${line%%|*}")
        read -r -a cmd <<< "${line#*|}"
        log_title "[$i/${#steps[@]}] $desc"
        if "${cmd[@]}"; then
            results+=("${GREEN}✓${NC} $desc")
            ok=$((ok + 1))
        else
            results+=("${RED}✗${NC} $desc")
        fi
    done
    AUTO_MODE=$was_auto
    ACTIVE_PROFILE=""

    echo ""
    echo -e "${PURPLE}${BOLD}📊 $(t 'Resumen del perfil %s (%s min):' "$name" "$(( ($(date +%s) - start) / 60 ))")${NC}\n"
    printf '  %b\n' "${results[@]}"
    echo ""
    if [ "$ok" -eq ${#steps[@]} ]; then
        log_success "$(t 'Perfil %s aplicado por completo' "$name")"
    else
        log_warning "$(t '%s de %s pasos completados. Detalles en: %s' "$ok" "${#steps[@]}" "$LOG_FILE")"
    fi
    echo -e "${YELLOW}⚠ $(t 'Reinicia para aplicar todos los cambios')${NC}"
    [ "$ok" -eq ${#steps[@]} ]
}

profiles_menu() {
    local i entry choice
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "$(box_line "🚀 $(t 'PERFILES AUTOMÁTICOS')")"
    echo -e "${NC}"
    echo -e "${PURPLE}$(t 'Aplican varias optimizaciones de una vez, sin preguntas intermedias.')${NC}\n"
    i=0
    for entry in "${PROFILES[@]}"; do
        i=$((i + 1))
        printf "  ${PURPLE}%s)${NC} %-14s %s\n" "$i" "${entry%%|*}" "$(t_item "${entry#*|}")"
    done
    echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
    echo -e "\n${YELLOW}💡 $(t 'También desde terminal: ./ubuntu-ultimate-tools.sh --perfil gaming')${NC}\n"
    read -r -p "📌 $(t 'Opción:') " choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#PROFILES[@]} ]; then
        entry=${PROFILES[$((choice - 1))]}
        run_profile "${entry%%|*}"
        pause
    fi
}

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
    if [ -f "$RESOLVED_DNS_CONF" ]; then changed_line "$(t 'DNS: %s' "$(current_dns)")"; else factory_line "$(t 'DNS: automático (el del router)')"; fi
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
    if extreme_gaming_active; then changed_line "$(t 'Perfil gaming-extremo: prioridades, disco, ntsync o sched-ext cambiados')"; else factory_line "$(t 'Ajustes del perfil gaming-extremo: no aplicados')"; fi
    echo ""
    [ "$changed" -gt 0 ]
}

# Todo lo que el script cambia en la configuración, sin desinstalar programas
restore_all_tweaks() {
    echo -e "${YELLOW}🔧 $(t 'Ajustes del sistema (RAM, inotify, BBR...)')${NC}"
    restore_sysctl_defaults
    echo -e "${YELLOW}🌐 $(t 'DNS y Wi-Fi')${NC}"
    if [ -f "$RESOLVED_DNS_CONF" ]; then reset_dns; else echo -e "  ${GREEN}✓ $(t 'El DNS ya es el automático')${NC}"; fi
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
    echo -e "${YELLOW}🎮 $(t 'Perfil gaming-extremo')${NC}"
    remove_extreme_gaming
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
        echo -e "  ${RED}11)${NC} 🖥️ $(t 'Quitar el escritorio instalado por el script')"
        echo -e "  ${RED}12)${NC} 🖥️ $(t 'Quitar OTROS escritorios (no el original ni el que está abierto)')"
        echo -e "  ${RED}13)${NC} 📝 $(t 'Quitar el registro de auditoría (auditd)')"
        echo -e "  ${RED}14)${NC} 🎮 $(t 'Quitar los ajustes del perfil gaming-extremo (prioridades, disco, ntsync, sched-ext...)')"
        echo -e "\n  ${RED} 0)${NC} 🔙 $(t 'Volver')"
        echo -e "\n${YELLOW}ℹ $(t 'Otros cambios se deshacen en su menú: kernel (%s), distribución original (%s),' "$(menu_n kernel)" "$(menu_n revertir)")${NC}"
        echo -e "${YELLOW}  $(t 'Snap (%s), accesos directos (%s), DNS/BBR/Wi-Fi (%s), energía e indexador (%s)' "$(menu_n reinstalar_snap)" "$(menu_n accesos)" "$(menu_n red)" "$(menu_n energia)")${NC}\n"
        read -r -p "📌 $(t 'Opción (0-14):') " undo_option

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
            11) submenu_run remove_installed_desktop ;;
            12) submenu_run remove_extra_desktop ;;
            13) submenu_run disable_audit ;;
            14) submenu_run remove_extreme_gaming ;;
            5) submenu_run restore_all_tweaks_menu ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@parte comun: datos_info_quiet info_title cpu_temperature info_summary
#@parte apt: info_fastfetch

# Ejecuta inxi: el instalado o el paquete oficial de Ubuntu, usado sin instalar
info_inxi() {
    local flags="$1" tmp
    if command -v inxi &> /dev/null; then
        # shellcheck disable=SC2086  # varias opciones
        inxi $flags
        return
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ $(t 'inxi no está instalado. Se puede ver sin instalar: se descarga el paquete oficial de')${NC}"
    echo -e "${CYAN}  $(t 'Ubuntu (~350 KB) a una carpeta temporal y se borra al terminar.')${NC}"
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
    echo "$(t 'Informe de Linux Ultimate Tools (%s) · %s' Ubuntu "$(date '+%Y-%m-%d %H:%M')")"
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
    if wget -qO /dev/null "https://speed.cloudflare.com/__down?bytes=$bytes" 2>> "$LOG_FILE"; then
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
    echo "## Ubuntu Ultimate Tools: registro de auditoría (se quita desde el menú 2 → 5)"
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

# Las versiones anteriores se llamaban "Kubuntu Lite" y guardaban su configuración con
# ese nombre. La primera vez se renombra todo (sin cambiar su contenido) para que el
# script siga reconociendo lo que ya se configuró. Si no hay nada viejo, no hace nada.
migrate_from_kubuntu_lite() {
    local old new pair f ext orig moved=false grub_changed=false
    local pairs=(
        "/etc/kubuntu-lite|$UUT_ETC"
        "/etc/sysctl.d/99-kubuntu-lite.conf|$SYSCTL_FILE"
        "/etc/modules-load.d/kubuntu-lite-bbr.conf|$BBR_MODULES_FILE"
        "/etc/NetworkManager/conf.d/99-kubuntu-lite-wifi.conf|$NM_WIFI_CONF"
        "/etc/systemd/resolved.conf.d/99-kubuntu-lite-dns.conf|$RESOLVED_DNS_CONF"
        "/etc/default/grub.kubuntu-lite.orig|$GRUB_DEFAULT_BACKUP"
        "/etc/grub.d/09_kubuntu_lite_otros_primero|$GRUB_OTHERS_FIRST"
        "/etc/grub.d/42_kubuntu_lite_apariencia|$GRUB_LOOK_FILE"
    )

    # Archivos del usuario
    rm -f "$HOME/kubuntu-lite.log"
    if [ -d "$HOME/.local/share/kubuntu-lite" ] && [ ! -e "$STATE_DIR" ]; then
        mkdir -p "$(dirname "$STATE_DIR")"
        mv "$HOME/.local/share/kubuntu-lite" "$STATE_DIR" && moved=true
    fi

    # Archivos del sistema
    for pair in "${pairs[@]}"; do
        old=${pair%%|*}
        new=${pair#*|}
        if [ -e "$old" ] && [ ! -e "$new" ]; then
            sudo mv "$old" "$new" && moved=true
            [[ "$new" == /etc/grub.d/* || "$new" == "$GRUB_DEFAULT_BACKUP" ]] && grub_changed=true
        fi
    done

    # Fondo de GRUB: archivo y ruta en /etc/default/grub
    for f in /boot/grub/kubuntu-lite-fondo.*; do
        [ -f "$f" ] || continue
        ext=${f##*.}
        sudo mv "$f" "/boot/grub/ubuntu-ultimate-tools-fondo.$ext"
        sudo sed -i '/^GRUB_BACKGROUND=/s|kubuntu-lite-fondo\.|ubuntu-ultimate-tools-fondo.|' /etc/default/grub
        moved=true
        grub_changed=true
    done

    # Filtros de entradas ocultas: llevan las rutas dentro, se escriben de nuevo
    for f in /etc/grub.d/*_kubuntu_lite; do
        [ -f "$f" ] || continue
        orig=${f%_kubuntu_lite}
        sudo rm -f "$f"
        [ -f "$orig" ] && write_grub_filter_wrapper "$orig"
        moved=true
        grub_changed=true
    done

    $moved || return 0
    # Los que llevan rutas dentro se reescriben con las nuevas
    [ -f "$GRUB_FILTER_AWK" ] && write_grub_filter
    [ -f "$GRUB_OTHERS_FIRST" ] && write_others_first_script
    log_success "$(t 'Configuración de "Kubuntu Lite" pasada a "Linux Ultimate Tools"')"
    if $grub_changed; then
        regen_grub || log_warning "$(t 'Revisa el menú de GRUB en la opción %s' "$(menu_n arranque)")"
    fi
}

# ============================================================
# MENÚ PRINCIPAL (COLOR: CIAN)
# ============================================================

# Ubuntu y sus derivadas (Kubuntu, Mint, Pop!_OS...) usan todo el script; en las demás
# distribuciones solo está el menú de arranque, que funciona en cualquier Linux con GRUB
ubuntu_based() {
    [[ " $(os_release_value ID) $(os_release_value ID_LIKE) " == *" ubuntu "* ]]
}

BOOT_ONLY=false

boot_only_menu() {
    while true; do
        print_header
        echo -e "${CYAN}ℹ $(t 'En %s está disponible el menú de arranque (GRUB y EFI), que sirve en' "$BOOT_DISTRO")${NC}"
        echo -e "${CYAN}  $(t 'Ubuntu, Debian, Arch, Manjaro, Fedora y openSUSE, y descargar sistemas y crear un USB.')${NC}"
        echo -e "${CYAN}  $(t 'El resto del script es para Ubuntu.')${NC}\n"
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
            1|"$(menu_n arranque)") ( MENU_SUBSHELL=1; grub_repair_menu ) ;;
            2|"$(menu_n descargar)") ( MENU_SUBSHELL=1; create_usb_menu ) ;;
            3|"$(menu_n apagar)") ( MENU_SUBSHELL=1; shutdown_menu ) ;;
            l|L) language_menu ;;
            t|T) theme_menu ;;
            0)
                ut_goodbye
                exit 0
                ;;
            *)
                echo -e "${RED}❌ $(t 'Opción inválida')${NC}"
                sleep 1
                ;;
        esac
    done
}
#@parte usb: datos_usb_distros usb_download_dir usb_norm_sums usb_pick_from_sums usb_first_hash usb_hash_of usb_hash_name usb_check_signature usb_get usb_index_names usb_sorted usb_windows_sum usb_resolve_download usb_choose_distro usb_download_iso usb_write_sum_file usb_pick_local_iso usb_entry_pattern usb_official_sum_for usb_sum_lookup usb_known_sum usb_verify_local_iso usb_check_iso usb_candidates usb_pick_device usb_unmount_dev create_usb_menu tails_update datos_ventoy_dir ventoy_get_tool ventoy_has ventoy_need_partitioner ventoy_part_label ventoy_find_part ventoy_run ventoy_candidates ventoy_pick_and_mount ventoy_list_images ventoy_write_json ventoy_conf_set ventoy_alias_for ventoy_install ventoy_add ventoy_guess_name ventoy_manage ventoy_persistence_kind ventoy_persistence ventoy_update ventoy_menu

# Texto de cada opción del menú principal (el número sale de su lugar en MAIN_MENU_KEYS)
main_menu_item() {
    case $1 in
        actualizar) echo "$(t '🔄 ACTUALIZAR SISTEMA (actualizar paquetes o subir de versión)')" ;;
        origenes) echo "$(t '🗂️ Orígenes del software: repositorios de Ubuntu (main, universe...) y servidor')" ;;
        auditoria) echo "$(t '🛡️ AUDITORÍA DE SEGURIDAD (Lynis, linaudit y registro)')" ;;
        info) echo "$(t '📊 Información del sistema y hardware')" ;;
        eliminar_apps) echo "$(t '🚮 Eliminar aplicaciones preinstaladas')" ;;
        snap_nuclear) echo "$(t '💥 ELIMINACIÓN NUCLEAR DE SNAP')" ;;
        accesos) echo "$(t '🧹 Quitar accesos directos (escritorio y panel)')" ;;
        software)
            if has_desktop; then echo "$(t '📦 Instalar software opcional')"
            else echo "$(t '📦 Instalar software opcional o un ESCRITORIO (KDE, GNOME, Xfce...)')"; fi ;;
        alacritty) echo "$(t '💻 Instalar Alacritty (terminal GPU, con colores Tokyo Night)')" ;;
        tema) echo "$(t '🎨 TEMA DEL ESCRITORIO: Tokyo Night completo (Plasma o GNOME)')" ;;
        reinstalar_snap) echo "$(t '📥 Reinstalar Snap')" ;;
        deshacer) echo "$(t '🩹 Deshacer optimizaciones / quitar programas')" ;;
        revertir) echo "$(t '⏪ Revertir a distribución original')" ;;
        configurar)
            if [ "$FLAVOR" = kubuntu ]; then echo "$(t '🔩 Configurar sistema (meta-paquete, manuales, Rolling Release solo Kubuntu)')"
            else echo "$(t '🔩 Configurar sistema (meta-paquete y manuales)')"; fi ;;
        gpu) echo "$(t '🎮 Optimizar GPU (NVIDIA/AMD/Intel)')" ;;
        kernel) echo "$(t '🐧 Kernel: Liquorix, XanMod, oficial o el más nuevo de kernel.org')" ;;
        ram) echo "$(t '💾 Optimizar Memoria RAM (automático)')" ;;
        red) echo "$(t '🌐 Red, DNS y drivers')" ;;
        perifericos) echo "$(t '🔌 Periféricos: impresoras, escáneres, cámaras, Bluetooth, mandos...')" ;;
        energia) echo "$(t '🔋 Energía y rendimiento')" ;;
        perfiles) echo "$(t '🚀 PERFILES AUTOMÁTICOS (gaming, productividad...)')" ;;
        arranque) echo "$(t '🔧 ARRANQUE: reparar GRUB/EFI, orden y sistema por defecto, rescate desde USB')" ;;
        descargar) echo "$(t '💿 SISTEMAS Y USB: descargar ISOs, crear USB de instalación, Ventoy y Tails')" ;;
        repositorio) echo "$(t '🌐 Web del proyecto y repositorio (abre la web en el navegador)')" ;;
        apagar) echo "$(t '🔌 Apagar / Reiniciar sistema')" ;;
    esac
}

main_menu_run() {
    case $1 in
        actualizar) system_update_menu ;;
        origenes) origins_menu ;;
        auditoria) security_menu ;;
        info) sysinfo_menu ;;
        eliminar_apps) select_apps_to_remove ;;
        snap_nuclear) nuclear_snap_removal ;;
        accesos) remove_shortcuts_menu ;;
        software) select_optional_software ;;
        alacritty) install_custom_software ;;
        tema) desktop_theme_menu ;;
        reinstalar_snap) reinstall_snap ;;
        deshacer) undo_menu ;;
        revertir) revert_changes ;;
        configurar) configure_system ;;
        gpu) optimize_gpu_menu ;;
        kernel) optimize_kernel_menu ;;
        ram) optimize_ram_menu ;;
        red) network_menu ;;
        perifericos) peripherals_menu ;;
        energia) power_menu ;;
        perfiles) profiles_menu ;;
        arranque) grub_repair_menu ;;
        descargar) create_usb_menu ;;
        repositorio) open_repo ;;
        apagar) shutdown_menu ;;
    esac
}

# Después de estas opciones va una línea en blanco (grupos del menú)
MAIN_MENU_BREAKS=" info accesos revertir arranque descargar "

main_menu() {
    $BOOT_ONLY && boot_only_menu
    local i key total=${#MAIN_MENU_KEYS[@]}
    while true; do
        print_header
        echo -e "${CYAN}📌 $(t '¿Qué deseas hacer?')${NC}\n"
        for i in "${!MAIN_MENU_KEYS[@]}"; do
            key=${MAIN_MENU_KEYS[$i]}
            if [ "$key" = origenes ] && ! origins_supported; then
                # En gris: el número se mantiene igual en todos los sistemas
                printf "  ${DIM}%2d) %s  %s${NC}\n" $((i + 1)) "$(main_menu_item "$key")" "$(t '(no aplica en %s)' "$(origins_distro_name)")"
            else
                echo -e "  ${CYAN}$(printf '%2d' $((i + 1))))${NC} $(main_menu_item "$key")"
            fi
            [[ "$MAIN_MENU_BREAKS" == *" $key "* ]] && echo ""
        done
        echo -e "\n  ${CYAN} L)${NC} 🌐 Idioma / Language"
        echo -e "  ${CYAN} T)${NC} $(t '🎨 Colores del script')"
        echo -e "  ${CYAN} 0)${NC} $(t '❌ Salir')"
        echo ""
        ut_signature
        read -r -p "🔢 $(t 'Opción (0-%s): ' $total)" option

        if [[ "$option" =~ ^[0-9]+$ ]] && [ "$option" -ge 1 ] && [ "$option" -le "$total" ]; then
            ( MENU_SUBSHELL=1; main_menu_run "${MAIN_MENU_KEYS[$((option - 1))]}" )
        elif [ "$option" = l ] || [ "$option" = L ]; then
            language_menu
        elif [ "$option" = t ] || [ "$option" = T ]; then
            theme_menu
        elif [ "$option" = 0 ]; then
            ut_goodbye
            exit 0
        elif [ "$option" = mate ] || [ "$option" = "🧉" ]; then
            ( MENU_SUBSHELL=1; mate_easter_egg )
        else
            echo -e "${RED}❌ $(t 'Opción inválida')${NC}"
            sleep 1
        fi
    done
}
#@parte comun: datos_notice_version

first_run_notice() {
    [ "$(sed -n 's/^version=//p' "$NOTICE_FILE" 2>/dev/null)" = "$NOTICE_VERSION" ] && return 0
    $NOTICE_OK && { notice_save; return 0; }
    echo -e "${CYAN}${BOLD}📜 $(t 'AVISO ANTES DEL PRIMER USO')${NC}\n"
    echo -e "${BOLD}$(t 'Linux Ultimate Tools')${NC} $(t 'es software libre bajo la licencia') ${BOLD}$(t 'GNU AGPL-3.0')${NC} ($(t 'archivo LICENSE).')"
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

SCRIPT_FAMILY=ubuntu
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
    LOG_FILE="$LOG_DIR/ubuntu-ultimate-tools.log"
    for old in ubuntu debian arch; do
        [ -f "$HOME/$old-ultimate-tools.log" ] \
            && mv -f "$HOME/$old-ultimate-tools.log" "$LOG_DIR/$old-ultimate-tools-anterior.log" 2> /dev/null
    done
fi

usage() {
    local c=${UT_COMANDO:-$0}
    echo "$(t 'Uso: %s [opciones]' "$c")"
    echo ""
    echo "  $(t '(sin opciones)')          $(t 'Menú interactivo')"
    echo "  -p, --perfil $(t 'NOMBRE')     $(t 'Aplica un perfil automáticamente')"
    echo "  -y, --si                $(t 'No pedir confirmación antes de aplicar el perfil')"
    echo "  -l, --perfiles          $(t 'Lista los perfiles disponibles')"
    echo "  -h, --ayuda             $(t 'Muestra esta ayuda')"
    echo "  -v, --version           $(t 'Muestra la versión')"
    echo "      --entiendo          $(t 'No mostrar el aviso del primer uso (si ya lo leíste)')"
    echo "      --idioma $(t 'CÓDIGO')     $(t 'Idioma: es, en... (--lang en también sirve)')"
    echo "      --probar-descargas  $(t 'Prueba que se encuentren las ISOs de todos los sistemas (sin bajarlas)')"
    echo ""
    echo "$(t 'Ejemplos:')"
    echo "  $c --perfil gaming"
    echo "  $c --perfil productividad --si"
}

UT_ARGS=("$@")   # para volver a abrirse igual después de actualizarse
# El idioma va primero, para que hasta la ayuda y los errores salgan en el elegido
for ((i = 1; i < $#; i++)); do [[ "${!i}" == --idioma || "${!i}" == --lang ]] && { j=$((i + 1)); UT_LANG_ARG=${!j}; }; done
ut_language_init
ut_theme_init
PROFILE=""
NOTICE_OK=false
while [ $# -gt 0 ]; do
    case $1 in
        -p|--perfil)
            PROFILE="$2"
            if [ -z "$PROFILE" ]; then
                echo -e "${RED}❌ $(t 'Falta el nombre del perfil')${NC}"
                list_profiles
                exit 1
            fi
            shift ;;
        -y|--si) ASSUME_YES=true ;;
        -l|--perfiles) list_profiles; exit 0 ;;
        -h|--ayuda) usage; exit 0 ;;
        -v|--version) echo "Linux Ultimate Tools ${UT_VERSION} (${UT_VERSION_DATE}) · $(basename "$0")"
        echo "$(t 'Hecho en Argentina 🇦🇷 por Oldtheone') · https://github.com/george0884/linux-ultimate-tools"
        echo "Web: https://george0884.github.io/linux-ultimate-tools"
        echo "© 2026 Oldtheone. $(t 'Software libre con licencia GNU AGPL v3 o posterior, sin ninguna garantía.')"; exit 0 ;;
        --entiendo) NOTICE_OK=true ;;
        --idioma|--lang) shift ;;   # ya se leyó antes, en ut_language_init
        --probar-descargas) usb_test_all; exit $? ;;
        *) echo -e "${RED}❌ $(t 'Opción desconocida: %s' "$1")${NC}\n"; usage; exit 1 ;;
    esac
    shift
done

if [ -n "$PROFILE" ] && [ -z "$(profile_steps "$PROFILE")" ]; then
    echo -e "${RED}❌ $(t 'Perfil desconocido: %s' "$PROFILE")${NC}\n"
    list_profiles
    exit 1
fi

# Como root solo desde un Live USB (el de Arch y el de Manjaro entran como root) o dentro del sistema montado
if [ "$EUID" -eq 0 ] && [ "${UT_EN_CHROOT:-}" != 1 ] && ! is_live_session; then
    echo -e "${RED}❌ $(t 'No ejecutes este script como root (no uses sudo)')${NC}"
    exit 1
fi

set_terminal_title "Linux Ultimate Tools · $(os_release_value PRETTY_NAME)"

# Antes de pedir la contraseña o tocar nada
first_run_notice
update_check
[ "${UT_EN_CHROOT:-}" = 1 ] || offer_right_script

echo "=== Linux Ultimate Tools (Ubuntu) ${UT_VERSION} - $(date) ===" > "$LOG_FILE"

# Como root en un Live USB sin sudo instalado: los comandos se ejecutan directo
if [ "$EUID" -eq 0 ] && ! command -v sudo &> /dev/null; then
    UT_SUDO_DIR=$(mktemp -d)
    printf '%s\n' '#!/bin/bash' 'while [[ "${1:-}" == -* ]]; do shift; done' '[ $# -eq 0 ] || exec "$@"' > "$UT_SUDO_DIR/sudo"
    chmod +x "$UT_SUDO_DIR/sudo"
    PATH="$UT_SUDO_DIR:$PATH"
fi

# Pide la contraseña una sola vez y la mantiene activa mientras corre el script
echo -e "${YELLOW}🔑 $(t 'Se necesitan permisos de administrador')${NC}"
# En un Live USB el usuario no tiene contraseña: si la pide igual, se sigue con Enter
if is_live_session && [ "$EUID" -ne 0 ]; then
    echo -e "${CYAN}   💿 $(t 'Estás en un Live USB: no hay contraseña. Si te la pide, presiona Enter (vacía)')${NC}"
fi
if ! sudo -v; then
    echo -e "${RED}❌ $(t 'No se pudo obtener sudo')${NC}"
    exit 1
fi
while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 60; done 2>/dev/null &

# Abierto desde un Live USB sobre el sistema del disco (live_chroot_run): solo el menú de arranque
if [ "${UT_EN_CHROOT:-}" = 1 ]; then
    boot_detect
    grub_repair_menu
    exit 0
fi

migrate_from_kubuntu_lite
boot_detect
if ubuntu_based; then
    detect_flavor
    boot_detect   # otra vez, ahora con el nombre del sabor
    repair_broken_packages
    cleanup_pending_kernels
else
    BOOT_ONLY=true
    FLAVOR_NAME="$BOOT_DISTRO" DESKTOP_NAME="$(t 'modo arranque')"
    if [ -n "$PROFILE" ]; then
        echo -e "${RED}❌ $(t 'Los perfiles son solo para Ubuntu y sus sabores (este sistema es %s)' "$BOOT_DISTRO")${NC}"
        exit 1
    fi
fi

if [ -n "$PROFILE" ]; then
    run_profile "$PROFILE"
    exit $?
fi

main_menu
