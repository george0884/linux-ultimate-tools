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

# Variables de estado
SELECTED_APPS=()
SELECTED_OPTIONAL=()
# Versión de Linux Ultimate Tools (la misma en los tres scripts). Al cambiarla, agrega su entrada en
# CHANGELOG.md: "bash armar.sh --comprobar" avisa si falta
UT_VERSION="3.32.1"
UT_VERSION_DATE="2027-01-01"

# Idiomas. El script está escrito en español y cada idioma es un archivo en idiomas/ (en.po es el inglés); armar.sh
# los mete en la tabla UT_TEXTOS (pieza datos_idiomas). t 'texto' escribe la traducción; con más argumentos el texto
# es una plantilla de printf: t 'Se liberaron %s' "$tam". Lo que falte traducir se ve en inglés y, si tampoco está
# en inglés, en español. Para traducir: TRANSLATING.md.
UT_LANG=es
UT_LANG_ARG=""
declare -A UT_LANG_NAMES=([es]="Español" [en]="English" [pt]="Português" [fr]="Français" [de]="Deutsch" [it]="Italiano")
t() {
    local s=$1
    [ "$UT_LANG" = es ] || s=${UT_TEXTOS["$UT_LANG|$1"]:-${UT_TEXTOS["en|$1"]:-$1}}
    shift
    if [ $# -gt 0 ]; then
        # shellcheck disable=SC2059  # la plantilla es el texto traducido
        printf -- "$s" "$@"
    else
        printf '%s' "$s"
    fi
}
# Idiomas que se pueden elegir: el español y los que tienen su archivo en idiomas/
ut_languages() { echo es "${UT_IDIOMAS[@]}"; }
# El idioma a usar: el elegido con --idioma, el guardado en la opción «Idioma», o el del sistema. Con el sistema en
# un idioma sin traducción se usa el inglés; sin idioma (C, POSIX: servidores, contenedores) queda el español.
ut_language_init() {
    local code base v saved="" langs
    langs=" $(ut_languages) "
    [ -f "$STATE_DIR/idioma" ] && saved=$(<"$STATE_DIR/idioma")
    for code in "$UT_LANG_ARG" "$saved"; do
        [ -n "$code" ] && [[ "$langs" == *" $code "* ]] && { UT_LANG=$code; return 0; }
    done
    for v in ${LANGUAGE//:/ } "${LC_ALL:-}" "${LC_MESSAGES:-}" "${LANG:-}"; do
        code=${v%%.*}; code=${code%%@*}
        case $code in ""|C|POSIX) continue ;; esac
        base=${code%%_*}
        [[ "$langs" == *" $code "* ]] && { UT_LANG=$code; return 0; }
        [[ "$langs" == *" $base "* ]] && { UT_LANG=$base; return 0; }
        UT_LANG=en; return 0
    done
    UT_LANG=es
}
# Opción «L» del menú principal (siempre dice Idioma / Language, para quien no entienda el idioma en que está)
language_menu() {
    local codes i option
    read -r -a codes <<< "$(ut_languages)"
    echo -e "\n${CYAN}🌐 Idioma / Language${NC}\n"
    for i in "${!codes[@]}"; do
        printf "  ${CYAN}%2d)${NC} %s%s\n" $((i + 1)) "${UT_LANG_NAMES[${codes[$i]}]:-${codes[$i]}}" \
            "$([ "${codes[$i]}" = "$UT_LANG" ] && echo "  ✓")"
    done
    echo -e "\n  ${CYAN} 0)${NC} $(t '↩️ Volver')\n"
    read -r -p "🔢 $(t 'Opción (0-%s): ' "${#codes[@]}")" option
    if [[ "$option" =~ ^[0-9]+$ ]] && [ "$option" -ge 1 ] && [ "$option" -le "${#codes[@]}" ]; then
        UT_LANG=${codes[$((option - 1))]}
        mkdir -p "$STATE_DIR" && echo "$UT_LANG" > "$STATE_DIR/idioma"
    fi
}
# Una línea del recuadro del título, con el texto centrado (para que una traducción más larga o más corta no lo rompa).
# El ancho es el que se ve: un emoji ocupa dos lugares (wc -L), también los que llevan el selector U+FE0F (🗂️, ⬆️)
box_line() {
    local LC_ALL=C.UTF-8 text=$1 width=66 w left vs fe0f=$'\xef\xb8\x8f'
    w=$(printf '%s' "$text" | LC_ALL=C.UTF-8 wc -L)
    vs=${text//[!$fe0f]/}
    w=$((w + ${#vs}))
    left=$(( (width - w) / 2 ))
    [ "$left" -lt 0 ] && left=0
    printf '║%*s%s%*s║' "$left" '' "$text" "$((width - left - w > 0 ? width - left - w : 0))" ''
}

# Traducciones: salen de idiomas/*.po (se cambian ahí y se corre "bash armar.sh"; guía en TRANSLATING.md)
UT_IDIOMAS=(en)
declare -A UT_TEXTOS=(
    ['en|No respondieron: %s→ se reintenta por IPv4']='No response from: %s→ retrying over IPv4'
    ['en|Por IPv4 respondieron todos']='Over IPv4 they all responded'
    ['en|Los servidores de Ubuntu no responden: buscando un espejo que funcione...']='Ubuntu'\''s servers are not responding: looking for a mirror that works...'
    ['en|¿Usar el espejo %s solo para esta actualización? (tus fuentes no se cambian)']='Use the mirror %s just for this update? (your sources are not changed)'
    ['en|Con el espejo respondieron todos (tus fuentes siguen siendo las oficiales)']='With the mirror they all responded (your sources are still the official ones)'
    ['en|No se encontró un espejo que responda']='No responding mirror was found'
    ['en|No se pudo leer: %s— lo de esos repositorios NO se actualiza ahora (prueba más tarde)']='Could not read: %s— those repositories are NOT updated now (try again later)'
    ['en|Transformación y Optimización Extrema']='Extreme Transformation and Optimization'
    ['en|Detectado:']='Detected:'
    ['en|Log activo:']='Active log:'
    ['en|No hay paquetes huérfanos']='No orphan packages'
    ['en|Quitados %s paquetes huérfanos']='Removed %s orphan packages'
    ['en|Las llaves de firma están viejas: se actualiza el llavero y se reintenta']='The signing keys are old: updating the keyring and retrying'
    ['en|Hay archivos que chocan con un paquete ("exists in filesystem")']='Some files clash with a package ("exists in filesystem")'
    ['en|Revisa el log (%s): suele ser un programa instalado a mano en /usr.']='Check the log (%s): it is usually a program installed by hand in /usr.'
    ['en|No se fuerza la instalación porque podría pisar archivos tuyos.']='The install is not forced because it could overwrite your files.'
    ['en|sin escritorio']='no desktop'
    ['en|Actualizando todo el sistema (pacman -Syu)...']='Updating the whole system (pacman -Syu)...'
    ['en|Paquetes huérfanos...']='Orphan packages...'
    ['en|Limpiando caché de paquetes (se guardan las 2 últimas versiones)...']='Cleaning the package cache (the last 2 versions are kept)...'
    ['en|Sin pacman-contrib: se omite (actívalo en la opción %s)']='No pacman-contrib: skipped (turn it on in option %s)'
    ['en|Apps Flatpak...']='Flatpak apps...'
    ['en|Flatpak no está instalado']='Flatpak is not installed'
    ['en|Programas instalados por fuera de los repositorios...']='Programs installed outside the repositories...'
    ['en|Sistema actualizado']='System updated'
    ['en|Se actualizó el kernel: reinicia antes de instalar drivers o conectar USB']='The kernel was updated: restart before installing drivers or plugging in USB devices'
    ['en|%s no tiene versiones para subir: se actualiza de forma continua (rolling).']='%s has no releases to upgrade to: it is updated continuously (rolling).'
    ['en|Con la opción 1 → 1 (Actualizar paquetes) siempre quedas en la última versión.']='With option 1 → 1 (Update packages) you always stay on the latest version.'
    ['en|Manjaro publica "versiones" que son solo una actualización grande: antes de hacerla conviene']='Manjaro publishes "releases" that are just a big update: before doing it, it'\''s best to'
    ['en|leer su anuncio en forum.manjaro.org (categoría Announcements → Stable Updates).']='read its announcement on forum.manjaro.org (Announcements → Stable Updates).'
    ['en|ACTUALIZAR SISTEMA']='UPDATE SYSTEM'
    ['en|Se ejecutará:']='This will run:'
    ['en|Quitar paquetes huérfanos']='Remove orphan packages'
    ['en|paccache -rk2 (limpia la caché, si está pacman-contrib)']='paccache -rk2 (cleans the cache, if pacman-contrib is there)'
    ['en|Actualizar las apps Flatpak, si está instalado']='Update Flatpak apps, if it is installed'
    ['en|Proton-GE y SysMonitorPro nuevos, y SeaMonkey, Android Studio y el tema GTK, si están']='New Proton-GE and SysMonitorPro, plus SeaMonkey, Android Studio and the GTK theme, if present'
    ['en|Manjaro: antes de actualizar conviene leer el anuncio de la versión en forum.manjaro.org']='Manjaro: before updating, it'\''s best to read the release announcement on forum.manjaro.org'
    ['en|Arch: si una actualización necesita un paso manual, se anuncia en archlinux.org/news']='Arch: if an update needs a manual step, it is announced at archlinux.org/news'
    ['en|¿Actualizar el sistema?']='Update the system?'
    ['en|%s está basado en Ubuntu: usa ubuntu-ultimate-tools.sh, que tiene todo.']='%s is based on Ubuntu: use ubuntu-ultimate-tools.sh, which has everything.'
    ['en|Aquí está disponible el menú de arranque (GRUB y EFI), que sirve en cualquier Linux.']='Here you get the boot menu (GRUB and EFI), which works on any Linux.'
    ['en|En %s está disponible el menú de arranque (GRUB y EFI), que sirve en']='On %s you get the boot menu (GRUB and EFI), which works on'
    ['en|Ubuntu, Debian, Arch, Manjaro, Fedora y openSUSE. El resto del script es para Arch.']='Ubuntu, Debian, Arch, Manjaro, Fedora and openSUSE. The rest of the script is for Arch.'
    ['en|¿Qué deseas hacer?']='What do you want to do?'
    ['en|🔧 ARRANQUE: reparar GRUB/EFI, orden y sistema por defecto, rescate desde USB']='🔧 BOOT: repair GRUB/EFI, boot order and default system, rescue from USB'
    ['en|💿 SISTEMAS Y USB: descargar ISOs, crear USB de instalación, Ventoy y Tails']='💿 SYSTEMS AND USB: download ISOs, make an install USB, Ventoy and Tails'
    ['en|🔌 Apagar / Reiniciar sistema']='🔌 Shut down / Restart'
    ['en|❌ Salir']='❌ Exit'
    ['en|Opción (0-%s): ']='Option (0-%s): '
    ['en|Opción inválida']='Invalid option'
    ['en|🔄 ACTUALIZAR SISTEMA (actualizar paquetes o subir de versión)']='🔄 UPDATE SYSTEM (update packages or upgrade the release)'
    ['en|🛡️ AUDITORÍA DE SEGURIDAD (Lynis, linaudit y registro)']='🛡️ SECURITY AUDIT (Lynis, linaudit and log)'
    ['en|📊 Información del sistema y hardware']='📊 System and hardware information'
    ['en|🚮 Eliminar aplicaciones preinstaladas']='🚮 Remove preinstalled apps'
    ['en|🧹 Quitar accesos directos (escritorio y panel)']='🧹 Remove shortcuts (desktop and panel)'
    ['en|📦 Instalar software opcional']='📦 Install optional software'
    ['en|💻 Instalar Alacritty (terminal GPU, con colores Tokyo Night)']='💻 Install Alacritty (GPU terminal, with Tokyo Night colors)'
    ['en|🎨 TEMA DEL ESCRITORIO: Tokyo Night completo (Plasma o GNOME)']='🎨 DESKTOP THEME: full Tokyo Night (Plasma or GNOME)'
    ['en|🩹 Deshacer optimizaciones / quitar programas']='🩹 Undo optimizations / remove programs'
    ['en|⏪ Revertir a la instalación original']='⏪ Revert to the original install'
    ['en|🔩 Configurar sistema (multilib, servidores, descargas en paralelo)']='🔩 Configure system (multilib, mirrors, parallel downloads)'
    ['en|🎮 GPU y drivers (NVIDIA/AMD/Intel)']='🎮 GPU and drivers (NVIDIA/AMD/Intel)'
    ['en|🐧 Kernel (linux, LTS, Zen; en Manjaro con mhwd-kernel)']='🐧 Kernel (linux, LTS, Zen; mhwd-kernel on Manjaro)'
    ['en|💾 Optimizar Memoria RAM (automático)']='💾 Optimize RAM (automatic)'
    ['en|🌐 Red, DNS y firmware']='🌐 Network, DNS and firmware'
    ['en|🔌 Periféricos: impresoras, escáneres, cámaras, Bluetooth, mandos...']='🔌 Peripherals: printers, scanners, cameras, Bluetooth, gamepads...'
    ['en|🔋 Energía y rendimiento']='🔋 Power and performance'
    ['en|🌐 Web del proyecto y repositorio (abre la web en el navegador)']='🌐 Project website and repository (opens the site in the browser)'
    ['en|Versión beta: los perfiles automáticos llegan en una próxima versión.']='Beta version: automatic profiles are coming in a future release.'
    ['en|AVISO ANTES DEL PRIMER USO']='NOTICE BEFORE FIRST USE'
    ['en|GNU AGPL-3.0']='GNU AGPL-3.0'
    ['en|Linux Ultimate Tools · Arch (beta)']='Linux Ultimate Tools · Arch (beta)'
    ['en|archivo LICENSE).']='LICENSE file).'
    ['en|es software libre bajo la licencia']='is free software under the'
    ['en|Puedes usarlo, estudiarlo, modificarlo y compartirlo. Si distribuyes una versión modificada,']='You can use it, study it, change it and share it. If you distribute a modified version,'
    ['en|o la ofreces como servicio en red, debes publicar su código con la misma licencia.']='or offer it as a network service, you must publish its code under the same license.'
    ['en|SIN GARANTÍA']='WITHOUT WARRANTY'
    ['en|Se ofrece']='It is provided'
    ['en|de ningún tipo (secciones 15 y 16 de la licencia).']='of any kind (sections 15 and 16 of the license).'
    ['en|Este script MODIFICA TU SISTEMA:']='This script CHANGES YOUR SYSTEM:'
    ['en|quita programas, cambia el arranque (GRUB),']='it removes programs, changes the boot loader (GRUB),'
    ['en|instala kernels y drivers... Casi todo se puede deshacer (opciones %s y %s del menú),']='installs kernels and drivers... Almost everything can be undone (menu options %s and %s),'
    ['en|pero conviene tener una copia de seguridad de tus archivos.']='but it'\''s wise to have a backup of your files.'
    ['en|Créditos y licencias de todo el software que usa: CREDITOS.md']='Credits and licenses of all the software it uses: CREDITOS.md'
    ['en|No necesitas aceptar la licencia para usar el script: esto solo confirma que entiendes lo que hace.']='You don'\''t need to accept the license to use the script: this only confirms you understand what it does.'
    ['en|Este aviso aparece una sola vez.']='This notice appears only once.'
    ['en|Para usarlo sin terminal interactiva (por ejemplo en servidores o tareas programadas),']='To use it without an interactive terminal (for example on servers or scheduled tasks),'
    ['en|agrega --entiendo después de leer este aviso.']='add --entiendo after reading this notice.'
    ['en|¿Entiendes y quieres continuar? (s/n):']='Do you understand and want to continue? (y/n):'
    ['en|De acuerdo: no se cambió nada. Puedes volver cuando quieras.']='OK: nothing was changed. Come back whenever you want.'
    ['en|Software libre con licencia GNU AGPL v3 o posterior, sin ninguna garantía.']='Free software under the GNU AGPL v3 or later, with no warranty.'
    ['en|Se necesitan permisos de administrador']='Administrator permissions are needed'
    ['en|modo arranque']='boot mode'
    ['en|%s arranca con systemd-boot, no con GRUB: esta opción no aplica']='%s boots with systemd-boot, not GRUB: this option doesn'\''t apply'
    ['en|GRUB no está instalado en %s']='GRUB is not installed on %s'
    ['en|No sé instalar paquetes en %s: hazlo con su gestor de paquetes']='I don'\''t know how to install packages on %s: use its package manager'
    ['en|Secure Boot está activo: el GRUB de %s no viene firmado y puede no arrancar']='Secure Boot is on: %s'\''s GRUB isn'\''t signed and may not boot'
    ['en|Desactiva Secure Boot en la BIOS, o firma GRUB (por ejemplo con sbctl).']='Turn off Secure Boot in the BIOS, or sign GRUB (for example with sbctl).'
    ['en|en un Live USB se repara con la opción 12 (las demás son para el sistema ya arrancado)']='on a Live USB you repair with option 12 (the others are for the booted system)'
    ['en|este equipo arranca en modo UEFI: GRUB va en la partición EFI (usa la 2 o la 3)']='this computer boots in UEFI mode: GRUB goes on the EFI partition (use 2 or 3)'
    ['en|este equipo arranca en modo BIOS (Legacy): no tiene partición EFI ni entradas UEFI']='this computer boots in BIOS (Legacy) mode: it has no EFI partition or UEFI entries'
    ['en|%s no usa GRUB (¿systemd-boot?)']='%s doesn'\''t use GRUB (systemd-boot?)'
    ['en|no aplica en este equipo']='doesn'\''t apply on this computer'
    ['en|ARRANQUE: GRUB Y EFI']='BOOT: GRUB AND EFI'
    ['en|Live USB · modo %s']='Live USB · %s mode'
    ['en|Buscando el sistema instalado en el disco...']='Looking for the system installed on the disk...'
    ['en|En el disco:']='On the disk:'
    ['en|Opción 12: repara su arranque automáticamente (monta todo, reinstala GRUB y el orden UEFI)']='Option 12: repairs its boot automatically (mounts everything, reinstalls GRUB and the UEFI order)'
    ['en|Las demás opciones también funcionan: entran a ese sistema y se aplican ahí']='The other options work too: they enter that system and apply there'
    ['en|No se encontró un sistema Linux instalado en los discos (opción 12 para ver las particiones)']='No installed Linux system was found on the disks (option 12 to see the partitions)'
    ['en|Desde el Live USB, trabajando sobre el sistema del disco: %s']='From the Live USB, working on the system on the disk: %s'
    ['en|UEFI (EFI en %s)']='UEFI (EFI at %s)'
    ['en|modo %s']='%s mode'
    ['en|GRUB: menú en %s · se regenera con %s']='GRUB: menu at %s · regenerated with %s'
    ['en|GRUB no está instalado (¿usas systemd-boot?): solo se muestra lo que sirve igual']='GRUB is not installed (using systemd-boot?): only what still works is shown'
    ['en|Las opciones en gris no se pueden usar en este equipo (elígelas para ver por qué)']='Grayed-out options can'\''t be used on this computer (pick one to see why)'
    ['en|Diagnóstico:']='Diagnosis:'
    ['en|DIAGNÓSTICO - Estado del arranque (y guardar un informe)']='DIAGNOSIS - Boot status (and save a report)'
    ['en|Reparar (con el sistema arrancado):']='Repair (with the system booted):'
    ['en|REPARACIÓN RÁPIDA - Reinstalar GRUB y regenerar el menú']='QUICK REPAIR - Reinstall GRUB and regenerate the menu'
    ['en|REPARACIÓN COMPLETA - EFI + paquetes de GRUB + reinstalación + orden UEFI']='FULL REPAIR - EFI + GRUB packages + reinstall + UEFI order'
    ['en|REPARACIÓN COMPLETA - Paquetes de GRUB + reinstalación en el disco + menú']='FULL REPAIR - GRUB packages + reinstall on the disk + menu'
    ['en|INSTALAR GRUB EN OTRO DISCO - Elegir en qué disco va el arranque']='INSTALL GRUB ON ANOTHER DISK - Choose which disk holds the boot loader'
    ['en|PARTICIÓN EFI - Verificar, reparar y ver espacio libre']='EFI PARTITION - Check, repair and see free space'
    ['en|Configurar el menú de arranque:']='Configure the boot menu:'
    ['en|SISTEMA POR DEFECTO - Qué arranca solo y cuánto espera el menú']='DEFAULT SYSTEM - What boots by itself and how long the menu waits'
    ['en|OTROS SISTEMAS - Detectar Windows y otras distros']='OTHER SYSTEMS - Detect Windows and other distros'
    ['en|ORDEN DE ARRANQUE UEFI - Qué arranca primero / solo la próxima vez']='UEFI BOOT ORDER - What boots first / only next time'
    ['en|PERSONALIZAR MENÚ - Ocultar entradas, orden, colores, fondo, parámetros']='CUSTOMIZE MENU - Hide entries, order, colors, background, parameters'
    ['en|ARRANQUE DETALLADO (verbose) - Activado: elige para restaurar la pantalla de carga']='VERBOSE BOOT - On: pick it to restore the splash screen'
    ['en|ARRANQUE DETALLADO (verbose) - Quitar la pantalla de carga (splash) para ver errores']='VERBOSE BOOT - Remove the splash screen to see errors'
    ['en|LIMPIAR EL MENÚ DE ARRANQUE DE LA BIOS (%s) - Quitar entradas de sistemas que ya no están']='CLEAN UP THE BIOS BOOT MENU (%s) - Remove entries of systems that are gone'
    ['en|Cuando el sistema NO arranca:']='When the system WON'\''T boot:'
    ['en|REPARAR EL SISTEMA DEL DISCO - Automático (chroot)']='REPAIR THE SYSTEM ON THE DISK - Automatic (chroot)'
    ['en|REPARAR DESDE LIVE USB - Automático (chroot): se usa desde el USB']='REPAIR FROM A LIVE USB - Automatic (chroot): used from the USB'
    ['en|GUÍA '\''grub>'\'' - Arrancar a mano desde el prompt de GRUB']=''\''grub>'\'' GUIDE - Boot by hand from the GRUB prompt'
    ['en|GUÍA '\''grub rescue>'\'' - Recuperar el menú de GRUB']=''\''grub rescue>'\'' GUIDE - Get the GRUB menu back'
    ['en|GUÍA LIVE USB - Reparación manual con comandos']='LIVE USB GUIDE - Manual repair with commands'
    ['en|Prepárate ANTES de que falle (con el sistema funcionando):']='Get ready BEFORE it fails (with the system working):'
    ['en|TARJETA DE RESCATE - Los comandos exactos de TU PC para '\''grub>'\'' y']='RESCUE CARD - The exact commands for YOUR PC for '\''grub>'\'' and'
    ['en|'\''grub rescue>'\'', para fotografiar y copiar al USB junto con el script']=''\''grub rescue>'\'', to photograph and copy to the USB along with the script'
    ['en|ARRANQUE DE RESPALDO UEFI - Que la PC arranque aunque la BIOS']='UEFI FALLBACK BOOT - So the PC boots even if the BIOS'
    ['en|pierda la entrada de tu sistema (actualización de BIOS, reseteo...)']='loses your system'\''s entry (BIOS update, reset...)'
    ['en|Pantalla negra o trabada al arrancar (driver de video):']='Black or frozen screen at boot (video driver):'
    ['en|VIDEO - Modo seguro (nomodeset), recompilar o quitar el driver de NVIDIA']='VIDEO - Safe mode (nomodeset), rebuild or remove the NVIDIA driver'
    ['en|Volver al Live USB (se desmonta el sistema del disco)']='Back to the Live USB (unmounts the system on the disk)'
    ['en|Volver al menú principal']='Back to the main menu'
    ['en|Opción:']='Option:'
    ['en|La opción %s no aplica: %s']='Option %s doesn'\''t apply: %s'
    ['en|Fecha: %s']='Date: %s'
    ['en|Sistema: %s · kernel en uso %s']='System: %s · running kernel %s'
    ['en|Familia: %s · GRUB: %s-* · menú: %s · regenerar: %s']='Family: %s · GRUB: %s-* · menu: %s · regenerate: %s'
    ['en|MODO DE ARRANQUE']='BOOT MODE'
    ['en|UEFI · Secure Boot: %s']='UEFI · Secure Boot: %s'
    ['en|BIOS (Legacy)']='BIOS (Legacy)'
    ['en|DISCOS Y PARTICIONES']='DISKS AND PARTITIONS'
    ['en|ESPACIO EN /boot']='SPACE ON /boot'
    ['en|KERNELS INSTALADOS']='INSTALLED KERNELS'
    ['en|Entradas de kernels en formato BLS (/boot/loader/entries)']='Kernel entries in BLS format (/boot/loader/entries)'
    ['en|GRUB no está instalado: el sistema usa systemd-boot']='GRUB is not installed: the system uses systemd-boot'
    ['en|GRUB NO está instalado']='GRUB is NOT installed'
    ['en|Entrada guardada: %s']='Saved entry: %s'
    ['en|GRUB ARRANCA WINDOWS POR DEFECTO: si el menú pasa rápido parece que la PC va directo a Windows']='GRUB BOOTS WINDOWS BY DEFAULT: if the menu goes by fast, the PC seems to go straight to Windows'
    ['en|Se arregla en el menú de arranque → 6 (sistema por defecto)']='Fix it in the boot menu → 6 (default system)'
    ['en|Configuración modificada por Grub Customizer']='Settings changed by Grub Customizer'
    ['en|MENÚ DE ARRANQUE']='BOOT MENU'
    ['en|ENTRADAS UEFI']='UEFI ENTRIES'
    ['en|WINDOWS ESTÁ PRIMERO en el orden de arranque de la placa: sin tocar nada arranca Windows']='WINDOWS IS FIRST in the motherboard'\''s boot order: if you touch nothing, Windows boots'
    ['en|Se arregla en el menú de arranque → 8 (orden UEFI). Windows suele volver a ponerse primero']='Fix it in the boot menu → 8 (UEFI order). Windows tends to put itself first again'
    ['en|al actualizarse: en la BIOS, Boot Option #1 = tu sistema lo deja fijo']='when it updates: in the BIOS, Boot Option #1 = your system makes it stick'
    ['en|PARTICIÓN EFI']='EFI PARTITION'
    ['en|Carpetas: %s(la de esta distro: %s)']='Folders: %s(this distro'\''s: %s)'
    ['en|No hay partición EFI montada (en /boot/efi, /efi ni /boot)']='No EFI partition is mounted (at /boot/efi, /efi or /boot)'
    ['en|DIAGNÓSTICO DEL ARRANQUE']='BOOT DIAGNOSIS'
    ['en|Informe guardado en: %s']='Report saved to: %s'
    ['en|sirve para pedir ayuda: compártelo si algo no arranca)']='useful when asking for help: share it if something won'\''t boot)'
    ['en|Presiona Enter para volver...']='Press Enter to go back...'
    ['en|REPARACIÓN RÁPIDA DE GRUB']='QUICK GRUB REPAIR'
    ['en|Reinstala GRUB y regenera el menú. Si no alcanza, usa la REPARACIÓN COMPLETA (3).']='Reinstalls GRUB and regenerates the menu. If that'\''s not enough, use the FULL REPAIR (3).'
    ['en|¿Reparar GRUB ahora?']='Repair GRUB now?'
    ['en|Reparando GRUB en modo UEFI (partición EFI en %s, carpeta %s)...']='Repairing GRUB in UEFI mode (EFI partition at %s, folder %s)...'
    ['en|La partición EFI no está montada (revisa la opción 5)']='The EFI partition is not mounted (check option 5)'
    ['en|No se pudo detectar el disco del sistema; usa la opción 4']='Couldn'\''t detect the system disk; use option 4'
    ['en|Reparando GRUB en modo BIOS (disco: /dev/%s)...']='Repairing GRUB in BIOS mode (disk: /dev/%s)...'
    ['en|Regenerando configuración (%s)...']='Regenerating the configuration (%s)...'
    ['en|GRUB reparado correctamente']='GRUB repaired successfully'
    ['en|La reparación tuvo errores: prueba la REPARACIÓN COMPLETA (opción 3)']='The repair had errors: try the FULL REPAIR (option 3)'
    ['en|INSTALAR GRUB EN OTRO DISCO']='INSTALL GRUB ON ANOTHER DISK'
    ['en|Este equipo arranca en modo UEFI: GRUB no se instala en un disco sino en la']='This computer boots in UEFI mode: GRUB isn'\''t installed on a disk but on the'
    ['en|partición EFI. Usa la REPARACIÓN RÁPIDA (2) o la COMPLETA (3).']='EFI partition. Use the QUICK REPAIR (2) or the FULL one (3).'
    ['en|Discos disponibles:']='Available disks:'
    ['en|Volver (o Enter)']='Back (or Enter)'
    ['en|Disco (ej: /dev/sda; el DISCO, no una partición como /dev/sda1):']='Disk (e.g. /dev/sda; the DISK, not a partition like /dev/sda1):'
    ['en|No se cambió nada']='Nothing was changed'
    ['en|%s no es un disco']='%s is not a disk'
    ['en|Esto instalará GRUB en %s']='This will install GRUB on %s'
    ['en|¿Confirmar?']='Confirm?'
    ['en|GRUB instalado en %s']='GRUB installed on %s'
    ['en|TUS COMANDOS (calculados para esta PC)']='YOUR COMMANDS (worked out for this PC)'
    ['en|Escribe estas líneas en '\''grub>'\'' y aparece el menú de siempre:']='Type these lines at '\''grub>'\'' and the usual menu appears:'
    ['en|O, para arrancar directo sin menú:']='Or, to boot straight away without the menu:'
    ['en|Escribe estas 4 líneas en '\''grub rescue>'\'':']='Type these 4 lines at '\''grub rescue>'\'':'
    ['en|el número de disco es calculado: si falla, prueba hd0, hd1, hd2...)']='the disk number is worked out: if it fails, try hd0, hd1, hd2...)'
    ['en|Sácales una foto, o guarda la tarjeta completa con la opción 16 (también al USB).']='Take a photo of them, or save the whole card with option 16 (to a USB too).'
    ['en|Si ya estás frente a '\''grub>'\'' en otra PC o no tienes la foto, sigue la guía de abajo.']='If you'\''re already at '\''grub>'\'' on another PC or don'\''t have the photo, follow the guide below.'
    ['en|ARRANQUE MANUAL DESDE '\''grub>'\''']='MANUAL BOOT FROM '\''grub>'\'''
    ['en|Desde ahí se puede arrancar escribiendo unos comandos.']='From there you can boot by typing a few commands.'
    ['en|autocompleta.']='autocompletes.'
    ['en|GUÍA PARA '\''grub rescue>'\''']='GUIDE FOR '\''grub rescue>'\'''
    ['en|archivos. Es un modo muy limitado: solo existen']='files. It'\''s a very limited mode: the only commands are'
    ['en|no puede buscar solo). Hay que decirle dónde está su carpeta.']='it can'\''t search on its own). You have to tell it where its folder is.'
    ['en|REPARACIÓN MANUAL DESDE LIVE USB']='MANUAL REPAIR FROM A LIVE USB'
    ['en|Sistemas en el disco:']='Systems on the disk:'
    ['en|¿Sobre cuál? (0 = volver):']='Which one? (0 = back):'
    ['en|%s) para usar la opción %s sobre ese sistema...']='%s) to use option %s on that system...'
    ['en|Entrando a']='Entering'
    ['en|Desmontando %s...']='Unmounting %s...'
    ['en|%s está cifrada. ¿Desbloquearla?']='%s is encrypted. Unlock it?'
    ['en|No se pudo desbloquear %s']='Couldn'\''t unlock %s'
    ['en|SISTEMA POR DEFECTO Y TIEMPO DEL MENÚ']='DEFAULT SYSTEM AND MENU TIMEOUT'
    ['en|No se pudo leer el menú de GRUB (%s)']='Couldn'\''t read the GRUB menu (%s)'
    ['en|Entradas del menú de arranque:']='Boot menu entries:'
    ['en|¿Cuál arranca por defecto? (Enter = no cambiar):']='Which one boots by default? (Enter = don'\''t change):'
    ['en|Por defecto: %s']='Default: %s'
    ['en|Segundos que espera el menú (actual: %s; 0 = no mostrarlo; Enter = no cambiar):']='Seconds the menu waits (now: %s; 0 = don'\''t show it; Enter = don'\''t change):'
    ['en|Escribe un número de segundos']='Type a number of seconds'
    ['en|El menú de GRUB espera %s segundos']='The GRUB menu waits %s seconds'
    ['en|DETECTAR OTROS SISTEMAS']='DETECT OTHER SYSTEMS'
    ['en|La detección de otros sistemas ya está activada']='Detection of other systems is already on'
    ['en|¿Desactivarla? (los otros sistemas desaparecerán del menú)']='Turn it off? (the other systems will disappear from the menu)'
    ['en|Detección de otros sistemas desactivada']='Detection of other systems turned off'
    ['en|Desde GRUB 2.06, muchas distros (Ubuntu, Debian, Arch...) no buscan otros sistemas por seguridad.']='Since GRUB 2.06, many distros (Ubuntu, Debian, Arch...) don'\''t look for other systems, for security.'
    ['en|Al activarlo, aparecerán en el menú de arranque.']='Once on, they'\''ll show up in the boot menu.'
    ['en|¿Activar la detección de otros sistemas?']='Turn on detection of other systems?'
    ['en|Buscando otros sistemas...']='Looking for other systems...'
    ['en|Encontrados:']='Found:'
    ['en|No se encontró otro sistema (si está en otro disco, conéctalo y vuelve a intentarlo)']='No other system found (if it'\''s on another disk, connect it and try again)'
    ['en|Detección activada']='Detection turned on'
    ['en|Si el menú no aparece al encender, usa la opción 6 para darle unos segundos']='If the menu doesn'\''t show at power-on, use option 6 to give it a few seconds'
    ['en|ORDEN DE ARRANQUE UEFI']='UEFI BOOT ORDER'
    ['en|Este equipo arranca en modo BIOS (Legacy): el orden se cambia en la BIOS']='This computer boots in BIOS (Legacy) mode: the order is changed in the BIOS'
    ['en|No se pudieron leer las entradas UEFI']='Couldn'\''t read the UEFI entries'
    ['en|Entradas de arranque (orden actual: %s):']='Boot entries (current order: %s):'
    ['en|Volver sin cambiar nada']='Back without changing anything'
    ['en|Entrada:']='Entry:'
    ['en|Ponerla primera (siempre)']='Put it first (always)'
    ['en|Arrancarla solo la próxima vez (p. ej. entrar a Windows una vez)']='Boot it only next time (e.g. go into Windows once)'
    ['en|Primero: %s (orden: %s)']='First: %s (order: %s)'
    ['en|El próximo arranque será: %s']='The next boot will be: %s'
    ['en|¿Reiniciar ahora?']='Restart now?'
    ['en|LIMPIAR EL MENÚ DE ARRANQUE DE LA BIOS (%s)']='CLEAN UP THE BIOS BOOT MENU (%s)'
    ['en|Este equipo arranca en modo BIOS (Legacy): no tiene entradas UEFI']='This computer boots in BIOS (Legacy) mode: it has no UEFI entries'
    ['en|Cada sistema que instalas agrega su entrada a ese menú; al borrarlo, la entrada queda.']='Every system you install adds its entry to that menu; when you delete it, the entry stays.'
    ['en|Aquí se quitan las que ya no sirven. No se tocan: la de este sistema, la de Windows ni las']='Here you remove the ones that are no longer any use. Left alone: this system'\''s, Windows'\'' and the'
    ['en|que agrega la placa sola (discos, USB, '\''Enter Setup'\'').']='ones the motherboard adds by itself (disks, USB, '\''Enter Setup'\'').'
    ['en|con esta arrancaste ahora: se queda)']='you booted with this one: it stays)'
    ['en|Windows: se queda)']='Windows: it stays)'
    ['en|No hay entradas para quitar']='There are no entries to remove'
    ['en|Marca las entradas que quieres QUITAR']='Tick the entries you want to REMOVE'
    ['en|Menú de arranque de la BIOS (%s)']='BIOS boot menu (%s)'
    ['en|¿Quitar %s entrada(s) del menú de arranque?']='Remove %s entry(ies) from the boot menu?'
    ['en|Respaldo de la lista: %s']='Backup of the list: %s'
    ['en|Quitada: %s']='Removed: %s'
    ['en|No se pudo quitar: %s']='Couldn'\''t remove: %s'
    ['en|¿Borrar también la carpeta %s de la partición EFI? (queda una copia en el respaldo)']='Also delete the %s folder from the EFI partition? (a copy stays in the backup)'
    ['en|Carpeta borrada: %s (copia en %s.%s.tar.gz)']='Folder deleted: %s (copy at %s.%s.tar.gz)'
    ['en|Listo: la próxima vez que abras el menú de arranque (%s) ya no aparecen']='Done: next time you open the boot menu (%s) they won'\''t be there'
    ['en|No hay partición EFI montada en /boot/efi, /efi ni /boot (¿el equipo arranca en modo BIOS?)']='No EFI partition mounted at /boot/efi, /efi or /boot (does the computer boot in BIOS mode?)'
    ['en|Partición EFI: %s']='EFI partition: %s'
    ['en|Sistemas registrados en ella:']='Systems registered on it:'
    ['en|Windows con '\''inicio rápido'\'' o un apagado brusco pueden dañarla y dejar GRUB sin arrancar']='Windows with '\''fast startup'\'' or a hard power-off can damage it and leave GRUB unable to boot'
    ['en|¿Verificar y reparar la partición EFI? (se desmonta unos segundos)']='Check and repair the EFI partition? (it'\''s unmounted for a few seconds)'
    ['en|Partición EFI sin errores']='EFI partition has no errors'
    ['en|Partición EFI reparada']='EFI partition repaired'
    ['en|Quedaron errores en la partición EFI (código %s)']='Errors remain on the EFI partition (code %s)'
    ['en|Regenerando el menú de GRUB...']='Regenerating the GRUB menu...'
    ['en|Falló %s (código %s). El menú de arranque anterior sigue intacto.']='%s failed (code %s). The previous boot menu is untouched.'
    ['en|Últimas líneas del error:']='Last lines of the error:'
    ['en|Grub Customizer cambió los scripts de /etc/grub.d: suele ser la causa de este error.']='Grub Customizer changed the scripts in /etc/grub.d: that'\''s usually the cause of this error.'
    ['en|Deshazlo en: opción %s → 9 (Personalizar menú) → 7']='Undo it at: option %s → 9 (Customize menu) → 7'
    ['en|Los otros sistemas ya aparecen primero. ¿Volver a mostrar %s primero?']='The other systems already come first. Show %s first again?'
    ['en|%s vuelve a estar primero en el menú']='%s is first in the menu again'
    ['en|¿Mostrar Windows y los otros sistemas ANTES que %s en el menú?']='Show Windows and the other systems BEFORE %s in the menu?'
    ['en|Los otros sistemas aparecen primero (%s sigue arrancando por defecto; cámbialo con la opción 6)']='The other systems come first (%s still boots by default; change it with option 6)'
    ['en|GRUB recuerda el último sistema elegido. ¿Desactivarlo?']='GRUB remembers the last system chosen. Turn that off?'
    ['en|GRUB arrancará siempre la entrada por defecto (opción 6)']='GRUB will always boot the default entry (option 6)'
    ['en|¿Que GRUB arranque solo el último sistema que elegiste en el menú?']='Have GRUB boot the last system you chose in the menu?'
    ['en|GRUB recordará el último sistema elegido']='GRUB will remember the last system chosen'
    ['en|El arranque ya es detallado (no hay pantalla de carga ni quiet)']='Boot is already verbose (no splash screen or quiet)'
    ['en|Se quita:']='Removed:'
    ['en|Arranque detallado activado: al reiniciar vas a ver cada paso y los errores, sin pantalla de carga']='Verbose boot on: when you restart you'\''ll see each step and the errors, with no splash screen'
    ['en|Si el arranque se queda trabado, la última línea es la pista de qué falla (sácale una foto).']='If the boot gets stuck, the last line is the clue to what fails (take a photo of it).'
    ['en|Para restaurar la pantalla de carga: esta misma opción.']='To restore the splash screen: this same option.'
    ['en|Pantalla de carga restaurada: el arranque vuelve a como estaba']='Splash screen restored: the boot is back to how it was'
    ['en|ARRANQUE DETALLADO (verbose)']='VERBOSE BOOT'
    ['en|Muchas distros arrancan con una pantalla de carga decorada (splash, la dibuja Plymouth) y en']='Many distros boot with a decorated loading screen (splash, drawn by Plymouth) and in'
    ['en|modo silencioso (quiet): eso tapa los errores. En arranque detallado ves cada paso y cada fallo.']='quiet mode: that hides the errors. With verbose boot you see every step and every failure.'
    ['en|La pantalla de carga se puede restaurar cuando quieras desde esta misma opción.']='You can restore the splash screen whenever you want from this same option.'
    ['en|Parámetros ahora:']='Parameters now:'
    ['en|Solo para un arranque: en el menú de GRUB pulsa '\''e'\'', borra '\''quiet splash'\'' y pulsa Ctrl+X;']='For one boot only: in the GRUB menu press '\''e'\'', delete '\''quiet splash'\'' and press Ctrl+X;'
    ['en|en Ubuntu también puedes pulsar Esc mientras se ve el logo.']='on Ubuntu you can also press Esc while the logo shows.'
    ['en|Estado:']='Status:'
    ['en|arranque detallado activado']='verbose boot on'
    ['en|lo cambió el script)']='changed by the script)'
    ['en|¿Restaurar la pantalla de carga (splash) y el arranque silencioso?']='Restore the splash screen and quiet boot?'
    ['en|arranque con pantalla de carga (como viene de fábrica)']='boot with splash screen (factory default)'
    ['en|¿Activar el arranque detallado (quitar la pantalla de carga)?']='Turn on verbose boot (remove the splash screen)?'
    ['en|El modo seguro de video ya está activado']='Safe video mode is already on'
    ['en|Modo seguro de video activado: arranca con video básico, sin el driver de la placa']='Safe video mode on: boots with basic video, without the graphics card driver'
    ['en|La imagen puede verse con baja resolución y sin aceleración: es para poder entrar y arreglar el driver.']='The picture may look low-resolution and unaccelerated: it'\''s so you can get in and fix the driver.'
    ['en|Cuando esté arreglado, quítalo desde esta misma opción.']='Once it'\''s fixed, remove it from this same option.'
    ['en|Modo seguro de video quitado: vuelve a arrancar con el driver de la placa']='Safe video mode removed: boots with the graphics card driver again'
    ['en|Rearmando el initramfs de los kernels...']='Rebuilding the kernels'\'' initramfs...'
    ['en|Kernel %s']='Kernel %s'
    ['en|Faltan los encabezados (headers) de %s: no se puede compilar para ese kernel']='The headers for %s are missing: can'\''t build for that kernel'
    ['en|Tu driver viene ya armado para cada kernel (paquetes linux-modules-nvidia): no se compila.']='Your driver comes prebuilt for each kernel (linux-modules-nvidia packages): nothing to build.'
    ['en|Si con un kernel nuevo no arranca, elige el anterior (menú de arranque → 6) o quita el driver (opción 3).']='If it won'\''t boot with a new kernel, pick the previous one (boot menu → 6) or remove the driver (option 3).'
    ['en|Tu driver viene armado para el kernel de Arch (nvidia / nvidia-open): no se compila.']='Your driver comes built for the Arch kernel (nvidia / nvidia-open): nothing to build.'
    ['en|Tiene que ser de la misma actualización que el kernel: se arregla con '\''sudo pacman -Syu'\''']='It has to come from the same update as the kernel: '\''sudo pacman -Syu'\'' fixes it'
    ['en|con el sistema arrancado (con nomodeset), o quitando el driver (opción 3).']='with the system booted (with nomodeset), or by removing the driver (option 3).'
    ['en|No encontré cómo recompilar el driver en %s (ni akmods ni DKMS).']='I couldn'\''t find how to rebuild the driver on %s (neither akmods nor DKMS).'
    ['en|Arráncalo con el modo seguro de video (opción 1) y reinstala el driver desde el sistema.']='Boot it with safe video mode (option 1) and reinstall the driver from the system.'
    ['en|Driver de NVIDIA compilado para %s kernel(s)']='NVIDIA driver built for %s kernel(s)'
    ['en|Compilado para %s kernel(s); falló en %s (si no arranca: modo seguro de video o quitar el driver)']='Built for %s kernel(s); failed on %s (if it won'\''t boot: safe video mode or remove the driver)'
    ['en|No hay paquetes del driver de NVIDIA instalados']='No NVIDIA driver packages are installed'
    ['en|Se quitan:']='To be removed:'
    ['en|¿Quitar el driver de NVIDIA? El equipo va a usar el driver libre (nouveau); después lo puedes volver a instalar']='Remove the NVIDIA driver? The computer will use the free driver (nouveau); you can reinstall it later'
    ['en|No sé quitar paquetes en %s']='I don'\''t know how to remove packages on %s'
    ['en|Desactivado %s (queda como %s.desactivado-ultimate-tools)']='Disabled %s (kept as %s.desactivado-ultimate-tools)'
    ['en|Driver de NVIDIA quitado: al reiniciar usa el driver libre (nouveau)']='NVIDIA driver removed: after a restart it uses the free driver (nouveau)'
    ['en|El modo seguro de video sigue activado: si arranca bien, quítalo (opción 1) para tener la resolución completa.']='Safe video mode is still on: if it boots fine, remove it (option 1) to get full resolution.'
    ['en|VIDEO: PANTALLA NEGRA O TRABADA AL ARRANCAR']='VIDEO: BLACK OR FROZEN SCREEN AT BOOT'
    ['en|Suele pasar con el driver de la placa de video, sobre todo NVIDIA después de actualizar el kernel:']='It usually happens with the graphics card driver, especially NVIDIA after a kernel update:'
    ['en|el driver no se armó para el kernel nuevo y la pantalla queda negra o trabada.']='the driver wasn'\''t built for the new kernel and the screen stays black or frozen.'
    ['en|Para un solo arranque: en el menú de GRUB pulsa '\''e'\'', agrega '\''nomodeset'\'' al final de la línea']='For one boot only: in the GRUB menu press '\''e'\'', add '\''nomodeset'\'' at the end of the line'
    ['en|que empieza con '\''linux'\'' y pulsa Ctrl+X.']='that starts with '\''linux'\'' and press Ctrl+X.'
    ['en|Driver de NVIDIA instalado: no']='NVIDIA driver installed: no'
    ['en|Quitar el modo seguro de video (volver a usar el driver de la placa)']='Remove safe video mode (use the graphics card driver again)'
    ['en|Modo seguro de video (nomodeset): arrancar con video básico para poder entrar']='Safe video mode (nomodeset): boot with basic video so you can get in'
    ['en|Modo seguro de video  (no aplica: el sistema no usa GRUB)']='Safe video mode  (doesn'\''t apply: the system doesn'\''t use GRUB)'
    ['en|Recompilar el driver de NVIDIA para los kernels instalados (%s)']='Rebuild the NVIDIA driver for the installed kernels (%s)'
    ['en|Quitar el driver de NVIDIA y volver al driver libre (nouveau)']='Remove the NVIDIA driver and go back to the free driver (nouveau)'
    ['en|Recompilar el driver de NVIDIA  (no hay driver de NVIDIA instalado)']='Rebuild the NVIDIA driver  (no NVIDIA driver installed)'
    ['en|Quitar el driver de NVIDIA  (no hay driver de NVIDIA instalado)']='Remove the NVIDIA driver  (no NVIDIA driver installed)'
    ['en|Volver']='Back'
    ['en|Sin GRUB no se puede agregar nomodeset desde aquí']='Without GRUB, nomodeset can'\''t be added from here'
    ['en|¿Quitar el modo seguro de video?']='Remove safe video mode?'
    ['en|¿Activar el modo seguro de video (nomodeset)?']='Turn on safe video mode (nomodeset)?'
    ['en|No hay driver de NVIDIA instalado']='No NVIDIA driver installed'
    ['en|¿Recompilar el driver de NVIDIA para cada kernel instalado?']='Rebuild the NVIDIA driver for each installed kernel?'
    ['en|Parámetros actuales:']='Current parameters:'
    ['en|Arranque detallado (verbose): quitar la pantalla de carga para ver errores']='Verbose boot: remove the splash screen to see errors'
    ['en|Restaurar la pantalla de carga y el arranque silencioso (como estaba, o '\''quiet splash'\'')']='Restore the splash screen and quiet boot (as it was, or '\''quiet splash'\'')'
    ['en|Escribirlos a mano']='Type them by hand'
    ['en|Quitar el modo seguro de video (nomodeset)']='Remove safe video mode (nomodeset)'
    ['en|Modo seguro de video (nomodeset): para la pantalla negra por el driver de video']='Safe video mode (nomodeset): for the black screen caused by the video driver'
    ['en|Parámetros del kernel: %s (se aplican al reiniciar)']='Kernel parameters: %s (applied on restart)'
    ['en|PERSONALIZAR MENÚ DE GRUB']='CUSTOMIZE THE GRUB MENU'
    ['en|Así se ve ahora el menú:']='This is how the menu looks now:'
    ['en|Grub Customizer modificó este menú: usa la opción 7 para deshacerlo.']='Grub Customizer changed this menu: use option 7 to undo it.'
    ['en|Ocultar o mostrar entradas: marca cada una (kernels, Windows, memtest...)']='Hide or show entries: tick each one (kernels, Windows, memtest...)'
    ['en|Orden: otros sistemas (Windows...) antes o después de %s']='Order: other systems (Windows...) before or after %s'
    ['en|Recordar el último sistema elegido']='Remember the last system chosen'
    ['en|Apariencia: colores, imagen de fondo y resolución']='Look: colors, background image and resolution'
    ['en|Parámetros de arranque del kernel']='Kernel boot parameters'
    ['en|Restaurar el menú original (deshace los cambios de este script)']='Restore the original menu (undoes this script'\''s changes)'
    ['en|Deshacer los cambios de Grub Customizer']='Undo Grub Customizer'\''s changes'
    ['en|Qué arranca por defecto y cuánto espera el menú: opción 6 del menú de GRUB']='What boots by default and how long the menu waits: option 6 of the GRUB menu'
    ['en|Opción (0-7):']='Option (0-7):'
    ['en|rEFInd quitado']='rEFInd removed'
    ['en|REPARACIÓN COMPLETA DEL ARRANQUE']='FULL BOOT REPAIR'
    ['en|Se hará, en orden:']='This will be done, in order:'
    ['en|Verificar y reparar la partición EFI']='Check and repair the EFI partition'
    ['en|Reinstalar los paquetes de GRUB: %s']='Reinstall the GRUB packages: %s'
    ['en|Regenerar el menú de arranque']='Regenerate the boot menu'
    ['en|Poner %s primero en el orden de arranque UEFI']='Put %s first in the UEFI boot order'
    ['en|Arranque de respaldo UEFI (se pregunta; si ya está, se actualiza)']='UEFI fallback boot (asks first; if it'\''s already there, it'\''s updated)'
    ['en|Comprobar el resultado y actualizar la tarjeta de rescate']='Check the result and update the rescue card'
    ['en|Para un sistema que NO arranca, usa la opción 12 desde un Live USB']='For a system that WON'\''T boot, use option 12 from a Live USB'
    ['en|¿Empezar la reparación completa?']='Start the full repair?'
    ['en|rEFInd está instalado y puede tapar a GRUB. ¿Quitarlo?']='rEFInd is installed and may hide GRUB. Remove it?'
    ['en|%s/%s] Partición EFI...']='%s/%s] EFI partition...'
    ['en|%s/%s] Reinstalando los paquetes de GRUB...']='%s/%s] Reinstalling the GRUB packages...'
    ['en|No sé qué paquetes de GRUB usa %s: se reinstala solo GRUB']='I don'\''t know which GRUB packages %s uses: only GRUB is reinstalled'
    ['en|%s/%s] Reinstalando GRUB...']='%s/%s] Reinstalling GRUB...'
    ['en|No se pudo detectar el disco del sistema (usa la opción 4)']='Couldn'\''t detect the system disk (use option 4)'
    ['en|%s/%s] Regenerando el menú...']='%s/%s] Regenerating the menu...'
    ['en|%s/%s] Orden de arranque UEFI...']='%s/%s] UEFI boot order...'
    ['en|%s/%s] Arranque de respaldo UEFI...']='%s/%s] UEFI fallback boot...'
    ['en|Si la BIOS pierde la entrada de %s (al actualizarla o resetearla), la PC no arranca.']='If the BIOS loses %s'\''s entry (when updated or reset), the PC won'\''t boot.'
    ['en|El arranque de respaldo lo evita: arranca igual por la ruta de emergencia.']='The fallback boot prevents that: it still boots through the emergency path.'
    ['en|¿Instalar el arranque de respaldo? (recomendado)']='Install the fallback boot? (recommended)'
    ['en|La ruta de respaldo la usa otro sistema: no se toca (opción 17 para más detalles)']='Another system uses the fallback path: it'\''s left alone (option 17 for details)'
    ['en|%s/%s] Comprobando...']='%s/%s] Checking...'
    ['en|El menú de GRUB tiene %s entradas']='The GRUB menu has %s entries'
    ['en|El menú de GRUB quedó vacío']='The GRUB menu ended up empty'
    ['en|No hay entrada UEFI de %s (carpeta %s)']='There'\''s no UEFI entry for %s (folder %s)'
    ['en|Tarjeta de rescate actualizada (%s)']='Rescue card updated (%s)'
    ['en|Consejo: genera tu tarjeta de rescate (opción 16) para estar preparado si falla otra vez']='Tip: make your rescue card (option 16) to be ready if it fails again'
    ['en|Reparación completa terminada sin errores']='Full repair finished with no errors'
    ['en|Pasos con problemas: %s. Detalles en: %s']='Steps with problems: %s. Details in: %s'
    ['en|TARJETA DE RESCATE DE ESTA PC']='RESCUE CARD FOR THIS PC'
    ['en|Esto es un Live USB: la tarjeta se genera desde tu sistema instalado, cuando arranca bien']='This is a Live USB: the card is made from your installed system, when it boots fine'
    ['en|Si tu sistema no arranca, usa la opción 12.']='If your system won'\''t boot, use option 12.'
    ['en|No se pudieron leer los datos del arranque (¿falta %s?). Usa el diagnóstico (opción 1)']='Couldn'\''t read the boot data (is %s missing?). Use the diagnosis (option 1)'
    ['en|Presiona Enter para ver la tarjeta...']='Press Enter to see the card...'
    ['en|Guardada en: %s']='Saved to: %s'
    ['en|Copia en la partición EFI: %s']='Copy on the EFI partition: %s'
    ['en|¿Copiar la tarjeta y este script a un USB?']='Copy the card and this script to a USB?'
    ['en|%s ya instala y mantiene su arranque de respaldo: no hace falta nada']='%s already installs and maintains its fallback boot: nothing needed'
    ['en|Arranque de respaldo repuesto por %s']='Fallback boot restored by %s'
    ['en|El paquete %s no puso la ruta de respaldo: revisa la partición EFI (opción 5)']='The %s package didn'\''t set up the fallback path: check the EFI partition (option 5)'
    ['en|El arranque de respaldo ya estaba puesto: se actualizó']='The fallback boot was already in place: it was updated'
    ['en|%s ya puso su arranque de respaldo: no hace falta nada']='%s already set up its fallback boot: nothing needed'
    ['en|La ruta de respaldo la tiene Windows (una copia de su cargador).']='Windows holds the fallback path (a copy of its loader).'
    ['en|Si la PC va directo a Windows aunque elijas %s en el menú de la BIOS (%s),']='If the PC goes straight to Windows even when you pick %s in the BIOS menu (%s),'
    ['en|la placa ignora esa entrada y solo arranca esta ruta: poner GRUB ahí lo resuelve.']='the motherboard ignores that entry and only boots this path: putting GRUB there fixes it.'
    ['en|Windows sigue arrancando igual: desde el menú de GRUB y con su propia entrada']='Windows still boots just the same: from the GRUB menu and with its own entry'
    ['en|«Windows Boot Manager»), que no se toca. Se guarda una copia para volver atrás (opción 2).']='«Windows Boot Manager»), which is left alone. A copy is kept to go back (option 2).'
    ['en|¿Poner el arranque de %s en la ruta de respaldo?']='Put %s'\''s boot on the fallback path?'
    ['en|No se pudo guardar la copia: no se cambió nada']='Couldn'\''t save the copy: nothing was changed'
    ['en|La ruta de respaldo ya tiene el arranque de otro sistema (otra distro o un programa).']='The fallback path already has another system'\''s boot (another distro or a program).'
    ['en|¿Reemplazarlo por el de %s? (se guarda una copia para volver atrás)']='Replace it with %s'\''s? (a copy is kept to go back)'
    ['en|Arranque de respaldo instalado en la ruta de respaldo EFI/BOOT (se actualiza solo con cada actualización de GRUB)']='Fallback boot installed on the EFI/BOOT fallback path (updates itself with every GRUB update)'
    ['en|En %s no se actualiza solo: vuelve a usar esta opción después de actualizar GRUB']='On %s it doesn'\''t update itself: use this option again after updating GRUB'
    ['en|No se pudo instalar el arranque de respaldo (¿falta la carpeta EFI/%s? Prueba la reparación completa)']='Couldn'\''t install the fallback boot (is the EFI/%s folder missing? Try the full repair)'
    ['en|El arranque de respaldo no lo puso este script: no se toca']='This script didn'\''t set up the fallback boot: it'\''s left alone'
    ['en|¿Quitar el arranque de respaldo?']='Remove the fallback boot?'
    ['en|Se restauró el arranque de respaldo que había antes']='The previous fallback boot was restored'
    ['en|Arranque de respaldo quitado']='Fallback boot removed'
    ['en|ARRANQUE DE RESPALDO UEFI']='UEFI FALLBACK BOOT'
    ['en|Este equipo arranca en modo BIOS (Legacy): esto es solo para UEFI']='This computer boots in BIOS (Legacy) mode: this is only for UEFI'
    ['en|En BIOS, GRUB vive en el propio disco y no depende de entradas del firmware.']='With BIOS, GRUB lives on the disk itself and doesn'\''t depend on firmware entries.'
    ['en|Estado: INSTALADO (lo puso este script)']='Status: INSTALLED (set up by this script)'
    ['en|Estado: INSTALADO por %s']='Status: INSTALLED by %s'
    ['en|Estado: no hay arranque de respaldo']='Status: no fallback boot'
    ['en|Estado: la ruta de respaldo es de Windows']='Status: the fallback path belongs to Windows'
    ['en|Estado: la ruta de respaldo tiene el arranque de otro sistema']='Status: the fallback path has another system'\''s boot'
    ['en|Partición EFI: %s · carpeta de %s: EFI/%s']='EFI partition: %s · %s'\''s folder: EFI/%s'
    ['en|Quitarlo (vuelve a como estaba)']='Remove it (back to how it was)'
    ['en|Opción (0-2):']='Option (0-2):'
    ['en|↩️ Volver']='↩️ Back'
    ['en|Hecho en Argentina por Oldtheone']='Made in Argentina by Oldtheone'
    ['en|🎄 ¡Feliz Nochebuena! Que la pases lindo con los tuyos']='🎄 Merry Christmas Eve! Enjoy it with your loved ones'
    ['en|🎄 ¡Feliz Navidad!']='🎄 Merry Christmas!'
    ['en|🥂 ¡Feliz fin de año! Que el %s venga con todo']='🥂 Happy New Year'\''s Eve! May %s be a great one'
    ['en|🎆 ¡Feliz Año Nuevo %s!']='🎆 Happy New Year %s!'
    ['en|🇦🇷 ¡Feliz 9 de Julio, Día de la Independencia Argentina!']='🇦🇷 Happy July 9th, Argentina'\''s Independence Day!'
    ['en|🇦🇷 2 de Abril: homenaje a los veteranos y caídos en Malvinas · Las Malvinas son argentinas']='🇦🇷 April 2nd: tribute to the veterans and the fallen of the Malvinas · The Malvinas are Argentine'
    ['en|🧉 ¡Feliz Día Nacional del Mate! Guarda que no se hierva el agua']='🧉 Happy National Mate Day! Don'\''t let the water boil'
    ['en|🇦🇷 ¡Feliz 25 de Mayo!']='🇦🇷 Happy May 25th!'
    ['en|🇦🇷 Homenaje al Gral. Martín Miguel de Güemes']='🇦🇷 Tribute to General Martín Miguel de Güemes'
    ['en|🇦🇷 Día de la Bandera · Homenaje al Gral. Manuel Belgrano']='🇦🇷 Flag Day · Tribute to General Manuel Belgrano'
    ['en|🇦🇷 Homenaje al Gral. José de San Martín']='🇦🇷 Tribute to General José de San Martín'
    ['en|🇦🇷 Día de la Soberanía Nacional']='🇦🇷 National Sovereignty Day'
    ['en|🇦🇷 24 de Marzo: Día Nacional de la Memoria por la Verdad y la Justicia']='🇦🇷 March 24th: National Day of Remembrance for Truth and Justice'
    ['en|¡Gracias por usar Linux Ultimate Tools!']='Thanks for using Linux Ultimate Tools!'
    ['en|¡Nos vemos! Que la PC te ande joya']='See you! May your PC run great'
    ['en|¡Chau, che! Cualquier cosa, acá estamos']='Bye, che! We'\''re here if you need anything'
    ['en|¡Listo! Andá a cebarte unos mates, que la compu quedó al día']='Done! Go brew yourself some mate, the computer is up to date'
    ['en|¡Hasta la próxima! No te olvides de apagar la pava']='Until next time! Don'\''t forget to turn off the kettle'
    ['en|¡Nos vemos! Que la PC vuele']='See you! May your PC fly'
    ['en|¡Abrazo grande! Volvé cuando quieras']='Big hug! Come back anytime'
    ['en|¡Feliz Navidad! 🎄 Gracias por usar Linux Ultimate Tools']='Merry Christmas! 🎄 Thanks for using Linux Ultimate Tools'
    ['en|¡Feliz %s! 🥂 Nos vemos el año que viene']='Happy %s! 🥂 See you next year'
    ['en|¡Feliz Año Nuevo %s! 🎆 Que sea un gran año']='Happy New Year %s! 🎆 Make it a great one'
    ['en|¿Te sirvió? Dale una ⭐ en %s']='Found it useful? Give it a ⭐ at %s'
    ['en|La ventana se cierra sola en unos segundos (Enter para cerrarla ya)']='This window closes by itself in a few seconds (Enter to close it now)'
    ['en|Presiona Enter para continuar...']='Press Enter to continue...'
    ['en|sí (ya confirmado)']='yes (already confirmed)'
    ['en|no (modo automático)']='no (automatic mode)'
    ['en|%s (s/n, 0 = volver al menú):']='%s (y/n, 0 = back to the menu):'
    ['en|Volviendo al menú (lo que ya se hizo queda hecho)']='Back to the menu (what was already done stays done)'
    ['en|Se liberaron %s']='Freed %s'
    ['en|%s (código %s). Detalles en: %s']='%s (code %s). Details in: %s'
    ['en|Motivo:']='Reason:'
    ['en|Listo en %s']='Done in %s'
    ['en|Flathub: primero sale qué se descarga y cuánto pesa, después el avance.']='Flathub: first it shows what is downloaded and how big it is, then the progress.'
    ['en|La primera vez también baja la base que usa la app (puede pesar varios cientos de MB).']='The first time it also downloads the runtime the app uses (it can be several hundred MB).'
    ['en|Proton-GE:']='Proton-GE:'
    ['en|Proton-GE quedó como estaba']='Proton-GE was left as it was'
    ['en|%s: ahora se actualiza solo (%s)']='%s: now updates by itself (%s)'
    ['en|%s: se actualiza solo desde su menú (%s)']='%s: updates by itself from its menu (%s)'
    ['en|SysMonitorPro: no se pudo consultar su repositorio']='SysMonitorPro: its repository could not be checked'
    ['en|SysMonitorPro al día']='SysMonitorPro is up to date'
    ['en|SysMonitorPro actualizado']='SysMonitorPro updated'
    ['en|No se pudo actualizar SysMonitorPro']='SysMonitorPro could not be updated'
    ['en|Tema Tokyo Night GTK: no se pudo consultar su repositorio']='Tokyo Night GTK theme: its repository could not be checked'
    ['en|Tema Tokyo Night GTK: desde ahora se avisa cuando salga una versión nueva']='Tokyo Night GTK theme: from now on you'\''ll be told when a new version comes out'
    ['en|Tema Tokyo Night GTK: hay una versión nueva. Se arma de nuevo en la opción %s']='Tokyo Night GTK theme: there is a new version. It is rebuilt in option %s'
    ['en|Tema Tokyo Night GTK al día']='Tokyo Night GTK theme is up to date'
    ['en|Kernel de kernel.org %s: no se pudo consultar si hay uno nuevo']='kernel.org kernel %s: could not check for a newer one'
    ['en|Kernel de kernel.org: salió el %s (tienes %s) y no se instala solo']='kernel.org kernel: %s is out (you have %s) and it is not installed automatically'
    ['en|Opción %s → kernel.org para instalarlo']='Option %s → kernel.org to install it'
    ['en|Kernel de kernel.org %s al día en su serie (%s)']='kernel.org kernel %s is up to date in its series (%s)'
    ['en|Nada instalado por fuera de los repositorios']='Nothing installed outside the repositories'
    ['en|Hay una versión nueva: %s']='There is a new version: %s'
    ['en|tienes %s)']='you have %s)'
    ['en|Para actualizar:']='To update:'
    ['en|o con Discover / el Centro de software)']='or with Discover / the Software Center)'
    ['en|Lo instalaste con el PPA de Launchpad, que está atrasado: todavía no publicó la %s.']='You installed it from the Launchpad PPA, which is behind: it has not published %s yet.'
    ['en|El repositorio apt de GitHub tiene siempre la última. Para pasarte (quita el PPA y agrega el de GitHub):']='The GitHub apt repository always has the latest. To switch (removes the PPA and adds GitHub'\''s):'
    ['en|Lo instalaste como paquete de Arch: baja el nuevo e instálalo con pacman']='You installed it as an Arch package: download the new one and install it with pacman'
    ['en|o con el PKGBUILD:']='or with the PKGBUILD:'
    ['en|Lo instalaste con']='You installed it with'
    ['en|en la carpeta donde hiciste git clone, corre']='in the folder where you did git clone, run'
    ['en|make install']='make install'
    ['en|Buscando actualizaciones...']='Checking for updates...'
    ['en|Live USB: hay cambios nuevos del script en el repositorio']='Live USB: there are new changes to the script in the repository'
    ['en|se usa siempre lo último)']='the latest is always used)'
    ['en|Para actualizar, abre el script sin opciones']='To update, open the script without options'
    ['en|¿Actualizar ahora? (s/n):']='Update now? (y/n):'
    ['en|Sigues con la %s; se vuelve a ofrecer la próxima vez']='You stay on %s; it will be offered again next time'
    ['en|No se pudo comprobar la descarga (la suma SHA-256 no coincide): no se cambió nada.']='The download could not be verified (the SHA-256 sum does not match): nothing was changed.'
    ['en|Prueba de nuevo en unos minutos.']='Try again in a few minutes.'
    ['en|La descarga está dañada: no se cambió nada']='The download is damaged: nothing was changed'
    ['en|El script está en %s: se necesita sudo para reemplazarlo']='The script is in %s: sudo is needed to replace it'
    ['en|No se pudo reemplazar %s: sigues con la %s']='%s could not be replaced: you stay on %s'
    ['en|Actualizado a %s (la anterior quedó en %s/respaldos)']='Updated to %s (the previous one was kept in %s/respaldos)'
    ['en|Este script está en una copia de git (%s): se actualiza con git pull']='This script is in a git copy (%s): it is updated with git pull'
    ['en|Tienes cambios propios en la copia: guárdalos y corre  git -C "%s" pull']='You have your own changes in the copy: save them and run  git -C "%s" pull'
    ['en|¿Actualizar ahora con git pull? (s/n):']='Update now with git pull? (y/n):'
    ['en|Revisa con  git -C "%s" status  y sigue con lo que tienes']='Check with  git -C "%s" status  and carry on with what you have'
    ['en|Copia al día con git pull (%s)']='Copy updated with git pull (%s)'
    ['en|Cambios que trajo:']='What it brought:'
    ['en|Revisa con  git -C "%s" status  y sigue con la %s']='Check with  git -C "%s" status  and carry on with %s'
    ['en|Actualizado a %s con git pull']='Updated to %s with git pull'
    ['en|Sistema:']='System:'
    ['en|Actualizar paquetes (lo de todos los días: arreglos de seguridad y programas)']='Update packages (the everyday one: security fixes and programs)'
    ['en|Subir de versión (dist-upgrade: p. ej. de una versión a la siguiente)']='Upgrade the release (dist-upgrade: e.g. from one release to the next)'
    ['en|SUBIR DE VERSIÓN']='UPGRADE THE RELEASE'
    ['en|Versión actual:']='Current version:'
    ['en|Hay una actualización esperando un reinicio: reinicia primero y vuelve a esta opción']='An update is waiting for a restart: restart first and come back to this option'
    ['en|Antes de subir de versión:']='Before upgrading:'
    ['en|Haz una copia de tus archivos (o una instantánea con Timeshift).']='Back up your files (or take a Timeshift snapshot).'
    ['en|Tarda entre 30 minutos y un par de horas: deja la PC enchufada y con internet.']='It takes between 30 minutes and a couple of hours: keep the PC plugged in and online.'
    ['en|No cierres esta ventana ni apagues la PC hasta que termine.']='Don'\''t close this window or turn off the PC until it finishes.'
    ['en|Los repositorios de terceros (PPA, Chrome, Docker...) pueden quedar desactivados:']='Third-party repositories (PPA, Chrome, Docker...) may be disabled:'
    ['en|se vuelven a activar cuando tengan versión para el sistema nuevo.']='they are turned back on when they have a version for the new system.'
    ['en|Estás por SSH: si se corta, la subida se interrumpe. Mejor usar tmux o screen.']='You'\''re on SSH: if it drops, the upgrade is interrupted. Better use tmux or screen.'
    ['en|F8, F11 o F12']='F8, F11 or F12'
    ['en|F8, F11 o F12 según tu placa']='F8, F11 or F12 depending on your motherboard'
    ['en|%s en tu notebook %s']='%s on your %s laptop'
    ['en|%s en tu placa %s']='%s on your %s motherboard'
    ['en|Actualizando lista de paquetes...']='Updating the package list...'
    ['en|Revisa tu conexión. Si el error menciona un repositorio externo, quítalo o']='Check your connection. If the error mentions an external repository, remove it or'
    ['en|corrígelo en /etc/apt/sources.list.d/ y vuelve a intentar.']='fix it in /etc/apt/sources.list.d/ and try again.'
    ['en|Actualizando paquetes del sistema...']='Updating system packages...'
    ['en|Intentando reparar paquetes a medio instalar...']='Trying to repair half-installed packages...'
    ['en|Eliminando paquetes huérfanos...']='Removing orphan packages...'
    ['en|Limpiando caché de paquetes...']='Cleaning the package cache...'
    ['en|Actualización a medias: los repositorios que no respondieron quedaron sin actualizar (prueba más tarde)']='Partial update: the repositories that did not respond were not updated (try again later)'
    ['en|Hay que reiniciar para terminar la actualización']='A restart is needed to finish the update'
    ['en|Usas Debian testing/sid: se actualiza siempre con la opción 1 (Actualizar paquetes)']='You use Debian testing/sid: it is always updated with option 1 (Update packages)'
    ['en|Buscando cuál es la versión estable actual de Debian...']='Finding out the current stable Debian release...'
    ['en|No se pudo consultar deb.debian.org (¿sin internet?)']='Could not reach deb.debian.org (no internet?)'
    ['en|Ya tienes la versión estable más nueva de Debian (%s)']='You already have the newest stable Debian release (%s)'
    ['en|No sé cuál es la versión siguiente a %s']='I don'\''t know which release comes after %s'
    ['en|Se puede subir de']='You can upgrade from'
    ['en|la estable es %s; se sube de a una versión)']='the stable one is %s; you upgrade one release at a time)'
    ['en|Repositorios de terceros que no se cambian (actualízalos cuando tengan versión para %s): %s']='Third-party repositories that are not changed (update them when they have a version for %s): %s'
    ['en|¿Subir a Debian %s?']='Upgrade to Debian %s?'
    ['en|Poniendo el sistema al día...']='Bringing the system up to date...'
    ['en|Primero tiene que terminar la actualización normal']='The normal update has to finish first'
    ['en|Cambiando las fuentes oficiales a %s (respaldo de las actuales)...']='Switching the official sources to %s (backing up the current ones)...'
    ['en|Se vuelven las fuentes a %s (no se cambió nada más)']='Sources are put back to %s (nothing else was changed)'
    ['en|Revisando qué cambia...']='Checking what changes...'
    ['en|Se quitan (reemplazados u obsoletos en %s): %s']='Being removed (replaced or obsolete in %s): %s'
    ['en|¿Seguir con la subida?']='Go on with the upgrade?'
    ['en|Subiendo de versión (primero sin paquetes nuevos, como indica Debian)...']='Upgrading (first without new packages, as Debian advises)...'
    ['en|Completando la subida (full-upgrade)...']='Completing the upgrade (full-upgrade)...'
    ['en|La subida quedó a medias: complétala con la opción 1 → 1 (las fuentes ya apuntan a %s)']='The upgrade is half done: complete it with option 1 → 1 (the sources already point to %s)'
    ['en|Fuentes anteriores en %s']='Previous sources in %s'
    ['en|Subida a Debian %s terminada. Reinicia para usarla (fuentes anteriores en %s)']='Upgrade to Debian %s finished. Restart to use it (previous sources in %s)'
    ['en|renovar las claves de los repositorios externos (Spotify, Brave, Edge...)']='renew the keys of external repositories (Spotify, Brave, Edge...)'
    ['en|(si está instalado)']='(if installed)'
    ['en|Ubuntu, Debian, Arch, Manjaro, Fedora y openSUSE. El resto del script es para Debian.']='Ubuntu, Debian, Arch, Manjaro, Fedora and openSUSE. The rest of the script is for Debian.'
    ['en|🔩 Configurar sistema (contrib/non-free, backports, manuales)']='🔩 Configure system (contrib/non-free, backports, manuals)'
    ['en|🐧 Kernel (oficial, backports, Liquorix, XanMod)']='🐧 Kernel (official, backports, Liquorix, XanMod)'
    ['en|Linux Ultimate Tools · Debian (beta)']='Linux Ultimate Tools · Debian (beta)'
    ['en|Para completar la actualización se QUITAN: %s']='To complete the update these are REMOVED: %s'
    ['en|Vuelven a la versión de KDE neon (neon las fija a propósito): %s']='Going back to the KDE neon version (neon pins them on purpose): %s'
    ['en|¿Seguir con la actualización?']='Go on with the update?'
    ['en|KDE neon: apt update y apt full-upgrade (como indica su documentación)...']='KDE neon: apt update and apt full-upgrade (as its documentation says)...'
    ['en|Actualización a medias: los repositorios que no respondieron quedaron sin actualizar']='Partial update: the repositories that did not respond were not updated'
    ['en|Esto es un Live USB: se sube de versión el sistema instalado']='This is a Live USB: the installed system is upgraded'
    ['en|Poniendo el sistema al día (la herramienta de subida lo exige)...']='Bringing the system up to date (the upgrade tool requires it)...'
    ['en|Primero tiene que terminar la actualización normal: lee el error de arriba']='The normal update has to finish first: read the error above'
    ['en|La actualización pide reiniciar: reinicia y vuelve a esta opción para subir de versión']='The update asks for a restart: restart and come back to this option to upgrade'
    ['en|Buscando la versión nueva...']='Looking for the new release...'
    ['en|Se abre la herramienta oficial de Linux Mint: ella revisa si hay versión nueva y guía cada paso']='Linux Mint'\''s official tool opens: it checks for a new release and guides every step'
    ['en|¿Abrir mintupgrade?']='Open mintupgrade?'
    ['en|Subiendo de versión con mintupgrade...']='Upgrading with mintupgrade...'
    ['en|¿Subir de versión ahora?']='Upgrade now?'
    ['en|Subiendo de versión con pop-upgrade...']='Upgrading with pop-upgrade...'
    ['en|Listo: reinicia para entrar a la versión nueva']='Done: restart to get into the new release'
    ['en|Tu sistema está configurado para no ofrecer versiones nuevas (Prompt=never)']='Your system is set not to offer new releases (Prompt=never)'
    ['en|¿Permitir subir a la próxima versión LTS (la de soporte largo)?']='Allow upgrading to the next LTS release (the long-term support one)?'
    ['en|El servidor de versiones de Ubuntu no responde (%s): no se puede saber ahora']='Ubuntu'\''s release server is not responding (%s): there'\''s no way to know now'
    ['en|si hay una versión nueva ni bajarla. Prueba de nuevo más tarde.']='whether there is a new release, or to download it. Try again later.'
    ['en|KDE neon tiene la versión nueva solo como VISTA PREVIA (todavía no la publicó para todos):']='KDE neon has the new release only as a PREVIEW (it has not released it to everyone yet):'
    ['en|Puede tener fallos. Lo seguro es esperar a que neon la publique (entonces aparece sola aquí).']='It may have bugs. The safe thing is to wait until neon releases it (then it shows up here by itself).'
    ['en|¿Subir igual a la vista previa?']='Upgrade to the preview anyway?'
    ['en|No hay una versión nueva publicada para tu sistema todavía']='No new release has been published for your system yet'
    ['en|El aviso de versión nueva venía de una lista vieja guardada en tu usuario: ya se renovó.']='The new-release notice came from an old list saved in your user: it has been renewed.'
    ['en|Cuando la versión nueva se publique de verdad, esta opción la va a encontrar.']='When the new release is really published, this option will find it.'
    ['en|Como administrador no se logra bajar la lista de versiones: la subida fallaría (también desde el aviso)']='As administrator the release list can'\''t be downloaded: the upgrade would fail (also from the notice)'
    ['en|El diagnóstico quedó en el registro: %s']='The diagnosis was saved in the log: %s'
    ['en|Pásame ese registro para ver por qué; mientras tanto no subas de versión.']='Send me that log to see why; meanwhile, don'\''t upgrade.'
    ['en|No hay una versión nueva para subir: ya tienes la última que corresponde']='There is no new release to upgrade to: you already have the latest one for you'
    ['en|Tu sistema sigue solo las versiones LTS (soporte de 5 años). La próxima LTS se ofrece cuando']='Your system follows only LTS releases (5 years of support). The next LTS is offered when'
    ['en|sale su primera corrección (.1). Las versiones intermedias tienen 9 meses de soporte.']='its first point release (.1) is out. Interim releases get 9 months of support.'
    ['en|¿Ofrecer también las versiones intermedias (no LTS)?']='Also offer interim (non-LTS) releases?'
    ['en|Tampoco hay una intermedia nueva']='There'\''s no new interim release either'
    ['en|¿Subir de versión ahora? (tarda, y al final pide reiniciar)']='Upgrade now? (it takes a while, and asks for a restart at the end)'
    ['en|Subiendo de versión con do-release-upgrade...']='Upgrading with do-release-upgrade...'
    ['en|La herramienta oficial va a hacer preguntas: lee cada una (Enter acepta lo recomendado)']='The official tool will ask questions: read each one (Enter accepts the recommended answer)'
    ['en|Subida de versión terminada: reinicia para usar la versión nueva']='Upgrade finished: restart to use the new release'
    ['en|do-release-upgrade no terminó. Sus registros están en /var/log/dist-upgrade/']='do-release-upgrade did not finish. Its logs are in /var/log/dist-upgrade/'
    ['en|Si quedó a medias, al abrir de nuevo este script se reparan los paquetes pendientes.']='If it was left half done, opening this script again repairs the pending packages.'
    ['en|lo que indica KDE neon; antes muestra qué se quita o vuelve atrás)']='as KDE neon says; first it shows what is removed or rolled back)'
    ['en|Proton-GE y SysMonitorPro nuevos; SeaMonkey, Android Studio, tema GTK y kernels de kernel.org, si están']='New Proton-GE and SysMonitorPro; SeaMonkey, Android Studio, GTK theme and kernel.org kernels, if present'
    ['en|los Snap se actualizan solos: snapd los revisa varias veces por día)']='Snaps update by themselves: snapd checks them several times a day)'
    ['en|Se actualizó lo que se pudo: algunos repositorios no respondieron. Prueba de nuevo más tarde.']='What could be updated was updated: some repositories did not respond. Try again later.'
    ['en|¡SISTEMA ACTUALIZADO COMPLETAMENTE!']='SYSTEM FULLY UPDATED!'
    ['en|La actualización NO terminó: el sistema quedó sin actualizar (o a medias).']='The update did NOT finish: the system was left not updated (or half updated).'
    ['en|Lee el error de arriba; el detalle completo está en %s']='Read the error above; the full detail is in %s'
    ['en|Ubuntu, Debian, Arch, Manjaro, Fedora y openSUSE, y descargar sistemas y crear un USB.']='Ubuntu, Debian, Arch, Manjaro, Fedora and openSUSE, plus downloading systems and making a USB.'
    ['en|El resto del script es para Ubuntu.']='The rest of the script is for Ubuntu.'
    ['en|🗂️ Orígenes del software: repositorios de Ubuntu (main, universe...) y servidor']='🗂️ Software sources: Ubuntu repositories (main, universe...) and mirror'
    ['en|💥 ELIMINACIÓN NUCLEAR DE SNAP']='💥 NUCLEAR SNAP REMOVAL'
    ['en|📦 Instalar software opcional o un ESCRITORIO (KDE, GNOME, Xfce...)']='📦 Install optional software or a DESKTOP (KDE, GNOME, Xfce...)'
    ['en|📥 Reinstalar Snap']='📥 Reinstall Snap'
    ['en|⏪ Revertir a distribución original']='⏪ Revert to the original distribution'
    ['en|🔩 Configurar sistema (meta-paquete, manuales, Rolling Release solo Kubuntu)']='🔩 Configure system (meta-package, manuals, Rolling Release Kubuntu only)'
    ['en|🔩 Configurar sistema (meta-paquete y manuales)']='🔩 Configure system (meta-package and manuals)'
    ['en|🎮 Optimizar GPU (NVIDIA/AMD/Intel)']='🎮 Optimize GPU (NVIDIA/AMD/Intel)'
    ['en|🐧 Kernel: Liquorix, XanMod, oficial o el más nuevo de kernel.org']='🐧 Kernel: Liquorix, XanMod, official or the newest from kernel.org'
    ['en|🌐 Red, DNS y drivers']='🌐 Network, DNS and drivers'
    ['en|🚀 PERFILES AUTOMÁTICOS (gaming, productividad...)']='🚀 AUTOMATIC PROFILES (gaming, productivity...)'
    ['en|(no aplica en %s)']='(not available on %s)'
    ['en|Linux Ultimate Tools']='Linux Ultimate Tools'
    ['en|No está gpg: solo se comprobó la suma %s']='gpg isn'\''t installed: only the %s sum was checked'
    ['en|Comprobando la firma oficial (GPG)...']='Checking the official signature (GPG)...'
    ['en|Firma oficial correcta']='Official signature is correct'
    ['en|La firma no es la oficial: la ISO no se usa']='The signature isn'\''t the official one: the ISO is not used'
    ['en|No se pudo comprobar la firma (sin internet o gpg no la acepta): queda comprobada solo con %s']='Couldn'\''t check the signature (no internet or gpg won'\''t accept it): checked with %s only'
    ['en|No se pudo saber cuál es la última versión LTS de Ubuntu']='Couldn'\''t find out the latest Ubuntu LTS version'
    ['en|No se pudo leer la lista de %s']='Couldn'\''t read the %s list'
    ['en|GoldenDog publica dos sumas distintas para %s (el sitio y el CDN): no se descarga hasta que lo corrijan']='GoldenDog publishes two different sums for %s (the site and the CDN): not downloaded until they fix it'
    ['en|Microsoft no entregó el enlace de descarga%s']='Microsoft didn'\''t hand over the download link%s'
    ['en|A veces rechaza las descargas automáticas (sobre todo con VPN): prueba más tarde, o bájala']='It sometimes rejects automatic downloads (especially with a VPN): try later, or download it'
    ['en|64 bits).']='64-bit).'
    ['en|Español (México)']='Español (México)'
    ['en|desde']='from'
    ['en|idioma']='language'
    ['en|Suma oficial SHA-256:']='Official SHA-256 sum:'
    ['en|¿Abro la página en el navegador?']='Open the page in the browser?'
    ['en|%s se baja con una cuenta gratuita de su sitio']='%s is downloaded with a free account on its site'
    ['en|hay que iniciar sesión, por eso']='you have to log in, so'
    ['en|no la puedo descargar sola). Pasos:']='I can'\''t download it myself). Steps:'
    ['en|1. Entra a']='1. Go to'
    ['en|y crea la cuenta o inicia sesión.']='and create the account or log in.'
    ['en|2. Baja la ISO y copia la suma SHA-256 que muestra la página.']='2. Download the ISO and copy the SHA-256 sum the page shows.'
    ['en|%s → 3) Grabar en un USB una ISO que ya tengo']='%s → 3) Write an ISO I already have to a USB'
    ['en|3. Vuelve aquí:']='3. Come back here:'
    ['en|y pega esa suma.']='and paste that sum.'
    ['en|No se encontró la ISO de %s con su suma oficial: no se descarga sin poder comprobarla']='The %s ISO with its official sum wasn'\''t found: it'\''s not downloaded without a way to check it'
    ['en|descarga oficial, se verifica sola)']='official download, checked automatically)'
    ['en|¿De qué familia es el sistema?']='Which family is the system from?'
    ['en|Familia:']='Family:'
    ['en|Volver a las familias']='Back to the families'
    ['en|Falta curl para descargar']='curl is missing to download'
    ['en|Buscando la última versión y su suma oficial...']='Looking for the latest version and its official sum...'
    ['en|No se pudo escribir en %s']='Couldn'\''t write to %s'
    ['en|desde %s']='from %s'
    ['en|se guarda en %s']='saved to %s'
    ['en|Ya la tenías descargada y está entera']='You already had it downloaded and it'\''s intact'
    ['en|La ISO no está en el servidor%s: la distribución pudo cambiarla de lugar.']='The ISO isn'\''t on the server%s: the distribution may have moved it.'
    ['en|Avísanos en el repositorio para corregirlo; mientras, bájala de su página y usa la opción 3.']='Let us know on the repository so we can fix it; meanwhile, download it from its page and use option 3.'
    ['en|No hay espacio en %s: la ISO ocupa ~%s MB y hay %s MB libres']='Not enough space on %s: the ISO takes ~%s MB and there are %s MB free'
    ['en|Descargando (si se corta, vuelve a elegirla y sigue donde quedó)...']='Downloading (if it'\''s cut off, pick it again and it resumes where it stopped)...'
    ['en|La descarga se cortó: vuelve a elegirla para continuar']='The download was cut off: pick it again to continue'
    ['en|Comprobando que llegó entera (%s)...']='Checking it arrived intact (%s)...'
    ['en|La ISO no coincide con la suma oficial: está dañada, no se usa (se borra)']='The ISO doesn'\''t match the official sum: it'\''s damaged and won'\''t be used (deleted)'
    ['en|ISO descargada y verificada']='ISO downloaded and verified'
    ['en|Falta curl']='curl is missing'
    ['en|Probando las descargas de todos los sistemas (no se baja ninguna ISO; tarda unos minutos)...']='Testing the downloads of all systems (no ISO is downloaded; takes a few minutes)...'
    ['en|tamaño ?']='size ?'
    ['en|Funcionan:']='Working:'
    ['en|con problemas:']='with problems:'
    ['en|Si alguna falla, avísanos en el repositorio (o manda una foto de esta pantalla).']='If any fails, let us know on the repository (or send a photo of this screen).'
    ['en|ISOs encontradas:']='ISOs found:'
    ['en|No encontré ISOs en Descargas, tu carpeta personal ni en discos conectados']='I found no ISOs in Downloads, your home folder or connected disks'
    ['en|Escribir la ruta a mano']='Type the path by hand'
    ['en|Ruta de la ISO (Enter = volver):']='Path to the ISO (Enter = back):'
    ['en|No existe: %s']='Doesn'\''t exist: %s'
    ['en|Opción inválida: %s']='Invalid option: %s'
    ['en|Es una ISO de']='It'\''s an ISO of'
    ['en|busco su suma oficial...']='looking for its official sum...'
    ['en|Comprobando que la ISO esté entera (calculando su suma, puede tardar un minuto)...']='Checking the ISO is intact (working out its sum, may take a minute)...'
    ['en|No encontré la suma oficial de esta ISO. Su SHA-256 es:']='I couldn'\''t find this ISO'\''s official sum. Its SHA-256 is:'
    ['en|Compárala con la que publica la página de descarga de tu distribución.']='Compare it with the one published on your distribution'\''s download page.'
    ['en|Pega aquí la suma oficial (Enter = grabar sin comprobar, 0 = volver):']='Paste the official sum here (Enter = write without checking, 0 = back):'
    ['en|Se graba sin comprobar la suma']='Writing without checking the sum'
    ['en|Eso no es una suma SHA-256 ni SHA-512 (64 o 128 caracteres hexadecimales)']='That'\''s not a SHA-256 or SHA-512 sum (64 or 128 hex characters)'
    ['en|La ISO está entera: coincide con la suma oficial (%s)']='The ISO is intact: it matches the official sum (%s)'
    ['en|La ISO NO coincide con la suma oficial (%s): está dañada o es otra versión. Vuelve a descargarla.']='The ISO does NOT match the official sum (%s): it'\''s damaged or a different version. Download it again.'
    ['en|Es una ISO de Windows: grabada con dd no arranca, por eso no se graba']='It'\''s a Windows ISO: written with dd it won'\''t boot, so it'\''s not written'
    ['en|Esta ISO no es '\''híbrida'\'': grabada con dd puede no arrancar desde USB']='This ISO isn'\''t '\''hybrid'\'': written with dd it may not boot from USB'
    ['en|¿Grabarla igualmente?']='Write it anyway?'
    ['en|Conecta el USB ahora... (lo detecto solo; Ctrl+C para cancelar)']='Connect the USB now... (I'\''ll detect it; Ctrl+C to cancel)'
    ['en|No se detectó ningún USB en 2 minutos']='No USB detected in 2 minutes'
    ['en|USB conectados:']='Connected USBs:'
    ['en|Opción [1]:']='Option [1]:'
    ['en|El USB es chico: tiene %s y la ISO necesita %s']='The USB is too small: it has %s and the ISO needs %s'
    ['en|No se pudo desmontar %s: cierra lo que lo esté usando']='Couldn'\''t unmount %s: close whatever is using it'
    ['en|SISTEMAS Y USB: ISOs, INSTALACIÓN, VENTOY Y TAILS']='SYSTEMS AND USB: ISOs, INSTALL, VENTOY AND TAILS'
    ['en|Descarga la imagen (ISO) oficial de más de 40 sistemas, verificada, y grábala en un USB']='Download the official image (ISO) of more than 40 systems, verified, and write it to a USB'
    ['en|para instalarla o probarla en cualquier PC. También sirve para solo descargarla.']='to install or try it on any PC. You can also just download it.'
    ['en|Al grabar, se borra todo lo que tenga el USB.']='Writing erases everything on the USB.'
    ['en|El disco de tu sistema nunca aparece.']='Your system disk never shows up.'
    ['en|Descargar un sistema y grabarlo en un USB']='Download a system and write it to a USB'
    ['en|Solo descargar la imagen ISO (para grabarla después o usarla en una máquina virtual)']='Just download the ISO image (to write it later or use it in a virtual machine)'
    ['en|Grabar en un USB una ISO que ya tengo (la busco sola)']='Write an ISO I already have to a USB (I'\''ll find it)'
    ['en|VENTOY: varios sistemas en un solo USB (live, con persistencia)']='VENTOY: several systems on one USB (live, with persistence)'
    ['en|Probar que todas las descargas funcionen (no baja nada)']='Test that all downloads work (downloads nothing)'
    ['en|TAILS: instalarlo en su propio USB y mantenerlo al día']='TAILS: install it on its own USB and keep it up to date'
    ['en|Opción (0-6):']='Option (0-6):'
    ['en|Lista:']='List:'
    ['en|Para activar Windows hace falta una licencia (la descarga es gratis).']='Activating Windows needs a license (the download is free).'
    ['en|Para grabarla en un USB más tarde: opción %s → 3.']='To write it to a USB later: option %s → 3.'
    ['en|Windows no se graba directo en un USB: solo se descarga.']='Windows isn'\''t written straight to a USB: it'\''s only downloaded.'
    ['en|ISO:']='ISO:'
    ['en|SE VA A BORRAR TODO ESTE USB:']='THIS WHOLE USB WILL BE ERASED:'
    ['en|Es muy grande para ser un USB: ¿no será un disco externo con tus archivos?']='It'\''s very big for a USB: could it be an external disk with your files?'
    ['en|Tiene Tails con Almacenamiento Persistente: tus archivos cifrados de Tails se pierden.']='It has Tails with Persistent Storage: your encrypted Tails files will be lost.'
    ['en|Para actualizar Tails sin perderlos: opción %s → 6 → 2.']='To upgrade Tails without losing them: option %s → 6 → 2.'
    ['en|Tails pide un USB de 8 GB o más: en este arranca, pero no entra el Almacenamiento Persistente']='Tails asks for a USB of 8 GB or more: it boots from this one, but Persistent Storage won'\''t fit'
    ['en|Se grabará:']='Will be written:'
    ['en|Grabar un USB siempre se confirma a mano']='Writing a USB is always confirmed by hand'
    ['en|BORRAR']='ERASE'
    ['en|Para confirmar escribe %s (cualquier otra cosa cancela):']='To confirm type %s (anything else cancels):'
    ['en|Cancelado: no se tocó nada']='Cancelled: nothing was touched'
    ['en|El USB cambió o se desconectó: no se grabó nada']='The USB changed or was disconnected: nothing was written'
    ['en|Grabando (no desconectes el USB)...']='Writing (don'\''t disconnect the USB)...'
    ['en|Falló la grabación: prueba con otro puerto o con otro USB']='Writing failed: try another port or another USB'
    ['en|Comprobando que se grabó bien...']='Checking it was written correctly...'
    ['en|USB listo y verificado']='USB ready and verified'
    ['en|La copia no coincide con la ISO: el USB puede estar dañado, prueba con otro']='The copy doesn'\''t match the ISO: the USB may be damaged, try another'
    ['en|Expulsado: ya puedes sacarlo']='Ejected: you can remove it now'
    ['en|Ya puedes sacarlo']='You can remove it now'
    ['en|Para arrancar desde el USB: enchúfalo, enciende la PC y pulsa la tecla del menú de']='To boot from the USB: plug it in, turn on the PC and press the boot menu'
    ['en|arranque (suele ser F12, F11, F10, F8 o Esc según la marca) y elige el USB.']='key (usually F12, F11, F10, F8 or Esc depending on the brand) and pick the USB.'
    ['en|En esta PC: %s.']='On this PC: %s.'
    ['en|Si no aparece, desactiva "Secure Boot" o activa el arranque USB en la BIOS.']='If it doesn'\''t show, turn off "Secure Boot" or enable USB boot in the BIOS.'
    ['en|¿Borrar la ISO descargada para liberar espacio?']='Delete the downloaded ISO to free up space?'
    ['en|ISO borrada']='ISO deleted'
    ['en|Tails no se puede usar con Ventoy']='Tails can'\''t be used with Ventoy'
    ['en|Tails no lo admite: puede no arrancar, o arrancar sin Almacenamiento Persistente ni actualizaciones']='Tails doesn'\''t support it: it may not boot, or boot without Persistent Storage or upgrades'
    ['en|%s → 6 → 1) Instalar Tails en un USB']='%s → 6 → 1) Install Tails on a USB'
    ['en|opción']='option'
    ['en|Primeros pasos con Tails:']='First steps with Tails:'
    ['en|Al arrancar, en la pantalla de bienvenida eliges idioma y teclado, y pulsas «Iniciar Tails».']='When it boots, on the Welcome Screen you pick language and keyboard, and press «Start Tails».'
    ['en|Sin Almacenamiento Persistente, al apagar se borra todo. Para guardar archivos y ajustes (cifrados),']='Without Persistent Storage, everything is erased at shutdown. To keep files and settings (encrypted),'
    ['en|activa «Crear Almacenamiento Persistente» en esa misma pantalla, o después en']='turn on «Create Persistent Storage» on that same screen, or later in'
    ['en|Aplicaciones ▸ Tails ▸ Almacenamiento Persistente.']='Applications ▸ Tails ▸ Persistent Storage.'
    ['en|Se actualiza solo: al conectarse a Tor avisa si hay una versión nueva.']='It updates itself: when it connects to Tor it tells you if there'\''s a new version.'
    ['en|Guía oficial en castellano:']='Official guide:'
    ['en|Ahora actualiza tu Tails sin perder tus datos']='Now upgrade your Tails without losing your data'
    ['en|pasos oficiales de Tails):']='Tails'\'' official steps):'
    ['en|1. Apaga la PC y arranca desde el USB']='1. Shut down the PC and boot from the'
    ['en|el intermedio).']='the intermediary one).'
    ['en|nuevo']='new USB'
    ['en|2. En la pantalla de bienvenida pulsa «Iniciar Tails» (no hace falta conectarse a internet).']='2. On the Welcome Screen press «Start Tails» (no need to connect to the internet).'
    ['en|3. Conecta también tu USB de Tails de siempre%s.']='3. Also connect your usual Tails USB%s.'
    ['en|4. Abre']='4. Open'
    ['en|Aplicaciones ▸ Tails ▸ Tails Cloner']='Applications ▸ Tails ▸ Tails Cloner'
    ['en|5. En el USB de destino (Target USB stick) elige tu Tails de siempre y pulsa']='5. As the Target USB stick choose your usual Tails and press'
    ['en|Actualizar']='Upgrade'
    ['en|No marques «Clonar el Almacenamiento Persistente actual»: con eso solo se']='Don'\''t tick «Clone the current Persistent Storage»: with that it can only'
    ['en|puede reinstalar, y se borran tus datos.']='reinstall, and your data is erased.'
    ['en|6. Cuando termine, arranca desde tu Tails de siempre: ya está al día, con tus datos.']='6. When it'\''s done, boot from your usual Tails: it'\''s up to date, with your data.'
    ['en|El intermedio después lo puedes borrar o guardar para la próxima vez.']='You can erase the intermediary one afterwards or keep it for next time.'
    ['en|Guía oficial:']='Official guide:'
    ['en|TAILS: INSTALARLO EN UN USB Y MANTENERLO AL DÍA']='TAILS: INSTALL IT ON A USB AND KEEP IT UP TO DATE'
    ['en|Tails es un sistema para el anonimato: todo lo que sale a internet pasa por Tor y, al apagar,']='Tails is a system for anonymity: everything that goes out to the internet goes through Tor and, at shutdown,'
    ['en|No se instala en el disco']='It isn'\''t installed on the disk'
    ['en|no queda nada en la PC.']='nothing is left on the PC.'
    ['en|va en su propio USB y se arranca desde ahí.']='it goes on its own USB and boots from there.'
    ['en|Necesita un USB solo para Tails, de 8 GB o más (se borra). No funciona con Ventoy.']='It needs a USB just for Tails, 8 GB or more (it'\''s erased). It doesn'\''t work with Ventoy.'
    ['en|Instalar Tails en un USB (descarga oficial, verificada con la firma de Tails)']='Install Tails on a USB (official download, verified with Tails'\'' signature)'
    ['en|Ver si tu USB con Tails está al día y actualizarlo']='See if your Tails USB is up to date and upgrade it'
    ['en|Descargar la ISO de Tails (para una máquina virtual o un DVD)']='Download the Tails ISO (for a virtual machine or a DVD)'
    ['en|Opción (0-3):']='Option (0-3):'
    ['en|Actualizar un USB con Tails']='Upgrade a Tails USB'
    ['en|Tails se actualiza automáticamente al conectarse a Tor, sin tocar el Almacenamiento Persistente.']='Tails upgrades automatically when it connects to Tor, without touching Persistent Storage.'
    ['en|Esta opción comprueba la versión de tu USB y, si hace falta una actualización manual, prepara']='This option checks your USB'\''s version and, if a manual upgrade is needed, prepares'
    ['en|lo necesario.']='what'\''s needed.'
    ['en|Buscando la última versión de Tails...']='Looking for the latest version of Tails...'
    ['en|No se pudo saber cuál es la última versión de Tails (¿sin internet?)']='Couldn'\''t find out the latest version of Tails (no internet?)'
    ['en|Tails %s']='Tails %s'
    ['en|Última versión:']='Latest version:'
    ['en|Conecta tu USB con Tails.']='Connect your Tails USB.'
    ['en|USB:']='USB:'
    ['en|Tiene:']='Has:'
    ['en|Con Almacenamiento Persistente (cifrado):']='With Persistent Storage (encrypted):'
    ['en|se conserva al actualizar con Tails Cloner']='kept when upgrading with Tails Cloner'
    ['en|Sin Almacenamiento Persistente']='No Persistent Storage'
    ['en|Está al día']='It'\''s up to date'
    ['en|Hay una versión nueva: Tails %s → %s']='There'\''s a new version: Tails %s → %s'
    ['en|Para actualizarlo automáticamente, arráncalo y conéctate a Tor.']='To upgrade it automatically, boot it and connect to Tor.'
    ['en|Si Tails indica que la actualización debe ser manual, o la automática falló, hace falta un']='If Tails says the upgrade must be manual, or the automatic one failed, you need a'
    ['en|8 GB o más; se borra) para grabar un Tails «intermedio» y actualizar el tuyo desde ahí.']='8 GB or more; it'\''s erased) to write an «intermediary» Tails and upgrade yours from there.'
    ['en|segundo USB']='second USB'
    ['en|Grabar el Tails intermedio en otro USB (recomendado: tus datos de Tails se conservan)']='Write the intermediary Tails to another USB (recommended: your Tails data is kept)'
    ['en|BORRA el Almacenamiento Persistente)']='ERASES Persistent Storage)'
    ['en|Reinstalar este USB desde cero']='Reinstall this USB from scratch'
    ['en|Deja conectado tu Tails y conecta el otro USB: el tuyo no aparece en la lista, así no se borra.']='Leave your Tails connected and connect the other USB: yours isn'\''t in the list, so it won'\''t be erased.'
    ['en|Buscando la última versión de Ventoy...']='Looking for the latest version of Ventoy...'
    ['en|Sin conexión: se usa Ventoy %s, que ya estaba bajado']='Offline: using Ventoy %s, which was already downloaded'
    ['en|No se pudo consultar Ventoy en SourceForge (¿hay internet?)']='Couldn'\''t check Ventoy on SourceForge (is there internet?)'
    ['en|Ventoy']='Ventoy'
    ['en|ya bajado)']='already downloaded)'
    ['en|Descargando Ventoy %s (oficial)...']='Downloading Ventoy %s (official)...'
    ['en|No se pudo descargar Ventoy']='Couldn'\''t download Ventoy'
    ['en|Ventoy no coincide con su suma oficial: no se usa']='Ventoy doesn'\''t match its official sum: not used'
    ['en|No se pudo descomprimir Ventoy en %s']='Couldn'\''t unpack Ventoy in %s'
    ['en|Ventoy %s descargado y verificado (SHA-256 oficial)']='Ventoy %s downloaded and verified (official SHA-256)'
    ['en|Ventoy necesita %s para preparar el USB y no está instalado']='Ventoy needs %s to prepare the USB and it isn'\''t installed'
    ['en|¿Instalar %s?']='Install %s?'
    ['en|Instala %s con el gestor de paquetes de tu sistema']='Install %s with your system'\''s package manager'
    ['en|Ningún USB conectado tiene Ventoy: instálalo primero (opción 1 de este menú)']='No connected USB has Ventoy: install it first (option 1 in this menu)'
    ['en|USB con Ventoy:']='USB with Ventoy:'
    ['en|No se pudo abrir la partición de Ventoy (%s)']='Couldn'\''t open the Ventoy partition (%s)'
    ['en|No se puede escribir en el USB (%s): ¿está protegido contra escritura?']='Can'\''t write to the USB (%s): is it write-protected?'
    ['en|El USB tiene un ventoy.json propio: no lo cambio (los nombres y la persistencia quedan sin configurar)']='The USB has its own ventoy.json: I won'\''t change it (names and persistence stay unconfigured)'
    ['en|Instalar Ventoy borra un USB: siempre se confirma a mano']='Installing Ventoy erases a USB: it'\''s always confirmed by hand'
    ['en|Este USB ya tiene Ventoy. Para actualizarlo sin borrar las ISO usa la opción 5.']='This USB already has Ventoy. To update it without erasing the ISOs use option 5.'
    ['en|Tipo de partición:']='Partition type:'
    ['en|MBR (recomendado: arranca en PCs viejas y nuevas)']='MBR (recommended: boots on old and new PCs)'
    ['en|GPT (solo PCs nuevas con UEFI)']='GPT (new PCs with UEFI only)'
    ['en|¿Activar la compatibilidad con Secure Boot? (recomendado)']='Enable Secure Boot support? (recommended)'
    ['en|El USB cambió o se desconectó: no se tocó nada']='The USB changed or was disconnected: nothing was touched'
    ['en|Instalando Ventoy (no desconectes el USB)...']='Installing Ventoy (don'\''t disconnect the USB)...'
    ['en|Ventoy no quedó instalado (detalles en %s/log.txt)']='Ventoy wasn'\''t installed (details in %s/log.txt)'
    ['en|Con Secure Boot, la primera vez que arranques aparece una pantalla azul (MokManager):']='With Secure Boot, the first time you boot a blue screen (MokManager) appears:'
    ['en|elige "Enroll key from disk" → VTOYEFI → ENROLL_THIS_KEY_IN_MOKMANAGER.cer → Continue → Yes,']='choose "Enroll key from disk" → VTOYEFI → ENROLL_THIS_KEY_IN_MOKMANAGER.cer → Continue → Yes,'
    ['en|y reinicia. Se hace una sola vez por PC.']='and restart. It'\''s done only once per PC.'
    ['en|¿Agregar sistemas al USB ahora?']='Add systems to the USB now?'
    ['en|Agregado: %s']='Added: %s'
    ['en|Esa ISO ya está en el USB']='That ISO is already on the USB'
    ['en|No entra: la ISO ocupa %s y quedan %s']='It doesn'\''t fit: the ISO takes %s and %s are left'
    ['en|Copiando al USB...']='Copying to the USB...'
    ['en|Comprobando la copia...']='Checking the copy...'
    ['en|La copia no salió bien (¿USB lleno o dañado?): se borró']='The copy went wrong (USB full or damaged?): it was deleted'
    ['en|Copiada y comprobada: %s']='Copied and checked: %s'
    ['en|Descargar un sistema directo al USB (la misma lista de la opción %s, verificada)']='Download a system straight to the USB (the same list as option %s, verified)'
    ['en|Copiar una ISO que ya tengo (se comprueba antes y después de copiar)']='Copy an ISO I already have (checked before and after copying)'
    ['en|Terminar']='Finish'
    ['en|Al arrancar desde el USB, Ventoy muestra un menú con todos los sistemas.']='When booting from the USB, Ventoy shows a menu with all the systems.'
    ['en|¿Quitar %s del USB?']='Remove %s from the USB?'
    ['en|¿Borrar también sus cambios guardados (persistencia, %s)?']='Also delete its saved changes (persistence, %s)?'
    ['en|Sistemas en el USB:']='Systems on the USB:'
    ['en|ninguno todavía: agrégalos con la opción 2)']='none yet: add them with option 2)'
    ['en|con persistencia']='with persistence'
    ['en|Comprobar que todas estén enteras (con su suma oficial)']='Check they'\''re all intact (with their official sum)'
    ['en|Quitar una']='Remove one'
    ['en|Sin suma conocida: no se puede comprobar']='No known sum: can'\''t be checked'
    ['en|Entera']='Intact'
    ['en|DAÑADA: no coincide con la suma oficial (%s). Quítala y vuelve a agregarla']='DAMAGED: doesn'\''t match the official sum (%s). Remove it and add it again'
    ['en|Enteras:']='Intact:'
    ['en|dañadas:']='damaged:'
    ['en|sin suma:']='no sum:'
    ['en|¿Cuál quitar? (número, 0 = volver):']='Which one to remove? (number, 0 = back):'
    ['en|Ninguna ISO del USB admite persistencia con Ventoy de forma sencilla']='None of the ISOs on the USB supports persistence with Ventoy in a simple way'
    ['en|Funciona con Ubuntu y sus sabores, Linux Mint, Zorin, Pop!_OS, KDE neon, Debian live, LMDE y Kali live.']='It works with Ubuntu and its flavors, Linux Mint, Zorin, Pop!_OS, KDE neon, Debian live, LMDE and Kali live.'
    ['en|¿A cuál le guardo los cambios?']='Which one should keep its changes?'
    ['en|Ya tiene persistencia (%s): para cambiar el tamaño, quítala con la opción 3 y vuelve a crearla']='It already has persistence (%s): to change the size, remove it with option 3 and create it again'
    ['en|Tamaño para los cambios']='Size for the changes'
    ['en|libre: %s MB):']='free: %s MB):'
    ['en|16 GB']='16 GB'
    ['en|2 GB']='2 GB'
    ['en|4 GB']='4 GB'
    ['en|8 GB']='8 GB'
    ['en|Opción [2]:']='Option [2]:'
    ['en|No entra: necesita %s MB y quedan %s MB']='It doesn'\''t fit: it needs %s MB and %s MB are left'
    ['en|Creando el archivo de persistencia (%s MB, puede tardar unos minutos)...']='Creating the persistence file (%s MB, may take a few minutes)...'
    ['en|No se pudo crear la persistencia']='Couldn'\''t create the persistence'
    ['en|Listo: %s guardará los cambios en %s']='Done: %s will keep its changes in %s'
    ['en|Al arrancar, Ventoy pregunta si usar la persistencia: elige %s.']='When booting, Ventoy asks whether to use persistence: choose %s.'
    ['en|Agrega a tu ventoy.json: "persistence": [{ "image": "%s", "backend": "%s" }]']='Add to your ventoy.json: "persistence": [{ "image": "%s", "backend": "%s" }]'
    ['en|Ningún USB conectado tiene Ventoy']='No connected USB has Ventoy'
    ['en|En el USB:']='On the USB:'
    ['en|última:']='latest:'
    ['en|Ya tiene la última versión de Ventoy']='It already has the latest version of Ventoy'
    ['en|¿Actualizar Ventoy? Las ISO y tus archivos del USB no se tocan']='Update Ventoy? The ISOs and your files on the USB aren'\''t touched'
    ['en|Ventoy actualizado a %s']='Ventoy updated to %s'
    ['en|No se pudo actualizar (detalles en %s/log.txt)']='Couldn'\''t update (details in %s/log.txt)'
    ['en|VENTOY: VARIOS SISTEMAS EN UN SOLO USB']='VENTOY: SEVERAL SYSTEMS ON ONE USB'
    ['en|Ventoy se instala una vez en el USB. Después los sistemas se copian como archivos y,']='Ventoy is installed once on the USB. Then systems are copied as files and,'
    ['en|al arrancar, eliges cuál probar o instalar. Puede guardar los cambios del live (persistencia).']='when booting, you pick which one to try or install. It can keep the live system'\''s changes (persistence).'
    ['en|Ventoy es de longpanda (ventoy.net, GPL-3.0): se baja de su sitio oficial y se verifica.']='Ventoy is by longpanda (ventoy.net, GPL-3.0): it'\''s downloaded from its official site and verified.'
    ['en|Instalar Ventoy en un USB (lo borra)']='Install Ventoy on a USB (erases it)'
    ['en|Agregar sistemas (descargarlos directo al USB o copiar ISOs)']='Add systems (download them straight to the USB or copy ISOs)'
    ['en|Ver, comprobar y quitar los sistemas del USB']='See, check and remove the systems on the USB'
    ['en|Guardar los cambios del live (persistencia)']='Keep the live system'\''s changes (persistence)'
    ['en|Actualizar Ventoy en el USB (no borra los sistemas)']='Update Ventoy on the USB (doesn'\''t erase the systems)'
    ['en|Opción (0-5):']='Option (0-5):'
)

# Orígenes externos: salen de origenes.conf (se cambian ahí y se corre "bash armar.sh")
declare -A ORIGEN=(
    [mozilla.nombre]='Mozilla (Firefox .deb)'
    [mozilla.url]='https://packages.mozilla.org/apt'
    [mozilla.suite]='mozilla'
    [mozilla.comp]='main'
    [mozilla.clave]='https://packages.mozilla.org/apt/repo-signing-key.gpg'
    [mozilla.huella]='35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3'
    [brave.nombre]='Brave'
    [brave.url]='https://brave-browser-apt-release.s3.brave.com/'
    [brave.suite]='stable'
    [brave.comp]='main'
    [brave.arq]='amd64 arm64'
    [brave.clave]='https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg'
    [brave.huella]='DBF1A116C220B8C7164F98230686B78420038257 47D32A74E9A9E013A4B4926C68D513D36A73CD96 B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0'
    [edge.nombre]='Microsoft Edge'
    [edge.url]='https://packages.microsoft.com/repos/edge'
    [edge.suite]='stable'
    [edge.comp]='main'
    [edge.arq]='amd64'
    [edge.clave]='https://packages.microsoft.com/keys/microsoft.asc'
    [edge.huella]='BC528686B50D79E339D3721CEB3E94ADBE1229CF'
    [tor.nombre]='Tor Project (servicio tor)'
    [tor.url]='https://deb.torproject.org/torproject.org'
    [tor.suite]='{codename}'
    [tor.comp]='main'
    [tor.arq]='amd64 arm64'
    [tor.clave]='https://deb.torproject.org/torproject.org/A3C4F0F979CAA22CDBA8F512EE8CBC9E886DDD89.asc'
    [tor.huella]='A3C4F0F979CAA22CDBA8F512EE8CBC9E886DDD89'
    [xanmod.nombre]='XanMod'
    [xanmod.url]='http://deb.xanmod.org'
    [xanmod.suite]='{codename}'
    [xanmod.comp]='main'
    [xanmod.arq]='amd64'
    [xanmod.clave]='https://dl.xanmod.org/archive.key'
    [xanmod.huella]='D38D7D1DA1349567ADED882D86F7D09EE734E623'
    [flathub.nombre]='Flathub'
    [flathub.url]='https://dl.flathub.org/repo/flathub.flatpakrepo'
    [chrome.nombre]='Google Chrome'
    [chrome.url]='https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb'
    [discord.nombre]='Discord'
    [discord.url]='https://discord.com/api/download?platform=linux&format=deb'
    [vscode.nombre]='Visual Studio Code'
    [vscode.url]='https://go.microsoft.com/fwlink/?LinkID=760868'
    [steam.nombre]='Steam (instalador oficial)'
    [steam.url]='https://cdn.fastly.steamstatic.com/client/installer/steam.deb'
    [steam.espejo]='https://repo.steampowered.com/steam/archive/stable/steam_latest.deb'
    [fastfetch.nombre]='fastfetch'
    [fastfetch.deb]='https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-{arch}.deb'
    [fastfetch.tgz]='https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-{arch}.tar.gz'
    [proton_ge.nombre]='Proton-GE'
    [proton_ge.api]='https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest'
    [proton_ge.descarga]='https://github.com/GloriousEggroll/proton-ge-custom/releases/download/{tag}/{tag}'
    [proton_ge.patron]='"tag_name"'
    [android_studio.nombre]='Android Studio'
    [android_studio.pagina]='https://developer.android.com/studio'
    [android_studio.patron]='https://[a-z0-9.]+\.gvt1\.com/(edgedl/)?android/studio/ide-zips/[0-9.]+/android-studio-[a-z0-9.-]+-linux\.tar\.gz'
    [android_sdk.nombre]='Android SDK (herramientas de línea de comandos)'
    [android_sdk.lista]='https://dl.google.com/android/repository/repository2-3.xml'
    [android_sdk.base]='https://dl.google.com/android/repository/{archivo}'
    [android_sdk.patron]='commandlinetools-linux-[0-9]+_latest\.zip'
    [seamonkey.nombre]='SeaMonkey'
    [seamonkey.pagina]='https://www.seamonkey-project.org/releases/'
    [seamonkey.patron]='linux-x86_64/(es-ES|en-US)/[^"'\'' ]+\.tar\.(bz2|xz)'
    [kernel_org.nombre]='kernel.org (versiones del kernel)'
    [kernel_org.lista]='https://www.kernel.org/releases.json'
    [kernel_org.patron]='"latest_stable"'
    [mainline.nombre]='Kernels mainline de Ubuntu'
    [mainline.url]='https://kernel.ubuntu.com/mainline'
    [ubuntu_lts.nombre]='Lista de versiones LTS de Ubuntu'
    [ubuntu_lts.url]='https://changelogs.ubuntu.com/meta-release-lts'
    [ubuntu_lts.patron]='Supported: 1'
    [ventoy.nombre]='Ventoy (SourceForge)'
    [ventoy.rss]='https://sourceforge.net/projects/ventoy/rss?limit=40'
    [ventoy.patron]='ventoy-[0-9.]+-linux\.tar\.gz'
    [ventoy.descarga]='https://downloads.sourceforge.net/project/ventoy/v{ver}'
    [tails.nombre]='Tails (última versión, para crear USB)'
    [tails.url]='https://tails.net/install/v2/Tails/amd64/stable/latest.json'
    [tails.patron]='/tails-amd64-[0-9.~a-z]+\.img'
    [tails.clave]='https://tails.net/tails-signing.key'
    [tails.huella]='A490D0F4D311A4153E2BB7CADBB802B258ACD84F'
    [rustup.nombre]='rustup (para compilar linaudit)'
    [rustup.url]='https://static.rust-lang.org/rustup/dist/{triple}/rustup-init'
    [linaudit.nombre]='linaudit'
    [linaudit.git]='https://github.com/alexiarstein/linaudit'
    [linaudit.tgz]='https://codeload.github.com/alexiarstein/linaudit/tar.gz/refs/heads/main'
    [tokyonight_gtk.nombre]='Tokyo Night GTK'
    [tokyonight_gtk.git]='https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme'
    [tokyonight_gtk.tgz]='https://codeload.github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme/tar.gz/refs/heads/master'
    [ananicy_rules.nombre]='Reglas de ananicy-cpp (CachyOS)'
    [ananicy_rules.git]='https://github.com/CachyOS/ananicy-rules'
    [ananicy_rules.tgz]='https://codeload.github.com/CachyOS/ananicy-rules/tar.gz/refs/heads/master'
    [sysmonitorpro.nombre]='SysMonitorPro'
    [sysmonitorpro.url]='https://raw.githubusercontent.com/george0884/sysmonitorpro/main/sysmonitorpro.py'
)

# Un origen externo de la tabla ORIGEN (sale de origenes.conf), con sus "{nombre}" completados:
#   url=$(origen nvidia.url debian=13 version=1.1-1)
origen() {
    local v="${ORIGEN[$1]-}" kv
    if [ -z "$v" ]; then
        echo "✗ Falta el origen \"$1\" en el script (avísanos en el repositorio)" >&2
        return 1
    fi
    shift
    for kv in "$@"; do
        v=${v//"{${kv%%=*}}"/${kv#*=}}
    done
    printf '%s\n' "$v"
}

# ============================================================
# FUNCIONES DE LOG Y PROGRESO
# ============================================================

log() {
    local msg="$1"
    echo -e "$msg"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $(echo -e "$msg" | sed 's/\x1b\[[0-9;]*m//g')" >> "$LOG_FILE"
}

log_info() { log "${BLUE}ℹ $1${NC}"; }
log_success() { log "${GREEN}✓ $(criollo_prefix)$1${NC}"; }

# Firma del creador: al pie del menú principal y en --version
ut_signature() { echo -e "  \033[2m🧉 $(t 'Hecho en Argentina por Oldtheone') · github.com/george0884\033[0m"; }

# ¿La PC está en la zona horaria de Argentina? (para las fechas patrias que solo se ven ahí)
ut_in_argentina() {
    [[ "${TZ:-}" == *America/Argentina/* ]] && return 0
    [[ "$(readlink -f /etc/localtime 2>/dev/null)" == */America/Argentina/* ]] && return 0
    grep -qs '^America/Argentina/' /etc/timezone
}

# Fecha especial de hoy, para la cabecera (vacío si no hay ninguna). Navidad, Año Nuevo, el 9 de julio,
# el 2 de abril, el Día del Mate y el del Programador los ve todo el mundo; las demás fechas patrias, solo en Argentina.
# Las de memoria (24 de marzo, 2 de abril) van sin "feliz" ni humor.
ut_special_day() {
    local today year
    today=$(date +%m-%d)
    year=$(date +%Y)
    # Navidad y Año Nuevo, para todos: la fecha y el año salen de la hora local (la zona horaria del
    # equipo), así el saludo cambia a medianoche donde esté cada uno, y el año se calcula solo
    case $today in
        12-24) t '🎄 ¡Feliz Nochebuena! Que la pases lindo con los tuyos'; echo; return ;;
        12-25) t '🎄 ¡Feliz Navidad!'; echo; return ;;
        12-31) t '🥂 ¡Feliz fin de año! Que el %s venga con todo' $((year + 1)); echo; return ;;
        01-01) t '🎆 ¡Feliz Año Nuevo %s!' "$year"; echo; return ;;
    esac
    case $today in
        07-09) t '🇦🇷 ¡Feliz 9 de Julio, Día de la Independencia Argentina!'; echo; return ;;
        04-02) t '🇦🇷 2 de Abril: homenaje a los veteranos y caídos en Malvinas · Las Malvinas son argentinas'; echo; return ;;
        11-30) t '🧉 ¡Feliz Día Nacional del Mate! Guarda que no se hierva el agua'; echo; return ;;
    esac
    [ "$(date +%-j)" = 256 ] && { t '💻 ¡Feliz Día del Programador!'; echo; return; }
    ut_in_argentina || return 0
    case $today in
        05-25) t '🇦🇷 ¡Feliz 25 de Mayo!'; echo ;;
        06-17) t '🇦🇷 Homenaje al Gral. Martín Miguel de Güemes'; echo ;;
        06-20) t '🇦🇷 Día de la Bandera · Homenaje al Gral. Manuel Belgrano'; echo ;;
        08-17) t '🇦🇷 Homenaje al Gral. José de San Martín'; echo ;;
        11-20) t '🇦🇷 Día de la Soberanía Nacional'; echo ;;
        03-24) t '🇦🇷 24 de Marzo: Día Nacional de la Memoria por la Verdad y la Justicia'; echo ;;
    esac
}

# Despedida al salir con 0: una frase distinta cada vez, y el pedido de la estrella
ut_goodbye() {
    local phrases=(
        "$(t '¡Gracias por usar Linux Ultimate Tools!')"
        "$(t '¡Nos vemos! Que la PC te ande joya')"
        "$(t '¡Chau, che! Cualquier cosa, acá estamos')"
        "$(t '¡Listo! Andá a cebarte unos mates, que la compu quedó al día')"
        "$(t '¡Hasta la próxima! No te olvides de apagar la pava')"
        "$(t '¡Nos vemos! Que la PC vuele')"
        "$(t '¡Abrazo grande! Volvé cuando quieras')"
    )
    # En las fiestas, la despedida es el saludo del día (con la hora local, como la cabecera)
    local year
    year=$(date +%Y)
    case $(date +%m-%d) in
        12-24|12-25) phrases=("$(t '¡Feliz Navidad! 🎄 Gracias por usar Linux Ultimate Tools')") ;;
        12-31) phrases=("$(t '¡Feliz %s! 🥂 Nos vemos el año que viene' $((year + 1)))") ;;
        01-01) phrases=("$(t '¡Feliz Año Nuevo %s! 🎆 Que sea un gran año' "$year")") ;;
    esac
    echo -e "\n${GREEN}✅ ${phrases[RANDOM % ${#phrases[@]}]}${NC} 🧉"
    echo -e "  \033[2m$(t '¿Te sirvió? Dale una ⭐ en %s' github.com/george0884/linux-ultimate-tools)\033[0m"
    # Abierto desde el menú de aplicaciones, la ventana se cierra al salir: se espera para que se lea
    if [ "${UT_DESDE_MENU:-}" = 1 ] && [ -t 0 ]; then
        echo ""
        read -r -t 8 -p "  $(t 'La ventana se cierra sola en unos segundos (Enter para cerrarla ya)')" || true
        echo ""
    fi
}

# Opción del menú «Web del proyecto y repositorio»: abre la web en el navegador y muestra también el
# repositorio y el grupo de Telegram; sin escritorio (por SSH, en un servidor) muestra los enlaces, y si está
# qrencode, también un código QR de la web para abrirla desde el celular
open_repo() {
    local url="https://george0884.github.io/linux-ultimate-tools"
    echo -e "\n${CYAN}🌐 Web del proyecto:${NC} ${BOLD}$url${NC}"
    echo -e "${CYAN}📦 Repositorio (código, novedades y errores):${NC} https://github.com/george0884/linux-ultimate-tools"
    echo -e "${CYAN}💬 Grupo de Telegram:${NC} https://t.me/GNULinuxGrupo"
    if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open > /dev/null; then
        setsid xdg-open "$url" > /dev/null 2>&1 < /dev/null &
        echo -e "${GREEN}✓ Abriendo en el navegador...${NC}"
    else
        echo -e "${YELLOW}ℹ No hay un escritorio en esta sesión: abrí los enlaces en tu navegador.${NC}"
        command -v qrencode > /dev/null && qrencode -t ANSIUTF8 "$url"
    fi
    echo -e "  \033[2mEn la web, cómo instalarlo; en el repositorio, el manual y los avisos de errores (Issues). ¡Y dale una ⭐!\033[0m"
    pause
}

# Tono criollo: se prende y se apaga escribiendo "mate" en el menú principal (queda guardado).
# Solo cambia los mensajes de ánimo: nunca las advertencias ni las preguntas. Apagado en modo automático.
criollo_on() { ! ${AUTO_MODE:-false} && [ -f "$STATE_DIR/tono-criollo" ]; }

# Con el tono criollo, a veces un "¡Quedó joya!" delante de un mensaje de éxito
criollo_prefix() {
    criollo_on || return 0
    [ $((RANDOM % 3)) -eq 0 ] || return 0
    local f=("¡Quedó joya! " "¡Listo el pollo! " "¡Joya, che! " "¡De diez! ")
    echo -n "${f[RANDOM % ${#f[@]}]}"
}

# Con el tono criollo, una frase para las tareas largas
criollo_tip() {
    criollo_on || return 0
    local f=("🧉 Mientras tanto, cebate un mate." "🧉 Esto tarda: buen momento para unos mates."
        "🧉 Andá poniendo la pava (guarda que no se hierva el agua).")
    echo -e "  ${CYAN}${f[RANDOM % ${#f[@]}]}${NC}"
}

# Opción escondida: "mate" (o 🧉) en el menú principal. Ceba un mate y prende o apaga el tono criollo.
mate_easter_egg() {
    local t i bar hot=false file="$STATE_DIR/tono-criollo"
    local frases=("¡Guarda que no se hierva el agua!" "Listo el pollo, pelada la gallina" "Pasame la yerba, che"
        "El que cebó, que no se queje" "A 80° y sin palito, como debe ser")
    [ $((RANDOM % 6)) -eq 0 ] && hot=true
    clear
    echo -e "${GREEN}"
    echo "        ( ("
    echo "         ) )"
    echo "      .______."
    echo "      |      |]    Calentando el agua..."
    echo "      \\      /"
    echo "       \`----´"
    echo -e "${NC}"
    for ((t = 20; t <= 100; t += 5)); do
        $hot || [ $t -le 80 ] || break
        bar=""
        for ((i = 20; i < 100; i += 6)); do
            if [ $i -lt $t ]; then bar+="█"; else bar+="░"; fi
        done
        printf "\r      [%s] %3d°" "$bar" "$t"
        sleep 0.08
    done
    echo ""
    if $hot; then
        echo -e "\n  ${RED}💨 ¡Uh, se hirvió el agua! Se te lavó el mate.${NC}"
        echo -e "  Tirá la yerba y empezá de nuevo 🧉"
    else
        echo -e "\n  ${GREEN}🧉 ${frases[RANDOM % ${#frases[@]}]}${NC}"
        echo -e "  El mate está servido."
    fi
    mkdir -p "$STATE_DIR"
    if [ -f "$file" ]; then
        rm -f "$file"
        echo -e "\n  Tono criollo: ${BOLD}APAGADO${NC}  (escribe \"mate\" de nuevo para prenderlo)"
    else
        touch "$file"
        echo -e "\n  Tono criollo: ${BOLD}ACTIVADO${NC}  (escribe \"mate\" de nuevo para apagarlo)"
    fi
    echo ""
    pause
}
log_error() { log "${RED}✗ $1${NC}"; }
log_warning() { log "${YELLOW}⚠ $1${NC}"; }
log_title() { log "\n${PURPLE}${BOLD}► $1${NC}\n"; }

# Título en recuadro. En una terminal angosta (celular, SSH desde el teléfono) el recuadro se partiría en
# pedazos: ahí va sin bordes, con una raya del ancho de la terminal.
box_title() {
    local cols line
    cols=$(tput cols 2>/dev/null || echo 80)
    if [ "$cols" -ge 70 ]; then
        echo "╔══════════════════════════════════════════════════════════════════╗"
        for line in "$@"; do echo "$line"; done
        echo "╚══════════════════════════════════════════════════════════════════╝"
    else
        printf -v line '%*s' "$((cols - 1))" ''
        echo "${line// /━}"
        for line in "$@"; do
            line=${line#║}; line=${line%║}
            line=${line#"${line%%[! ]*}"}; line=${line%"${line##*[! ]}"}
            echo " $line"
        done
        printf -v line '%*s' "$((cols - 1))" ''
        echo "${line// /━}"
    fi
}

print_header() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "║                       LINUX ULTIMATE TOOLS                       ║" "$(box_line "$(t 'Transformación y Optimización Extrema')")"
    echo -e "${NC}"
    local version
    version=$(os_release_value VERSION_ID)
    echo -e "${GREEN}🐧 $(t 'Detectado:') ${FLAVOR_NAME}${version:+ $version} · ${DESKTOP_NAME}${NC}"
    echo -e "${YELLOW}📁 $(t 'Log activo:') $LOG_FILE${NC}"
    echo -e "${CYAN}🔖 Linux Ultimate Tools ${UT_VERSION} (${UT_VERSION_DATE})${NC}"
    local special
    special=$(ut_special_day)
    [ -n "$special" ] && echo -e "${BOLD}${special}${NC}"
    echo ""
}

# Modo automático (perfiles): sin pausas ni preguntas; las confirmaciones responden "no"
AUTO_MODE=false
ASSUME_YES=false
ACTIVE_PROFILE=""

clear() {
    $AUTO_MODE || command clear
}

pause() {
    $AUTO_MODE && return 0
    echo -e "\n${YELLOW}─────────────────────────────────────────────────────────${NC}"
    echo -e "${YELLOW}📌 $(t 'Presiona Enter para continuar...')${NC}"
    read -r
}

confirm() {
    local prompt="$1"
    local response
    if [ "${FORCE_YES:-false}" = true ]; then
        echo -e "$prompt ${YELLOW}→ $(t 'sí (ya confirmado)')${NC}"
        return 0
    fi
    if $AUTO_MODE; then
        echo -e "$prompt ${YELLOW}→ $(t 'no (modo automático)')${NC}"
        return 1
    fi
    # Dentro de una opción de un menú, 0 vuelve a ese menú en cualquier pregunta s/n
    if [ -n "${MENU_SUBSHELL:-}" ]; then
        echo -e -n "$(t '%s (s/n, 0 = volver al menú):' "$prompt") "
    else
        echo -e -n "$(t '%s (s/n):' "$prompt") "
    fi
    read -r response
    if [ "$response" = 0 ] && [ -n "${MENU_SUBSHELL:-}" ]; then
        echo -e "${YELLOW}↩ $(t 'Volviendo al menú (lo que ya se hizo queda hecho)')${NC}"
        sleep 1
        exit 2
    fi
    [[ "$response" =~ ^([sSyY]|[sS][iI]|[sS]í|[sS]Í)$ ]]
}

# Corre una opción de un submenú en su propio subshell: si en una pregunta s/n respondes 0, se
# vuelve a ESE submenú (no al menú principal). Devuelve 2 si se canceló con 0
submenu_run() {
    ( MENU_SUBSHELL=1; "$@" )
    MENU_RC=$?
    return $MENU_RC
}

# Pausa después de una opción, salvo que se haya cancelado con 0 (no hay nada que leer)
menu_pause() {
    if [ "${MENU_RC:-0}" = 2 ]; then
        MENU_RC=0
        return 0
    fi
    MENU_RC=0
    pause
}

# ============================================================
# FUNCIONES DE EJECUCIÓN SEGURA
# ============================================================

# Ejecuta un comando guardando su salida en el log.
# Si falla, muestra el error en pantalla en lugar de ocultarlo.
run() {
    local desc="$1"
    shift
    echo "[$(date '+%H:%M:%S')] \$ $*" >> "$LOG_FILE"
    RUN_LOG_START=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    # Instalar, quitar o actualizar paquetes puede tardar minutos: con terminal se muestra el avance
    if [ -t 1 ] && progress_wanted "$@"; then
        run_with_progress "$desc" "$@"
        return
    fi
    "$@" >> "$LOG_FILE" 2>&1
    local rc=$?
    if [ $rc -ne 0 ]; then
        log_error "$(t '%s (código %s). Detalles en: %s' "$desc" "$rc" "$LOG_FILE")"
        show_command_errors "$RUN_LOG_START"
    fi
    return $rc
}

# Bytes a texto, como los muestra el sistema: 512 B, 12,3 KiB, 4,5 MiB, 1,2 GiB
size_human() {
    awk -v b="${1:-0}" 'BEGIN {
        split("B KiB MiB GiB TiB", u, " "); i = 1
        while (b >= 1024 && i < 5) { b /= 1024; i++ }
        s = (i == 1) ? sprintf("%d %s", b, u[i]) : sprintf("%.1f %s", b, u[i])
        sub(/\./, ",", s); print s
    }'
}

# Al final de un paso de limpieza: cuánto espacio se liberó, solo si se borró algo
freed_report() {
    [[ "${1:-0}" =~ ^[0-9]+$ ]] && [ "$1" -gt 0 ] && echo -e "  ${GREEN}✓ $(t 'Se liberaron %s' "$(size_human "$1")")${NC}"
    return 0
}

# Muestra el motivo de una falla: las líneas de error que el comando dejó en el registro (desde la línea $1)
show_command_errors() {
    local lines
    lines=$(tail -n +"$((${1:-0} + 1))" "$LOG_FILE" 2>/dev/null \
        | grep -a -E '^(E|W): |^Error|^dpkg: |[Ee]rror!|unmet dependencies|Depends: |exited with return code|failed for|not installable|Sub-process|errors were encountered|Errors were encountered' \
        | grep -av 'unsandboxed' | tail -n 8)
    [ -n "$lines" ] || return 0
    echo -e "${YELLOW}   $(t 'Motivo:')${NC}"
    sed 's/^/     /' <<< "$lines"
}

# ¿El comando es apt-get o pacman cambiando paquetes? (no las consultas rápidas)
progress_wanted() {
    local a
    for a in "$@"; do
        case $a in
            apt-get|pacman) return 0 ;;
        esac
    done
    return 1
}

# Barra de avance: [#######-------]  45%  01:23  Quitando libreoffice-core
progress_draw() {
    local pct="$1" text="$2" secs="$3" elapsed cols width filled bar line
    cols=$(tput cols 2>/dev/null || echo 80)
    printf -v elapsed '%02d:%02d' $((secs / 60)) $((secs % 60))
    if [ -n "$pct" ]; then
        width=20
        filled=$((pct * width / 100))
        printf -v bar '%*s' "$filled" ''
        bar=${bar// /#}
        printf -v bar '%-*s' "$width" "$bar"
        bar=${bar// /-}
        line="  [$bar] $(printf '%3d' "$pct")%  $elapsed  $text"
    else
        local spin='|/-\'
        line="  ${spin:$((secs % 4)):1} Trabajando...  $elapsed  $text"
    fi
    printf '\r\033[K%s' "${line:0:$((cols - 1))}"
}

run_with_progress() {
    local desc="$1"
    shift
    local status="" verb="Procesando" a cmd=() is_apt=false pid rc start line pct pkg n m
    for a in "$@"; do
        case $a in
            apt-get) is_apt=true ;;
            install|-S|-Syu|-Su) verb="Instalando" ;;
            purge|remove|-R|-Rns|-Rs) verb="Quitando" ;;
            autoremove) verb="Limpiando" ;;
            full-upgrade|upgrade|dist-upgrade) verb="Actualizando" ;;
        esac
    done
    if $is_apt && [ "$1" = sudo ]; then
        # apt informa su avance real por un descriptor aparte (APT::Status-Fd). El archivo va dentro de una
        # carpeta propia: en /tmp directo, root no puede escribir en un archivo de otro usuario (fs.protected_regular)
        status=$(mktemp -d)/avance && : > "$status"
        shift
        cmd=(sudo bash -c 'exec 3>>"$1"; shift; exec "$@"' _ "$status")
        for a in "$@"; do
            cmd+=("$a")
            [ "$a" = apt-get ] && cmd+=(-o APT::Status-Fd=3)
        done
    else
        cmd=("$@")
    fi
    "${cmd[@]}" >> "$LOG_FILE" 2>&1 &
    pid=$!
    start=$SECONDS
    # sudo corre como root: se mira /proc en vez de kill -0
    while [ -d "/proc/$pid" ]; do
        pct="" line=""
        if [ -n "$status" ]; then
            line=$(grep -a -E '^(pm|dl)status:' "$status" 2>/dev/null | tail -1)
            if [ -n "$line" ]; then
                IFS=: read -r _ pkg pct _ <<< "$line"
                pct=${pct%%.*}
                if [[ "$line" == dlstatus:* ]]; then
                    line="Descargando"
                elif [ "$pkg" = dpkg-exec ]; then
                    line="Preparando..."
                else
                    line="$verb $pkg"
                fi
            fi
        else
            # pacman escribe "( 3/12) eliminando paquete": el avance sale de ahí
            line=$(tail -n 5 "$LOG_FILE" 2>/dev/null | grep -a -E '^\( *[0-9]+/[0-9]+\)' | tail -1)
            if [[ "$line" =~ ^\(\ *([0-9]+)/([0-9]+)\)\ *(.*)$ ]]; then
                n=${BASH_REMATCH[1]} m=${BASH_REMATCH[2]}
                pct=$((n * 100 / m))
                line=${BASH_REMATCH[3]}
            else
                line=$(tail -n 1 "$LOG_FILE" 2>/dev/null | tr -d '\r')
            fi
        fi
        [[ "$pct" =~ ^[0-9]+$ ]] || pct=""
        progress_draw "$pct" "$line" $((SECONDS - start))
        sleep 0.5
    done
    wait "$pid"
    rc=$?
    printf '\r\033[K'
    [ -n "$status" ] && rm -f "$status" && rmdir "${status%/avance}" 2>/dev/null
    if [ $rc -ne 0 ]; then
        log_error "$(t '%s (código %s). Detalles en: %s' "$desc" "$rc" "$LOG_FILE")"
        show_command_errors "${RUN_LOG_START:-0}"
    elif [ $((SECONDS - start)) -ge 3 ]; then
        echo -e "  ${GREEN}✓ $(t 'Listo en %s' "$(printf '%02d:%02d' $(((SECONDS - start) / 60)) $(((SECONDS - start) % 60)))")${NC}"
    fi
    return $rc
}

# Nombre del script en la pestaña y la ventana de la terminal (Konsole muestra la carpeta si no)
set_terminal_title() {
    [ -t 1 ] || return 0
    printf '\033]0;%s\007\033]30;%s\007' "$1" "$1"
    trap 'printf "\033]30;\007"' EXIT
}

# Como 'run', pero mostrando la salida en pantalla (para operaciones largas)
run_visible() {
    local desc="$1"
    shift
    echo "[$(date '+%H:%M:%S')] \$ $*" >> "$LOG_FILE"
    "$@" 2>&1 | tee -a "$LOG_FILE"
    local rc=${PIPESTATUS[0]}
    if [ "$rc" -ne 0 ]; then
        log_error "$desc (código $rc). Detalles en: $LOG_FILE"
    fi
    return "$rc"
}

# Instala desde Flatpak mostrando qué baja, cuánto pesa y el avance (porcentaje y velocidad).
# Flatpak solo muestra la barra si escribe en una terminal: por eso no se pasa por tee, sino
# por "script", que le da una terminal y a la vez guarda lo que muestra en el registro.
# Uso: flatpak_install "mensaje si falla" [--system] remoto ref...
flatpak_install() {
    local desc="$1" cmd tmp rc
    shift
    echo -e "${CYAN}  ⬇ $(t 'Flathub: primero sale qué se descarga y cuánto pesa, después el avance.')${NC}"
    echo -e "${CYAN}    $(t 'La primera vez también baja la base que usa la app (puede pesar varios cientos de MB).')${NC}"
    echo "[$(date '+%H:%M:%S')] \$ sudo flatpak install -y $*" >> "$LOG_FILE"
    if [ -t 0 ] && [ -t 1 ] && command -v script &> /dev/null && tmp=$(mktemp 2>/dev/null); then
        printf -v cmd '%q ' sudo flatpak install -y "$@"
        script -qec "$cmd" "$tmp"
        rc=$?
        # Al registro sin colores ni las líneas repetidas de la barra
        tr -d '\000' < "$tmp" | tr '\r' '\n' | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -v -e '^[[:space:]]*$' -e '^Script \(started\|done\) on ' | awk '!seen[$0]++' >> "$LOG_FILE"
        rm -f "$tmp"
    else
        sudo flatpak install -y --noninteractive "$@" 2>&1 | tee -a "$LOG_FILE"
        rc=${PIPESTATUS[0]}
    fi
    [ "$rc" -ne 0 ] && log_error "$(t '%s (código %s). Detalles en: %s' "$desc" "$rc" "$LOG_FILE")"
    return "$rc"
}

# Opción 1: actualizar los paquetes o subir a la versión nueva del sistema
system_update_menu() {
    local option
    while true; do
        clear
        echo -e "${GREEN}${BOLD}"
        box_title "$(box_line "🔄 $(t 'ACTUALIZAR SISTEMA')")"
        echo -e "${NC}"
        echo -e "${GREEN}🐧 $(t 'Sistema:') ${BOLD}$(os_release_value PRETTY_NAME)${NC}\n"
        echo -e "  ${GREEN}1)${NC} 🔄 $(t 'Actualizar paquetes (lo de todos los días: arreglos de seguridad y programas)')"
        echo -e "  ${GREEN}2)${NC} ⬆️ $(t 'Subir de versión (dist-upgrade: p. ej. de una versión a la siguiente)')"
        echo -e "\n  ${GREEN}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-2):') " option
        case $option in
            1) submenu_run system_update ;;
            2) submenu_run release_upgrade; menu_pause ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1 ;;
        esac
    done
}

release_upgrade_header() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "⬆️  $(t 'SUBIR DE VERSIÓN')")"
    echo -e "${NC}"
    echo -e "${GREEN}🐧 $(t 'Versión actual:') ${BOLD}$(os_release_value PRETTY_NAME)${NC}\n"
}

# Lo que conviene saber antes de subir de versión. Devuelve 1 si no se puede seguir
release_upgrade_warnings() {
    if [ -f /var/run/reboot-required ]; then
        log_warning "$(t 'Hay una actualización esperando un reinicio: reinicia primero y vuelve a esta opción')"
        return 1
    fi
    echo -e "${YELLOW}⚠ $(t 'Antes de subir de versión:')${NC}"
    echo -e "${YELLOW}  • $(t 'Haz una copia de tus archivos (o una instantánea con Timeshift).')${NC}"
    echo -e "${YELLOW}  • $(t 'Tarda entre 30 minutos y un par de horas: deja la PC enchufada y con internet.')${NC}"
    echo -e "${YELLOW}  • $(t 'No cierres esta ventana ni apagues la PC hasta que termine.')${NC}"
    echo -e "${YELLOW}  • $(t 'Los repositorios de terceros (PPA, Chrome, Docker...) pueden quedar desactivados:')${NC}"
    echo -e "${YELLOW}    $(t 'se vuelven a activar cuando tengan versión para el sistema nuevo.')${NC}\n"
    if [ -n "$SSH_CONNECTION" ]; then
        echo -e "${YELLOW}ℹ $(t 'Estás por SSH: si se corta, la subida se interrumpe. Mejor usar tmux o screen.')${NC}\n"
    fi
    return 0
}

# Número de una opción del menú principal en ESTE script (cada script tiene su lista en MAIN_MENU_KEYS).
# Los textos que dicen "opción N" usan esto, así no se desordenan si el menú cambia
menu_n() {
    local i
    for i in "${!MAIN_MENU_KEYS[@]}"; do
        [ "${MAIN_MENU_KEYS[$i]}" = "$1" ] && { echo $((i + 1)); return 0; }
    done
    echo "?"
}

# Tecla del menú de arranque de la placa (el que se abre al encender para elegir disco o USB).
# Cada marca usa la suya: se busca por el fabricante de la placa (o de la notebook).
# Sin argumento: "F12"; con "--texto": "F12 en tu placa Gigabyte" (o "en tu notebook ...").
# Si la marca no se conoce: "F8, F11 o F12" (con "--texto": "F8, F11 o F12 según tu placa")
boot_menu_key() {
    local dmi="${DMI_DIR:-/sys/class/dmi/id}" vendor chassis key="" brand="" laptop=false
    vendor="$(cat "$dmi/board_vendor" "$dmi/sys_vendor" 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr '\n' ' ')"
    chassis="$(cat "$dmi/chassis_type" 2>/dev/null)"
    case "$chassis" in 8|9|10|14|31|32) laptop=true ;; esac
    case "$vendor" in
        *asus*)             brand="ASUS";     if $laptop; then key="Esc"; else key="F8"; fi ;;
        *micro-star*|*msi*) brand="MSI";      key="F11" ;;
        *gigabyte*)         brand="Gigabyte"; key="F12" ;;
        *asrock*)           brand="ASRock";   key="F11" ;;
        *dell*)             brand="Dell";     key="F12" ;;
        *hewlett*|hp\ *|*\ hp\ *) brand="HP"; key="F9" ;;
        *lenovo*)           brand="Lenovo";   key="F12" ;;
        *acer*)             brand="Acer";     key="F12" ;;
        *toshiba*|*dynabook*) brand="Toshiba"; key="F12" ;;
        *sony*)             brand="Sony";     key="F11" ;;
        *biostar*)          brand="Biostar";  key="F9" ;;
        *huawei*)           brand="Huawei";   key="F12" ;;
        *framework*)        brand="Framework"; key="F12" ;;
        *samsung*)          brand="Samsung";  key="F10" ;;
        *intel*)            brand="Intel";    key="F10" ;;
    esac
    if [ -z "$key" ]; then
        if [ "${1:-}" = "--texto" ]; then echo "$(t 'F8, F11 o F12 según tu placa')"; else echo "$(t 'F8, F11 o F12')"; fi
    elif [ "${1:-}" = "--texto" ]; then
        if $laptop; then echo "$(t '%s en tu notebook %s' "$key" "$brand")"; else echo "$(t '%s en tu placa %s' "$key" "$brand")"; fi
    else
        echo "$key"
    fi
}

# Las salidas que el script interpreta se piden en inglés: con el sistema en español,
# apt-cache escribe "Candidato:" o "Depende:" en lugar de "Candidate:" o "Depends:",
# y free escribe "Mem.:" en lugar de "Mem:".
apt-cache() { LC_ALL=C command apt-cache "$@"; }
free() { LC_ALL=C command free "$@"; }

# Sin preguntas: ante un archivo de configuración modificado se conserva el del usuario
APT_OPTS=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
APT_LISTS_FRESH=false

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
    run "Falló 'apt update'" sudo apt-get update || return 1
    APT_LISTS_FRESH=true
}

# Paso «Eliminando paquetes huérfanos» de la actualización: apt-get autoremove --purge, y al final cuánto ocupaban
# los paquetes que de verdad se quitaron (su tamaño instalado, que dpkg anota en KiB)
apt_autoremove_freed() {
    local pkgs=() p s kib=0 rc
    local -A sizes=()
    mapfile -t pkgs < <(LC_ALL=C apt-get -s autoremove --purge 2>/dev/null | awk '/^(Purg|Remv) / {print $2}')
    for p in "${pkgs[@]}"; do
        sizes[$p]=$(dpkg-query -W -f='${Installed-Size}' "$p" 2>/dev/null)
    done
    run "Falló autoremove" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    rc=$?
    for p in "${pkgs[@]}"; do
        dpkg-query -W -f='${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' && continue
        s=${sizes[$p]}
        [[ "$s" =~ ^[0-9]+$ ]] && kib=$((kib + s))
    done
    freed_report $((kib * 1024))
    return $rc
}

# Paso «Limpiando caché de paquetes»: apt-get autoclean, y al final cuánto pesaban los .deb que borró de la caché
apt_cache_bytes() {
    find /var/cache/apt/archives -maxdepth 1 -type f -name '*.deb' -printf '%s\n' 2>/dev/null | awk '{s += $1} END {printf "%d\n", s}'
}
apt_autoclean_freed() {
    local before rc
    before=$(apt_cache_bytes)
    run "Falló autoclean" sudo apt-get autoclean -y
    rc=$?
    freed_report $((before - $(apt_cache_bytes)))
    return $rc
}
apt_install() { run "No se pudo instalar: $*" sudo env DEBIAN_FRONTEND=noninteractive apt-get install "${APT_OPTS[@]}" "$@"; }
apt_purge() { run "No se pudo eliminar: $*" sudo env DEBIAN_FRONTEND=noninteractive apt-get purge "${APT_OPTS[@]}" "$@"; }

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
    if ! run "No se pudo descargar la clave de $name" wget -qO "$tmp/clave" "$url" || ! [ -s "$tmp/clave" ]; then
        [ -s "$tmp/clave" ] || log_error "La clave de $name llegó vacía ($url)"
        rm -rf "$tmp"
        return 1
    fi
    # Huellas de las claves principales del archivo (sin tocar el llavero del usuario)
    got=$(gpg --batch --homedir "$tmp" --show-keys --with-colons "$tmp/clave" 2>/dev/null \
        | awk -F: '$1 == "pub" {p = 1; next} $1 == "fpr" && p {print $10; p = 0}')
    if [ -z "$got" ]; then
        log_error "Lo que se bajó de $url no es una clave válida: no se agrega el repositorio de $name"
        rm -rf "$tmp"
        return 1
    fi
    if [ -n "$want" ]; then
        for fp in $got; do
            if [[ " $want " != *" $fp "* ]]; then
                log_error "La clave de $name no es la esperada (huella $fp): no se agrega su repositorio"
                echo -e "${YELLOW}   Puede que $name haya cambiado de clave o que la descarga no sea legítima.${NC}"
                echo -e "${YELLOW}   Avísanos en el repositorio de Linux Ultimate Tools para revisarlo.${NC}"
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
    run "No se pudo instalar la clave de $name" sudo install -m 0644 "$tmp/clave" "$dest"
    local rc=$?
    rm -rf "$tmp"
    # Con la huella fijada, se renueva sola cada día (ver keys_renew_setup)
    [ $rc -eq 0 ] && keys_renew_register "$id" "$dest" "$url" "$want"
    return $rc
}
# Renovación de las claves de los repositorios externos (Spotify, Brave, Edge, Mozilla, XanMod,
# Liquorix), aunque se actualice con Discover, el Centro de software o apt sin pasar por el script:
# un temporizador de systemd la corre cada día. Ver keys_renew_setup.
KEYS_RENEW_BIN="/usr/local/sbin/linux-ultimate-tools-claves"
KEYS_RENEW_LIST="/etc/linux-ultimate-tools/claves.list"
KEYS_RENEW_UNIT="linux-ultimate-tools-claves"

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
    echo -e "  ${CYAN}Claves de los repositorios externos (Spotify, Brave, Edge...):${NC}"
    local out
    out=$(sudo "$KEYS_RENEW_BIN" 2>&1)
    echo "$out" >> "$LOG_FILE"
    if [ -n "$out" ]; then
        sed 's/^/    /' <<< "$out"
    else
        echo -e "    ${GREEN}✓ al día${NC}"
    fi
    return 0
}

# Quita paquetes del registro de instalados
forget_installed() {
    local p
    for p in "$@"; do
        [ -f "$INSTALLED_LIST" ] && sed -i "/^${p//./\\.}\$/d" "$INSTALLED_LIST"
        [ -f "$INSTALL_ORIGIN" ] && sed -i "/^${p//./\\.}|/d" "$INSTALL_ORIGIN"
    done
    return 0
}

# Anota en el registro un programa instalado por el script, con la fecha y de dónde salió
record_installed() {
    local pkg="$1" origin="$2"
    mkdir -p "$STATE_DIR"
    echo "$pkg" >> "$INSTALLED_LIST"
    sort -u -o "$INSTALLED_LIST" "$INSTALLED_LIST"
    [ -f "$INSTALL_ORIGIN" ] && sed -i "/^${pkg//./\\.}|/d" "$INSTALL_ORIGIN"
    echo "$pkg|$(date '+%Y-%m-%d %H:%M')|$origin" >> "$INSTALL_ORIGIN"
}

# "origen, fecha" de un programa del registro (vacío si no está anotado)
install_origin() {
    [ -f "$INSTALL_ORIGIN" ] || return 0
    awk -F'|' -v p="$1" '$1 == p {o = $3 ", instalado el " $2} END {if (o) print o}' "$INSTALL_ORIGIN"
}

# Lista los paquetes instalados que coinciden con los patrones dados
installed_pkgs() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' "$@" 2>/dev/null | awk '$1 ~ /^.i/ {print $2}'
}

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

# Dependencias y recomendaciones del meta-paquete del sabor (las apps originales)
flavor_meta_pkgs() {
    [ -n "$FLAVOR_META" ] || return 0
    apt-cache depends "$FLAVOR_META" 2>/dev/null \
        | awk '$1 ~ /^\|?(Depends|Recommends):$/ && $2 !~ /^</ {print $2}' | sort -u
}
# Paquete fuente de cada paquete instalado (de qué programa es): vlc, vlc-bin y vlc-plugin-* → vlc
pkg_sources() {
    dpkg-query -W -f='${source:Package}\n' "$@" 2>/dev/null | sort -u
}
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
# Opciones de red y de fuentes para la actualización en curso (las pone apt_update_checked):
# APT_NET_OPTS = por IPv4 si por IPv6 no respondía; APT_SRC_OPTS = espejo temporal (sin tocar tus fuentes)
APT_NET_OPTS=()
APT_SRC_OPTS=()
APT_SRC_TMP=""
UPDATE_PARTIAL=false

# Repositorios que no respondieron en el último "apt update" (lo que quedó en el registro desde la línea $1)
apt_update_failed() {
    tail -n +"$(( $1 + 1 ))" "$LOG_FILE" 2>/dev/null \
        | grep -aE '^(W|E): (Fallo al obtener|Failed to fetch|No se pudo obtener|Some index files)' \
        | grep -aoE 'https?://[^/ ]+' | sed 's#https\?://##' | sort -u | tr '\n' ' '
}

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

# "apt update" que no da por buena una lista vieja. apt termina bien aunque un repositorio no responda
# (solo deja una advertencia): aquí se detecta, se reintenta por IPv4 y, si los que fallan son los
# servidores de Ubuntu, se ofrece un espejo solo para esta actualización (con una copia de tus fuentes:
# los archivos del sistema no se cambian). Devuelve 1 si falla del todo, 2 si quedaron repositorios sin leer
apt_update_checked() {
    local start failed mirror f
    APT_NET_OPTS=() APT_SRC_OPTS=()
    UPDATE_PARTIAL=false
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "Falló 'apt update'" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update || return 1
    failed=$(apt_update_failed "$start")
    [ -z "$failed" ] && return 0

    echo -e "${YELLOW}⚠ $(t 'No respondieron: %s→ se reintenta por IPv4' "${failed}")${NC}"
    APT_NET_OPTS=(-o Acquire::ForceIPv4=true)
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "Falló 'apt update'" sudo apt-get "${APT_NET_OPTS[@]}" -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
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
            run_visible "Falló 'apt update'" sudo apt-get "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" \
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

# Borra la copia temporal de las fuentes (si se usó un espejo)
apt_update_cleanup() {
    if [ -n "$APT_SRC_TMP" ] && [ -d "$APT_SRC_TMP" ]; then
        rm -f -- "${APT_SRC_TMP:?}"/sources.list "${APT_SRC_TMP:?}"/sources.list.d/*
        rmdir -- "${APT_SRC_TMP:?}/sources.list.d" "${APT_SRC_TMP:?}" 2>/dev/null
    fi
    APT_SRC_TMP="" APT_SRC_OPTS=() APT_NET_OPTS=()
}

SYSCTL_FILE="/etc/sysctl.d/99-ubuntu-ultimate-tools.conf"
BBR_MODULES_FILE="/etc/modules-load.d/ubuntu-ultimate-tools-bbr.conf"

# Aplica un parámetro sysctl y lo deja persistente sin duplicar líneas
set_sysctl() {
    local key="$1" value="$2"
    run "No se pudo aplicar $key=$value" sudo sysctl -w "$key=$value"
    # Versiones anteriores añadían líneas repetidas en /etc/sysctl.conf
    sudo sed -i "/^${key//./\\.}=/d" /etc/sysctl.conf 2>/dev/null
    sudo touch "$SYSCTL_FILE"
    if grep -q "^${key//./\\.} *=" "$SYSCTL_FILE"; then
        sudo sed -i "s|^${key//./\\.} *=.*|$key = $value|" "$SYSCTL_FILE"
    else
        echo "$key = $value" | sudo tee -a "$SYSCTL_FILE" > /dev/null
    fi
}

# Colores de alto contraste para whiptail: los de fábrica (azul y gris claro) se leen
# mal con muchos temas de Konsole. Se respeta NEWT_COLORS si el usuario ya lo definió.
WHIPTAIL_COLORS='
root=white,black
border=cyan,black
window=white,black
shadow=black,black
title=brightcyan,black
textbox=white,black
listbox=white,black
actlistbox=black,cyan
sellistbox=white,black
actsellistbox=black,cyan
checkbox=white,black
actcheckbox=black,cyan
button=white,blue
actbutton=black,cyan
compactbutton=white,black
helpline=white,black
roottext=white,black
'

# Colores de dialog iguales a los del script: fondo oscuro y la línea del cursor resaltada en celeste.
# Lo resaltado va SIN negrita: muchas terminales (Konsole) muestran el negro en negrita como gris
# claro, y sobre celeste no se lee.
DIALOG_RC='use_shadow = OFF
use_colors = ON
screen_color = (WHITE,BLACK,OFF)
dialog_color = (WHITE,BLACK,OFF)
title_color = (CYAN,BLACK,ON)
border_color = (CYAN,BLACK,OFF)
border2_color = (CYAN,BLACK,OFF)
button_active_color = (BLACK,CYAN,OFF)
button_inactive_color = (WHITE,BLACK,OFF)
button_key_active_color = (BLACK,CYAN,OFF)
button_key_inactive_color = (WHITE,BLACK,ON)
button_label_active_color = (BLACK,CYAN,OFF)
button_label_inactive_color = (WHITE,BLACK,ON)
menubox_color = (WHITE,BLACK,OFF)
menubox_border_color = (CYAN,BLACK,OFF)
menubox_border2_color = (CYAN,BLACK,OFF)
item_color = (WHITE,BLACK,OFF)
item_selected_color = (BLACK,CYAN,OFF)
tag_color = (CYAN,BLACK,OFF)
tag_selected_color = (BLACK,CYAN,OFF)
tag_key_color = (CYAN,BLACK,OFF)
tag_key_selected_color = (BLACK,CYAN,OFF)
check_color = (WHITE,BLACK,OFF)
check_selected_color = (BLACK,CYAN,OFF)
uarrow_color = (CYAN,BLACK,ON)
darrow_color = (CYAN,BLACK,ON)
position_indicator_color = (CYAN,BLACK,ON)'

# whiptail (viene en todas las distros) solo marca la casilla del cursor, no la línea; dialog sí
# resalta la línea entera. Si no está dialog, se ofrece instalarlo una vez (~300 KB).
checklist_tool() {
    if command -v dialog &> /dev/null; then
        echo dialog
        return
    fi
    if ! $AUTO_MODE && [ ! -f "$STATE_DIR/dialog-preguntado" ]; then
        mkdir -p "$STATE_DIR"
        touch "$STATE_DIR/dialog-preguntado"
        echo -e "${CYAN}ℹ Las listas con casillas se ven mejor con 'dialog': resalta la línea donde está el cursor${NC}" >&2
        echo -e "${CYAN}  (~300 KB, de los repositorios oficiales; se quita en $(menu_n deshacer) → 1).${NC}" >&2
        if confirm "${CYAN}¿Instalar dialog?${NC}" >&2; then
            if declare -F apt_install_recorded > /dev/null; then
                { apt_update; apt_install_recorded dialog; } >&2
            else
                pkg_install_recorded dialog >&2
            fi
            command -v dialog &> /dev/null && { echo dialog; return; }
        fi
    fi
    command -v whiptail &> /dev/null && echo whiptail
}

# Lista con casillas: barra espaciadora para marcar, Enter para aceptar.
# Entradas "paquete|descripción" o "paquete|descripción|ON" (casilla ya marcada);
# deja lo elegido en CHOSEN. Devuelve 1 si se cancela.
# Con CHECKLIST_NOTAGS=true no se muestra la columna de nombres internos.
# Si no hay dialog ni whiptail (o no es una terminal interactiva) se elige escribiendo números;
# LISTAS=numeros lo fuerza. En el celular (Termux) también son casillas: dialog va sin ratón para
# que tocar la pantalla siga abriendo el teclado.
checklist_select() {
    local title="$1" text="$2"
    shift 2
    local entries=("$@") args=() entry name desc status i=0 input num tool="" has_sys=false width
    CHOSEN=()
    width=$(tput cols 2>/dev/null || echo 80)

    [ -t 0 ] && [ -t 1 ] && [ "${LISTAS:-}" != numeros ] && tool=$(checklist_tool)
    if [ -n "$tool" ]; then
        local cols lines w h lh tagw=0 max_desc out notags="${CHECKLIST_NOTAGS:-}"
        cols=$(tput cols 2>/dev/null || echo 80)
        lines=$(tput lines 2>/dev/null || echo 24)
        # Ancho según la terminal (entre 60 y 120 columnas) y alto justo para la lista
        w=$((cols - 4))
        [ "$w" -gt 120 ] && w=120
        [ "$w" -lt 60 ] && w=$((cols < 62 ? cols - 2 : 60))
        if [ -z "$notags" ]; then
            for entry in "${entries[@]}"; do
                name=${entry%%|*}
                [ ${#name} -gt "$tagw" ] && tagw=${#name}
            done
            [ "$tagw" -gt 28 ] && tagw=28
        fi
        # Lo que queda para la descripción: así ningún renglón se sale del recuadro
        max_desc=$((w - tagw - 14))
        [ "$max_desc" -lt 12 ] && max_desc=12
        for entry in "${entries[@]}"; do
            status=off
            [[ "$entry" == *"|ON" ]] && { status=on; entry=${entry%|ON}; }
            name=${entry%%|*}
            desc=${entry#*|}
            local sysmark=false
            [[ "$desc" == SYS::* ]] && { sysmark=true; desc=${desc#SYS::}; has_sys=true; }
            # Sin el emoji inicial: se calcula mal su ancho y descuadra la lista
            [[ "$desc" == *" "* ]] && [[ "${desc%% *}" != *[A-Za-z0-9]* ]] && desc=${desc#* }
            if $sysmark; then
                if [ "$tool" = dialog ]; then desc="\\Z1⚠ SISTEMA\\Zn $desc"; else desc="⚠ SISTEMA: $desc"; fi
            fi
            # whiptail no se adapta: se recorta al ancho de ahora. dialog se ajusta solo (también al
            # agrandar o achicar la ventana), así que solo se limita a algo razonable
            if [ "$tool" = whiptail ]; then
                [ ${#desc} -gt "$max_desc" ] && desc="${desc:0:$((max_desc - 1))}…"
            else
                [ ${#desc} -gt 100 ] && desc="${desc:0:99}…"
            fi
            args+=("$name" "$desc" "$status")
        done
        lh=${#entries[@]}
        [ "$lh" -gt $((lines - 12)) ] && lh=$((lines - 12))
        [ "$lh" -lt 3 ] && lh=3
        h=$((lh + 10))
        if [ "$tool" = dialog ]; then
            # Tamaño 0 0 0 = automático: dialog lo calcula y lo recalcula si cambias el tamaño de la ventana
            local rc_file
            rc_file=$(mktemp)
            printf '%s\n' "$DIALOG_RC" > "$rc_file"
            $has_sys && text="$text\n\Z1⚠ SISTEMA\Zn = herramienta del sistema o de tu distribución: quítala solo si sabes que no la usas"
            # --no-mouse: con el ratón activado, en Termux tocar la pantalla ya no abre el teclado
            out=$(DIALOGRC="${DIALOGRC:-$rc_file}" NCURSES_NO_UTF8_ACS=1 dialog --no-mouse --colors --title " $title " --ok-label "Aceptar" --cancel-label "Cancelar" \
                --separate-output ${notags:+--no-tags} \
                --checklist "$text\n\nEspacio: marcar/desmarcar · Flechas: moverse · Enter: aceptar" \
                0 0 0 "${args[@]}" 3>&1 1>&2 2>&3)
            local rc=$?
            rm -f "$rc_file"
            [ $rc -eq 0 ] || return 1
        else
            $has_sys && text="$text\n⚠ SISTEMA = herramienta del sistema o de tu distribución: quítala solo si sabes que no la usas"
            out=$(NEWT_COLORS="${NEWT_COLORS:-$WHIPTAIL_COLORS}" \
                whiptail --title "$title" --ok-button "Aceptar" --cancel-button "Cancelar" \
                --separate-output ${notags:+--notags} \
                --checklist "$text\n\nEspacio: marcar/desmarcar · Flechas: moverse · Enter: aceptar" \
                "$h" "$w" "$lh" "${args[@]}" 3>&1 1>&2 2>&3) || return 1
        fi
        [ -n "$out" ] && mapfile -t CHOSEN <<< "$out"
        return 0
    fi

    echo -e "${CYAN}$text${NC}\n"
    for entry in "${entries[@]}"; do
        i=$((i + 1))
        status=" "
        [[ "$entry" == *"|ON" ]] && { status="x"; entry=${entry%|ON}; }
        [[ "${entry#*|}" == SYS::* ]] && entry="${entry%%|*}|⚠ SISTEMA: ${entry#*|SYS::}"
        if [ "$width" -lt 70 ]; then
            # Pantalla angosta: solo la descripción, recortada para que no se parta en dos renglones
            desc=${entry#*|}
            [ ${#desc} -gt $((width - 12)) ] && desc="${desc:0:$((width - 13))}…"
            printf "${CYAN}%2s)${NC} [%s] %s\n" "$i" "$status" "$desc"
        elif [ -n "$CHECKLIST_NOTAGS" ]; then
            printf "  ${CYAN}[%2s]${NC} [%s] %s\n" "$i" "$status" "${entry#*|}"
        else
            printf "  ${CYAN}[%2s]${NC} [%s] %-22s - %s\n" "$i" "$status" "${entry%%|*}" "${entry#*|}"
        fi
    done
    echo -e "\n${CYAN}([x] = marcado ahora; escribe todos los que quieras dejar marcados; 0 o Enter = volver)${NC}"
    read -r -p "🔢 Números separados por espacio: " input
    # Sin respuesta (o 0) no se cambia nada (no significa "desmarcar todo")
    [ -n "${input// /}" ] && [ "${input// /}" != 0 ] || return 1
    for num in $input; do
        if [[ "$num" =~ ^[0-9]+$ ]] && [ "$num" -ge 1 ] && [ "$num" -le ${#entries[@]} ]; then
            CHOSEN+=("${entries[$((num - 1))]%%|*}")
        fi
    done
}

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

has_desktop() { [ "$FLAVOR" != server ]; }

# Aviso para las opciones que dependen de un escritorio concreto
desktop_only() {
    local needed="$1" what="$2"
    [[ " $needed " == *" $DESKTOP "* ]] && return 0
    log_warning "$what no está disponible en $FLAVOR_NAME ($DESKTOP_NAME)"
    return 1
}

# ------------------------------------------------------------
# Apps que se pueden eliminar. Salen de los meta-paquetes de cada sabor,
# SIN las piezas del escritorio (gestor de archivos, configuración, panel,
# sesión, ventanas, red, sonido, energía, notificaciones, portales...).
# Solo se muestran las que están instaladas.
# ------------------------------------------------------------

# Comunes a varios sabores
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
APPS_BUDGIE=(
    "gedit|📝 Gedit (editor de texto)"
    "atril|📖 Atril (visor de PDF)"
    "mate-calc|🧮 Calculadora"
    "mate-system-monitor|📊 Monitor del sistema"
)
# shellcheck disable=SC2034  # se usa por referencia en flavor_app_list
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
print_pkgs_described() {
    local p d
    for p in "$@"; do
        d=$(pkg_summary "$p")
        if [ -n "$d" ]; then
            [ ${#d} -gt 70 ] && d="${d:0:69}…"
            echo -e "  ${YELLOW}•${NC} $p ${CYAN}— $d${NC}"
        else
            echo -e "  ${YELLOW}•${NC} $p"
        fi
    done
}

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

# ============================================================
# OPCIÓN 4: ELIMINAR APLICACIONES (COLOR: CIAN)
# ============================================================

# Apps con ícono en el menú que no están en la lista conocida: se detectan solas en cualquier
# distro (cada .desktop de /usr/share/applications se busca en el gestor de paquetes)
desktop_file_owners() {
    local files=() f owned
    shopt -s nullglob
    files=(/usr/share/applications/*.desktop /usr/local/share/applications/*.desktop)
    shopt -u nullglob
    [ ${#files[@]} -gt 0 ] || return 0
    if command -v dpkg-query &> /dev/null; then
        # "paquete: ruta" (o "paquete:amd64: ruta")
        owned=$(dpkg-query -S "${files[@]}" 2>/dev/null \
            | awk -F': ' '{split($1, p, ", "); sub(/:.*/, "", p[1]); print p[1], $2}')
    elif command -v pacman &> /dev/null; then
        # "ruta is owned by paquete versión"
        owned=$(LC_ALL=C pacman -Qo "${files[@]}" 2>/dev/null | awk '{print $(NF-1), $1}')
    fi
    [ -n "$owned" ] && echo "$owned"
    # Los que no son de ningún paquete (instalados a mano): "- ruta"
    for f in "${files[@]}"; do
        grep -qF " $f" <<< "$owned" || echo "- $f"
    done
}

# Nunca se ofrecen: piezas del escritorio, la terminal (la que estás usando) ni paneles de configuración
DETECT_SKIP_PKGS=(konsole gnome-terminal gnome-console kgx xfce4-terminal qterminal mate-terminal lxterminal
    terminator tilix xterm kitty sudo policykit-1 polkitd)

detected_app_entries() {
    local -A seen=() important=()
    local k pkg path name desc stem known=" $* "
    for k in "$@" "${CORE_PKGS[@]}" "${DETECT_SKIP_PKGS[@]}"; do
        seen[$k]=1
    done
    # Paquetes que la distribución marca como imprescindibles (Debian/Ubuntu: prioridad required o important)
    if command -v dpkg-query &> /dev/null; then
        while read -r k; do important[$k]=1; done < <(dpkg-query -W -f='${Package} ${Priority}\n' 2>/dev/null \
            | awk '$2 == "required" || $2 == "important" {print $1}')
    fi
    while read -r pkg path; do
        [ -n "$pkg" ] && [ -f "$path" ] || continue
        if [ "$pkg" = - ]; then
            name=$(awk '/^\[/ {main = ($0 == "[Desktop Entry]")} main && /^Name=/ {sub(/^[^=]*=/, ""); print; exit}' "$path")
            grep -qiE '^(NoDisplay|Hidden)=true' "$path" || echo "-|${name:-$(basename "$path" .desktop)}"
            continue
        fi
        [ -n "${seen[$pkg]:-}" ] || [ -n "${important[$pkg]:-}" ] && continue
        # libreoffice-common, foo-data...: es la misma app que una de la lista conocida
        stem=${pkg%-common}
        stem=${stem%-data}
        [ "$stem" != "$pkg" ] && [[ "$known" == *" $stem-"* ]] && continue
        grep -qiE '^(NoDisplay|Hidden)=true' "$path" && continue
        grep -q '^Type=Application' "$path" || continue
        # Nombre en castellano si lo tiene, solo de la sección principal (no de sus acciones)
        name=$(awk '/^\[/ {main = ($0 == "[Desktop Entry]")} main && /^Name\[es\]=/ {sub(/^[^=]*=/, ""); print; exit}' "$path")
        [ -n "$name" ] || name=$(awk '/^\[/ {main = ($0 == "[Desktop Entry]")} main && /^Name=/ {sub(/^[^=]*=/, ""); print; exit}' "$path")
        # Qué es: nombre genérico ("Navegador web") o, si no tiene, el comentario del .desktop
        desc=""
        for k in 'GenericName[es]' GenericName 'Comment[es]' Comment; do
            desc=$(awk -v key="$k=" '/^\[/ {main = ($0 == "[Desktop Entry]")} main && index($0, key) == 1 {print substr($0, length(key) + 1); exit}' "$path")
            [ -n "$desc" ] && [ "$desc" != "$name" ] && break
            desc=""
        done
        [ ${#desc} -gt 55 ] && desc="${desc:0:54}…"
        seen[$pkg]=1
        echo "$pkg|🔎 ${name:-$pkg}${desc:+ — $desc} (detectada)"
    done < <(desktop_file_owners)
}

# Apps de Flatpak instaladas: "flatpak:ID|📦 Nombre (Flatpak)"
flatpak_app_entries() {
    command -v flatpak &> /dev/null || return 0
    local id name
    flatpak list --app --columns=application,name 2>/dev/null | while IFS=$'\t' read -r id name; do
        [ -n "$id" ] && echo "flatpak:$id|📦 ${name:-$id} (Flatpak)"
    done
}

# Quita apps de Flatpak, del sistema o del usuario según dónde estén instaladas
remove_flatpak_apps() {
    local id where
    for id in "$@"; do
        where=$(flatpak list --app --columns=application,installation 2>/dev/null | awk -v a="$id" '$1 == a {print $2; exit}')
        if [ "$where" = user ]; then
            run "No se pudo quitar $id" flatpak uninstall -y --noninteractive --user "$id"
        else
            run "No se pudo quitar $id" sudo flatpak uninstall -y --noninteractive --system "$id"
        fi && echo -e "  ${GREEN}✓ Eliminado: $id (Flatpak)${NC}"
    done
    # Runtimes que ya no usa ninguna app
    sudo flatpak uninstall -y --noninteractive --unused >> "$LOG_FILE" 2>&1
}

# Paquetes de herramientas del sistema o de la propia distro (categorías System, Settings, Security,
# HardwareSettings o PackageManager en su .desktop, o nombre que empieza con el de la distro):
# en "Eliminar aplicaciones" llevan la marca ⚠ SISTEMA
system_app_pkgs() {
    local id pkg path cats
    id=$(os_release_value ID)
    while read -r pkg path; do
        [ "$pkg" != - ] && [ -f "$path" ] || continue
        cats=$(awk '/^\[/ {main = ($0 == "[Desktop Entry]")} main && /^Categories=/ {sub(/^[^=]*=/, ""); print; exit}' "$path")
        if [[ ";$cats;" =~ \;(System|Settings|Security|HardwareSettings|PackageManager)\; ]] \
            || { [ -n "$id" ] && [[ "$pkg" == "$id"-* ]]; }; then
            echo "$pkg"
        fi
    done < <(desktop_file_owners) | sort -u
}

select_apps_to_remove() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "║                    🚮 ELIMINAR APLICACIONES                      ║"
    echo -e "${NC}"

    echo -e "${CYAN}🖥️ Apps de ${FLAVOR_NAME} (${DESKTOP_NAME}) y comunes a todos los Ubuntu${NC}\n"
    local apps=()
    mapfile -t apps < <(flavor_app_list)

    # Solo se ofrecen las que están instaladas
    local installed=() entries=() app
    mapfile -t installed < <(installed_pkgs "${apps[@]%%|*}")
    for app in "${apps[@]}"; do
        printf '%s\n' "${installed[@]}" | grep -qx -- "${app%%|*}" && entries+=("$app")
    done
    local known=${#entries[@]} detected=() flatpaks=()
    echo -e "${CYAN}🔎 Buscando el resto de las apps instaladas (las del menú y las de Flatpak)...${NC}"
    local unowned=()
    mapfile -t detected < <(detected_app_entries "${entries[@]%%|*}" | sort -t'|' -k2,2f)
    mapfile -t unowned < <(printf '%s\n' "${detected[@]}" | sed -n 's/^-|//p')
    mapfile -t detected < <(printf '%s\n' "${detected[@]}" | grep -v '^-|' | grep -v '^$')
    if [ ${#unowned[@]} -gt 0 ]; then
        echo -e "${YELLOW}ℹ Estas apps del menú no vienen de ningún paquete (se instalaron a mano), así que no se${NC}"
        echo -e "${YELLOW}  pueden quitar desde aquí: $(printf '%s, ' "${unowned[@]}" | sed 's/, $//')${NC}"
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
        echo -e "${YELLOW}ℹ No se encontraron aplicaciones para quitar${NC}"
        pause
        return 0
    fi

    SELECTED_APPS=()
    if checklist_select "Eliminar aplicaciones" "Marca las que quieres ELIMINAR: $known conocidas, ${#detected[@]} detectadas en el menú (🔎), ${#flatpaks[@]} de Flatpak (📦)" "${entries[@]}"; then
        SELECTED_APPS=("${CHOSEN[@]}")
    fi
    clear

    if [ ${#SELECTED_APPS[@]} -gt 0 ]; then
        echo ""
        echo -e "${CYAN}📋 Se eliminarán las siguientes aplicaciones:${NC}"
        for app in "${SELECTED_APPS[@]}"; do
            echo -e "  ${CYAN}•${NC} $app"
        done
        echo ""

        local sys_chosen=()
        mapfile -t sys_chosen < <(printf '%s\n' "${SELECTED_APPS[@]}" | grep -xF -f <(printf '%s\n' "${sys_pkgs[@]}" | grep .))
        if [ ${#sys_chosen[@]} -gt 0 ]; then
            echo -e "${RED}⚠ Marcaste ${#sys_chosen[@]} herramienta(s) del sistema o de tu distribución: ${sys_chosen[*]}${NC}"
            echo -e "${RED}  Quítalas solo si sabes que no las usas (por ejemplo, la configuración de tu tarjeta gráfica).${NC}\n"
        fi
        if confirm "${CYAN}⚠️ ¿Confirmar eliminación de estas ${#SELECTED_APPS[@]} aplicaciones?${NC}"; then
            # Las de Flatpak se quitan con flatpak; el resto, con el gestor de paquetes
            local pkgs=() fps=()
            for app in "${SELECTED_APPS[@]}"; do
                if [[ "$app" == flatpak:* ]]; then fps+=("${app#flatpak:}"); else pkgs+=("$app"); fi
            done
            [ ${#pkgs[@]} -gt 0 ] && remove_apps_with_progress "${pkgs[@]}"
            [ ${#fps[@]} -gt 0 ] && remove_flatpak_apps "${fps[@]}"
            echo -e "${GREEN}✓ Eliminación completada${NC}"
        else
            echo -e "${YELLOW}ℹ Eliminación cancelada${NC}"
            SELECTED_APPS=()
        fi
    else
        echo -e "${YELLOW}ℹ No seleccionaste ninguna aplicación${NC}"
    fi

    pause
}

# ============================================================
# OPCIÓN 12: CONFIGURAR SISTEMA (COLOR: VERDE)
# ============================================================

remove_flavor_meta() {
    if [ -z "$FLAVOR_META" ] || ! installed_pkgs "$FLAVOR_META" | grep -qx -- "$FLAVOR_META"; then
        echo -e "  ${YELLOW}ℹ El meta-paquete de ${FLAVOR_NAME} ya no está instalado${NC}"
        return 0
    fi
    # Sin el meta-paquete, sus apps quedan "huérfanas" y 'apt autoremove' (opción 1)
    # las borraría. Se marcan como instaladas manualmente para conservarlas.
    local kd_pkgs
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t kd_pkgs < <(installed_pkgs $(flavor_meta_pkgs))
    [ ${#kd_pkgs[@]} -gt 0 ] && run "No se pudieron proteger las apps de ${FLAVOR_NAME}" sudo apt-mark manual "${kd_pkgs[@]}"
    purge_and_record "$FLAVOR_META" && log_success "Se eliminó $FLAVOR_META (las apps se conservan)"
}

enable_backports() {
    # El PPA de backports es de Kubuntu: en los demás sabores no existe
    if [ "$FLAVOR" != kubuntu ]; then
        log_warning "KDE Rolling Release es solo para Kubuntu (este sistema es ${FLAVOR_NAME})"
        return 0
    fi
    if grep -rqs 'kubuntu-ppa/backports' /etc/apt/sources.list /etc/apt/sources.list.d/; then
        echo -e "  ${GREEN}✓ KDE Rolling Release (backports) ya está activo${NC}"
        return 0
    fi
    run "No se pudo agregar ppa:kubuntu-ppa/backports" sudo add-apt-repository -y ppa:kubuntu-ppa/backports \
        && apt_update force && log_success "Se cambió a KDE Rolling Release (actualiza el sistema para aplicarlo)"
}

# man-db reindexa los manuales tras cada instalación: es lo más lento de apt/dpkg
disable_mandb() {
    echo "man-db man-db/auto-update boolean false" | sudo debconf-set-selections
    sudo rm -f /var/lib/man-db/auto-update
    log_success "Indexación de manuales desactivada (apt será más rápido)"
}

enable_mandb() {
    echo "man-db man-db/auto-update boolean true" | sudo debconf-set-selections
    sudo touch /var/lib/man-db/auto-update
    log_success "Indexación de manuales activada"
}

configure_system() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "║                    🔩 CONFIGURAR SISTEMA                         ║"
    echo -e "${NC}"

    if [ -z "$FLAVOR_META" ]; then
        echo -e "\n${YELLOW}ℹ ${FLAVOR_NAME}: no hay meta-paquete de escritorio${NC}"
    else
    echo -e "\n${GREEN}1. Meta-paquete ${FLAVOR_META}${NC}"
    echo -e "   ${GREEN}📝 Descripción:${NC} Es el paquete que agrupa todas las apps de ${FLAVOR_NAME}"
    echo -e "   ${GREEN}✓ Si lo eliminas:${NC} Podrás desinstalar apps sin que se reinstalen"
    echo ""
    if confirm "${GREEN}¿Eliminar ${FLAVOR_META}? (recomendado)${NC}"; then
        remove_flavor_meta
    else
        echo -e "${YELLOW}ℹ Se mantiene ${FLAVOR_META}${NC}"
    fi
    fi

    if [ "$FLAVOR" = kubuntu ]; then
    echo ""
    echo -e "${GREEN}2. Cambio a KDE Rolling Release (solo para Kubuntu)${NC}"
    echo -e "   ${GREEN}📝 Descripción:${NC} Cambia los repositorios a versión Rolling Release"
    echo -e "   ${GREEN}✓ Beneficio:${NC} Te dará las últimas versiones de KDE Plasma"
    echo ""
    if confirm "${GREEN}¿Cambiar a KDE Rolling Release? (recomendado)${NC}"; then
        enable_backports
    else
        echo -e "${YELLOW}ℹ Se mantienen repositorios estándar${NC}"
    fi
    fi

    echo ""
    echo -e "${GREEN}3. Indexación de manuales (man-db)${NC}"
    echo -e "   ${GREEN}📝 Descripción:${NC} Tras cada instalación se reindexan los manuales de terminal"
    echo -e "   ${GREEN}✓ Si la desactivas:${NC} Instalar y desinstalar es bastante más rápido"
    echo ""
    if [ ! -e /var/lib/man-db/auto-update ]; then
        echo -e "${GREEN}✓ Ya está desactivada${NC}"
        if confirm "${GREEN}¿Volver a activarla?${NC}"; then
            enable_mandb
        fi
    elif confirm "${GREEN}¿Desactivar la indexación de manuales? (recomendado)${NC}"; then
        disable_mandb
    fi

    pause
}

# ------------------------------------------------------------
# NVIDIA: qué tarjeta hay, de qué generación y qué driver usa. Cada script arma con esto
# su menú de drivers (optimize_nvidia), con los paquetes de su distribución.
# ------------------------------------------------------------

# La línea de lspci de la primera GPU NVIDIA (con [10de:xxxx], el identificador de la tarjeta)
nvidia_gpu_line() {
    declare -F ensure_lspci > /dev/null && ensure_lspci
    LC_ALL=C lspci -nn 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | grep -i '10de:' | head -n1
}

# Nombre de la tarjeta para mostrar: "GeForce RTX 5060" (o la línea entera si no tiene corchetes)
nvidia_gpu_name() {
    local line name
    line=$(nvidia_gpu_line)
    name=$(sed -n 's/.*NVIDIA Corporation [^[]*\[\([^]]*\)\].*/\1/p' <<< "$line")
    [ -n "$name" ] && [[ "$name" != 10de:* ]] && { echo "$name"; return; }
    sed 's/^[^]]*\]: //; s/ \[10de:[^]]*\].*//' <<< "$line"
}

# Generación según el identificador de la tarjeta (los rangos que usa NVIDIA en sus PCI ID).
# blackwell: RTX 50 · ada: RTX 40 · ampere: RTX 30 (y Hopper) · turing: RTX 20 / GTX 16 · vieja: anteriores
nvidia_generation() {
    local id
    id=$(nvidia_gpu_line | grep -oiE '\[10de:[0-9a-f]{4}\]' | head -n1 | cut -c7-10)
    [ -n "$id" ] || { echo desconocida; return; }
    id=$((16#$id))
    if   [ "$id" -ge $((16#2900)) ]; then echo blackwell
    elif [ "$id" -ge $((16#2680)) ]; then echo ada
    elif [ "$id" -ge $((16#2200)) ]; then echo ampere
    elif [ "$id" -ge $((16#1e00)) ]; then echo turing
    else echo vieja
    fi
}

nvidia_generation_label() {
    case $1 in
        blackwell) echo "Blackwell (serie RTX 50): solo funciona el driver abierto, 570 o más nuevo" ;;
        ada)       echo "Ada (serie RTX 40): driver abierto (recomendado) o propietario" ;;
        ampere)    echo "Ampere (serie RTX 30): driver abierto (recomendado) o propietario" ;;
        turing)    echo "Turing (RTX 20 / GTX 16): driver abierto o propietario" ;;
        vieja)     echo "anterior a la GTX 16 (Pascal o más vieja): solo el driver propietario, el abierto no la soporta" ;;
        *)         echo "no se pudo saber la generación" ;;
    esac
}

# Driver de NVIDIA abierto: solo desde Turing (RTX 20 / GTX 16)
nvidia_open_supported() { [[ "$1" =~ ^(blackwell|ada|ampere|turing)$ ]]; }

# Driver que está usando la tarjeta ahora: "NVIDIA 580.95.05 (abierto)", "nouveau (libre)" o "ninguno"
nvidia_driver_in_use() {
    local drv ver lic
    drv=$(LC_ALL=C lspci -k -d 10de: 2>/dev/null | awk -F': ' '/Kernel driver in use/ {print $2; exit}')
    case $drv in
        nvidia)
            ver=$(cat /sys/module/nvidia/version 2>/dev/null)
            lic=$(modinfo -F license nvidia 2>/dev/null)
            if [[ "$lic" == *MIT* ]]; then lic=" (abierto)"; else lic=" (propietario)"; fi
            echo "NVIDIA ${ver}${lic}"
            ;;
        nouveau) echo "nouveau (libre, sin aceleración completa)" ;;
        "") echo "ninguno" ;;
        *) echo "$drv" ;;
    esac
}

nvidia_driver_working() { command -v nvidia-smi &> /dev/null && nvidia-smi -L &> /dev/null; }

# Cabecera del menú de NVIDIA: tarjeta, generación, driver en uso y Secure Boot
nvidia_status() {
    local gen
    gen=$(nvidia_generation)
    echo -e "${PURPLE}🎮 Tarjeta:${NC} $(nvidia_gpu_name)"
    echo -e "${PURPLE}🧬 Generación:${NC} $(nvidia_generation_label "$gen")"
    echo -e "${PURPLE}🔧 Driver en uso:${NC} $(nvidia_driver_in_use)"
    if declare -F secure_boot_enabled > /dev/null && secure_boot_enabled; then
        echo -e "${PURPLE}🔒 Secure Boot:${NC} activo (el módulo de NVIDIA tiene que estar firmado)"
    fi
}

# Modo persistente: la tarjeta queda lista y no se reinicializa en cada uso (menos demora al abrir juegos)
nvidia_persistence() {
    if ! nvidia_driver_working; then
        log_warning "El driver de NVIDIA no está funcionando: instálalo y reinicia antes"
        return 1
    fi
    if systemctl list-unit-files nvidia-persistenced.service &> /dev/null \
        && systemctl list-unit-files nvidia-persistenced.service | grep -q nvidia-persistenced; then
        run "No se pudo activar nvidia-persistenced" sudo systemctl enable --now nvidia-persistenced \
            && log_success "Modo persistente activado (servicio nvidia-persistenced: sigue activo al reiniciar)"
    else
        run "No se pudo activar el modo persistente" sudo nvidia-smi -pm 1 \
            && log_success "Modo persistente activado (hasta reiniciar)"
    fi
}

# Aviso de Secure Boot después de instalar un driver que se compila (DKMS): hay que registrar la clave
# con la que se firma el módulo, o no carga. Ubuntu lo pregunta solo durante la instalación.
nvidia_secure_boot_mok() {
    declare -F secure_boot_enabled > /dev/null && secure_boot_enabled || return 0
    command -v mokutil &> /dev/null || return 0
    local pub
    for pub in /var/lib/dkms/mok.pub /var/lib/shim-signed/mok/MOK.der; do
        [ -f "$pub" ] || continue
        if sudo mokutil --test-key "$pub" 2>/dev/null | grep -qi 'already enrolled'; then
            return 0
        fi
        log_warning "Secure Boot está activo: hay que registrar la clave que firma el módulo de NVIDIA"
        echo -e "${YELLOW}  Ahora pide una contraseña nueva (la usas una sola vez). Al reiniciar aparece una pantalla${NC}"
        echo -e "${YELLOW}  azul (MOK Manager): elige 'Enroll MOK' → 'Continue' → 'Yes', escribe esa contraseña y reinicia.${NC}"
        sudo mokutil --import "$pub" || log_warning "No se registró la clave: el driver no va a cargar con Secure Boot activo"
        return 0
    done
}

# ============================================================
# OPCIÓN 13: OPTIMIZACIÓN DE GPU (COLOR: MAGENTA)
# ============================================================

optimize_gpu_menu() {
    while true; do
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "║                    🎮 OPTIMIZACIÓN DE GPU                        ║"
        echo -e "${NC}"

        echo -e "\n${PURPLE}🎮 Selecciona tu tarjeta gráfica:${NC}\n"
        echo -e "  ${PURPLE}1)${NC} NVIDIA - Elegir e instalar el driver"
        echo -e "  ${PURPLE}2)${NC} AMD   - Optimización completa"
        echo -e "  ${PURPLE}3)${NC} Intel - Optimización completa"
        echo -e "  ${PURPLE}4)${NC} Detectar automáticamente y optimizar"
        echo -e "  ${PURPLE}5)${NC} 🔁 Reinstalar los controladores (video, Wi-Fi y firmware) y probar"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-5): " gpu_option

        case $gpu_option in
            1) submenu_run optimize_nvidia ;;
            2) submenu_run optimize_amd ;;
            3) submenu_run optimize_intel ;;
            4) submenu_run auto_detect_gpu ;;
            5) submenu_run reinstall_system_drivers ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
        return 0
    done
}

# Quita el driver de NVIDIA y vuelve al libre (nouveau). En Debian, si está el repositorio de NVIDIA,
# ofrece quitarlo también (así apt vuelve a los drivers de Debian).
nvidia_back_to_nouveau() {
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs 'nvidia-*' 'libnvidia-*' 'linux-modules-nvidia-*' 'linux-objects-nvidia-*' \
        'linux-signatures-nvidia-*' 'xserver-xorg-video-nvidia*' 'firmware-nvidia-*' 'cuda-drivers*' | sort -u)
    if [ ${#pkgs[@]} -eq 0 ]; then
        log_success "No hay driver de NVIDIA instalado: ya se usa el libre (nouveau)"
    else
        echo -e "${PURPLE}Se van a quitar:${NC} ${pkgs[*]}"
        echo -e "${YELLOW}Con nouveau la pantalla funciona, pero sin la aceleración completa (juegos, CUDA).${NC}"
        confirm "${PURPLE}¿Quitar el driver de NVIDIA?${NC}" || return 2
        apt_purge "${pkgs[@]}" || return 1
        forget_installed "${pkgs[@]}"
        [ -n "$(available_pkgs xserver-xorg-video-nouveau)" ] && apt_install xserver-xorg-video-nouveau
        run "No se pudo rehacer el arranque (initramfs)" sudo update-initramfs -u
        log_success "Driver de NVIDIA quitado: al reiniciar se usa nouveau"
    fi
    if [ -n "$(installed_pkgs cuda-keyring)" ] && confirm "${PURPLE}¿Quitar también el repositorio de NVIDIA?${NC}"; then
        apt_purge cuda-keyring && forget_installed cuda-keyring && apt_update
    fi
    echo -e "${YELLOW}⚠ Reinicia el sistema para aplicar el cambio${NC}"
}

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
    echo -e "${PURPLE}📦 Se va a instalar ${BOLD}$drv${NC}"
    if [[ "$drv" == *-open ]]; then
        echo -e "   Driver abierto de NVIDIA (el que NVIDIA recomienda desde la serie RTX 20)"
    else
        echo -e "   Driver propietario de NVIDIA"
    fi
    if [ -n "$mods" ] && [ -n "$(available_pkgs "$mods")" ]; then
        echo -e "   Con el módulo ya compilado y firmado por Ubuntu ($mods): funciona con Secure Boot"
        pkgs=("$drv" "$mods")
    else
        echo -e "   El módulo se compila en tu PC (DKMS) para cada kernel"
        pkgs=("$drv")
    fi
    [ -n "$old" ] && echo -e "   ${YELLOW}Reemplaza al que tienes ahora ($old)${NC}"
    confirm "${PURPLE}¿Instalar?${NC}" || return 2
    apt_install_recorded "${pkgs[@]}" || return 1
    [ "${#pkgs[@]}" -eq 1 ] && nvidia_secure_boot_mok
    log_success "Driver $drv instalado"
    echo -e "${YELLOW}⚠ Reinicia el sistema para empezar a usarlo${NC}"
}

# Menú de NVIDIA: muestra la tarjeta y el driver en uso, y deja elegir entre los que ofrece Ubuntu
optimize_nvidia() {
    local gen all=() drivers=() mods=() recs=() e drv hidden=0 i n opt mark
    if [ -z "$(nvidia_gpu_line)" ]; then
        log_warning "No se encontró una tarjeta NVIDIA"
        return 1
    fi
    echo -e "${PURPLE}🔍 Buscando los drivers que ofrece Ubuntu para tu tarjeta...${NC}"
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
        box_title "║                    🟢 DRIVERS DE NVIDIA                          ║"
        echo -e "${NC}"
        nvidia_status
        echo ""
        if [ "$n" -eq 0 ]; then
            echo -e "  ${YELLOW}Ubuntu no ofrece drivers de NVIDIA para tu tarjeta en tus repositorios.${NC}"
            echo -e "  ${YELLOW}Prueba después de actualizar el sistema (opción $(menu_n actualizar)).${NC}"
        else
            echo -e "${PURPLE}📋 Drivers que ofrece Ubuntu para tu tarjeta:${NC}\n"
        fi
        for ((i = 0; i < n; i++)); do
            mark=""
            [ "${recs[i]}" = 1 ] && mark=" ${GREEN}← recomendado por Ubuntu${NC}"
            [ -n "$(installed_pkgs "${drivers[i]}")" ] && mark+=" ${CYAN}(instalado)${NC}"
            if [[ "${drivers[i]}" == *-open ]]; then
                echo -e "  ${PURPLE}$((i + 1)))${NC} ${drivers[i]}  · abierto${mark}"
            else
                echo -e "  ${PURPLE}$((i + 1)))${NC} ${drivers[i]}  · propietario${mark}"
            fi
        done
        [ "$hidden" -gt 0 ] && echo -e "  ${CYAN}(se ocultan $hidden que no funcionan con tu tarjeta)${NC}"
        echo ""
        echo -e "  ${PURPLE}$((n + 1)))${NC} 🔙 Volver al driver libre (nouveau): quita el de NVIDIA"
        echo -e "  ${PURPLE}$((n + 2)))${NC} 🧮 CUDA Toolkit (varios GB, solo para desarrollo/IA)"
        echo -e "  ${PURPLE}$((n + 3)))${NC} ⚡ Modo persistente (la tarjeta queda lista, menos demora al abrir juegos)"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-$((n + 3))): " opt
        if [[ "$opt" =~ ^[0-9]+$ ]] && [ "$opt" -ge 1 ] && [ "$opt" -le "$n" ]; then
            submenu_run ubuntu_install_nvidia "${drivers[opt - 1]}" "${mods[opt - 1]}"
        else
            case $opt in
                $((n + 1))) submenu_run nvidia_back_to_nouveau ;;
                $((n + 2))) submenu_run apt_install_recorded nvidia-cuda-toolkit && log_success "CUDA Toolkit instalado" ;;
                $((n + 3))) submenu_run nvidia_persistence ;;
                0|"") return 2 ;;
                *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
            esac
        fi
        menu_pause
    done
}

optimize_amd() {
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "║                    🔴 OPTIMIZACIÓN AMD                           ║"
    echo -e "${NC}\n"

    echo -e "${PURPLE}🔧 Actualizando drivers AMD...${NC}"
    apt_update
    apt_install mesa-utils mesa-vulkan-drivers libgl1-mesa-dri || return 1

    echo -e "${PURPLE}🔧 Activando overclocking y control de fans...${NC}"
    echo 'options amdgpu ppfeaturemask=0xffffffff' | sudo tee /etc/modprobe.d/amd_ppfeaturemask.conf > /dev/null
    run "No se pudo regenerar initramfs" sudo update-initramfs -u

    echo -e "${PURPLE}🔧 Instalando CoreCtrl para control gráfico...${NC}"
    apt_install_recorded corectrl

    echo ""
    echo -e "${GREEN}✓ ¡OPTIMIZACIÓN AMD COMPLETADA!${NC}"
    echo -e "${YELLOW}⚠ Reinicia el sistema para aplicar todos los cambios${NC}"
}

optimize_intel() {
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "║                    🔵 OPTIMIZACIÓN INTEL                         ║"
    echo -e "${NC}\n"

    echo -e "${PURPLE}🔧 Actualizando driver Intel...${NC}"
    apt_update
    apt_install intel-media-va-driver intel-gpu-tools va-driver-all vainfo || return 1

    echo -e "${PURPLE}🔧 Activando GuC/HuC para códecs...${NC}"
    echo 'options i915 enable_guc=3' | sudo tee /etc/modprobe.d/i915_guc.conf > /dev/null
    run "No se pudo regenerar initramfs" sudo update-initramfs -u

    echo ""
    echo -e "${GREEN}✓ ¡OPTIMIZACIÓN INTEL COMPLETADA!${NC}"
    echo -e "${YELLOW}⚠ Reinicia el sistema para aplicar todos los cambios${NC}"
}

auto_detect_gpu() {
    echo -e "${PURPLE}🔄 Detectando GPU...${NC}"
    # Solo dispositivos de vídeo: evita confundir la CPU/chipset AMD o Intel con la GPU
    local gpus
    gpus=$(lspci 2>/dev/null | grep -Ei 'vga|3d controller|display controller')
    if grep -qi nvidia <<< "$gpus"; then
        echo -e "${GREEN}🟢 GPU NVIDIA detectada${NC}"
        optimize_nvidia
    elif grep -Eqi 'amd|ati|radeon' <<< "$gpus"; then
        echo -e "${GREEN}🔴 GPU AMD detectada${NC}"
        optimize_amd
    elif grep -qi intel <<< "$gpus"; then
        echo -e "${GREEN}🔵 GPU Intel detectada${NC}"
        optimize_intel
    else
        echo -e "${YELLOW}⚠ No se detectó ninguna GPU compatible${NC}"
    fi
}

# ============================================================
# OPCIÓN 14: OPTIMIZACIÓN DE KERNEL (COLOR: AZUL)
# ============================================================

optimize_kernel_menu() {
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "║                    🐧 OPTIMIZACIÓN DEL KERNEL                    ║"
        echo -e "${NC}"

        echo -e "${BLUE}🐧 Kernel en uso: ${BOLD}$(uname -r)${NC}"
        echo -e "\n${BLUE}📋 Opciones de optimización del kernel:${NC}\n"
        echo -e "  ${BLUE}1)${NC} Kernel Liquorix (basado en Zen, máximo rendimiento, gaming)"
        echo -e "  ${BLUE}2)${NC} Kernel XanMod (rendimiento balanceado, desktop)"
        echo -e "  ${BLUE}3)${NC} Kernel oficial Ubuntu: LTS, HWE o versión específica (recomendado)"
        echo -e "  ${BLUE}4)${NC} Kernel oficial + Livepatch (Ubuntu Pro)"
        echo -e "  ${BLUE}5)${NC} Ajustes avanzados de kernel"
        echo -e "  ${BLUE}6)${NC} Kernel de kernel.org, el más nuevo: los 3 estables más recientes y el de prueba (rc)"
        echo -e "\n  ${BLUE}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-6): " kernel_option

        case $kernel_option in
            1) submenu_run install_liquorix_kernel ;;
            2) submenu_run install_xanmod_kernel ;;
            3) submenu_run optimize_standard_kernel ;;
            4) submenu_run install_standard_livepatch_kernel ;;
            5) submenu_run advanced_kernel_tweaks ;;
            6) submenu_run kernel_org_menu ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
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

# Versiones de kernel instaladas que contienen el texto dado (de menor a mayor)
kernel_versions() {
    installed_pkgs 'linux-image-[0-9]*' | sed 's/^linux-image-//' | grep -- "$1" | sort -V
}

secure_boot_enabled() {
    if command -v mokutil &> /dev/null; then
        mokutil --sb-state 2>/dev/null | grep -qi "SecureBoot enabled"
        return
    fi
    # Sin mokutil (Arch, Manjaro...): se lee la variable del firmware (el último byte es 1 si está activo)
    local var
    var=$(ls /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d0-aa0d-00e098032b8c 2>/dev/null) || return 1
    [ "$(od -An -t u1 "$var" 2>/dev/null | awk '{print $NF}')" = 1 ]
}

# ------------------------------------------------------------
# Vuelta atrás al instalar un kernel: si algo falla, se quita lo que entró en ese intento
# (aunque haya quedado a medio instalar) y GRUB vuelve a arrancar el kernel que estaba por defecto.
# Así nunca queda apt trabado ni la PC arrancando un kernel que no funciona.
# ------------------------------------------------------------

KERNEL_TXN_PKGS=""
KERNEL_TXN_SAVED=""
KERNEL_TXN_DEFAULT=""

# Paquetes de kernel presentes (instalados o a medias)
kernel_pkgs_present() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-image-*' 'linux-modules-*' 'linux-headers-*' 'linux-generic*' 2>/dev/null \
        | awk 'substr($1, 2, 1) !~ /[nc]/ { print $2 }' | sort -u
}

# Antes de instalar: anota los kernels que hay y a cuál arranca GRUB
kernel_txn_begin() {
    # apt tiene que estar sano antes de empezar
    if ! repair_broken_packages; then
        log_error "apt tiene paquetes rotos que no se pudieron reparar: no se instala nada"
        return 1
    fi
    KERNEL_TXN_PKGS=$(kernel_pkgs_present)
    KERNEL_TXN_SAVED=$(sudo grub-editenv list 2>/dev/null | sed -n 's/^saved_entry=//p')
    KERNEL_TXN_DEFAULT=$(sed -n 's/^GRUB_DEFAULT=//p' /etc/default/grub 2>/dev/null | head -n1)
}

# Algo falló: se deja todo como estaba antes de kernel_txn_begin
kernel_txn_rollback() {
    local new=() left=() running madeflag=false
    running=$(uname -r)
    echo -e "\n${YELLOW}↩ Volviendo a como estaba antes (kernel $running)...${NC}"
    # Sin DKMS mientras se arregla: suele ser lo que hizo fallar (controladores que no compilan)
    if [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    mapfile -t new < <(kernel_pkgs_present | comm -23 - <(printf '%s\n' "$KERNEL_TXN_PKGS") | grep -v -- "$running")
    if [ ${#new[@]} -gt 0 ]; then
        echo -e "   Se quita lo que entró en este intento: ${new[*]}"
        # Lo que otro paquete necesita no se puede quitar: se resuelve en el paso siguiente
        # shellcheck disable=SC2024  # el registro es del usuario: se escribe sin sudo
        sudo env DEBIAN_FRONTEND=noninteractive dpkg --purge --force-remove-reinstreq "${new[@]}" >> "$LOG_FILE" 2>&1
    fi
    # Lo que no se pudo quitar (otro paquete lo necesita) se termina de configurar, sin DKMS
    run "dpkg no pudo terminar la configuración" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
    [ -n "$(dpkg_broken_pkgs)" ] && run "apt no pudo reparar las dependencias" \
        sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    mapfile -t left < <(kernel_pkgs_present | comm -23 - <(printf '%s\n' "$KERNEL_TXN_PKGS") | grep -v -- "$running")

    # GRUB: la misma configuración que antes y arrancando el kernel de antes
    if [ -n "$KERNEL_TXN_DEFAULT" ] && ! grep -qx "GRUB_DEFAULT=$KERNEL_TXN_DEFAULT" /etc/default/grub 2>/dev/null; then
        sudo sed -i "s|^GRUB_DEFAULT=.*|GRUB_DEFAULT=$KERNEL_TXN_DEFAULT|" /etc/default/grub
    fi
    run "Falló update-grub" sudo update-grub
    if [ ${#left[@]} -gt 0 ]; then
        # Quedó un kernel nuevo que no se pudo quitar: GRUB se fija en el que estabas usando
        grub_select "$running"
        echo -e "${YELLOW}ℹ No se pudo quitar ${left[*]} (lo necesita otro paquete): quedó instalado sin${NC}"
        echo -e "${YELLOW}  controladores DKMS, pero GRUB arranca tu kernel de siempre ($running)${NC}"
    elif [ -n "$KERNEL_TXN_SAVED" ]; then
        run "No se pudo fijar el kernel por defecto" sudo grub-set-default "$KERNEL_TXN_SAVED"
    else
        sudo grub-editenv - unset saved_entry 2>/dev/null
    fi

    if [ -n "$(dpkg_broken_pkgs)" ] || ! kernel_file_ok "$running"; then
        log_error "No se pudo dejar todo como antes. Quedó pendiente: $(dpkg_broken_pkgs | tr '\n' ' ')"
        echo -e "${YELLOW}   Tu kernel actual ($running) sigue instalado; detalle en $LOG_FILE${NC}"
        return 1
    fi
    log_success "Listo: arranca con el kernel que tenías ($running) y apt funciona normal"
}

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

repair_broken_packages_steps() {
    local broken=() running madeflag=false sim removes=() p
    mapfile -t broken < <(dpkg_broken_pkgs)
    if [ ${#broken[@]} -eq 0 ] && ! apt_unmet; then
        return 0
    fi
    running=$(uname -r)
    echo -e "${YELLOW}🩹 Una instalación anterior quedó cortada y dejó apt trabado: se repara${NC}"
    [ ${#broken[@]} -gt 0 ] && echo -e "   A medias: ${broken[*]}"
    # Los de kernel.org a medias se quitan (no se pueden terminar sin headers)
    declare -F kernel_org_clean_broken > /dev/null && kernel_org_clean_broken
    # Kernels que dpkg marcó "necesita ser reinstalado" y no están en uso: se quitan a la fuerza
    local reinst=()
    mapfile -t reinst < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-*' 2>/dev/null \
        | awk 'substr($1, 3, 1) == "R" { print $2 }' | grep -v -- "$running")
    if [ ${#reinst[@]} -gt 0 ]; then
        echo -e "   Kernel dañado (no se puede terminar ni reinstalar): se quita ${reinst[*]}"
        if [ ! -e /etc/dkms/no-autoinstall ]; then
            sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
        fi
        run "No se pudo quitar el kernel dañado" sudo env DEBIAN_FRONTEND=noninteractive \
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
        run "dpkg no pudo terminar la configuración" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        $madeflag && sudo rm -f /etc/dkms/no-autoinstall
        grub_select "$running"
    fi
    # Paquetes instalados pero incompletos (p. ej. un kernel sin sus módulos): "apt --fix-broken install"
    if [ -n "$(dpkg_broken_pkgs)" ] || apt_unmet; then
        sim=$(LC_ALL=C apt-get -s -f install 2>&1)
        mapfile -t removes < <(awk '/^Remv / {print $2}' <<< "$sim")
        if [ ${#removes[@]} -gt 0 ]; then
            echo -e "   Para destrabar apt se quita: ${removes[*]}"
            # Si no son solo kernels que no están en uso, se pregunta
            for p in "${removes[@]}"; do
                if [[ "$p" != linux-* ]] || [[ "$p" == *"$running"* ]]; then
                    confirm "${YELLOW}¿Quitar esos paquetes para reparar apt?${NC}" || return 1
                    break
                fi
            done
        fi
        if [ ! -e /etc/dkms/no-autoinstall ]; then
            sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
        fi
        run "apt no pudo reparar las dependencias" \
            sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
        $madeflag && sudo rm -f /etc/dkms/no-autoinstall
        madeflag=false
        grub_select "$running" > /dev/null
    fi
    if [ -n "$(dpkg_broken_pkgs)" ] || apt_unmet; then
        log_error "No se pudo reparar apt (detalle en $LOG_FILE)"
        return 1
    fi
    log_success "Reparado: apt funciona normal y arranca tu kernel de siempre ($running)"
    sleep 2
}

# ¿apt tiene dependencias rotas? (lo que pide "apt --fix-broken install")
# Sin sudo: con Debug::NoLocking no necesita el bloqueo de apt (sin eso, como usuario siempre "falla")
apt_unmet() {
    LC_ALL=C apt-get check -o Debug::NoLocking=1 2>&1 | grep -qiE 'unmet dependencies|fix-broken'
}

# ¿Está el archivo del kernel en /boot?
kernel_file_ok() { [ -e "/boot/vmlinuz-$1" ]; }

# Paquetes a medio instalar o configurar en todo el sistema
dpkg_broken_pkgs() {
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null | awk 'substr($1, 2, 1) ~ /[UFHWt]/ { print $2 }'
}

# ------------------------------------------------------------
# Instalar un kernel resolviendo las fallas: si apt falla, se busca la causa en su salida, se resuelve
# y se sigue con la instalación (hasta 3 reintentos). Solo si no hay forma, quien llama vuelve atrás.
# ------------------------------------------------------------

KERNEL_DKMS_SKIPPED=""   # Controladores DKMS que no se pudieron compilar para el kernel nuevo

# Espera a que otro programa (Discover, actualizaciones automáticas) suelte apt
wait_for_apt_lock() {
    local i=0
    while sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock &> /dev/null; do
        [ $i -eq 0 ] && echo -e "${YELLOW}⏳ Otro programa está instalando paquetes; esperando a que termine...${NC}"
        i=$((i + 1))
        if [ $i -ge 60 ]; then
            log_error "apt sigue ocupado después de 5 minutos: cierra Discover y vuelve a intentar"
            return 1
        fi
        sleep 5
    done
    return 0
}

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
        echo -e "\n${CYAN}🔧 Falló el intento $try: se busca la causa para resolverla y seguir...${NC}"
        if grep -qiE 'dkms' <<< "$out" && [ -z "$KERNEL_DKMS_SKIPPED" ]; then
            KERNEL_DKMS_SKIPPED=$(grep -oE 'failed for .*' <<< "$out" | head -n1 | sed 's/^failed for //')
            KERNEL_DKMS_SKIPPED=${KERNEL_DKMS_SKIPPED:-controladores DKMS}
            echo -e "   Causa: DKMS no pudo compilar ${BOLD}$KERNEL_DKMS_SKIPPED${NC} para el kernel nuevo"
            echo -e "   ${GREEN}→ Se termina la instalación sin compilarlos (con tu kernel actual siguen funcionando)${NC}"
            if [ ! -e /etc/dkms/no-autoinstall ]; then
                sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
            fi
            run "dpkg no pudo terminar la configuración" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        elif grep -qiE 'Could not get lock|Unable to acquire|is locked|dpkg was interrupted' <<< "$out"; then
            echo -e "   Causa: otro programa estaba usando apt, o una instalación quedó interrumpida"
            echo -e "   ${GREEN}→ Se espera a que termine y se completa lo pendiente${NC}"
            wait_for_apt_lock || break
            run "dpkg no pudo terminar la configuración" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
        elif grep -qiE 'No space left|not enough free space|enough free space' <<< "$out"; then
            echo -e "   Causa: falta espacio en el disco (suele ser /boot)"
            echo -e "   ${GREEN}→ Se quitan los kernels viejos que ya no se usan y la caché de paquetes${NC}"
            run "Falló autoremove" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
            run "Falló apt clean" sudo apt-get clean
        elif grep -qiE 'Failed to fetch|Temporary failure|Could not resolve|Connection (failed|timed out)|Hash Sum mismatch|File has unexpected size' <<< "$out"; then
            echo -e "   Causa: falló la descarga de algún paquete"
            echo -e "   ${GREEN}→ Se actualiza la lista de paquetes y se reintenta${NC}"
            run "Falló 'apt update'" sudo apt-get update
            sleep 3
        elif grep -qiE 'unmet dependencies|fix-broken|held broken|dependency problems' <<< "$out" || apt_unmet || [ -n "$(dpkg_broken_pkgs)" ]; then
            echo -e "   Causa: dependencias sin resolver"
            echo -e "   ${GREEN}→ Se reparan (como apt --fix-broken install) y se sigue${NC}"
            if [ ! -e /etc/dkms/no-autoinstall ] && grep -qiE 'dkms' <<< "$out"; then
                sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
            fi
            run "apt no pudo reparar las dependencias" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" -f install
        else
            echo -e "   ${YELLOW}No se reconoce la causa (detalle en $LOG_FILE): no se puede resolver sola${NC}"
            break
        fi
    done
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    return 1
}

# Si el kernel nuevo quedó sin algún controlador DKMS (p. ej. NVIDIA), se pregunta si arrancarlo por defecto.
# Devuelve 1 si se queda arrancando el kernel actual.
kernel_default_ok() {
    [ -n "$KERNEL_DKMS_SKIPPED" ] || return 0
    echo -e "\n${YELLOW}⚠ El kernel nuevo quedó instalado, pero sin: ${BOLD}$KERNEL_DKMS_SKIPPED${NC}"
    echo -e "${YELLOW}  Con ese kernel esos controladores no funcionan (si es NVIDIA, el video queda con el controlador libre).${NC}"
    if confirm "${BLUE}¿Arrancar igual con el kernel nuevo por defecto?${NC}"; then
        return 0
    fi
    grub_select "$(uname -r)"
    echo -e "${GREEN}✓ Se queda arrancando tu kernel de siempre ($(uname -r)); el nuevo está en 'Opciones avanzadas' de GRUB${NC}"
    return 1
}

# Comprobaciones antes de instalar un kernel de terceros
check_custom_kernel_requirements() {
    if [ "$(dpkg --print-architecture)" != "amd64" ]; then
        log_error "Este kernel solo está disponible para arquitectura amd64"
        return 1
    fi

    if secure_boot_enabled; then
        log_error "Secure Boot está activado"
        echo -e "${YELLOW}  Liquorix, XanMod y los de kernel.org no están firmados: con Secure Boot el equipo NO arrancará con ellos.${NC}"
        echo -e "${YELLOW}  Desactiva Secure Boot en la BIOS/UEFI o usa el kernel oficial (opción 3).${NC}"
        return 1
    fi

    if [ -z "$(kernel_versions generic)" ]; then
        log_warning "No hay un kernel oficial (generic) instalado como respaldo"
        if ! confirm "${BLUE}¿Continuar de todos modos?${NC}"; then
            return 1
        fi
    fi

    local boot_free
    boot_free=$(df --output=avail -m /boot 2>/dev/null | tail -1 | tr -d ' ')
    if [ -n "$boot_free" ] && [ "$boot_free" -lt 300 ]; then
        log_warning "Poco espacio libre en /boot (${boot_free} MB); la instalación podría fallar"
    fi
    return 0
}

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
        log_warning "El kernel en uso ($running) se eliminará al reiniciar y volver a abrir el script"
    fi
    [ ${#pkgs[@]} -eq 0 ] && return 0
    apt_purge "${pkgs[@]}"
}

# Resumen y confirmación antes de instalar Liquorix o XanMod: custom_kernel_confirm NOMBRE OTRO_ID OTRO_NOMBRE
custom_kernel_confirm() {
    echo -e "\n${BLUE}📋 Se va a hacer:${NC}"
    echo -e "  • Agregar el repositorio de $1 e instalar su kernel con los headers (puede tardar varios minutos)"
    echo -e "  • ${YELLOW}No está firmado${NC}: no arranca con Secure Boot (ya se comprobó que lo tienes desactivado)"
    [ -n "$(kernel_versions "$2")" ] && echo -e "  • Quitar el kernel $3, que tienes instalado"
    echo -e "  • Dejarlo como predeterminado en GRUB. El kernel oficial queda instalado de respaldo"
    echo ""
    confirm "${BLUE}¿Instalar el kernel $1?${NC}"
}

# Elimina por completo un kernel de terceros (imágenes, headers y su repositorio)
remove_kernel_family() {
    local family="$1" pkgs
    mapfile -t pkgs < <(installed_pkgs "linux-*${family}*")

    if [ ${#pkgs[@]} -gt 0 ]; then
        purge_kernel_pkgs "${pkgs[@]}" || return 1
        log_success "Kernel ${family} eliminado"
    fi

    case $family in
        liquorix)
            if ls /etc/apt/sources.list.d/*damentz*liquorix* &> /dev/null; then
                run "No se pudo quitar el PPA de Liquorix" sudo add-apt-repository --remove -y ppa:damentz/liquorix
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

# Antes del primer cambio guarda /etc/default/grub para poder volver al original
backup_grub_config() {
    [ -f "$GRUB_DEFAULT_BACKUP" ] || sudo cp -p /etc/default/grub "$GRUB_DEFAULT_BACKUP"
}

set_grub_default() {
    local value="$1"
    backup_grub_config
    if grep -q '^GRUB_DEFAULT=' /etc/default/grub; then
        sudo sed -i "s|^GRUB_DEFAULT=.*|GRUB_DEFAULT=\"$value\"|" /etc/default/grub
    else
        echo "GRUB_DEFAULT=\"$value\"" | sudo tee -a /etc/default/grub > /dev/null
    fi
}

# Elige el kernel que GRUB arranca por defecto: "0" (el más reciente) o una versión.
# Con GRUB_DEFAULT=saved basta 'grub-set-default': no hace falta regenerar grub.cfg
# (update-grub tarda bastante, sobre todo con os-prober). La instalación y
# eliminación de kernels ya regenera grub.cfg por su cuenta.
# Identificador (o, si no lo tiene, el título) de una línea menuentry/submenu de grub.cfg
grub_line_id() {
    local id
    id=$(grep -oP "\\\$menuentry_id_option '\K[^']+" <<< "$1")
    [ -z "$id" ] && id=$(grep -oP "^\s*(menuentry|submenu) ['\"]\K[^'\"]+" <<< "$1")
    echo "$id"
}

# Ruta para grub-set-default de la entrada del kernel indicado: "submenú>entrada" o
# solo "entrada" si no está en un submenú (GRUB_DISABLE_SUBMENU, grub-customizer...)
grub_entry_path() {
    local target="$1" cfg="$2" found=() sub_id entry_id
    mapfile -t found < <(sudo awk -v t="$target" '
        /^submenu / { s = $0; next }
        /^}/ { s = ""; next }
        /menuentry / && index($0, t) && tolower($0) !~ /recovery|recuperaci/ { print s; print $0; exit }
    ' "$cfg")
    [ ${#found[@]} -eq 2 ] || return 1
    entry_id=$(grub_line_id "${found[1]}")
    [ -n "$entry_id" ] || return 1
    if [ -n "${found[0]}" ]; then
        sub_id=$(grub_line_id "${found[0]}")
        [ -n "$sub_id" ] || return 1
        echo "${sub_id}>${entry_id}"
    else
        echo "$entry_id"
    fi
}

# Pasa GRUB a GRUB_DEFAULT=saved (una sola vez). Devuelve 2 si tuvo que regenerar grub.cfg.
ensure_grub_saved() {
    grep -Eq '^GRUB_DEFAULT="?saved"?$' /etc/default/grub && return 0
    set_grub_default saved
    run "No se pudo regenerar el menú" grub_update || return 1
    return 2
}

grub_select() {
    local target="$1" cfg="/boot/grub/grub.cfg" regenerated=false _ rc
    ensure_grub_saved
    rc=$?
    [ "$rc" -eq 1 ] && return 1
    [ "$rc" -eq 2 ] && regenerated=true

    if [ "$target" = "0" ]; then
        run "No se pudo fijar el kernel por defecto" sudo grub-set-default 0
        return
    fi

    local path=""
    for _ in 1 2; do
        path=$(grub_entry_path "$target" "$cfg") && break
        $regenerated && break
        run "Falló update-grub" sudo update-grub || return 1
        regenerated=true
    done

    if [ -n "$path" ]; then
        run "No se pudo fijar el kernel por defecto" sudo grub-set-default "$path" \
            && log_success "GRUB arrancará por defecto: $target"
    else
        log_warning "No se encontró $target en GRUB; se arrancará el kernel más reciente"
        run "No se pudo fijar el kernel por defecto" sudo grub-set-default 0
    fi
}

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

finish_custom_kernel() {
    local family="$1" label="$2" version
    version=$(kernel_versions "$family" | tail -1)
    if [ -z "$version" ] || [ ! -e "/boot/vmlinuz-$version" ]; then
        log_error "El kernel $label no quedó instalado en /boot"
        return 1
    fi

    kernel_default_ok || return 0
    grub_select "$version"

    echo ""
    log_success "Kernel $label instalado: $version"
    echo -e "${YELLOW}⚠ Reinicia para usar el nuevo kernel${NC}"
    echo -e "${BLUE}📋 Si no arranca, elige el kernel 'generic' en 'Opciones avanzadas' de GRUB${NC}"
    echo -e "${BLUE}   (mantén Shift o pulsa Esc al encender) y vuelve con la opción 3.${NC}"
}

# ------------------------------------------------------------
# Instalación de kernels
# ------------------------------------------------------------

install_liquorix_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    🐧 KERNEL LIQUORIX                            ║"
    echo -e "${NC}\n"

    check_custom_kernel_requirements || return 1
    custom_kernel_confirm Liquorix xanmod XanMod || return 2

    echo -e "${BLUE}[1/4] Agregando repositorio Liquorix...${NC}"
    run "No se pudo agregar el PPA de Liquorix" sudo add-apt-repository -y ppa:damentz/liquorix || return 1
    apt_update force || return 1

    echo -e "${BLUE}[2/4] Instalando kernel Liquorix (puede tardar varios minutos)...${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "No se pudo instalar Liquorix" linux-image-liquorix-amd64 linux-headers-liquorix-amd64 \
        || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/4] Eliminando XanMod si existe...${NC}"
    remove_kernel_family xanmod

    echo -e "${BLUE}[4/4] Configurando GRUB...${NC}"
    finish_custom_kernel liquorix "Liquorix" || { kernel_txn_rollback; return 1; }
}

install_xanmod_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    🐧 KERNEL XANMOD                              ║"
    echo -e "${NC}\n"

    echo -e "${YELLOW}ℹ El kernel Zen no existe para Ubuntu; XanMod es la alternativa equivalente${NC}\n"

    check_custom_kernel_requirements || return 1

    local level codename package
    level=$(x86_64_level)
    if [ -z "$level" ]; then
        log_error "Tu CPU no soporta x86-64-v2, requerido por XanMod"
        return 1
    fi
    package="linux-xanmod-x64v${level}"
    # shellcheck disable=SC1091
    codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
    echo -e "${BLUE}📋 CPU compatible con x86-64-v${level} → paquete ${package}${NC}"
    custom_kernel_confirm XanMod liquorix Liquorix || return 2
    echo ""

    echo -e "${BLUE}[1/5] Agregando repositorio XanMod...${NC}"
    command -v wget &> /dev/null || apt_install wget || return 1
    repo_key_install xanmod "$XANMOD_KEYRING" || return 1
    echo "deb [signed-by=$XANMOD_KEYRING] $(origen xanmod.url) $codename main" | sudo tee "$XANMOD_LIST" > /dev/null
    apt_update force || return 1

    if ! apt-cache policy "$package" 2>/dev/null | grep -q 'Candidate: [0-9]'; then
        log_error "XanMod no tiene el paquete $package para esta versión de Ubuntu ($codename)"
        remove_kernel_family xanmod
        return 1
    fi

    echo -e "${BLUE}[2/5] Instalando kernel XanMod (puede tardar varios minutos)...${NC}"
    kernel_txn_begin || return 1
    kernel_install_retry "No se pudo instalar XanMod" "$package" || { kernel_txn_rollback; return 1; }

    echo -e "${BLUE}[3/5] Eliminando Liquorix si existe...${NC}"
    remove_kernel_family liquorix

    echo -e "${BLUE}[4/5] Eliminando kernel Zen antiguo si existe...${NC}"
    local zen_pkgs
    mapfile -t zen_pkgs < <(installed_pkgs 'linux-*zen*')
    [ ${#zen_pkgs[@]} -gt 0 ] && apt_purge "${zen_pkgs[@]}"

    echo -e "${BLUE}[5/5] Configurando GRUB...${NC}"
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
    echo -e "${CYAN}ℹ Este kernel se armó para una Ubuntu más nueva: se adapta su instalación a tu sistema${NC}"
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
    echo -e "${YELLOW}🧹 Quedó a medio instalar un kernel de kernel.org (de un intento que falló): se quita${NC}"
    echo -e "   ${broken[*]}"
    # Sin DKMS mientras se quita: fue lo que lo dejó a medias
    local madeflag=false
    if [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    # --force-remove-reinstreq: si dpkg lo marcó "necesita ser reinstalado", sin esto se niega a quitarlo
    runparts_shim_on
    run "No se pudo quitar el kernel a medio instalar" sudo env DEBIAN_FRONTEND=noninteractive \
        dpkg --purge --force-remove-reinstreq --force-depends "${broken[@]}"
    runparts_shim_off
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    run "dpkg no pudo terminar la configuración" sudo env DEBIAN_FRONTEND=noninteractive dpkg --configure -a
    if [ -n "$(kernel_org_broken)" ]; then
        log_error "Siguen paquetes a medio instalar: corre  sudo dpkg --purge ${broken[*]}"
        return 1
    fi
    log_success "Listo: apt vuelve a funcionar normal"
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
            echo -e "  ${GREEN}✓ Adaptado: $(basename "$d")${NC}"
        fi
    done
    rm -rf -- "${w:?}"
}

kernel_org_menu() {
    local items=() builds=() debs_of=() entry kind ver build debs kver mark label i choice running
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║             🐧 KERNEL DE KERNEL.ORG (ESTABLES Y PRUEBA)          ║"
    echo -e "${NC}"
    running=$(uname -r)
    echo -e "${BLUE}🐧 Kernel en uso: ${BOLD}$running${NC}\n"
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_error "Las compilaciones de kernel.org para Ubuntu que instala el script son solo para amd64"
        return 1
    fi
    echo -e "${CYAN}🔎 Buscando las versiones en kernel.org y las compilaciones para Ubuntu...${NC}"
    mapfile -t MAINLINE_ALL < <(mainline_index)
    if [ ${#MAINLINE_ALL[@]} -eq 0 ]; then
        log_error "No se pudo leer $MAINLINE_URL (¿sin internet?)"
        return 1
    fi
    mapfile -t items < <(kernel_org_list)
    echo -e "\033[1A\033[2K${BLUE}📋 Versiones de kernel.org (como en su portada):${NC}\n"
    i=0
    for entry in "${items[@]}"; do
        kind=${entry%%|*}; ver=${entry#*|}
        build=$(mainline_build_for "$ver")
        debs=""
        [ -n "$build" ] && debs=$(mainline_debs "$build")
        i=$((i + 1))
        case $kind in
            prueba) label="${YELLOW}de prueba (rc)${NC}" ;;
            "recién salido") label="${YELLOW}recién salido${NC}" ;;
            estable) label="${GREEN}estable${NC}" ;;
            *) label="${GREEN}estable, largo plazo${NC}" ;;
        esac
        mark=""
        if ! grep -q '^linux-image-unsigned' <<< "$debs"; then
            mark=" ${RED}(Ubuntu aún no lo compiló)${NC}"
            build=""
        else
            [ "$build" != "$ver" ] && mark=" ${YELLOW}→ se instala $build (Ubuntu aún no compiló $ver)${NC}"
            # shellcheck disable=SC2086
            kver=$(mainline_kver $debs)
            [ -e "/boot/vmlinuz-$kver" ] && mark+=" ${GREEN}(instalado)${NC}"
            [ "$kver" = "$running" ] && mark+=" ${GREEN}(en uso)${NC}"
        fi
        builds+=("$build"); debs_of+=("$debs")
        echo -e "  ${BLUE}$i)${NC} ${BOLD}$ver${NC}  $label$mark"
    done
    echo -e "\n  ${BLUE}$((i + 1)))${NC} 🗑 Quitar un kernel de kernel.org instalado"
    echo -e "  ${BLUE}0)${NC} 🔙 Volver\n"
    echo -e "${YELLOW}ℹ No reciben actualizaciones automáticas ni están firmados (con Secure Boot no arrancan).${NC}"
    echo -e "${YELLOW}  El de prueba es para probar: puede tener errores. El kernel oficial queda de respaldo en GRUB.${NC}\n"
    read -r -p "📌 Opción: " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        return 2
    fi
    if [ "$choice" = "$((i + 1))" ]; then
        kernel_org_remove
        return
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$i" ]; then
        log_error "Opción inválida"
        return 1
    fi
    build=${builds[choice - 1]}
    if [ -z "$build" ]; then
        log_error "Esa versión todavía no tiene compilación para Ubuntu: prueba en unos días"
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
        echo -e "${YELLOW}ℹ El kernel $kver ya está instalado${NC}"
        confirm "${BLUE}¿Dejarlo como predeterminado en GRUB?${NC}" || return 2
        grub_select "$kver"
        return
    fi
    [[ "$build" == *-rc* ]] && echo -e "${YELLOW}⚠ $build es de PRUEBA: úsalo para probar, no en un equipo del que dependes${NC}"
    if lsmod 2>/dev/null | grep -q '^nvidia'; then
        echo -e "${YELLOW}⚠ Usas el controlador de NVIDIA: con kernels muy nuevos a veces no compila y arranca sin él${NC}"
    fi
    confirm "${BLUE}¿Instalar el kernel $build?${NC}" || return 2
    check_custom_kernel_requirements || return 1

    tmp=$(mktemp -d) || return 1
    chmod 755 "$tmp"
    echo -e "${BLUE}[1/4] Descargando las sumas SHA-256...${NC}"
    if ! curl -fsSL --connect-timeout 5 -m 30 -o "$tmp/CHECKSUMS" "$MAINLINE_URL/v$build/amd64/CHECKSUMS"; then
        log_error "No se pudieron bajar las sumas: no se instala nada"
        kernel_org_cleanup "$tmp"
        return 1
    fi
    echo -e "${BLUE}[2/4] Descargando y comprobando el kernel $build...${NC}"
    for d in "$@"; do
        want=$(awk -v f="$d" '$2 == f && length($1) == 64 { print $1 }' "$tmp/CHECKSUMS")
        if [ -z "$want" ] || ! curl -fL --progress-bar --connect-timeout 5 -o "$tmp/$d" "$MAINLINE_URL/v$build/amd64/$d"; then
            log_error "No se pudo bajar $d (o no tiene suma publicada): no se instala nada"
            kernel_org_cleanup "$tmp"
            return 1
        fi
        got=$(sha256sum "$tmp/$d" | cut -d' ' -f1)
        if [ "$got" != "$want" ]; then
            log_error "La suma SHA-256 de $d no coincide: no se instala nada"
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
        echo -e "${CYAN}ℹ Este kernel se armó para una Ubuntu más nueva: se adaptan sus scripts de instalación a tu sistema${NC}"
        if ! kernel_org_adapt_debs "$tmp" "${files[@]}"; then
            log_error "No se pudieron adaptar los paquetes: no se instala nada"
            kernel_org_cleanup "$tmp"
            return 1
        fi
    fi
    # apt tiene que estar sano antes de simular (si no, todo da "unmet dependencies")
    if ! repair_broken_packages; then
        log_error "apt tiene paquetes rotos que no se pudieron reparar: no se instala nada"
        kernel_org_cleanup "$tmp"
        return 1
    fi
    if ! sim=$(LC_ALL=C apt-get install -s "${files[@]}" 2>&1); then
        need=$(grep -oE 'Depends: [^ ]+ .*(not installable|not going to be installed)' <<< "$sim" | head -n1 | awk '{print $2}')
        if ! sim=$(LC_ALL=C apt-get install -s "${noheaders[@]}" 2>&1); then
            log_error "El kernel $build no se puede instalar en tu sistema (no se tocó nada):"
            grep -A4 'unmet dependencies' <<< "$sim" | sed 's/^/     /'
            kernel_org_cleanup "$tmp"
            return 1
        fi
        files=("${noheaders[@]}")
        echo -e "${YELLOW}ℹ Sus headers piden ${need:-bibliotecas} de una versión de Ubuntu más nueva que la tuya: se instala sin headers${NC}"
        mapfile -t mods < <(dkms_modules)
        if [ ${#mods[@]} -gt 0 ]; then
            echo -e "${YELLOW}⚠ Tienes controladores que se compilan con DKMS: ${BOLD}${mods[*]}${NC}"
            echo -e "${YELLOW}  Sin headers no se pueden compilar para $build y harían fallar toda la instalación.${NC}"
            echo -e "${YELLOW}  Se puede instalar igual salteando DKMS solo para este kernel: arranca, pero con $build${NC}"
            echo -e "${YELLOW}  no van a funcionar ${mods[*]} (con tu kernel actual siguen igual).${NC}"
            confirm "${BLUE}¿Instalar $build sin esos controladores?${NC}" || { kernel_org_cleanup "$tmp"; return 2; }
            nodkms=true
        fi
    fi

    echo -e "${BLUE}[3/4] Instalando...${NC}"
    kernel_txn_begin || { kernel_org_cleanup "$tmp"; return 1; }
    if $nodkms && [ ! -e /etc/dkms/no-autoinstall ]; then
        sudo mkdir -p /etc/dkms && sudo touch /etc/dkms/no-autoinstall && madeflag=true
    fi
    kernel_install_retry "No se pudo instalar el kernel $build" "${files[@]}"
    rc=$?
    $madeflag && sudo rm -f /etc/dkms/no-autoinstall
    kernel_org_cleanup "$tmp"
    if [ $rc -ne 0 ] || ! kernel_file_ok "$kver" || [ -n "$(kernel_org_broken)" ]; then
        log_error "El kernel $build no se pudo instalar"
        # Nunca dejarlo a medio instalar: si no, cada instalación con apt vuelve a fallar
        kernel_txn_rollback
        return 1
    fi

    echo -e "${BLUE}[4/4] Configurando GRUB...${NC}"
    kernel_default_ok || return 0
    grub_select "$kver"
    echo ""
    log_success "Kernel de kernel.org instalado: $kver"
    echo -e "${YELLOW}⚠ Reinicia para usarlo. Si no arranca, elige el kernel oficial en 'Opciones avanzadas' de GRUB${NC}"
    echo -e "${YELLOW}  (mantén Shift o pulsa Esc al encender) y quítalo con $(menu_n kernel) → 6.${NC}"
}

# Quita un kernel de kernel.org instalado (nunca el que está en uso)
kernel_org_remove() {
    local list=() v i=0 choice running
    running=$(uname -r)
    mapfile -t list < <(mainline_installed)
    if [ ${#list[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay kernels de kernel.org instalados${NC}"
        return 0
    fi
    echo -e "\n${BLUE}📋 Kernels de kernel.org instalados:${NC}\n"
    for v in "${list[@]}"; do
        i=$((i + 1))
        if [ "$v" = "$running" ]; then
            echo -e "  ${BLUE}$i)${NC} $v ${GREEN}(en uso: reinicia con otro para quitarlo)${NC}"
        else
            echo -e "  ${BLUE}$i)${NC} $v"
        fi
    done
    echo -e "  ${BLUE}0)${NC} 🔙 Volver\n"
    read -r -p "📌 ¿Cuál quitas?: " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        return 2
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$i" ]; then
        log_error "Opción inválida"
        return 1
    fi
    v=${list[choice - 1]}
    if [ "$v" = "$running" ]; then
        log_error "$v está en uso: reinicia con otro kernel y vuelve"
        return 1
    fi
    confirm "${YELLOW}¿Quitar el kernel $v?${NC}" || return 2
    runparts_shim_on
    purge_official_kernel_version "$v"
    local prc=$?
    runparts_shim_off
    [ $prc -eq 0 ] || return 1
    if [ -e "/boot/vmlinuz-$v" ]; then
        log_error "$v sigue en /boot"
        return 1
    fi
    # GRUB vuelve a arrancar el más reciente que quede
    grub_select 0
    log_success "Kernel $v quitado"
}

# Paquetes de la lista que tienen versión disponible en los repositorios
available_pkgs() {
    apt-cache policy "$@" 2>/dev/null | awk '/^[^ ]/ {p = $1; sub(/:$/, "", p)} /^  Candidate:/ && $2 != "(none)" {print p}'
}

# Versión del kernel a la que apunta un metapaquete instalado (p. ej. linux-image-generic)
meta_kernel_version() {
    dpkg-query -W -f='${Depends}' "$1" 2>/dev/null | grep -oE 'linux-image-(unsigned-)?[0-9][^ ,]*' | head -1 \
        | sed -E 's/^linux-image-(unsigned-)?//'
}

os_release_value() {
    # shellcheck disable=SC1091
    (. /etc/os-release && eval "echo \"\${$1:-}\"")
}

# Borra todos los paquetes de una versión concreta del kernel oficial
purge_official_kernel_version() {
    local base="${1%-generic}" pkgs
    mapfile -t pkgs < <(installed_pkgs "linux-*-${base}" "linux-*-${base}-*")
    [ ${#pkgs[@]} -gt 0 ] && purge_kernel_pkgs "${pkgs[@]}"
}

# "tu versión LTS de Ubuntu" o "tu versión de Ubuntu", sin el número (que cambia con los años)
ubuntu_release_label() {
    if [[ "$(os_release_value VERSION_ID)" =~ ^[0-9]*[02468]\.04$ ]]; then
        echo "tu versión LTS de Ubuntu"
    else
        echo "tu versión de Ubuntu"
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
        log_error "No se encontraron versiones del kernel oficial en los repositorios"
        return 1
    fi

    echo -e "\n${BLUE}📋 Versiones disponibles (las 15 más recientes):${NC}\n"
    for v in "${versions[@]}"; do
        i=$((i + 1))
        mark=""
        [ -e "/boot/vmlinuz-$v" ] && mark=" ${GREEN}(instalado)${NC}"
        [ "$v" = "$running" ] && mark=" ${GREEN}(en uso)${NC}"
        echo -e "  ${BLUE}[$(printf '%2s' "$i")]${NC} $v$mark"
    done
    echo -e "\n${CYAN}ℹ Estas son las que publica Ubuntu para $(ubuntu_release_label). Las más nuevas de kernel.org${NC}"
    echo -e "${CYAN}  (estables y de prueba) están en el menú del kernel, opción 6.${NC}"
    echo -e "\n  ${BLUE}[ 0]${NC} 🔙 Volver"
    echo ""
    read -r -p "📌 Número de versión: " choice
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        echo -e "${YELLOW}ℹ No se cambió nada${NC}"
        return 1
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#versions[@]} ]; then
        log_error "Opción inválida"
        return 1
    fi
    OFFICIAL_VERSION="${versions[$((choice - 1))]}"
}

# Pregunta qué kernel oficial usar; deja el resultado en OFFICIAL_KIND (ga|hwe|specific)
choose_official_kernel() {
    local allow_specific="$1" release hwe_available=false option
    release=$(os_release_value VERSION_ID)
    [ -n "$(available_pkgs "linux-generic-hwe-$release")" ] && hwe_available=true

    echo -e "${BLUE}📋 ¿Qué kernel oficial quieres usar?${NC}\n"
    echo -e "  ${BLUE}1)${NC} LTS / GA (linux-generic): el kernel con el que salió $(ubuntu_release_label), máxima estabilidad"
    if $hwe_available; then
        echo -e "  ${BLUE}2)${NC} HWE: el más reciente que Ubuntu publica para $(ubuntu_release_label), mejor soporte para hardware nuevo"
    else
        echo -e "  ${BLUE}2)${NC} HWE ${YELLOW}(no disponible: solo existe en versiones LTS)${NC}"
    fi
    $allow_specific && echo -e "  ${BLUE}3)${NC} Versión específica (elegir de la lista)"
    echo -e "\n  ${BLUE}0)${NC} 🔙 Volver"
    echo ""
    read -r -p "📌 Opción: " option

    OFFICIAL_VERSION=""
    case $option in
        0) return 1 ;;
        1) OFFICIAL_KIND="ga" ;;
        2)
            if ! $hwe_available; then
                log_error "El kernel HWE no está disponible en esta versión"
                return 1
            fi
            OFFICIAL_KIND="hwe" ;;
        3)
            $allow_specific || { log_error "Opción inválida"; return 1; }
            OFFICIAL_KIND="specific"
            choose_specific_kernel_version || return 1 ;;
        *) log_error "Opción inválida"; return 1 ;;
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
    echo -e "\n${BLUE}📋 Se va a hacer:${NC}"
    echo -e "  • Instalar el kernel oficial ${BOLD}$what${NC}. Está firmado por Ubuntu: funciona con Secure Boot"
    [ ${#others[@]} -gt 0 ] && echo -e "  • ${YELLOW}Quitar los kernels de terceros:${NC} ${others[*]}"
    [ ${#metas[@]} -gt 0 ] && echo -e "  • ${YELLOW}Quitar la otra línea oficial (LTS/HWE):${NC} ${metas[*]}"
    echo -e "  • Antes de borrar las demás versiones oficiales, se pregunta"
    echo -e "  • El kernel en uso ($(uname -r)) nunca se borra en caliente: si hay que quitarlo, se quita al reiniciar"
    if [ "$kind" = specific ]; then
        echo -e "  • GRUB queda fijo en $version: las actualizaciones no cambian el kernel con el que arranca"
    else
        echo -e "  • GRUB arranca el más nuevo de esa línea, que se actualiza con el sistema"
    fi
    echo ""
    confirm "${BLUE}¿Cambiar al kernel oficial $what?${NC}"
}

# Instala el kernel oficial elegido y elimina los de terceros. Devuelve 1 si falla.
switch_to_official_kernel() {
    local kind="$1" version="$2" release pkgs=() family v
    release=$(os_release_value VERSION_ID)
    KERNEL_PENDING_CLEANUP=false

    echo -e "\n${BLUE}[1/5] Instalando kernel oficial...${NC}"
    apt_update || return 1
    case $kind in
        ga) pkgs=(linux-generic) ;;
        hwe) pkgs=("linux-generic-hwe-$release") ;;
        specific)
            mapfile -t pkgs < <(available_pkgs "linux-image-$version" "linux-headers-$version" "linux-modules-extra-$version")
            if [ ${#pkgs[@]} -eq 0 ]; then
                log_error "La versión $version no está disponible"
                return 1
            fi ;;
    esac
    kernel_txn_begin || return 1
    kernel_install_retry "No se pudo instalar el kernel oficial" "${pkgs[@]}" || { kernel_txn_rollback; return 1; }

    case $kind in
        ga) version=$(meta_kernel_version linux-image-generic) ;;
        hwe) version=$(meta_kernel_version "linux-image-generic-hwe-$release") ;;
    esac
    if [ -z "$version" ] || [ ! -e "/boot/vmlinuz-$version" ]; then
        log_error "No se encontró el kernel oficial en /boot; no se eliminarán los demás kernels"
        kernel_txn_rollback
        return 1
    fi
    log_success "Kernel oficial disponible: $version"

    echo -e "${BLUE}[2/5] Eliminando kernels de terceros (Liquorix/XanMod)...${NC}"
    for family in "${CUSTOM_KERNELS[@]}"; do
        remove_kernel_family "$family" || return 1
    done

    echo -e "${BLUE}[3/5] Quitando la otra línea de kernel oficial (LTS/HWE)...${NC}"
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

    echo -e "${BLUE}[4/5] Limpiando kernels antiguos...${NC}"
    # Si el nuevo quedó sin algún controlador, los anteriores se conservan como respaldo
    if [ -z "$KERNEL_DKMS_SKIPPED" ] && confirm "${BLUE}¿Dejar SOLO el kernel $version y borrar las demás versiones oficiales?${NC}"; then
        for v in $(kernel_versions generic); do
            [ "$v" != "$version" ] && purge_official_kernel_version "$v"
        done
    fi
    run "Falló la limpieza de kernels antiguos" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    echo -e "${BLUE}[5/5] Configurando GRUB...${NC}"
    kernel_default_ok || return 0
    rm -f "$GRUB_TEMP_PIN_FILE"
    if [ "$kind" = "specific" ]; then
        grub_select "$version" || return 1
        echo -e "${YELLOW}ℹ Las actualizaciones pueden instalar kernels nuevos, pero GRUB seguirá arrancando $version${NC}"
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

# Al iniciar el script: borra los kernels que no se pudieron quitar porque estaban en uso
cleanup_pending_kernels() {
    [ -s "$KERNEL_CLEANUP_FILE" ] || return 0
    local running pkgs
    running=$(uname -r)
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t pkgs < <(installed_pkgs $(cat "$KERNEL_CLEANUP_FILE") | grep -vF -- "$running")
    if grep -qF -- "$running" "$KERNEL_CLEANUP_FILE"; then
        log_warning "Sigues usando un kernel marcado para eliminar ($running): reinicia y elige el nuevo"
        return 0
    fi
    if [ ${#pkgs[@]} -gt 0 ]; then
        echo -e "${YELLOW}🧹 Kernels anteriores pendientes de eliminar:${NC}"
        printf '  • %s\n' "${pkgs[@]}"
        confirm "${YELLOW}¿Eliminarlos ahora?${NC}" || return 0
        apt_purge "${pkgs[@]}" || return 1
    fi
    rm -f "$KERNEL_CLEANUP_FILE"
    if [ -f "$GRUB_TEMP_PIN_FILE" ]; then
        grub_select 0
        rm -f "$GRUB_TEMP_PIN_FILE"
    fi
    log_success "Kernels anteriores eliminados"
}

optimize_standard_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    🐧 KERNEL OFICIAL UBUNTU                      ║"
    echo -e "${NC}\n"

    choose_official_kernel true || return 1
    official_kernel_confirm "$OFFICIAL_KIND" "$OFFICIAL_VERSION" || return 2
    switch_to_official_kernel "$OFFICIAL_KIND" "$OFFICIAL_VERSION" || return 1

    echo -e "${BLUE}🔧 Aplicando optimizaciones de rendimiento...${NC}"
    set_sysctl vm.swappiness 10
    set_sysctl vm.vfs_cache_pressure 50

    echo ""
    log_success "Kernel oficial de Ubuntu configurado"
    echo -e "${YELLOW}⚠ Reinicia el sistema para usar el nuevo kernel${NC}"
    echo -e "${BLUE}📋 Para verificar: uname -r${NC}"
}

install_standard_livepatch_kernel() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    🔰 KERNEL CON LIVEPATCH                       ║"
    echo -e "${NC}\n"

    if ! grep -q 'LTS' /etc/os-release; then
        log_warning "Livepatch solo funciona en versiones LTS de Ubuntu"
    fi
    if ! command -v snap &> /dev/null; then
        log_warning "Livepatch necesita Snap; reinstálalo con la opción $(menu_n reinstalar_snap) del menú principal"
    fi

    # Livepatch solo da soporte a los kernels oficiales LTS (GA) y HWE
    choose_official_kernel false || return 1
    official_kernel_confirm "$OFFICIAL_KIND" || return 2
    switch_to_official_kernel "$OFFICIAL_KIND" || return 1

    echo -e "${BLUE}🔧 Instalando Ubuntu Pro client...${NC}"
    local pro_pkg="ubuntu-pro-client"
    apt-cache show "$pro_pkg" &> /dev/null || pro_pkg="ubuntu-advantage-tools"
    apt_install "$pro_pkg" || return 1

    set_sysctl vm.swappiness 10

    if command -v pro &> /dev/null; then
        echo -e "${YELLOW}📋 Para habilitar Livepatch, necesitas un token de Ubuntu Pro${NC}"
        echo -e "${BLUE}🔑 Obtén tu token gratuito en: https://ubuntu.com/pro/dashboard${NC}"
        if confirm "¿Tienes un token para habilitar Livepatch ahora?"; then
            local pro_token
            read -r -p "🔑 Ingresa tu token (Enter = omitir): " pro_token
            if [ -n "$pro_token" ]; then
                if run "No se pudo vincular Ubuntu Pro" sudo pro attach "$pro_token"; then
                    # 'pro attach' suele activar Livepatch por sí solo
                    if pro status 2>/dev/null | grep -Eq '^livepatch +yes +enabled' || \
                       run "No se pudo habilitar Livepatch" sudo pro enable livepatch; then
                        log_success "Livepatch habilitado correctamente"
                    fi
                fi
            fi
        else
            echo -e "${YELLOW}⚠ Livepatch no habilitado. Configúralo después con: sudo pro attach [token]${NC}"
        fi
    fi

    echo ""
    log_success "Kernel oficial configurado"
    echo -e "${YELLOW}⚠ Reinicia el sistema para usar el nuevo kernel${NC}"
}

enable_trim() {
    run "No se pudo habilitar fstrim.timer" sudo systemctl enable --now fstrim.timer \
        && log_success "TRIM automático semanal habilitado"
}

advanced_kernel_tweaks() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    🔧 AJUSTES AVANZADOS                          ║"
    echo -e "${NC}\n"

    echo -e "${YELLOW}⚠ ADVERTENCIA: Estos ajustes pueden afectar la seguridad${NC}\n"

    if grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=.*mitigations=off' /etc/default/grub; then
        echo -e "${YELLOW}ℹ Las mitigaciones de Spectre/Meltdown ya están deshabilitadas${NC}"
        if confirm "${BLUE}¿Volver a habilitarlas? (recomendado por seguridad)${NC}"; then
            sudo sed -i '/^GRUB_CMDLINE_LINUX_DEFAULT=/s/ *mitigations=off//' /etc/default/grub
            run "Falló update-grub" sudo update-grub && log_success "Mitigaciones habilitadas (requiere reinicio)"
        fi
    elif confirm "${BLUE}¿Deshabilitar mitigaciones de Spectre/Meltdown? (+rendimiento, riesgo alto)${NC}"; then
        sudo sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 mitigations=off"/' /etc/default/grub
        run "Falló update-grub" sudo update-grub && log_success "Mitigaciones deshabilitadas (requiere reinicio)"
    fi

    if confirm "${BLUE}¿Habilitar TRIM automático para SSD?${NC}"; then
        enable_trim
    fi

    echo -e "${GREEN}✓ Ajustes avanzados aplicados${NC}"
}

# ============================================================
# OPCIÓN 15: OPTIMIZACIÓN DE MEMORIA RAM (COLOR: AMARILLO)
# ============================================================

# ------------------------------------------------------------
# Swap y swappiness. El archivo swap está basado en create-swap, del mismo autor
# (https://github.com/george0884/create-swap, GPL-3.0), con más seguridad: solo toca
# /swapfile (nunca otras particiones swap ni la ZRAM), funciona en btrfs y comprueba el espacio.
# ------------------------------------------------------------
SWAPFILE="/swapfile"
FSTAB_BACKUP="/etc/fstab.antes-de-ultimate-tools"

zram_swap_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -q '^/dev/zram'; }
disk_swap_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -qv '^/dev/zram'; }
swapfile_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -qx "$SWAPFILE"; }

# "8G (archivo /swapfile) + 15,6G (ZRAM)" o "ninguno"
swap_summary() {
    local out
    out=$(swapon --noheadings --show=NAME,TYPE,SIZE 2>/dev/null | awk '{
        kind = ($1 ~ /^\/dev\/zram/) ? "ZRAM" : ($2 == "file" ? "archivo " $1 : "partición " $1)
        printf "%s%s (%s)", sep, $3, kind; sep = " + " }')
    echo "${out:-ninguno}"
}

# swappiness solo tiene efecto si hay swap: con ZRAM conviene usarla antes que el disco (100);
# con swap en disco, solo cuando hace falta (10); sin swap no se toca
ram_swappiness_auto() {
    if zram_swap_active; then
        set_sysctl vm.swappiness 100
        echo -e "  ${GREEN}✓ swappiness=100: con ZRAM conviene usar la memoria comprimida antes que el disco${NC}"
    elif disk_swap_active; then
        set_sysctl vm.swappiness 10
        echo -e "  ${GREEN}✓ swappiness=10: el swap en disco se usa solo cuando la RAM se llena${NC}"
    else
        echo -e "  ${CYAN}ℹ No hay swap: swappiness no se cambia (sin swap no tiene efecto).${NC}"
        echo -e "  ${CYAN}  Puedes crear un archivo swap o activar ZRAM en Optimizar RAM (opción $(menu_n ram)).${NC}"
    fi
}

apply_ram_tweaks() {
    echo -e "${YELLOW}🔧 Ajustando el uso de la memoria...${NC}"
    set_sysctl vm.vfs_cache_pressure 50
    echo -e "  ${GREEN}✓ Caché de archivos optimizada (vfs_cache_pressure=50)${NC}"
    ram_swappiness_auto
}

# Tamaño sugerido en GB: el doble de la RAM si es poca, igual a la RAM hasta 8 GB, luego 4-8 GB
suggest_swap_gb() {
    local ram
    ram=$(awk '/MemTotal/ {print int(($2 + 1048575) / 1048576)}' /proc/meminfo)
    if [ "$ram" -le 2 ]; then echo $((ram * 2))
    elif [ "$ram" -le 8 ]; then echo "$ram"
    elif [ "$ram" -le 32 ]; then echo 4
    else echo 8
    fi
}

create_swapfile() {
    local fs gb suggested free_gb current_gb=0
    echo -e "${YELLOW}💽 ARCHIVO SWAP${NC}\n"
    echo -e "   El swap es espacio del disco que se usa como RAM extra cuando la memoria se llena."
    echo -e "   Sin swap, si se llena la RAM el sistema cierra programas de golpe. Para hibernar hace falta"
    echo -e "   al menos tanto swap como RAM.\n"
    fs=$(findmnt -no FSTYPE / 2>/dev/null)
    case $fs in
        zfs) log_error "ZFS no admite archivo swap: usa ZRAM (opción 4 de este menú)"; return 1 ;;
    esac
    if [ -f "$SWAPFILE" ]; then
        current_gb=$(( $(stat -c %s "$SWAPFILE") / 1073741824 ))
        echo -e "   Ya hay un archivo swap de ${BOLD}${current_gb} GB${NC} en $SWAPFILE: se puede cambiar su tamaño.\n"
    fi
    suggested=$(suggest_swap_gb)
    read -r -p "📏 Tamaño en GB [Enter = $suggested, 0 = volver]: " gb
    gb=${gb:-$suggested}
    [ "$gb" = 0 ] && return 0
    if ! [[ "$gb" =~ ^[0-9]+$ ]] || [ "$gb" -lt 1 ] || [ "$gb" -gt 512 ]; then
        log_error "Tamaño no válido: escribe un número de GB entre 1 y 512"
        return 1
    fi
    free_gb=$(( $(df -P --block-size=1G / | awk 'NR == 2 {print $4}') + current_gb ))
    if [ "$free_gb" -lt $((gb + 2)) ]; then
        log_error "No hay espacio: hacen falta $((gb + 2)) GB libres en / (hay $free_gb GB)"
        return 1
    fi
    confirm "${YELLOW}¿Crear un archivo swap de $gb GB en $SWAPFILE?${NC}" || return 0

    # Solo se apaga y se borra este archivo, nunca otras particiones swap ni la ZRAM
    if [ -f "$SWAPFILE" ]; then
        swapfile_active && { run "No se pudo desactivar el swap actual (¿poca RAM libre?)" sudo swapoff "$SWAPFILE" || return 1; }
        sudo rm -f -- "$SWAPFILE"
    fi
    echo -e "${BLUE}⏳ Creando $SWAPFILE ($gb GB)...${NC}"
    if [ "$fs" = btrfs ]; then
        # En btrfs el archivo no puede tener copia en escritura (sin esto no funciona como swap)
        if sudo btrfs filesystem mkswapfile --help &> /dev/null; then
            run "No se pudo crear el archivo swap" sudo btrfs filesystem mkswapfile --size "${gb}g" "$SWAPFILE" || return 1
        else
            sudo truncate -s 0 "$SWAPFILE" && sudo chattr +C "$SWAPFILE" \
                && run "No se pudo crear el archivo swap" sudo fallocate -l "${gb}G" "$SWAPFILE" || return 1
        fi
    elif ! sudo fallocate -l "${gb}G" "$SWAPFILE" 2>> "$LOG_FILE"; then
        # Algunos sistemas de archivos no admiten fallocate: se escribe con dd
        run_visible "No se pudo crear el archivo swap" sudo dd if=/dev/zero of="$SWAPFILE" bs=1M count=$((gb * 1024)) status=progress || return 1
    fi
    sudo chmod 600 "$SWAPFILE"
    run "No se pudo preparar el swap" sudo mkswap "$SWAPFILE" || return 1
    run "No se pudo activar el swap" sudo swapon "$SWAPFILE" || return 1
    # fstab: copia una sola vez y solo se agrega la línea de /swapfile si no está
    [ -f "$FSTAB_BACKUP" ] || sudo cp -p /etc/fstab "$FSTAB_BACKUP"
    if ! grep -qE "^[[:space:]]*${SWAPFILE}[[:space:]]" /etc/fstab; then
        echo "$SWAPFILE none swap sw 0 0" | sudo tee -a /etc/fstab > /dev/null
    fi
    mkdir -p "$STATE_DIR"
    echo "$(date '+%Y-%m-%d %H:%M')|${gb}G" > "$STATE_DIR/swapfile.txt"
    log_success "Archivo swap de $gb GB activo (se mantiene al reiniciar)"
    ram_swappiness_auto
}

remove_swapfile() {
    if [ ! -f "$SWAPFILE" ]; then
        echo -e "${YELLOW}ℹ No hay archivo swap en $SWAPFILE${NC}"
        return 0
    fi
    if [ ! -f "$STATE_DIR/swapfile.txt" ]; then
        echo -e "${YELLOW}⚠ $SWAPFILE no lo creó este script (puede ser el de tu distribución)${NC}"
    fi
    local used avail
    used=$(swapon --noheadings --bytes --show=NAME,USED 2>/dev/null | awk -v f="$SWAPFILE" '$1 == f {print $2}')
    avail=$(awk '/MemAvailable/ {print $2 * 1024}' /proc/meminfo)
    if [ -n "$used" ] && [ "$used" -gt "$avail" ]; then
        log_error "El swap tiene más datos ($(numfmt --to=iec "$used")) que la RAM libre: cierra programas antes"
        return 1
    fi
    confirm "${RED}¿Quitar el archivo swap $SWAPFILE?${NC}" || return 0
    swapfile_active && { run "No se pudo desactivar el swap" sudo swapoff "$SWAPFILE" || return 1; }
    [ -f "$FSTAB_BACKUP" ] || sudo cp -p /etc/fstab "$FSTAB_BACKUP"
    # Solo la línea de /swapfile: las particiones swap quedan como estaban
    sudo sed -i "\\#^[[:space:]]*${SWAPFILE}[[:space:]]#d" /etc/fstab
    sudo rm -f -- "$SWAPFILE"
    rm -f "$STATE_DIR/swapfile.txt"
    log_success "Archivo swap quitado"
    ram_swappiness_auto
}

swappiness_manual() {
    local value
    echo -e "${YELLOW}🎚 swappiness: cuánto prefiere el sistema usar el swap${NC}"
    echo -e "   Ahora: ${BOLD}$(cat /proc/sys/vm/swappiness)${NC} · Swap: $(swap_summary)"
    echo -e "   10 = solo cuando la RAM se llena · 60 = lo normal · 100 o más = con ZRAM\n"
    read -r -p "🔢 Nuevo valor (0 a 200; Enter = volver): " value
    [ -n "$value" ] || return 0
    if ! [[ "$value" =~ ^[0-9]+$ ]] || [ "$value" -gt 200 ]; then
        log_error "Valor no válido"
        return 1
    fi
    set_sysctl vm.swappiness "$value" && log_success "swappiness=$value (se mantiene al reiniciar)"
}

ram_status() {
    echo -e "${YELLOW}📊 Memoria${NC}"
    free -h | sed 's/^/   /'
    echo -e "\n${YELLOW}💽 Swap${NC}"
    swapon --show 2>/dev/null | sed 's/^/   /' | grep . || echo "   (ninguno)"
    echo -e "\n   swappiness=$(cat /proc/sys/vm/swappiness) · vfs_cache_pressure=$(cat /proc/sys/vm/vfs_cache_pressure)"
}

# Opción 15 → 5: quita ZRAM y ajusta el swappiness a lo que quede
disable_zram_auto() { disable_zram && ram_swappiness_auto; }

optimize_ram_menu() {
    local option ram
    while true; do
        clear
        echo -e "${YELLOW}${BOLD}"
        box_title "║                    💾 MEMORIA RAM Y SWAP                         ║"
        echo -e "${NC}"
        ram=$(free -m | awk '/^Mem:/ {printf "%.1f", $2 / 1024}')
        echo -e "${YELLOW}📊 RAM: ${ram} GB · Swap: $(swap_summary) · swappiness=$(cat /proc/sys/vm/swappiness)${NC}\n"
        echo -e "  ${YELLOW}1)${NC} Optimizar automáticamente (caché, y swappiness según el swap que tengas)"
        echo -e "  ${YELLOW}2)${NC} Crear archivo swap o cambiar su tamaño ($SWAPFILE)"
        echo -e "  ${YELLOW}3)${NC} Quitar el archivo swap"
        echo -e "  ${YELLOW}4)${NC} Activar ZRAM (swap comprimida en la RAM: rápida, ideal con poca memoria)"
        echo -e "  ${YELLOW}5)${NC} Desactivar ZRAM"
        echo -e "  ${YELLOW}6)${NC} Ajustar swappiness a mano"
        echo -e "  ${YELLOW}7)${NC} Ver el estado de la RAM y el swap"
        echo -e "\n  ${YELLOW}0)${NC} 🔙 Volver\n"
        read -r -p "📌 Opción (0-7): " option
        case $option in
            1) submenu_run apply_ram_tweaks ;;
            2) submenu_run create_swapfile ;;
            3) submenu_run remove_swapfile ;;
            4) submenu_run enable_zram ;;
            5) submenu_run disable_zram_auto ;;
            6) submenu_run swappiness_manual ;;
            7) submenu_run ram_status ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

enable_zram() {
    echo -e "${YELLOW}📦 Configurando ZRAM...${NC}"
    apt_update
    apt_install_recorded zram-tools || return 1
    printf 'ALGO=zstd\nPERCENT=50\n' | sudo tee /etc/default/zramswap > /dev/null
    run "No se pudo reiniciar zramswap" sudo systemctl restart zramswap.service \
        && log_success "ZRAM configurado (50% de RAM como compresión)"
    ram_swappiness_auto
}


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
    run_visible "Falló la actualización (apt full-upgrade)" \
        sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" "${opts[@]}" full-upgrade
}


# Opción 1: lo que el script instaló por fuera de los repositorios no lo actualiza el gestor de paquetes.
# Proton-GE y SysMonitorPro se bajan nuevos si cambiaron; SeaMonkey y Android Studio (en /opt) quedan a nombre del usuario
# para que se actualicen solos desde su propio menú; del tema GTK y de los kernels de kernel.org se avisa.
update_external_programs() {
    local d name how me any=false remote known series ver best k tmp
    local -a ks MAINLINE_ALL
    me="$(id -un):$(id -gn)"
    if [ -n "$(ls -d "$(steam_dir)"/compatibilitytools.d/GE-Proton* 2>/dev/null)" ]; then
        any=true
        echo -e "  ${BLUE}$(t 'Proton-GE:')${NC}"
        install_proton_ge || log_warning "$(t 'Proton-GE quedó como estaba')"
    fi
    for d in "$SEAMONKEY_DIR" "$ANDROID_STUDIO_DIR"; do
        [ -d "$d" ] || continue
        any=true
        case $d in
            "$SEAMONKEY_DIR") name="SeaMonkey"; how="Ayuda → Acerca de SeaMonkey" ;;
            *) name="Android Studio"; how="Ayuda → Buscar actualizaciones" ;;
        esac
        # Instalado como root: su actualizador no podía escribir. Se pasa a tu usuario (una sola vez)
        if [ "$(stat -c %U "$d")" != "$(id -un)" ] || [ -n "$(find "$d" ! -user "$(id -un)" -print -quit 2>/dev/null)" ]; then
            run "No se pudo pasar $d a tu usuario" sudo chown -R "$me" "$d" \
                && echo -e "  ${GREEN}✓ $(t '%s: ahora se actualiza solo (%s)' "$name" "$how")${NC}"
        else
            echo -e "  ${GREEN}✓ $(t '%s: se actualiza solo desde su menú (%s)' "$name" "$how")${NC}"
        fi
    done
    # SysMonitorPro: se baja de su repositorio y se reemplaza si cambió
    if sysmon_installed; then
        any=true
        tmp=$(mktemp -d)
        if ! sysmon_download "$tmp/sysmonitorpro.py"; then
            echo -e "  ${YELLOW}ℹ $(t 'SysMonitorPro: no se pudo consultar su repositorio')${NC}"
        elif cmp -s "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py"; then
            echo -e "  ${GREEN}✓ $(t 'SysMonitorPro al día')${NC}"
        elif sudo install -Dm644 "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py"; then
            date '+%Y-%m-%d %H:%M' > "$STATE_DIR/sysmonitorpro.txt"
            echo -e "  ${GREEN}✓ $(t 'SysMonitorPro actualizado')${NC}"
        else
            log_warning "$(t 'No se pudo actualizar SysMonitorPro')"
        fi
        rm -rf -- "$tmp"
    fi
    # Tema GTK Tokyo Night (GNOME): se compara con el último commit de su repositorio
    if [ -d "$HOME/.themes/$TOKYO_GTK_NAME" ] && command -v git &> /dev/null; then
        any=true
        remote=$(timeout 20 git ls-remote "$TOKYO_GTK_GIT" HEAD 2>/dev/null | cut -f1)
        known=$(cat "$STATE_DIR/tokyo-gtk.txt" 2>/dev/null)
        if [[ ! "$remote" =~ ^[0-9a-f]{40}$ ]]; then
            echo -e "  ${YELLOW}ℹ $(t 'Tema Tokyo Night GTK: no se pudo consultar su repositorio')${NC}"
        elif [ -z "$known" ]; then
            # Instalado antes de que se anotara la versión: se toma la actual como punto de partida
            mkdir -p "$STATE_DIR"; echo "$remote" > "$STATE_DIR/tokyo-gtk.txt"
            echo -e "  ${GREEN}✓ $(t 'Tema Tokyo Night GTK: desde ahora se avisa cuando salga una versión nueva')${NC}"
        elif [ "$remote" != "$known" ]; then
            echo -e "  ${YELLOW}⬆ $(t 'Tema Tokyo Night GTK: hay una versión nueva. Se arma de nuevo en la opción %s' "$(menu_n tema)")${NC}"
        else
            echo -e "  ${GREEN}✓ $(t 'Tema Tokyo Night GTK al día')${NC}"
        fi
    fi
    # Kernels de kernel.org (Ubuntu): no reciben actualizaciones, se avisa si salió uno nuevo de la misma serie
    if declare -F mainline_installed &> /dev/null; then
        mapfile -t ks < <(mainline_installed)
        if [ ${#ks[@]} -gt 0 ]; then
            any=true
            k=${ks[${#ks[@]}-1]}
            ver=$(sed -E 's/-[0-9]{6}(rc[0-9]+)?-generic$//' <<< "$k")
            series=$(cut -d. -f1,2 <<< "$ver")
            # shellcheck disable=SC2034  # lo lee mainline_build_for
            mapfile -t MAINLINE_ALL < <(mainline_index)
            best=$(mainline_build_for "$series.999")
            [ -n "$best" ] && [[ "$best" != *.*.* ]] && best="$best.0"
            if [ -z "$best" ]; then
                echo -e "  ${YELLOW}ℹ $(t 'Kernel de kernel.org %s: no se pudo consultar si hay uno nuevo' "$ver")${NC}"
            elif update_version_newer "$best" "$ver"; then
                echo -e "  ${YELLOW}⬆ $(t 'Kernel de kernel.org: salió el %s (tienes %s) y no se instala solo' "$best" "$ver")${NC}"
                echo -e "  ${YELLOW}  $(t 'Opción %s → kernel.org para instalarlo' "$(menu_n kernel)")${NC}"
            else
                echo -e "  ${GREEN}✓ $(t 'Kernel de kernel.org %s al día en su serie (%s)' "$ver" "$series")${NC}"
            fi
        fi
    fi
    $any || echo -e "  ${GREEN}✓ $(t 'Nada instalado por fuera de los repositorios')${NC}"
    return 0
}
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
        run_visible "Falló la actualización" sudo env DEBIAN_FRONTEND=noninteractive \
            apt-get "${APT_OPTS[@]}" "${APT_NET_OPTS[@]}" "${APT_SRC_OPTS[@]}" full-upgrade || { apt_update_cleanup; return 1; }
    fi

    echo -e "${GREEN}[3/6] $(t 'Eliminando paquetes huérfanos...')${NC}"
    apt_autoremove_freed

    echo -e "${GREEN}[4/6] $(t 'Limpiando caché de paquetes...')${NC}"
    apt_autoclean_freed

    # Las apps de Flathub se actualizan desde Flathub, no con apt (como en Debian y Arch)
    echo -e "${GREEN}[5/6] $(t 'Apps Flatpak...')${NC}"
    if command -v flatpak &> /dev/null; then
        run_visible "No se pudieron actualizar las apps Flatpak" flatpak update -y --noninteractive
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
            if ! run_visible "No se pudo buscar la versión nueva" pop-upgrade release check; then
                return 1
            fi
            confirm "${GREEN}$(t '¿Subir de versión ahora?')${NC}" || return 2
            echo -e "${GREEN}[3/3] $(t 'Subiendo de versión con pop-upgrade...')${NC}"
            run_visible "pop-upgrade no pudo subir de versión" pop-upgrade release upgrade || return 1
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
        echo -e "${GREEN}⬆ $(sed "s/^SOLO-USUARIO New release '\(.*\)' available\./Versión nueva vista por tu usuario: \1/" <<< "$check")${NC}"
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
    echo -e "${GREEN}⬆ $(grep "^New release '" <<< "$check" | head -n1 | sed "s/New release '\(.*\)' available\./Hay una versión nueva: \1/")${NC}"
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
        main) echo "Software libre y abierto mantenido por Canonical" ;;
        universe) echo "Software libre y abierto mantenido por la comunidad" ;;
        restricted) echo "Controladores privativos para dispositivos" ;;
        multiverse) echo "Software restringido por copyright o cuestiones legales" ;;
    esac
}

origins_pocket_desc() {
    case $1 in
        updates) echo "Actualizaciones recomendadas" ;;
        backports) echo "Versiones más nuevas de algunos programas" ;;
        proposed) echo "Actualizaciones en pruebas ⚠" ;;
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
        archive.ubuntu.com) echo "Servidor principal" ;;
        [a-z][a-z].archive.ubuntu.com) echo "Servidor de $(tr 'a-z' 'A-Z' <<< "${host%%.*}") (del país)" ;;
        apt.pop-os.org) echo "Servidor de Pop!_OS" ;;
        *) echo "Espejo: $host" ;;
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
                echo -e "  ${RED}✗${NC} $uri $suite: no existe o no responde"
                ok=1
                continue
            fi
            line=$(grep -m1 '^Components:' <<< "$rel")
            for c in $want_comps; do
                if [[ " ${line#Components:} " != *" $c "* ]]; then
                    echo -e "  ${RED}✗${NC} $uri $suite: no tiene el componente $c"
                    ok=1
                elif [ "$src" = 1 ] && ! grep -q " $c/source/Sources" <<< "$rel"; then
                    echo -e "  ${RED}✗${NC} $uri $suite: no tiene el código fuente de $c"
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
        log_warning "Este equipo usa el servidor de ports (ARM y otros): no se cambia desde aquí"
        return 1
    fi
    cc=$(echo "${LANG:-}" | sed -n 's/^[a-z][a-z]_\([A-Z][A-Z]\).*/\1/p' | tr 'A-Z' 'a-z')
    echo -e "\n${CYAN}🌐 Servidor de descarga${NC} (ahora: $(origins_server_name "$cur"))\n"
    echo -e "  ${CYAN}1)${NC} Servidor principal (archive.ubuntu.com)"
    if [ -n "$cc" ]; then
        echo -e "  ${CYAN}2)${NC} Servidor de tu país ($cc.archive.ubuntu.com)"
        echo -e "  ${CYAN}3)${NC} Otro espejo (escribes su dirección)"
    else
        echo -e "  ${CYAN}2)${NC} Otro espejo (escribes su dirección)"
    fi
    echo -e "  ${CYAN}0)${NC} Volver"
    read -r -p "🔢 Opción: " choice
    [ -z "$cc" ] && [ "$choice" = 2 ] && choice=3
    case $choice in
        1) url=http://archive.ubuntu.com/ubuntu/ ;;
        2) url=http://$cc.archive.ubuntu.com/ubuntu/ ;;
        3)
            read -r -p "🔗 Dirección del espejo (p. ej. https://mirror.ejemplo.org/ubuntu/): " url
            url=$(tr -d ' ' <<< "$url")
            [[ "$url" =~ ^https?://[^/]+/.*ubuntu/?$ ]] || { log_error "Tiene que ser una dirección http(s) que termine en /ubuntu"; return 1; }
            [[ "$url" == */ ]] || url="$url/" ;;
        *) return 2 ;;
    esac
    echo -e "${BLUE}🔍 Comprobando que el servidor tenga $cn...${NC}"
    if ! curl -fsSI --connect-timeout 10 -m 20 "${url}dists/$cn/InRelease" > /dev/null 2>&1; then
        log_error "Ese servidor no responde o no tiene $cn: no se cambia"
        return 1
    fi
    echo -e "${GREEN}✓ Responde y tiene $cn${NC}"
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
        echo -e "${GREEN}✓ No hay nada que cambiar${NC}"
        rm -rf "$tmp"
        return 0
    fi
    echo -e "\n${CYAN}📝 Se cambian:${NC}"
    for f in "${files_changed[@]}"; do
        echo "   $f"
        diff -u "$f" "$tmp/$(basename "$f")" | grep '^[-+][^-+]' | sed 's/^/     /'
    done
    confirm "${GREEN}¿Guardar los cambios? (se guarda una copia para volver atrás)${NC}" || { rm -rf "$tmp"; return 2; }
    backup="$ORIGINS_BACKUP_DIR/$(date '+%Y%m%d-%H%M%S')"
    mkdir -p "$backup"
    for f in "${files_changed[@]}"; do
        cp -p "$f" "$backup/" && echo "$f" >> "$backup/archivos.txt"
    done
    for f in "${files_changed[@]}"; do
        sudo cp "$tmp/$(basename "$f")" "$f" && sudo chmod 644 "$f"
    done
    rm -rf "$tmp"
    log_success "Fuentes guardadas (copia en $backup)"
    echo -e "${BLUE}🔄 Actualizando la lista de paquetes...${NC}"
    start=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)
    run_visible "Falló 'apt update'" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
    failed=$(apt_update_failed "$start")
    if [ -n "$failed" ] && grep -qE 'ubuntu|pop-os|'"$(sed -E 's#^https?://([^/]+).*#\1#' <<< "${newuri:-x}")" <<< "$failed"; then
        log_error "Los repositorios de Ubuntu no respondieron con el cambio (${failed% }): se vuelve a como estaba"
        origins_restore "$backup"
        return 1
    fi
    log_success "Orígenes del software actualizados"
}

# Lo instalado que tiene una versión más nueva en backports: la lista y, si se quiere, se actualiza.
# Lo que viene de backports después se sigue actualizando desde ahí con las actualizaciones normales
origins_backports_upgrade() {
    local cn="$1" list pkgs
    echo -e "\n${BLUE}🔍 Buscando en ${cn}-backports versiones más nuevas de lo que tienes instalado...${NC}"
    run_visible "Falló 'apt update'" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
    list=$(LC_ALL=C apt-get -s -t "${cn}-backports" full-upgrade 2>/dev/null \
        | awk -v bp="${cn}-backports" '/^Inst / && index($0, bp) {
            old = $3; gsub(/[][]/, "", old); new = $4; sub(/^\(/, "", new)
            if (old ~ /^\(/) { new = old; sub(/^\(/, "", new); old = "nuevo" }
            print $2 "|" old "|" new }')
    if [ -z "$list" ]; then
        echo -e "${GREEN}✓ Backports no tiene versiones más nuevas de lo que tienes instalado${NC}"
        echo -e "${CYAN}ℹ Para instalar un programa desde backports: ${BOLD}sudo apt install -t ${cn}-backports programa${NC}"
        return 0
    fi
    echo -e "\n${CYAN}⬆ Con versión más nueva en backports:${NC}"
    while IFS='|' read -r p o n; do
        if [ "$o" = nuevo ]; then printf "   %-32s ${GREEN}%s${NC} (nuevo: lo necesita lo de arriba)\n" "$p" "$n"
        else printf "   %-32s %s → ${GREEN}%s${NC}\n" "$p" "$o" "$n"; fi
    done <<< "$list"
    echo -e "\n${YELLOW}ℹ Son versiones preparadas por Ubuntu para tu versión, pero con menos pruebas que las normales.${NC}"
    confirm "${GREEN}¿Instalarlas?${NC}" || return 0
    # Solo lo que ya está instalado: lo nuevo que haga falta lo agrega apt (y queda como dependencia)
    pkgs=$(awk -F'|' '$2 != "nuevo" {print $1}' <<< "$list" | tr '\n' ' ')
    # shellcheck disable=SC2086
    if run_visible "No se pudo instalar desde backports" sudo apt-get install -y -t "${cn}-backports" $pkgs; then
        log_success "Instalado desde backports: ${pkgs% }"
    fi
}

origins_restore() {
    local backup="$1" f
    [ -f "$backup/archivos.txt" ] || { log_error "La copia $backup está incompleta"; return 1; }
    while IFS= read -r f; do
        sudo cp "$backup/$(basename "$f")" "$f" && sudo chmod 644 "$f"
    done < "$backup/archivos.txt"
    log_success "Fuentes restauradas desde $backup"
    run_visible "Falló 'apt update'" sudo apt-get -o Acquire::http::Timeout=20 -o Acquire::Retries=1 update
}

origins_menu() {
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "║               🗂️  ORÍGENES DEL SOFTWARE (REPOSITORIOS)            ║"
    echo -e "${NC}"
    local cn entries main cur_uri cur_comps cur_src sel_uri sel_comps sel_src c i option last pending
    local cur_pockets sel_pockets security p
    if ! origins_supported; then
        echo -e "${YELLOW}ℹ Esta opción es solo para Ubuntu y sus sabores oficiales (Kubuntu, Xubuntu, Lubuntu, Ubuntu MATE...).${NC}"
        echo -e "${YELLOW}  $(origins_distro_name) maneja sus repositorios a su manera: para no romperlo, aquí no se toca nada.${NC}"
        case $(os_release_value ID) in
            neon) echo -e "${CYAN}  Sus repositorios se ven en Discover → Configuración.${NC}" ;;
            linuxmint) echo -e "${CYAN}  Usa \"Fuentes de software\" del menú de Linux Mint.${NC}" ;;
            pop) echo -e "${CYAN}  Usa Pop!_Shop → Configuración → Repositorios.${NC}" ;;
            *) echo -e "${CYAN}  Usa la herramienta de repositorios de tu distribución.${NC}" ;;
        esac
        pause
        return 0
    fi
    cn=$(origins_codename)
    [ -n "$cn" ] || { log_error "No se pudo saber la versión de Ubuntu de este sistema"; pause; return 1; }
    entries=$(origins_read "$cn")
    if [ -z "$entries" ]; then
        log_warning "No encontré los repositorios oficiales de Ubuntu ($cn) en tus fuentes de apt"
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
    echo -e "Los repositorios oficiales de Ubuntu ${BOLD}$cn${NC} de tu sistema (como la ventana \"Orígenes del software\")."
    echo -e "Los PPAs y los repositorios de terceros no se tocan."
    while true; do
        pending=""
        [ "$sel_uri$sel_comps$sel_src$sel_pockets" != "$cur_uri$cur_comps$cur_src$cur_pockets" ] && pending=" ${YELLOW}(hay cambios sin guardar)${NC}"
        echo -e "\n${CYAN}📦 Descargable desde Internet${NC}$pending"
        i=1
        for c in "${UBUNTU_COMPONENTS[@]}"; do
            printf "  ${CYAN}%d)${NC} [%s] %s (%s)\n" "$i" "$([[ "$sel_comps" == *" $c "* ]] && echo x || echo ' ')" "$(origins_component_desc "$c")" "$c"
            i=$((i + 1))
        done
        printf "  ${CYAN}%d)${NC} [%s] Código fuente\n" 5 "$([ "$sel_src" = 1 ] && echo x || echo ' ')"
        echo -e "\n${CYAN}🔄 Actualizaciones${NC}"
        if [ "$security" = 1 ]; then
            echo -e "      [x] Actualizaciones de seguridad (${cn}-security): siempre activas"
        else
            echo -e "      ${YELLOW}[ ] Actualizaciones de seguridad (${cn}-security): no están en tus fuentes${NC}"
        fi
        i=6
        for p in "${UBUNTU_POCKETS[@]}"; do
            printf "  ${CYAN}%d)${NC} [%s] %s (%s)\n" "$i" "$([[ "$sel_pockets" == *" $p "* ]] && echo x || echo ' ')" "$(origins_pocket_desc "$p")" "$cn-$p"
            i=$((i + 1))
        done
        echo ""
        echo -e "  ${CYAN}9)${NC} 🌐 Descargar desde: ${BOLD}$(origins_server_name "$sel_uri")${NC} ($sel_uri)"
        echo -e "  ${CYAN}10)${NC} ✅ Guardar los cambios (comprueba que existan y actualiza la lista de paquetes)"
        [[ "$cur_pockets" == *" backports "* ]] \
            && echo -e "  ${CYAN}11)${NC} ⬆ Instalar desde backports las versiones más nuevas de lo que tienes instalado"
        last=$(ls -1d "$ORIGINS_BACKUP_DIR"/*/ 2>/dev/null | tail -1)
        [ -n "$last" ] && echo -e "  ${CYAN}12)${NC} ⏪ Volver a como estaba antes del último cambio ($(basename "$last"))"
        echo -e "  ${CYAN}0)${NC} 🔙 Volver"
        read -r -p "🔢 Opción: " option
        case $option in
            1) log_warning "main no se puede quitar: ahí está el sistema base" ;;
            2|3|4)
                c=${UBUNTU_COMPONENTS[$((option - 1))]}
                if [[ "$sel_comps" == *" $c "* ]]; then sel_comps=${sel_comps/ $c / }; else sel_comps="$sel_comps$c "; fi ;;
            5) sel_src=$((1 - sel_src)) ;;
            6|7|8)
                p=${UBUNTU_POCKETS[$((option - 6))]}
                if [[ "$sel_pockets" == *" $p "* ]]; then
                    if [ "$p" = updates ]; then
                        echo -e "${YELLOW}⚠ Sin ${cn}-updates no te llegan los arreglos de errores de los programas (solo los de seguridad).${NC}"
                        confirm "${YELLOW}¿Quitarlas igual?${NC}" || continue
                    fi
                    sel_pockets=${sel_pockets/ $p / }
                else
                    if [ "$p" = proposed ]; then
                        echo -e "${YELLOW}⚠ proposed son actualizaciones que todavía se están probando: pueden romper el sistema.${NC}"
                        echo -e "${YELLOW}  Ubuntu la recomienda solo para ayudar a probarlas. Para estar más al día conviene backports.${NC}"
                        confirm "${YELLOW}¿Activarla igual?${NC}" || continue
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
                echo -e "\n${BLUE}🔍 Comprobando en el servidor que existan los repositorios...${NC}"
                if ! origins_verify "$new_entries" "$sel_src"; then
                    log_error "Falta algo en el servidor: no se cambió nada"
                    continue
                fi
                origins_apply "$cn" "$comps" "$sel_src" "$([ "$sel_uri" != "$cur_uri" ] && echo "$sel_uri")" "$addp" "$delp"
                pause
                return
                ;;
            11)
                [[ "$cur_pockets" == *" backports "* ]] || { echo -e "${RED}❌ Opción inválida${NC}"; continue; }
                origins_backports_upgrade "$cn"
                pause
                return ;;
            12)
                [ -n "$last" ] || { echo -e "${RED}❌ Opción inválida${NC}"; continue; }
                confirm "${YELLOW}¿Volver las fuentes a como estaban el $(basename "$last")?${NC}" && origins_restore "${last%/}"
                pause
                return ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}" ;;
        esac
    done
}

# ============================================================
# OPCIÓN 8 (ALACRITTY) Y 22 (TEMA DEL ESCRITORIO): COLORES TOKYO NIGHT
# ============================================================

# ------------------------------------------------------------
# Tema Tokyo Night (incluido en el script: no depende de descargas)
# Colores del tema Tokyo Night de enkia (https://github.com/enkia/tokyo-night-vscode-theme), licencia MIT
# ------------------------------------------------------------

# Un grupo de colores de KDE: $1 nombre, $2 fondo, $3 fondo alterno, $4 texto
tokyo_color_group() {
    cat << EOF
[Colors:$1]
BackgroundAlternate=$3
BackgroundNormal=$2
DecorationFocus=122,162,247
DecorationHover=125,207,255
ForegroundActive=255,158,100
ForegroundInactive=86,95,137
ForegroundLink=122,162,247
ForegroundNegative=247,118,142
ForegroundNeutral=224,175,104
ForegroundNormal=$4
ForegroundPositive=158,206,106
ForegroundVisited=187,154,247

EOF
}

write_tokyo_night_colors() {
    local file="$HOME/.local/share/color-schemes/TokyoNight.colors"
    mkdir -p "$(dirname "$file")"
    {
        tokyo_color_group View "26,27,38" "31,35,53" "192,202,245"
        tokyo_color_group Window "22,22,30" "26,27,38" "192,202,245"
        tokyo_color_group Button "41,46,66" "31,35,53" "192,202,245"
        tokyo_color_group Selection "61,89,161" "41,46,66" "192,202,245"
        tokyo_color_group Tooltip "22,22,30" "26,27,38" "192,202,245"
        tokyo_color_group Complementary "22,22,30" "26,27,38" "192,202,245"
        tokyo_color_group Header "22,22,30" "26,27,38" "192,202,245"
        cat << 'EOF'
[General]
ColorScheme=TokyoNight
Name=Tokyo Night
shadeSortColumn=true

[KDE]
contrast=4

[WM]
activeBackground=22,22,30
activeBlend=192,202,245
activeForeground=192,202,245
inactiveBackground=22,22,30
inactiveBlend=86,95,137
inactiveForeground=86,95,137
EOF
    } > "$file"
}

write_tokyo_night_konsole() {
    local dir="$HOME/.local/share/konsole"
    mkdir -p "$dir"
    # Colores 0-7 normales y su versión intensa (negro, rojo, verde, amarillo, azul, magenta, cian, blanco)
    local normal=("21,22,30" "247,118,142" "158,206,106" "224,175,104" "122,162,247" "187,154,247" "125,207,255" "169,177,214")
    local bright=("65,72,104" "247,118,142" "158,206,106" "224,175,104" "122,162,247" "187,154,247" "125,207,255" "192,202,245")
    local i
    {
        printf '[Background]\nColor=26,27,38\n\n[BackgroundIntense]\nColor=26,27,38\n\n'
        printf '[Foreground]\nColor=192,202,245\n\n[ForegroundIntense]\nColor=192,202,245\n\n'
        for i in 0 1 2 3 4 5 6 7; do
            printf '[Color%s]\nColor=%s\n\n[Color%sIntense]\nColor=%s\n\n' "$i" "${normal[$i]}" "$i" "${bright[$i]}"
        done
        printf '[General]\nDescription=Tokyo Night\nOpacity=1\n'
    } > "$dir/TokyoNight.colorscheme"

    printf '[Appearance]\nColorScheme=TokyoNight\n\n[General]\nName=Tokyo Night\nParent=FALLBACK/\n' \
        > "$dir/TokyoNight.profile"
}

THEME_BACKUP="$STATE_DIR/tema-anterior.txt"

# Anota un ajuste del tema tal como estaba antes del primer cambio (para "Revertir")
save_theme_value() {
    local key="$1" value="$2"
    mkdir -p "$STATE_DIR"
    grep -qs "^$key=" "$THEME_BACKUP" || echo "$key=$value" >> "$THEME_BACKUP"
}

theme_value() { sed -n "s/^$1=//p" "$THEME_BACKUP" 2>/dev/null | head -n1; }

kde_color_scheme() { sed -n '/^\[General\]/,/^\[/ s/^ColorScheme=//p' "$HOME/.config/kdeglobals" 2>/dev/null | head -n1; }

# Para aplicar el tema en tu sesión abierta aunque el script corra por SSH (por ejemplo desde Termux):
# se usa el bus de tu sesión y, sin pantalla, las herramientas de Plasma corren sin ventana
theme_session_env() {
    local bus
    bus="/run/user/$(id -u)/bus"
    [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$bus"
    [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && export QT_QPA_PLATFORM=offscreen
    return 0
}

# Instala paquetes del tema con el gestor de la distro (quedan registrados para quitarlos en 10 → 1)
theme_install_pkgs() {
    if declare -F apt_install_recorded > /dev/null; then
        apt_install_recorded "$@"
    else
        pkg_install_recorded "$@"
    fi
}

# Íconos Papirus-Dark (repositorios oficiales): combinan con Tokyo Night
tokyo_icons_ready() {
    [ -d /usr/share/icons/Papirus-Dark ] && return 0
    echo -e "${BLUE}🖼 Instalando los íconos Papirus...${NC}"
    theme_install_pkgs papirus-icon-theme && [ -d /usr/share/icons/Papirus-Dark ]
}

# Fondo de pantalla Tokyo Night hecho por el script (ciudad de noche con los colores del tema)
tokyo_night_wallpaper() {
    local file="$HOME/.local/share/wallpapers/tokyo-night-ultimate-tools.svg"
    mkdir -p "$(dirname "$file")"
    cat > "$file" << 'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="3840" height="2160" viewBox="0 0 3840 2160">
  <defs>
    <linearGradient id="cielo" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#16161e"/><stop offset="0.6" stop-color="#1a1b26"/><stop offset="1" stop-color="#24283b"/>
    </linearGradient>
    <radialGradient id="luz" cx="0.72" cy="0.3" r="0.4">
      <stop offset="0" stop-color="#bb9af7" stop-opacity="0.35"/><stop offset="1" stop-color="#bb9af7" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="brillo" cx="0.2" cy="0.9" r="0.5">
      <stop offset="0" stop-color="#7aa2f7" stop-opacity="0.25"/><stop offset="1" stop-color="#7aa2f7" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="3840" height="2160" fill="url(#cielo)"/>
  <rect width="3840" height="2160" fill="url(#luz)"/>
  <rect width="3840" height="2160" fill="url(#brillo)"/>
  <circle cx="2760" cy="640" r="170" fill="#c0caf5" opacity="0.9"/>
  <g fill="#15161e"><rect x="0" y="1740" width="188" height="420"/><rect x="200" y="1740" width="108" height="420"/><rect x="320" y="1640" width="168" height="520"/><rect x="500" y="1780" width="188" height="380"/><rect x="700" y="1900" width="188" height="260"/><rect x="900" y="1820" width="228" height="340"/><rect x="1140" y="1740" width="108" height="420"/><rect x="1260" y="1860" width="228" height="300"/><rect x="1500" y="1780" width="168" height="380"/><rect x="1680" y="1540" width="108" height="620"/><rect x="1800" y="1640" width="148" height="520"/><rect x="1960" y="1820" width="128" height="340"/><rect x="2100" y="1860" width="128" height="300"/><rect x="2240" y="1780" width="228" height="380"/><rect x="2480" y="1860" width="168" height="300"/><rect x="2660" y="1460" width="188" height="700"/><rect x="2860" y="1820" width="188" height="340"/><rect x="3060" y="1460" width="228" height="700"/><rect x="3300" y="1820" width="108" height="340"/><rect x="3420" y="1900" width="148" height="260"/><rect x="3580" y="1740" width="228" height="420"/><rect x="3820" y="1740" width="128" height="420"/></g>
  <g><rect x="70" y="1780" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="116" y="1780" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="24" y="1850" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="116" y="1850" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="24" y="1920" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="116" y="1920" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="24" y="1990" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="24" y="2060" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="270" y="1780" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="270" y="1920" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="270" y="2060" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="390" y="1820" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="436" y="1820" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="436" y="1960" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="344" y="2030" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="390" y="2030" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="390" y="2100" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="616" y="1960" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="924" y="1860" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="1016" y="2000" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1062" y="2000" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="1164" y="2060" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="1330" y="1900" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="1376" y="1970" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="1422" y="1970" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1284" y="2110" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1376" y="2110" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="1570" y="1820" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="1616" y="1890" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1750" y="1720" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1916" y="1680" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="1824" y="1960" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2030" y="1860" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="2030" y="2000" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2124" y="1970" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2170" y="1970" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2124" y="2040" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2170" y="2110" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2264" y="1820" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2310" y="1820" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2264" y="1890" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2264" y="2100" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2596" y="1900" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2550" y="1970" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="2596" y="2040" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2730" y="1500" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="2776" y="1500" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2730" y="2060" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2930" y="1930" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="2884" y="2070" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="3084" y="1500" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="3176" y="1500" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="3222" y="1570" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="3084" y="1640" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="3222" y="1710" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3130" y="1780" width="14" height="22" fill="#7dcfff" opacity="0.7"/><rect x="3370" y="1860" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3324" y="1930" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3536" y="1940" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3742" y="1780" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3650" y="1920" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="3844" y="1850" width="14" height="22" fill="#e0af68" opacity="0.7"/><rect x="3890" y="1850" width="14" height="22" fill="#bb9af7" opacity="0.7"/><rect x="3844" y="1990" width="14" height="22" fill="#e0af68" opacity="0.7"/></g>
</svg>
SVG
    echo "$file"
}

# ¿Está aplicado el tema Tokyo Night del script?
tokyo_theme_active() {
    case $DESKTOP in
        kde) [ "$(kde_color_scheme)" = TokyoNight ] ;;
        gnome) [ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'")" = "$TOKYO_GTK_NAME" ] ;;
        *) return 1 ;;
    esac
}

# Opción 22: el tema completo del escritorio (la 8 queda solo para Alacritty)
desktop_theme_menu() {
    local option
    while true; do
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "║                🎨 TEMA DEL ESCRITORIO: TOKYO NIGHT               ║"
        echo -e "${NC}"
        case $DESKTOP in
            kde) echo -e "Para ${BOLD}KDE Plasma${NC}: colores (ventanas, panel y apps GTK), íconos Papirus-Dark,"
                 echo -e "fondo de pantalla y de la pantalla de bloqueo, y perfil de Konsole." ;;
            gnome) echo -e "Para ${BOLD}GNOME${NC}: tema GTK (ventanas y apps de GNOME), apps Qt, íconos Papirus-Dark,"
                   echo -e "fondo de pantalla y perfil de GNOME Terminal." ;;
            *) echo -e "${YELLOW}ℹ El tema completo es para KDE Plasma y GNOME (este escritorio: ${DESKTOP_NAME:-ninguno}).${NC}"
               echo -e "${YELLOW}  La terminal Alacritty ya trae los colores Tokyo Night (opción $(menu_n alacritty)).${NC}" ;;
        esac
        if tokyo_theme_active; then
            echo -e "\nEstado: ${GREEN}Tokyo Night aplicado${NC}"
        else
            echo -e "\nEstado: ${YELLOW}tema de siempre${NC}"
        fi
        echo -e "\n  ${PURPLE}1)${NC} 🎨 Aplicar Tokyo Night completo"
        echo -e "  ${PURPLE}2)${NC} ↩  Volver al tema que tenías antes"
        echo -e "  ${PURPLE}0)${NC} 🔙 Volver\n"
        read -r -p "📌 Opción (0-2): " option
        case $option in
            1) submenu_run apply_tokyo_night_full ;;
            2) submenu_run restore_theme ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

apply_tokyo_night_full() {
    case $DESKTOP in
        kde) install_tokyo_night_theme ;;
        gnome) install_tokyo_night_gnome ;;
        *) log_error "El tema completo es para KDE Plasma y GNOME"; return 1 ;;
    esac
}

install_tokyo_night_theme() {
    local before kwrite kread current tool wall icons prev
    echo -e "${CYAN}🎨 Aplicando Tokyo Night a KDE Plasma...${NC}"
    theme_session_env
    kwrite=$(command -v kwriteconfig6 || command -v kwriteconfig5)
    kread=$(command -v kreadconfig6 || command -v kreadconfig5)

    # Colores: ventanas, panel (Breeze los sigue), barras de título y apps GTK (Breeze GTK los toma)
    before=$(kde_color_scheme)
    [ "$before" != TokyoNight ] && save_theme_value kde-colores "${before:-BreezeLight}"
    write_tokyo_night_colors
    if command -v plasma-apply-colorscheme &> /dev/null \
        && run "No se pudo aplicar el esquema de colores" plasma-apply-colorscheme TokyoNight; then
        log_success "Colores Tokyo Night aplicados a Plasma"
    elif [ -n "$kwrite" ]; then
        "$kwrite" --file kdeglobals --group General --key ColorScheme TokyoNight
        log_warning "Colores Tokyo Night elegidos: se ven del todo al volver a iniciar sesión"
    fi

    # Íconos
    if tokyo_icons_ready; then
        icons=$([ -n "$kread" ] && "$kread" --file kdeglobals --group Icons --key Theme)
        [ "$icons" != Papirus-Dark ] && save_theme_value kde-iconos "${icons:-breeze}"
        tool=$(ls /usr/lib/*/libexec/plasma-changeicons /usr/libexec/plasma-changeicons /usr/lib/libexec/plasma-changeicons 2>/dev/null | head -1)
        if [ -n "$tool" ] && "$tool" Papirus-Dark >> "$LOG_FILE" 2>&1; then
            log_success "Íconos Papirus-Dark aplicados"
        elif [ -n "$kwrite" ]; then
            "$kwrite" --file kdeglobals --group Icons --key Theme Papirus-Dark
            log_success "Íconos Papirus-Dark elegidos (se ven del todo al volver a iniciar sesión)"
        fi
    else
        log_warning "No se pudieron instalar los íconos Papirus: quedan los de siempre"
    fi

    # Fondo de pantalla y de la pantalla de bloqueo
    wall=$(tokyo_night_wallpaper)
    prev=$(grep -m1 '^Image=' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | cut -d= -f2-)
    [ -n "$prev" ] && [[ "$prev" != *tokyo-night-ultimate-tools* ]] && save_theme_value kde-fondo "$prev"
    if command -v plasma-apply-wallpaperimage &> /dev/null \
        && plasma-apply-wallpaperimage "$wall" >> "$LOG_FILE" 2>&1; then
        log_success "Fondo de pantalla Tokyo Night aplicado"
    else
        echo -e "${CYAN}ℹ Fondo de pantalla: clic derecho en el escritorio → Configurar escritorio → $wall${NC}"
    fi
    if [ -n "$kwrite" ]; then
        prev=$([ -n "$kread" ] && "$kread" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image)
        [[ "$prev" != *tokyo-night-ultimate-tools* ]] && save_theme_value kde-fondo-bloqueo "${prev:--}"
        "$kwrite" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$wall" \
            && log_success "Fondo de la pantalla de bloqueo Tokyo Night"
    fi

    # Konsole: perfil Tokyo Night como predeterminado (si ya usas otro, se pregunta)
    save_theme_value konsole-perfil "$(sed -n 's/^DefaultProfile=//p' "$HOME/.config/konsolerc" 2>/dev/null)"
    write_tokyo_night_konsole
    current=$(sed -n 's/^DefaultProfile=//p' "$HOME/.config/konsolerc" 2>/dev/null)
    if [ -n "$kwrite" ] && { [ -z "$current" ] || [ "$current" = "TokyoNight.profile" ] \
        || confirm "${CYAN}Konsole usa el perfil '$current'. ¿Cambiarlo por Tokyo Night?${NC}"; }; then
        "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile TokyoNight.profile \
            && log_success "Konsole usará Tokyo Night en las ventanas nuevas"
    else
        echo -e "${CYAN}ℹ En Konsole: Configuración → Gestionar perfiles → Tokyo Night${NC}"
    fi
    echo -e "${CYAN}ℹ Para volver al tema anterior: opción $(menu_n tema) → 2 (o $(menu_n revertir), Revertir)${NC}"
}
# Tema GTK Tokyo Night de Fausto-Korpsvart (GPL-3.0): se baja de su repositorio oficial y se instala
# con su propio instalador en ~/.themes (y en ~/.config/gtk-4.0 para las apps nuevas de GNOME)
TOKYO_GTK_GIT=${ORIGEN[tokyonight_gtk.git]}
TOKYO_GTK_TGZ=${ORIGEN[tokyonight_gtk.tgz]}
TOKYO_GTK_NAME="Tokyonight-Dark"
TOKYO_TERMINAL_NAME="Tokyo Night"
# Para que las apps Qt (VLC, qBittorrent...) usen los colores del tema GTK
TOKYO_QT_ENV="$HOME/.config/environment.d/60-ultimate-tools-qt.conf"

# Tokyo Night para GNOME: tema GTK (ventanas y apps de GNOME), modo oscuro y perfil de GNOME Terminal
install_tokyo_night_gnome() {
    local tmp f ok=false wall
    echo -e "${CYAN}🎨 Aplicando Tokyo Night a GNOME...${NC}"
    theme_session_env
    # Lo que necesita su instalador para armar el tema
    if command -v apt-get &> /dev/null; then
        apt_install_recorded sassc gtk2-engines-murrine gnome-themes-extra || return 1
    elif command -v pacman &> /dev/null; then
        pkg_install_recorded sassc gtk-engine-murrine gnome-themes-extra || return 1
    fi
    tmp=$(mktemp -d)
    if command -v git &> /dev/null; then
        git clone -q --depth 1 "$TOKYO_GTK_GIT" "$tmp/src" >> "$LOG_FILE" 2>&1
        # Commit instalado: la opción 1 avisa cuando sale uno nuevo
        mkdir -p "$STATE_DIR"
        git -C "$tmp/src" rev-parse HEAD > "$STATE_DIR/tokyo-gtk.txt" 2>/dev/null || rm -f "$STATE_DIR/tokyo-gtk.txt"
    fi
    if ! [ -f "$tmp/src/themes/install.sh" ]; then
        mkdir -p "$tmp/src"
        curl -sSfL -m 120 "$TOKYO_GTK_TGZ" 2>>"$LOG_FILE" | tar -xz --strip-components=1 -C "$tmp/src" 2>>"$LOG_FILE"
    fi
    if ! [ -f "$tmp/src/themes/install.sh" ]; then
        rm -rf -- "$tmp"
        log_error "No se pudo bajar el tema Tokyo Night (¿hay internet?)"
        return 1
    fi
    # Si ya tenías tu propio estilo para las apps nuevas de GNOME, se guarda una copia
    for f in gtk.css gtk-dark.css assets; do
        if [ -e "$HOME/.config/gtk-4.0/$f" ] && ! [ -L "$HOME/.config/gtk-4.0/$f" ] \
            && ! [ -e "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools" ]; then
            mv "$HOME/.config/gtk-4.0/$f" "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools"
        fi
    done
    echo -e "${BLUE}🔧 Armando el tema (un minuto)...${NC}"
    ( cd "$tmp/src/themes" && bash ./install.sh -c dark -l ) >> "$LOG_FILE" 2>&1 \
        && [ -d "$HOME/.themes/$TOKYO_GTK_NAME" ] && ok=true
    rm -rf -- "$tmp"
    if ! $ok; then
        log_error "No se pudo instalar el tema Tokyo Night (detalles en $LOG_FILE)"
        return 1
    fi
    save_theme_value gnome-estilo "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"
    save_theme_value gnome-tema "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null
    run "No se pudo aplicar el tema" gsettings set org.gnome.desktop.interface gtk-theme "$TOKYO_GTK_NAME" || return 1
    log_success "Tema Tokyo Night aplicado (las apps abiertas lo toman al volver a abrirlas)"
    if tokyo_icons_ready; then
        save_theme_value gnome-iconos "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)"
        gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark && log_success "Íconos Papirus-Dark aplicados"
    fi
    wall=$(tokyo_night_wallpaper)
    save_theme_value gnome-fondo "$(gsettings get org.gnome.desktop.background picture-uri 2>/dev/null)"
    save_theme_value gnome-fondo-oscuro "$(gsettings get org.gnome.desktop.background picture-uri-dark 2>/dev/null)"
    gsettings set org.gnome.desktop.background picture-uri "file://$wall" 2>/dev/null
    gsettings set org.gnome.desktop.background picture-uri-dark "file://$wall" 2>/dev/null \
        && log_success "Fondo de pantalla Tokyo Night aplicado"
    tokyo_night_qt
    tokyo_night_gnome_terminal
    echo -e "${CYAN}ℹ Para volver al tema anterior: opción $(menu_n tema) → 2 (o $(menu_n revertir), Revertir)${NC}"
}

# Apps Qt en GNOME: el complemento oficial de Qt para GTK les pasa los colores del tema GTK (Qt 5 y Qt 6)
tokyo_night_qt() {
    local pkgs=() f
    if command -v apt-get &> /dev/null; then
        mapfile -t pkgs < <(available_pkgs qt5-gtk-platformtheme qt6-gtk-platformtheme)
        [ ${#pkgs[@]} -gt 0 ] && { apt_install_recorded "${pkgs[@]}" || return 1; }
    fi
    # Si ya elegiste otro tema para Qt (qt5ct, Kvantum...), no se toca
    for f in "$HOME"/.config/environment.d/*.conf; do
        [ -f "$f" ] && [ "$f" != "$TOKYO_QT_ENV" ] && grep -q '^QT_QPA_PLATFORMTHEME=' "$f" && {
            echo -e "${YELLOW}ℹ Ya elegiste un tema para las apps Qt en $f: no se cambia${NC}"
            return 0
        }
    done
    mkdir -p "$(dirname "$TOKYO_QT_ENV")"
    printf '%s\n' "# Linux Ultimate Tools (tema Tokyo Night): las apps Qt usan los colores del tema GTK" \
        "QT_QPA_PLATFORMTHEME=gtk3" > "$TOKYO_QT_ENV"
    log_success "Las apps Qt (VLC, qBittorrent...) usarán los colores Tokyo Night desde el próximo inicio de sesión"
}

# Perfil "Tokyo Night" en GNOME Terminal, como predeterminado (el anterior queda anotado para Revertir)
tokyo_night_gnome_terminal() {
    local list uuid base
    if ! command -v gnome-terminal &> /dev/null || ! command -v dconf &> /dev/null; then
        command -v ptyxis &> /dev/null \
            && echo -e "${CYAN}ℹ En la terminal Ptyxis: Preferencias → Perfiles → elige una paleta oscura${NC}"
        return 0
    fi
    list=$(gsettings get org.gnome.Terminal.ProfilesList list 2>/dev/null)
    # Si ya existe, se reutiliza
    for uuid in $(grep -oE "[0-9a-f-]{36}" <<< "$list"); do
        [ "$(dconf read "/org/gnome/terminal/legacy/profiles:/:$uuid/visible-name")" = "'$TOKYO_TERMINAL_NAME'" ] && break
        uuid=""
    done
    if [ -z "$uuid" ]; then
        uuid=$(cat /proc/sys/kernel/random/uuid)
        base="/org/gnome/terminal/legacy/profiles:/:$uuid"
        dconf write "$base/visible-name" "'$TOKYO_TERMINAL_NAME'"
        dconf write "$base/use-theme-colors" false
        dconf write "$base/background-color" "'#1a1b26'"
        dconf write "$base/foreground-color" "'#c0caf5'"
        dconf write "$base/palette" "['#15161e', '#f7768e', '#9ece6a', '#e0af68', '#7aa2f7', '#bb9af7', '#7dcfff', '#a9b1d6', '#414868', '#f7768e', '#9ece6a', '#e0af68', '#7aa2f7', '#bb9af7', '#7dcfff', '#c0caf5']"
        if [ "$list" = "@as []" ] || [ -z "$list" ]; then
            list="['$uuid']"
        else
            list="${list%]}, '$uuid']"
        fi
        gsettings set org.gnome.Terminal.ProfilesList list "$list"
    fi
    save_theme_value gnome-terminal-perfil "$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null)"
    gsettings set org.gnome.Terminal.ProfilesList default "'$uuid'" \
        && log_success "GNOME Terminal usará Tokyo Night en las ventanas nuevas"
}

# Modo oscuro de GNOME: estilo oscuro y, con el tema Yaru de Ubuntu, su variante oscura
gnome_dark_mode() {
    local theme
    save_theme_value gnome-estilo "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"
    save_theme_value gnome-tema "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
    run "No se pudo activar el modo oscuro" gsettings set org.gnome.desktop.interface color-scheme prefer-dark || return 1
    theme=$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'")
    if [[ "$theme" == Yaru* && "$theme" != *-dark ]]; then
        gsettings set org.gnome.desktop.interface gtk-theme "${theme}-dark"
    fi
    log_success "Modo oscuro de GNOME activado"
}

# ============================================================
# OPCIÓN 23: PERIFÉRICOS (impresoras, escáneres, cámaras, Bluetooth, mandos, huella, tabletas)
# Detecta lo conectado leyendo /sys (no necesita instalar nada para mirar) e instala lo que falta
# desde los repositorios oficiales. Todo lo instalado se quita en 10 → 1
# ============================================================

# Paquetes de la lista que existen en los repositorios (apt o pacman)
periph_available() {
    if declare -F available_pkgs > /dev/null; then
        available_pkgs "$@"
    else
        pkg_available "$@"
    fi
}

# Paquetes de la lista que ya están instalados
periph_installed() {
    if declare -F installed_pkgs > /dev/null; then
        installed_pkgs "$@"
    else
        pkg_installed "$@"
    fi
}

# Instala los que existan y falten (avisa los que no están en tus repositorios)
periph_install() {
    local want=() have=() missing=() p
    mapfile -t want < <(periph_available "$@" | sort -u)
    for p in "$@"; do
        printf '%s\n' "${want[@]}" | grep -qx -- "$p" || missing+=("$p")
    done
    [ ${#missing[@]} -gt 0 ] && echo -e "${YELLOW}ℹ No están en tus repositorios (se omiten): ${missing[*]}${NC}"
    # Reinstalar (opción 9): todos los que existan, estén o no instalados
    if [ "${PERIPH_REINSTALL:-false}" = true ]; then
        [ ${#want[@]} -gt 0 ] || return 0
        echo -e "${BLUE}🔁 Reinstalando: ${want[*]}${NC}"
        pkgs_reinstall "${want[@]}"
        return
    fi
    mapfile -t have < <(periph_installed "${want[@]}")
    local new=()
    for p in "${want[@]}"; do
        printf '%s\n' "${have[@]}" | grep -qx -- "$p" || new+=("$p")
    done
    if [ ${#new[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ Ya está todo instalado${NC}"
        return 0
    fi
    echo -e "${BLUE}📦 Instalando: ${new[*]}${NC}"
    declare -F apt_update > /dev/null && apt_update
    theme_install_pkgs "${new[@]}"
}

# Vuelve a instalar paquetes que ya están (por si se dañaron o se borró algún archivo)
pkgs_reinstall() {
    if declare -F apt_install_recorded > /dev/null; then
        run "No se pudieron reinstalar: $*" sudo apt-get install -y --reinstall "$@"
    else
        run "No se pudieron reinstalar: $*" sudo pacman -S --noconfirm "$@"
    fi
}

# Resultado de una prueba: ✓ o ✗ con el motivo
periph_result() {
    if [ "$1" = ok ]; then
        echo -e "  ${GREEN}🧪 ✓ $2${NC}"
    else
        echo -e "  ${RED}🧪 ✗ $2${NC}"
    fi
}

# ¿Este script es de la familia apt (Ubuntu/Debian)? Se decide por el script, no por lo instalado
periph_is_apt() { declare -F apt_install_recorded > /dev/null; }

# Dispositivos USB: "vendedor|producto|clases de interfaz|nombre"
periph_usb_list() {
    local d v p classes name
    for d in /sys/bus/usb/devices/*; do
        [ -f "$d/idVendor" ] || continue
        v=$(cat "$d/idVendor"); p=$(cat "$d/idProduct")
        classes=$(cat "$d"/*:*/bInterfaceClass 2>/dev/null | sort -u | tr '\n' ' ')
        name="$(cat "$d/manufacturer" 2>/dev/null) $(cat "$d/product" 2>/dev/null)"
        name=$(echo "$name" | tr -s ' ' | sed 's/^ //; s/ $//')
        echo "$v|$p|$classes|${name:-dispositivo $v:$p}"
    done
}

# Deja en PERIPH_<tipo> los nombres de lo detectado (uno por línea) y la marca de la impresora
periph_detect() {
    local line v p classes name low
    PERIPH_PRINTER="" PERIPH_SCANNER="" PERIPH_CAMERA="" PERIPH_PHOTO="" PERIPH_BT="" PERIPH_PAD=""
    PERIPH_FINGER="" PERIPH_TABLET="" PERIPH_BRANDS=""
    while IFS='|' read -r v p classes name; do
        low=${name,,}
        if [[ " $classes" == *" 07"* ]]; then
            PERIPH_PRINTER+="$name"$'\n'
            case $v in
                03f0) PERIPH_BRANDS+=" hp" ;; 04f9) PERIPH_BRANDS+=" brother" ;; 04e8) PERIPH_BRANDS+=" samsung" ;;
                04b8) PERIPH_BRANDS+=" epson" ;; 04a9) PERIPH_BRANDS+=" canon" ;;
            esac
            # Las multifunción de estas marcas también escanean
            [[ "$v" =~ ^(03f0|04f9|04b8|04a9|04e8)$ ]] && PERIPH_SCANNER+="$name"$'\n'
        elif [[ "$low" == *scan* ]]; then
            PERIPH_SCANNER+="$name"$'\n'
        fi
        [[ " $classes" == *" 06"* ]] && PERIPH_PHOTO+="$name"$'\n'
        [[ " $classes" == *" 0e"* ]] && PERIPH_CAMERA+="$name"$'\n'
        case $v in
            27c6|138a|2808|1c7a|10a5) PERIPH_FINGER+="$name"$'\n' ;;
            06cb|04f3) [[ "$low" == *finger* ]] && PERIPH_FINGER+="$name"$'\n' ;;
            056a|256c|28bd) PERIPH_TABLET+="$name"$'\n' ;;
        esac
        # Mandos: dispositivos de entrada (HID) o de fabricantes de mandos; nunca hubs ni los
        # controladores USB de la placa ("xHCI Host Controller")
        if [[ " $classes" != *" 09"* ]] && [[ "$low" != *"host controller"* ]] && [ "$v" != 1d6b ]; then
            if [[ "$v" =~ ^(2dc8|28de)$ ]] \
                || { [[ "$low" =~ gamepad|joystick|xbox|dualsense|dualshock|controller ]] \
                     && { [[ " $classes" == *" 03"* ]] || [[ "$v" =~ ^(045e|054c|057e|046d|0e6f|24c6|0079|20d6)$ ]]; }; }; then
                PERIPH_PAD+="$name"$'\n'
            fi
        fi
    done < <(periph_usb_list)
    # Cámaras web (USB o integradas) y Bluetooth (USB o integrado)
    local f
    # Las integradas también aparecen en video4linux (si ya está por USB, no se repite)
    if [ -z "$PERIPH_CAMERA" ]; then
        for f in /sys/class/video4linux/video*/name; do
            [ -f "$f" ] && PERIPH_CAMERA+="$(cat "$f")"$'\n'
        done
    fi
    PERIPH_CAMERA=$(printf '%s' "$PERIPH_CAMERA" | sort -u)
    for f in /sys/class/bluetooth/hci*; do
        [ -e "$f" ] && PERIPH_BT+="Adaptador Bluetooth $(basename "$f")"$'\n'
    done
    for f in /dev/input/js*; do
        [ -e "$f" ] && [ -z "$PERIPH_PAD" ] && PERIPH_PAD="Mando de juego ($(basename "$f"))"$'\n'
    done
    return 0
}

# Muestra un tipo de periférico: lo detectado o "no se detectó"
periph_show() {
    local label="$1" list="$2" line
    if [ -n "${list//[$'\n' ]/}" ]; then
        echo -e "  ${GREEN}✓${NC} ${BOLD}$label${NC}"
        while IFS= read -r line; do
            [ -n "$line" ] && echo -e "      $line"
        done <<< "$list"
    else
        echo -e "  ${YELLOW}·${NC} $label: no se detectó"
    fi
}

periph_summary() {
    periph_detect
    echo -e "\n${CYAN}🔌 Conectado ahora:${NC}"
    periph_show "Impresoras (USB)" "$PERIPH_PRINTER"
    periph_show "Escáneres" "$PERIPH_SCANNER"
    periph_show "Cámaras web" "$PERIPH_CAMERA"
    periph_show "Cámaras de fotos y celulares (PTP)" "$PERIPH_PHOTO"
    periph_show "Bluetooth" "$PERIPH_BT"
    periph_show "Mandos de juego" "$PERIPH_PAD"
    periph_show "Lector de huella" "$PERIPH_FINGER"
    periph_show "Tabletas gráficas" "$PERIPH_TABLET"
    echo -e "\n${CYAN}ℹ Las impresoras y escáneres de red (Wi-Fi) se buscan en las opciones 2 y 3.${NC}"
}

# Impresoras: CUPS, soporte sin controlador (IPP Everywhere, también por USB) y el controlador de la marca
periph_printers() {
    local pkgs brand uris=() i choice uri name
    periph_detect
    pkgs=(cups cups-filters ipp-usb)
    for brand in $PERIPH_BRANDS; do
        if periph_is_apt; then
            case $brand in
                hp) pkgs+=(hplip) ;; brother) pkgs+=(printer-driver-brlaser) ;; samsung) pkgs+=(printer-driver-splix) ;;
                epson) pkgs+=(printer-driver-escpr) ;; canon) pkgs+=(printer-driver-gutenprint) ;;
            esac
        else
            case $brand in hp) pkgs+=(hplip) ;; *) pkgs+=(gutenprint) ;; esac
        fi
    done
    case $DESKTOP in
        kde) pkgs+=(print-manager) ;;
        gnome) ;;
        none|"") ;;
        *) pkgs+=(system-config-printer) ;;
    esac
    periph_install "${pkgs[@]}" || return 1
    sudo systemctl enable --now cups.service &> /dev/null || sudo systemctl enable --now cups.socket &> /dev/null
    getent group lpadmin > /dev/null && ! id -nG | grep -qw lpadmin \
        && sudo usermod -aG lpadmin "$(id -un)" && log_success "Tu usuario puede administrar impresoras (grupo lpadmin)"
    echo -e "\n${BLUE}🔍 Buscando impresoras (USB y de red, unos segundos)...${NC}"
    mapfile -t uris < <(sudo lpinfo --timeout 15 -v 2>/dev/null | awk '$2 ~ /^(usb|ipp|ipps|dnssd):/ {print $2}' | sort -u)
    # Las que ya están configuradas: "cola|dirección"
    local queues=() entries=() q quri found kind entry
    mapfile -t queues < <(LC_ALL=C lpstat -v 2>/dev/null | sed -n 's/^device for \([^:]*\): \(.*\)$/\1|\2/p')
    for q in "${queues[@]}"; do
        entries+=("cola|${q%%|*}|${q#*|}")
    done
    for uri in "${uris[@]}"; do
        found=false
        for q in "${queues[@]}"; do
            quri=${q#*|}
            [ "${quri%%\?*}" = "${uri%%\?*}" ] && found=true
        done
        $found || entries+=("nueva||$uri")
    done
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No encontré impresoras. Enciéndela y conéctala (USB o a tu misma red Wi-Fi) y vuelve a probar.${NC}"
        return 0
    fi
    echo -e "\n${CYAN}🖨 Impresoras:${NC}"
    i=1
    for entry in "${entries[@]}"; do
        IFS='|' read -r kind name uri <<< "$entry"
        if [ "$kind" = cola ]; then
            printf "  ${CYAN}%d)${NC} %s ${GREEN}(ya configurada)${NC} — %s\n" "$i" "$name" "$(periph_queue_state "$name")"
        else
            printf "  ${CYAN}%d)${NC} %s ${YELLOW}(nueva)${NC}\n" "$i" "$(periph_uri_name "$uri")"
        fi
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} Volver"
    read -r -p "🔢 ¿Cuál preparo? " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#entries[@]} ] || return 2
    IFS='|' read -r kind name uri <<< "${entries[$((choice - 1))]}"
    if [ "$kind" = cola ]; then
        periph_printer_fix "$name" "$uri"
    else
        periph_printer_add "$uri"
    fi
}

# "controlador · estado" de una cola de CUPS
periph_queue_state() {
    local q="$1" model state
    model=$(lpoptions -p "$q" 2>/dev/null | grep -o "printer-make-and-model='[^']*'" | cut -d"'" -f2)
    state=$(LC_ALL=C lpstat -p "$q" 2>/dev/null | head -1)
    case $state in
        *disabled*) state="${RED}deshabilitada${NC}" ;;
        *idle*|*printing*) state="lista" ;;
        *) state="estado desconocido" ;;
    esac
    echo -e "${model:-sin controlador} · $state"
}

# El mejor controlador instalado para un modelo ("HP Ink Tank 110 series"): el de HP (hpcups) si es HP,
# si no el primero que no sea "sin controlador"
periph_printer_driver() {
    local list
    list=$(sudo lpinfo -m --make-and-model "$1" 2>/dev/null | awk '{print $1}' | grep -v '^everywhere$\|driverless')
    grep -m1 'hpcups' <<< "$list" || head -1 <<< "$list"
}

# Agrega una impresora nueva: por USB primero con el controlador de su modelo; por red, sin controlador
periph_printer_add() {
    local uri="$1" pretty model name drv ok=false
    pretty=$(periph_uri_name "$uri")
    model=${pretty% (*}
    name=$(tr -c 'A-Za-z0-9_-' '_' <<< "$model" | sed 's/__*/_/g; s/^_//; s/_$//' | cut -c1-30)
    name=${name:-Impresora}
    drv=$(periph_printer_driver "$model")
    if [[ "$uri" == usb:* ]] && [ -n "$drv" ]; then
        sudo lpadmin -p "$name" -E -v "$uri" -m "$drv" 2>>"$LOG_FILE" && ok=true
    fi
    # Sin controlador (IPP Everywhere): casi todas las impresoras de red de los últimos años
    $ok || { sudo lpadmin -p "$name" -E -v "$uri" -m everywhere 2>>"$LOG_FILE" && ok=true; }
    $ok || { [ -n "$drv" ] && sudo lpadmin -p "$name" -E -v "$uri" -m "$drv" 2>>"$LOG_FILE" && ok=true; }
    if ! $ok; then
        log_warning "No encontré un controlador para $model: agrégala en Configuración → Impresoras"
        [[ "${model,,}" == hp* ]] && echo -e "${CYAN}  Para HP también sirve: sudo hp-setup -i${NC}"
        return 1
    fi
    log_success "Impresora agregada: $name ($(periph_queue_state "$name"))"
    periph_printer_ready "$name"
}

# Una impresora ya configurada que no imprime (o que Chrome no ve): controlador del modelo, habilitada
periph_printer_fix() {
    local q="$1" uri="$2" model drv current
    current=$(lpoptions -p "$q" 2>/dev/null | grep -o "printer-make-and-model='[^']*'" | cut -d"'" -f2)
    model=$(periph_uri_name "$uri")
    model=${model% (*}
    echo -e "\n   ${BOLD}$q${NC}: ${current:-sin controlador}"
    drv=$(periph_printer_driver "$model")
    if [ -n "$drv" ] && [[ "$current" != *hpcups* ]] && [[ "$drv" == *hpcups* || -z "$current" || "${current,,}" == *raw* || "${current,,}" == *everywhere* || "${current,,}" == *driverless* ]]; then
        if confirm "${CYAN}¿Ponerle el controlador de su modelo ($(basename "$drv" .ppd))?${NC}"; then
            sudo lpadmin -p "$q" -m "$drv" 2>>"$LOG_FILE" \
                && log_success "Controlador actualizado: $(periph_queue_state "$q")" \
                || log_warning "No se pudo cambiar el controlador (detalles en $LOG_FILE)"
        fi
    fi
    periph_printer_ready "$q"
}

# Deja la impresora habilitada, aceptando trabajos y (si quieres) como predeterminada; página de prueba
periph_printer_ready() {
    local q="$1"
    sudo cupsenable "$q" 2>/dev/null
    sudo cupsaccept "$q" 2>/dev/null
    if ! LC_ALL=C lpstat -d 2>/dev/null | grep -q "destination: $q\$" \
        && confirm "${CYAN}¿Usarla como impresora predeterminada?${NC}"; then
        sudo lpadmin -d "$q" 2>/dev/null && log_success "$q es la impresora predeterminada"
    fi
    echo -e "\n${BLUE}🧪 Probando la impresora...${NC}"
    if LC_ALL=C lpstat -p "$q" 2>/dev/null | grep -q disabled; then
        periph_result fail "$q está deshabilitada: $(LC_ALL=C lpstat -p "$q" 2>/dev/null | tail -1 | sed 's/^[[:space:]]*//')"
    elif ! LC_ALL=C lpstat -a "$q" 2>/dev/null | grep -q accepting; then
        periph_result fail "$q no acepta trabajos"
    else
        periph_result ok "$q está habilitada y acepta trabajos ($(periph_queue_state "$q"))"
    fi
    if confirm "${CYAN}¿Imprimir una página de prueba?${NC}"; then
        local job i
        job=$(lp -d "$q" /usr/share/cups/data/testprint 2>/dev/null | grep -o "$q-[0-9]*")
        if [ -z "$job" ]; then
            periph_result fail "No se pudo enviar la página de prueba"
        else
            echo -e "  Esperando a que la impresora la tome (hasta 60 s)..."
            for i in $(seq 30); do
                LC_ALL=C lpstat -W not-completed -o "$q" 2>/dev/null | grep -q "^$job " || break
                sleep 2
            done
            if LC_ALL=C lpstat -W not-completed -o "$q" 2>/dev/null | grep -q "^$job "; then
                periph_result fail "La página quedó en la cola: revisa que esté encendida, con papel y conectada ($(LC_ALL=C lpstat -p "$q" | tail -1 | sed 's/^[[:space:]]*//'))"
            else
                periph_result ok "La impresora recibió la página de prueba"
            fi
        fi
    fi
    echo -e "${CYAN}💡 Chrome y otros programas la ven al volver a abrirlos: cierra Chrome del todo (también el ícono${NC}"
    echo -e "${CYAN}   de la bandeja) y ábrelo; en Imprimir → Destino → Ver más.${NC}"
}

# Nombre legible de una dirección de impresora de CUPS
periph_uri_name() {
    local uri="$1" n kind
    kind=${uri%%:*}
    n=${uri#*://}
    n=${n%%\?*}
    case $kind in
        usb) n=${n//\// }; kind="USB" ;;                 # usb://HP/DeskJet%202700 → HP DeskJet 2700
        dnssd) n=${n%%._*}; kind="red" ;;                 # dnssd://Nombre._ipp._tcp.local/ → Nombre
        *) n=${n%%/*}; kind="red" ;;
    esac
    n=$(printf '%b' "${n//%/\\x}")
    echo "${n% } ($kind)"
}

# Escáneres: SANE y soporte sin controlador (eSCL/WSD, casi todas las multifunción modernas)
periph_scanners() {
    local pkgs list
    periph_detect
    if periph_is_apt; then pkgs=(sane-utils sane-airscan); else pkgs=(sane sane-airscan); fi
    [[ "$PERIPH_BRANDS" == *hp* ]] && pkgs+=(hplip)
    if has_desktop; then
        case $DESKTOP in kde) pkgs+=(skanpage) ;; *) pkgs+=(simple-scan) ;; esac
    fi
    periph_install "${pkgs[@]}" || return 1
    echo -e "\n${BLUE}🔍 Buscando escáneres (USB y de red, unos segundos)...${NC}"
    list=$(timeout 40 scanimage -L 2>/dev/null | grep -i 'device')
    if [ -n "$list" ]; then
        echo -e "${GREEN}✓ Escáneres listos:${NC}"
        sed "s/^device \`\([^']*\)' is a /   • /" <<< "$list"
        local dev out
        dev=$(sed -n "1s/^device \`\([^']*\)'.*/\1/p" <<< "$list")
        if [ -n "$dev" ] && confirm "${CYAN}¿Probar con un escaneo rápido (baja calidad, deja la tapa cerrada)?${NC}"; then
            out="$HOME/escaneo-de-prueba.png"
            if timeout 120 scanimage -d "$dev" --resolution 75 --format=png -o "$out" 2>>"$LOG_FILE" && [ -s "$out" ]; then
                periph_result ok "El escáner funciona: $out"
            else
                periph_result fail "El escaneo no salió (detalles en $LOG_FILE): revisa que esté encendido y libre"
            fi
        fi
        has_desktop && echo -e "${CYAN}💡 Para escanear: $([ "$DESKTOP" = kde ] && echo Skanpage || echo "Escáner de documentos")${NC}"
    else
        echo -e "${YELLOW}ℹ No encontré escáneres. Enciéndelo y conéctalo (USB o a tu misma red) y vuelve a probar.${NC}"
    fi
}

# Cámaras: herramientas para la web (v4l) y para cámaras de fotos (gphoto2), y una app para probarla
periph_cameras() {
    local pkgs=(v4l-utils gphoto2)
    periph_detect
    if has_desktop; then
        case $DESKTOP in kde) pkgs+=(kamoso) ;; *) pkgs+=(guvcview) ;; esac
    fi
    periph_install "${pkgs[@]}" || return 1
    if [ -n "$PERIPH_CAMERA" ]; then
        echo -e "\n${GREEN}✓ Cámaras web:${NC}"
        v4l2-ctl --list-devices 2>/dev/null | sed 's/^/   /' | head -20
    else
        echo -e "\n${YELLOW}ℹ No hay cámara web conectada${NC}"
    fi
    if command -v gphoto2 &> /dev/null && gphoto2 --auto-detect 2>/dev/null | tail -n +3 | grep -q .; then
        echo -e "${GREEN}✓ Cámaras de fotos:${NC}"
        gphoto2 --auto-detect 2>/dev/null | tail -n +3 | sed 's/^/   /'
    fi
    has_desktop && echo -e "${CYAN}💡 Para probar la cámara: $([ "$DESKTOP" = kde ] && echo Kamoso || echo guvcview)${NC}"
    # Prueba: tomar una imagen de la primera cámara
    local dev
    for dev in /dev/video*; do
        [ -e "$dev" ] || continue
        if command -v v4l2-ctl &> /dev/null \
            && timeout 15 v4l2-ctl -d "$dev" --stream-mmap --stream-count=1 --stream-to=/dev/null &> /dev/null; then
            periph_result ok "La cámara $dev entrega imagen"
            return 0
        fi
    done
    [ -n "$PERIPH_CAMERA" ] && periph_result fail "La cámara no entrega imagen (¿la usa otra app o tiene una tapa o tecla para apagarla?)"
    return 0
}

# Bluetooth: BlueZ, el servicio activo y el adaptador encendido
periph_bluetooth() {
    local pkgs=(bluez)
    periph_is_apt || pkgs+=(bluez-utils)
    case $DESKTOP in kde|gnome|none|"") ;; *) pkgs+=(blueman) ;; esac
    periph_install "${pkgs[@]}" || return 1
    command -v rfkill &> /dev/null && sudo rfkill unblock bluetooth 2>/dev/null
    run "No se pudo activar el servicio de Bluetooth" sudo systemctl enable --now bluetooth.service || return 1
    if ! compgen -G "/sys/class/bluetooth/hci*" > /dev/null; then
        log_warning "Bluetooth activado, pero no se detecta un adaptador (¿está apagado en la BIOS o es un USB sin conectar?)"
        return 0
    fi
    bluetoothctl power on &> /dev/null
    log_success "Bluetooth listo y encendido: vincula tus dispositivos desde la configuración del escritorio"
    # Prueba: encendido y ve dispositivos cerca
    if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        local n
        n=$(timeout 12 bluetoothctl --timeout 8 scan on 2>/dev/null | grep -c 'NEW.*Device')
        periph_result ok "Bluetooth encendido; encontró $n dispositivo(s) cerca"
    else
        periph_result fail "El adaptador no se encendió (rfkill list muestra si está bloqueado)"
    fi
}

# Mandos de juego: reglas para que Steam y los juegos los usen sin ser administrador
periph_gamepads() {
    if periph_is_apt; then
        periph_install steam-devices || return 1
        sudo udevadm control --reload 2>/dev/null
        sudo udevadm trigger 2>/dev/null
        log_success "Mandos listos (Xbox, PlayStation, Nintendo, 8BitDo, Steam Controller): desconéctalo y conéctalo"
    else
        echo -e "${CYAN}ℹ En Arch los mandos funcionan con el kernel y las reglas vienen con Steam (opción $(menu_n software) o $(menu_n energia) → 6).${NC}"
    fi
    # Prueba: el sistema lo ve como mando
    if grep -qE 'js[0-9]' /proc/bus/input/devices 2>/dev/null; then
        periph_result ok "El sistema reconoce el mando: $(grep -B5 -E 'js[0-9]' /proc/bus/input/devices | sed -n 's/^N: Name="\(.*\)"/\1/p' | head -1)"
    else
        periph_result fail "No hay un mando conectado ahora (conéctalo por cable o vincúlalo por Bluetooth y vuelve a probar)"
    fi
}

# Lector de huella: fprintd, registrar la huella y usarla para iniciar sesión y sudo
periph_fingerprint() {
    local pkgs=(fprintd)
    periph_is_apt && pkgs+=(libpam-fprintd)
    periph_install "${pkgs[@]}" || return 1
    periph_detect
    [ -z "$PERIPH_FINGER" ] \
        && echo -e "${YELLOW}ℹ No detecté un lector conocido. Si el tuyo no es compatible, fprintd no lo encontrará: https://fprint.freedesktop.org/supported-devices.html${NC}"
    if confirm "${CYAN}¿Registrar tu huella ahora? (apoya el dedo varias veces cuando lo pida)${NC}"; then
        fprintd-enroll "$USER" || log_warning "No se pudo registrar: prueba desde la configuración de usuarios del escritorio"
    fi
    if command -v pam-auth-update &> /dev/null && confirm "${CYAN}¿Usar la huella para iniciar sesión y para sudo?${NC}"; then
        run "No se pudo activar la huella" sudo pam-auth-update --enable fprintd && log_success "Huella activada para iniciar sesión y sudo"
    fi
    # Prueba: huellas registradas
    if fprintd-list "$(id -un)" 2>/dev/null | grep -q ' - #'; then
        periph_result ok "Huella registrada: $(fprintd-list "$(id -un)" 2>/dev/null | grep -c ' - #') dedo(s)"
        confirm "${CYAN}¿Probarla ahora (apoya el dedo)?${NC}" && { fprintd-verify "$(id -un)" 2>/dev/null | tail -1; }
    elif fprintd-list "$(id -un)" 2>&1 | grep -qi 'no devices'; then
        periph_result fail "fprintd no encuentra el lector: puede que no sea compatible"
    else
        periph_result fail "Todavía no hay huellas registradas"
    fi
}

# Tabletas gráficas (Wacom, Huion, XP-Pen)
periph_tablets() {
    if periph_is_apt; then
        periph_install libwacom-common xserver-xorg-input-wacom || return 1
    else
        periph_install libwacom xf86-input-wacom || return 1
    fi
    log_success "Soporte de tabletas listo; la presión y los botones se ajustan en la configuración del escritorio (Tableta gráfica)"
    # Prueba: el sistema la ve como tableta
    if grep -qiE 'wacom|huion|xp-pen|ugtablet|tablet' /proc/bus/input/devices 2>/dev/null; then
        periph_result ok "El sistema reconoce la tableta: $(grep -iE '^N: Name=.*(wacom|huion|xp-pen|ugtablet|tablet)' /proc/bus/input/devices | head -1 | sed 's/^N: Name=//; s/"//g')"
    else
        periph_result fail "No hay una tableta conectada ahora"
    fi
}

# Instala el soporte de todo lo detectado (sin preguntas de más: una confirmación al principio)
periph_install_detected() {
    local todo=() t
    periph_detect
    [ -n "$PERIPH_PRINTER" ] && todo+=("Impresoras|periph_printers")
    [ -n "$PERIPH_SCANNER" ] && todo+=("Escáneres|periph_scanners")
    { [ -n "$PERIPH_CAMERA" ] || [ -n "$PERIPH_PHOTO" ]; } && todo+=("Cámaras|periph_cameras")
    [ -n "$PERIPH_BT" ] && todo+=("Bluetooth|periph_bluetooth")
    [ -n "$PERIPH_PAD" ] && todo+=("Mandos de juego|periph_gamepads")
    [ -n "$PERIPH_FINGER" ] && todo+=("Lector de huella|periph_fingerprint")
    [ -n "$PERIPH_TABLET" ] && todo+=("Tabletas gráficas|periph_tablets")
    if [ ${#todo[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No detecté periféricos que necesiten algo. Conéctalos (y enciéndelos) y vuelve a probar.${NC}"
        return 0
    fi
    echo -e "${CYAN}Se va a preparar:${NC} $(printf '%s, ' "${todo[@]%%|*}" | sed 's/, $//')"
    confirm "${CYAN}¿Continuar?${NC}" || return 2
    for t in "${todo[@]}"; do
        log_title "${t%%|*}"
        "${t#*|}"
    done
}

# Opción 9: reinstala los paquetes de un periférico, reinicia su servicio y lo vuelve a probar
periph_reinstall() {
    local choice
    echo -e "\n${CYAN}🔁 ¿Qué reinstalo?${NC}"
    echo -e "  ${CYAN}1)${NC} Impresoras   ${CYAN}2)${NC} Escáneres   ${CYAN}3)${NC} Cámaras   ${CYAN}4)${NC} Bluetooth"
    echo -e "  ${CYAN}5)${NC} Mandos       ${CYAN}6)${NC} Huella      ${CYAN}7)${NC} Tabletas  ${CYAN}0)${NC} Volver"
    read -r -p "🔢 Opción: " choice
    PERIPH_REINSTALL=true
    case $choice in
        1) periph_printers; sudo systemctl restart cups.service 2>/dev/null ;;
        2) periph_scanners ;;
        3) periph_cameras ;;
        4) periph_bluetooth; sudo systemctl restart bluetooth.service 2>/dev/null ;;
        5) periph_gamepads ;;
        6) periph_fingerprint ;;
        7) periph_tablets ;;
        *) PERIPH_REINSTALL=false; return 2 ;;
    esac
    PERIPH_REINSTALL=false
}
# Paquetes que puede instalar la opción 23 (nombres de Ubuntu/Debian y de Arch), por tipo
PERIPH_PKGS_PRINTERS="cups cups-filters ipp-usb hplip printer-driver-brlaser printer-driver-splix printer-driver-escpr printer-driver-gutenprint gutenprint print-manager system-config-printer"
PERIPH_PKGS_SCANNERS="sane-utils sane sane-airscan skanpage simple-scan"
PERIPH_PKGS_CAMERAS="v4l-utils gphoto2 kamoso guvcview"
PERIPH_PKGS_BT="bluez bluez-utils blueman"
PERIPH_PKGS_PADS="steam-devices"
PERIPH_PKGS_FINGER="fprintd libpam-fprintd"
PERIPH_PKGS_TABLETS="libwacom-common xserver-xorg-input-wacom libwacom xf86-input-wacom"

# Opción 10: quitar impresoras, dispositivos Bluetooth vinculados, huellas o el soporte instalado
periph_remove() {
    local choice
    echo -e "\n${CYAN}🗑 ¿Qué quitas?${NC}"
    echo -e "  ${CYAN}1)${NC} Impresoras configuradas"
    echo -e "  ${CYAN}2)${NC} Dispositivos Bluetooth vinculados"
    echo -e "  ${CYAN}3)${NC} Las huellas registradas (y dejar de usarlas para iniciar sesión)"
    echo -e "  ${CYAN}4)${NC} El soporte que instaló el script (controladores y programas de periféricos)"
    echo -e "  ${CYAN}0)${NC} Volver"
    read -r -p "🔢 Opción: " choice
    case $choice in
        1) periph_remove_printers ;;
        2) periph_remove_bluetooth ;;
        3) periph_remove_fingerprints ;;
        4) periph_remove_support ;;
        *) return 2 ;;
    esac
}

periph_remove_printers() {
    local entries=() q
    while IFS= read -r q; do
        entries+=("${q%%|*}|$(periph_queue_state "${q%%|*}" | sed 's/\x1b\[[0-9;]*m//g')")
    done < <(LC_ALL=C lpstat -v 2>/dev/null | sed -n 's/^device for \([^:]*\): \(.*\)$/\1|\2/p')
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay impresoras configuradas${NC}"
        return 0
    fi
    checklist_select "Quitar impresoras" "Marca las impresoras que quieres QUITAR (la impresora no se toca, solo su configuración)" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    confirm "${YELLOW}¿Quitar ${CHOSEN[*]}?${NC}" || return 2
    for q in "${CHOSEN[@]}"; do
        if sudo lpadmin -x "$q" 2>>"$LOG_FILE"; then
            LC_ALL=C lpstat -v 2>/dev/null | grep -q "device for $q:" \
                && periph_result fail "$q sigue configurada" || periph_result ok "$q quitada"
        else
            periph_result fail "No se pudo quitar $q"
        fi
    done
}

periph_remove_bluetooth() {
    local entries=() line mac
    command -v bluetoothctl &> /dev/null || { echo -e "${YELLOW}ℹ Bluetooth no está instalado${NC}"; return 0; }
    # bluetoothctl nuevo: "devices Paired"; el anterior: "paired-devices"
    while read -r _ mac line; do
        [ -n "$mac" ] && entries+=("$mac|$line")
    done < <({ bluetoothctl devices Paired 2>/dev/null || bluetoothctl paired-devices 2>/dev/null; } | grep '^Device ')
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay dispositivos Bluetooth vinculados${NC}"
        return 0
    fi
    checklist_select "Quitar dispositivos Bluetooth" "Marca los que quieres DESVINCULAR (para usarlos de nuevo hay que volver a vincularlos)" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    for mac in "${CHOSEN[@]}"; do
        if bluetoothctl remove "$mac" 2>/dev/null | grep -qi 'removed'; then
            periph_result ok "Desvinculado: $mac"
        else
            periph_result fail "No se pudo desvincular $mac"
        fi
    done
}

periph_remove_fingerprints() {
    command -v fprintd-delete &> /dev/null || { echo -e "${YELLOW}ℹ El lector de huella no está instalado${NC}"; return 0; }
    confirm "${YELLOW}¿Borrar todas tus huellas registradas?${NC}" || return 2
    # Primero se deja de pedir la huella al iniciar sesión y en sudo
    command -v pam-auth-update &> /dev/null && sudo pam-auth-update --disable fprintd 2>/dev/null
    fprintd-delete "$(id -un)" &> /dev/null
    if fprintd-list "$(id -un)" 2>/dev/null | grep -q ' - #'; then
        periph_result fail "Quedaron huellas registradas"
    else
        periph_result ok "Huellas borradas; ya no se piden para iniciar sesión ni para sudo"
    fi
}

# Los paquetes de periféricos que instaló el script (nunca los que traía el sistema)
periph_remove_support() {
    local owned_pkgs=() entries=() p label extra=()
    [ -s "$INSTALLED_LIST" ] || { echo -e "${YELLOW}ℹ El script no instaló soporte de periféricos${NC}"; return 0; }
    for p in $PERIPH_PKGS_PRINTERS $PERIPH_PKGS_SCANNERS $PERIPH_PKGS_CAMERAS $PERIPH_PKGS_BT $PERIPH_PKGS_PADS $PERIPH_PKGS_FINGER $PERIPH_PKGS_TABLETS; do
        grep -qx -- "$p" "$INSTALLED_LIST" && [ -n "$(periph_installed "$p")" ] && owned_pkgs+=("$p")
    done
    if [ ${#owned_pkgs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ El script no instaló soporte de periféricos (o ya se quitó)${NC}"
        return 0
    fi
    for p in "${owned_pkgs[@]}"; do
        case " $PERIPH_PKGS_PRINTERS " in *" $p "*) label="Impresoras" ;; *)
        case " $PERIPH_PKGS_SCANNERS " in *" $p "*) label="Escáneres" ;; *)
        case " $PERIPH_PKGS_CAMERAS " in *" $p "*) label="Cámaras" ;; *)
        case " $PERIPH_PKGS_BT " in *" $p "*) label="Bluetooth" ;; *)
        case " $PERIPH_PKGS_FINGER " in *" $p "*) label="Huella" ;; *)
        case " $PERIPH_PKGS_TABLETS " in *" $p "*) label="Tabletas" ;; *) label="Mandos" ;; esac ;; esac ;; esac ;; esac ;; esac ;; esac
        entries+=("$p|$label: $(pkg_summary "$p" 2>/dev/null)")
    done
    checklist_select "Quitar soporte de periféricos" "Marca lo que quieres DESINSTALAR (solo aparece lo que instaló el script)" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    if declare -F apt_purge > /dev/null; then
        mapfile -t extra < <(LC_ALL=C apt-get -s purge "${CHOSEN[@]}" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' | grep -vxF -f <(printf '%s\n' "${CHOSEN[@]}"))
        [ ${#extra[@]} -gt 0 ] && echo -e "${YELLOW}⚠ También se quitan porque dependen de ellos: ${extra[*]}${NC}"
    fi
    confirm "${YELLOW}¿Desinstalar ${CHOSEN[*]}?${NC}" || return 2
    printf '%s\n' "${CHOSEN[@]}" | grep -qx 'fprintd\|libpam-fprintd' && command -v pam-auth-update &> /dev/null \
        && sudo pam-auth-update --disable fprintd 2>/dev/null
    if declare -F apt_purge > /dev/null; then
        apt_purge "${CHOSEN[@]}" || return 1
    else
        pkg_remove "${CHOSEN[@]}" || return 1
    fi
    forget_installed "${CHOSEN[@]}"
    for p in "${CHOSEN[@]}"; do
        if [ -z "$(periph_installed "$p")" ]; then periph_result ok "Desinstalado: $p"; else periph_result fail "Sigue instalado: $p"; fi
    done
}

peripherals_menu() {
    local option
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "║           🔌 PERIFÉRICOS: DETECTAR E INSTALAR                    ║"
        echo -e "${NC}"
        periph_summary
        echo -e "\n  ${CYAN}1)${NC} ✨ Preparar todo lo detectado"
        echo -e "  ${CYAN}2)${NC} 📠 Impresoras (USB y de red): instalar y agregar"
        echo -e "  ${CYAN}3)${NC} 📑 Escáneres (USB y de red)"
        echo -e "  ${CYAN}4)${NC} 📷 Cámaras web y de fotos"
        echo -e "  ${CYAN}5)${NC} 🔵 Bluetooth"
        echo -e "  ${CYAN}6)${NC} 🎮 Mandos de juego"
        echo -e "  ${CYAN}7)${NC} 👆 Lector de huella"
        echo -e "  ${CYAN}8)${NC} 📝 Tabletas gráficas"
        echo -e "  ${CYAN}9)${NC} 🔁 Reinstalar controladores (si algo dejó de andar) y probar"
        echo -e "  ${CYAN}10)${NC} 🗑 Quitar: impresoras, dispositivos Bluetooth, huellas o el soporte instalado"
        echo -e "  ${CYAN}0)${NC} 🔙 Volver\n"
        read -r -p "📌 Opción (0-10): " option
        case $option in
            1) submenu_run periph_install_detected ;;
            2) submenu_run periph_printers ;;
            3) submenu_run periph_scanners ;;
            4) submenu_run periph_cameras ;;
            5) submenu_run periph_bluetooth ;;
            6) submenu_run periph_gamepads ;;
            7) submenu_run periph_fingerprint ;;
            8) submenu_run periph_tablets ;;
            9) submenu_run periph_reinstall ;;
            10) submenu_run periph_remove ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# Prueba de los controladores: qué usa cada placa de video y de red, y si el Wi-Fi está
drivers_test() {
    local line dev drv ok=true
    echo -e "\n${BLUE}🧪 Probando los controladores...${NC}"
    if command -v lspci &> /dev/null; then
        while IFS= read -r line; do
            dev=$(sed 's/^[0-9a-f:.]* //' <<< "$line")
            drv=$(lspci -k -s "${line%% *}" 2>/dev/null | sed -n 's/.*Kernel driver in use: //p')
            if [ -n "$drv" ]; then
                periph_result ok "${dev:0:60} → controlador $drv"
            else
                periph_result fail "${dev:0:60} → sin controlador en uso"
                ok=false
            fi
        done < <(lspci 2>/dev/null | grep -Ei 'vga|3d controller|display|network|wireless|ethernet')
    fi
    if lspci 2>/dev/null | grep -qi nvidia && command -v nvidia-smi &> /dev/null; then
        if nvidia-smi -L &> /dev/null; then
            periph_result ok "NVIDIA responde: $(nvidia-smi -L 2>/dev/null | head -1)"
        else
            periph_result fail "El driver de NVIDIA está instalado pero no responde: reinicia (y si sigue, revisa Secure Boot)"
            ok=false
        fi
    fi
    if compgen -G "/sys/class/net/*/wireless" > /dev/null; then
        periph_result ok "Wi-Fi presente: $(basename "$(dirname "$(compgen -G "/sys/class/net/*/wireless" | head -1)")")"
    elif lspci 2>/dev/null | grep -qiE 'network controller|wireless'; then
        periph_result fail "Hay una placa Wi-Fi pero no aparece la interfaz: falta su firmware o hay que reiniciar"
        ok=false
    fi
    $ok && echo -e "  ${CYAN}ℹ Si acabas de instalar o reinstalar, los cambios se ven del todo al reiniciar${NC}"
    return 0
}

# 16 → 6: instalar los recomendados y probarlos
install_drivers_tested() {
    install_recommended_drivers
    drivers_test
}

# Reinstala los controladores que ya tienes (video, Wi-Fi, firmware y microcódigo), recompila los
# módulos externos (DKMS) y rehace el arranque; después prueba. No instala nada nuevo
reinstall_system_drivers() {
    local pkgs=()
    if declare -F apt_install_recorded > /dev/null; then
        mapfile -t pkgs < <(installed_pkgs 'nvidia-driver-*' 'libnvidia-gl-*' 'nvidia-dkms-*' 'xserver-xorg-video-*' \
            libgl1-mesa-dri mesa-vulkan-drivers 'linux-firmware*' 'firmware-*' intel-microcode amd64-microcode | sort -u)
    else
        mapfile -t pkgs < <(pkg_installed 'nvidia' 'nvidia-open' 'nvidia-dkms' 'nvidia-open-dkms' 'nvidia-utils' 'lib32-nvidia-utils' \
            mesa lib32-mesa 'vulkan-radeon' 'vulkan-intel' 'xf86-video-*' 'linux-firmware*' intel-ucode amd-ucode | sort -u)
    fi
    if [ ${#pkgs[@]} -eq 0 ]; then
        log_warning "No encontré controladores instalados para reinstalar: usa $(menu_n red) → 6 para instalar los recomendados"
        return 1
    fi
    echo -e "${CYAN}Se van a reinstalar:${NC} ${pkgs[*]}"
    confirm "${CYAN}¿Continuar? (no se quita nada; después conviene reiniciar)${NC}" || return 2
    declare -F apt_update > /dev/null && apt_update
    pkgs_reinstall "${pkgs[@]}" || return 1
    if command -v dkms &> /dev/null; then
        run "No se pudieron recompilar los módulos (DKMS)" sudo dkms autoinstall
    fi
    if command -v update-initramfs &> /dev/null; then
        run "No se pudo rehacer el arranque (initramfs)" sudo update-initramfs -u
    elif command -v mkinitcpio &> /dev/null; then
        run "No se pudo rehacer el arranque (mkinitcpio)" sudo mkinitcpio -P
    fi
    log_success "Controladores reinstalados"
    drivers_test
}

install_custom_software() {
    if ! has_desktop; then
        log_warning "Alacritty y los temas necesitan un escritorio (este sistema no tiene)"
        pause
        return 0
    fi
    clear
    echo -e "${CYAN}${BOLD}"
    box_title "║                    💻 ALACRITTY Y TEMA TOKYO NIGHT               ║"
    echo -e "${NC}"

    echo -e "\n${CYAN}✨ Alacritty es una terminal moderna que usa la GPU para renderizar${NC}\n"

    if confirm "${CYAN}¿Instalar Alacritty (terminal con aceleración GPU)?${NC}"; then
        echo -e "${CYAN}📦 Instalando Alacritty...${NC}"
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
        echo -e "${GREEN}✓ Alacritty instalado (usando GPU para renderizado)${NC}"
    fi

    echo -e "${CYAN}ℹ El tema Tokyo Night completo para el escritorio (Plasma o GNOME) está en la opción $(menu_n tema).${NC}"

    pause
}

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

android_tools_installed() { [ -x "$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" ]; }
android_studio_installed() {
    [ -x "$ANDROID_STUDIO_DIR/bin/studio" ] || [ -x "$ANDROID_STUDIO_DIR/bin/studio.sh" ] \
        || snap list android-studio &> /dev/null
}

# Avisa si no hay espacio suficiente (en GB) en la carpeta dada
enough_space() {
    local dir="$1" need="$2" free
    free=$(df -BG --output=avail "$dir" 2>/dev/null | tail -1 | tr -dc '0-9')
    [ -z "$free" ] || [ "$free" -ge "$need" ] && return 0
    log_error "Hace falta unos $need GB libres en $dir y hay $free GB"
    return 1
}

# Comprueba el SHA de un archivo (sha1 o sha256 según el largo)
check_sum() {
    local file="$1" sum="$2" got
    case ${#sum} in
        40) got=$(sha1sum < "$file" | cut -d' ' -f1) ;;
        64) got=$(sha256sum < "$file" | cut -d' ' -f1) ;;
        *) return 1 ;;
    esac
    [ "$got" = "$sum" ]
}

# JDK que usa Gradle: el 21 si existe en tu Ubuntu, si no el 17
install_jdk() {
    local jdk
    jdk=$(available_pkgs openjdk-21-jdk-headless openjdk-17-jdk-headless | head -n1)
    if [ -z "$jdk" ]; then
        log_error "No hay JDK 17 ni 21 en tus repositorios"
        return 1
    fi
    apt_install_recorded "$jdk" || return 1
    JAVA_HOME_DIR=$(dirname "$(dirname "$(dpkg -L "$jdk" 2>/dev/null | grep -m1 '/bin/javac$')")")
    [ -x "$JAVA_HOME_DIR/bin/javac" ] || { log_error "No se encontró el JDK instalado"; return 1; }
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

# Paquetes de Google para la última versión estable de Android
android_sdk_packages() {
    local list platform build
    list=$("$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_SDK" --list 2>/dev/null)
    platform=$(grep -oE '^ *platforms;android-[0-9]+ ' <<< "$list" | tr -d ' ' | sort -t- -k2 -n | tail -n1)
    build=$(grep -oE '^ *build-tools;[0-9.]+ ' <<< "$list" | tr -d ' ' | sort -V | tail -n1)
    echo platform-tools $platform $build
}

install_android_tools() {
    echo -e "${BLUE}🤖 Herramientas para compilar APK (sin Android Studio)${NC}"
    echo -e "${CYAN}  Java (JDK) + SDK de Android de Google + adb. Unos 3 GB en $ANDROID_SDK${NC}"
    enough_space "$HOME" 4 || return 1
    apt_update
    install_jdk || return 1
    # Reglas para que Linux reconozca el celular por USB (adb sin sudo) y unzip para el SDK
    apt_install_recorded android-sdk-platform-tools-common unzip || return 1
    getent group plugdev > /dev/null && ! id -nG | grep -qw plugdev \
        && run "No se pudo dar permiso al USB" sudo usermod -aG plugdev "$USER"

    if ! android_tools_installed; then
        local xml url sum tmp
        echo -e "${BLUE}⬇ Buscando la última versión de las herramientas de Google...${NC}"
        # La misma lista que usa sdkmanager: dice el archivo y su suma de comprobación
        xml=$(wget -qO- "${ORIGEN[android_sdk.lista]}" 2>> "$LOG_FILE")
        read -r sum url < <(awk '
            /<remotePackage path="cmdline-tools;latest">/ { on = 1 }
            on && /<checksum/ { c = $0; gsub(/.*">|<\/checksum>.*/, "", c) }
            on && /<url>/ { u = $0; gsub(/.*<url>|<\/url>.*/, "", u); if (u ~ /linux/) { print c, u; exit } }
            on && /<\/remotePackage>/ { on = 0 }' <<< "$xml")
        if [[ ! "$url" =~ ^${ORIGEN[android_sdk.patron]}$ ]]; then
            log_error "No se pudo consultar la versión de las herramientas de Google (¿sin internet?)"
            return 1
        fi
        tmp=$(mktemp -d)
        echo -e "${BLUE}⬇ Descargando $url...${NC}"
        if ! wget -q --show-progress -O "$tmp/tools.zip" "$(origen android_sdk.base archivo="$url")" \
            || ! check_sum "$tmp/tools.zip" "$sum"; then
            log_error "La descarga de las herramientas de Google falló o llegó dañada"
            rm -rf "$tmp"
            return 1
        fi
        mkdir -p "$ANDROID_SDK/cmdline-tools"
        rm -rf "$ANDROID_SDK/cmdline-tools/latest"
        if ! unzip -q "$tmp/tools.zip" -d "$tmp" || ! mv "$tmp/cmdline-tools" "$ANDROID_SDK/cmdline-tools/latest"; then
            log_error "No se pudieron descomprimir las herramientas de Google"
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
            log_error "Las licencias del SDK de Android deben aceptarse a mano: usa esta opción desde el menú"
            return 1
        fi
        echo -e "${YELLOW}📜 Licencias del SDK de Android (de Google, no de este script)${NC}"
        echo "   A continuación se muestra cada licencia. Léela y escribe 'y' para aceptarla"
        echo "   o 'N' para rechazarla. Sin aceptarlas no se puede instalar el SDK."
        echo "   Texto completo: https://developer.android.com/studio/terms"
        "$sdkm" --sdk_root="$ANDROID_SDK" --licenses < /dev/tty
        if [ ! -s "$ANDROID_SDK/licenses/android-sdk-license" ]; then
            log_error "No se aceptaron las licencias del SDK de Android: no se instala nada"
            return 1
        fi
        log_success "Licencias del SDK aceptadas por ti"
    fi
    read -r -a pkgs <<< "$(android_sdk_packages)"
    if [ ${#pkgs[@]} -lt 3 ]; then
        log_error "No se pudo leer la lista de paquetes del SDK (detalles en $LOG_FILE)"
        return 1
    fi
    echo -e "${BLUE}⬇ Instalando ${pkgs[*]}...${NC}"
    run_visible "No se pudo instalar el SDK de Android" "$sdkm" --sdk_root="$ANDROID_SDK" "${pkgs[@]}" || return 1
    # Si ya estaba instalado, se actualiza todo lo que tenga versión nueva (también el NDK)
    echo -e "${BLUE}🔄 Actualizando los paquetes del SDK que ya tenías...${NC}"
    run "No se pudo actualizar el SDK" "$sdkm" --sdk_root="$ANDROID_SDK" --update
    write_android_env
    mkdir -p "$STATE_DIR"
    log_success "Listo para compilar APK (Android ${pkgs[1]#platforms;android-}, ${pkgs[2]})"
    cat << 'GUIA'

  📖 CÓMO COMPILAR UN APK (abre una terminal NUEVA para que tome las variables)
     cd carpeta-de-tu-proyecto
     ./gradlew assembleDebug        → app/build/outputs/apk/debug/app-debug.apk
     ./gradlew assembleRelease      → APK para publicar (hay que firmarlo)

  🧩 PROYECTOS CON VARIANTES (por ejemplo, Telegram y sus derivados):
     ./gradlew tasks                → lista todo lo que se puede compilar
     ./gradlew :modulo:tasks        → solo las de un módulo (busca assemble...)
     El APK queda en <módulo>/build/outputs/apk/<variante>/

  ⚙️ NDK Y CMAKE (proyectos con código C/C++): no hace falta instalarlos a mano.
     Como las licencias ya están aceptadas, Gradle baja solo la versión exacta
     que pide el proyecto (ndkVersion) la primera vez que compilas.

  🔄 ACTUALIZAR: vuelve a usar esta opción (actualiza el SDK). Tu proyecto:
     git pull  y compila de nuevo.

  🔑 FIRMAR (para compartir o publicar): crea tu clave UNA vez y guárdala bien;
     si la pierdes no podrás actualizar tu app:
     keytool -genkey -v -keystore mi-clave.jks -alias mi-app -keyalg RSA -validity 10000
     apksigner sign --ks mi-clave.jks app-release-unsigned.apk

  📱 PROBAR EN TU CELULAR: activa "Depuración USB" (Ajustes → Opciones de
     desarrollador), conéctalo y: adb install app-debug.apk
     (cierra sesión y vuelve a entrar la primera vez para el permiso del USB)
GUIA
}

# El emulador de Android necesita la virtualización del procesador (KVM)
check_kvm() {
    echo -e "${BLUE}🖥️ Emulador de Android: comprobando la virtualización (KVM)...${NC}"
    if ! grep -Eqw 'vmx|svm' /proc/cpuinfo; then
        log_warning "Tu procesador no tiene virtualización: el emulador no funcionará. Prueba en tu celular por USB."
        return 0
    fi
    if [ ! -e /dev/kvm ]; then
        log_warning "La virtualización está APAGADA en la BIOS: el emulador será muy lento o no abrirá"
        echo -e "${YELLOW}  Actívala al encender (Supr, F2 o F10): busca 'Intel VT-x', 'Virtualization Technology'${NC}"
        echo -e "${YELLOW}  o en AMD 'SVM Mode', ponla en Enabled, guarda y reinicia.${NC}"
        return 0
    fi
    if getent group kvm > /dev/null && ! id -nG | grep -qw kvm; then
        run "No se pudo dar permiso para KVM" sudo usermod -aG kvm "$USER" \
            && log_success "Permiso para el emulador listo (cierra sesión y vuelve a entrar)"
    else
        log_success "La virtualización está activa: el emulador irá rápido"
    fi
}

# Android Studio oficial de Google: la página de descargas tiene el enlace y su SHA-256
install_android_studio_google() {
    local html url file sum tmp old=""
    enough_space "$HOME" 2 && enough_space /opt 4 || return 1
    command -v wget &> /dev/null || { apt_update; apt_install wget; }
    echo -e "${BLUE}⬇ Buscando la última versión estable en developer.android.com...${NC}"
    html=$(wget -qO- "${ORIGEN[android_studio.pagina]}" 2>> "$LOG_FILE" | tr -d '\n')
    url=$(grep -oE "${ORIGEN[android_studio.patron]}" <<< "$html" | head -n1)
    if [ -z "$url" ]; then
        log_error "No se encontró la descarga de Android Studio (¿sin internet o cambió la página de Google?)"
        return 1
    fi
    file=${url##*/}
    sum=$(grep -oE "${file//./\\.}.{0,800}" <<< "$html" | grep -oE '\b[0-9a-f]{64}\b' | head -n1)
    tmp=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}" 2>/dev/null || mktemp -d)
    echo -e "${BLUE}⬇ Descargando $file (más de 1 GB)...${NC}"
    if ! wget -q --show-progress -O "$tmp/$file" "$url"; then
        log_error "No se pudo descargar Android Studio"
        rm -rf "$tmp"
        return 1
    fi
    if [ -n "$sum" ]; then
        if ! check_sum "$tmp/$file" "$sum"; then
            log_error "La descarga de Android Studio llegó dañada (la suma de comprobación no coincide)"
            rm -rf "$tmp"
            return 1
        fi
        log_success "Descarga verificada (SHA-256)"
    else
        log_warning "Google no publicó la suma de comprobación en su página: no se pudo verificar la descarga"
        confirm "${YELLOW}¿Instalarla igual? (viene de la descarga oficial de Google por HTTPS)${NC}" \
            || { rm -rf "$tmp"; return 1; }
    fi
    # Si había una versión anterior, se aparta hasta que la nueva quede instalada
    if [ -d "$ANDROID_STUDIO_DIR" ]; then
        old="$ANDROID_STUDIO_DIR.anterior"
        sudo rm -rf "$old"
        sudo mv "$ANDROID_STUDIO_DIR" "$old"
    fi
    if ! sudo tar -xzf "$tmp/$file" -C /opt >> "$LOG_FILE" 2>&1 || [ ! -d "$ANDROID_STUDIO_DIR/bin" ]; then
        log_error "No se pudo descomprimir Android Studio"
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
    log_success "Android Studio ${file##*/} instalado en $ANDROID_STUDIO_DIR (está en el menú de aplicaciones)"
}

install_android_studio_snap() {
    if ! command -v snap &> /dev/null || [ -f /etc/apt/preferences.d/nosnap.pref ]; then
        log_error "Snap no está instalado en este sistema (opción $(menu_n reinstalar_snap) para reinstalarlo, o usa la versión de Google)"
        return 1
    fi
    echo -e "${BLUE}⬇ Instalando el snap de Android Studio (más de 1 GB)...${NC}"
    run_visible "No se pudo instalar el snap de Android Studio" sudo snap install android-studio --classic || return 1
    mkdir -p "$STATE_DIR"
    echo snap > "$ANDROID_STUDIO_STATE"
    log_success "Android Studio instalado (snap: se actualiza solo)"
}

install_android_studio() {
    if ! has_desktop; then
        log_warning "Android Studio necesita un escritorio (este sistema no tiene)"
        return 1
    fi
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_warning "Android Studio para Linux solo existe para PC de 64 bits (amd64)"
        return 1
    fi
    echo -e "\n${BLUE}🤖 ANDROID STUDIO - para programar apps de Android (con emulador)${NC}"
    echo -e "${CYAN}  Ocupa unos 3 GB, más el SDK y los emuladores que bajes (unos 10 GB en total).${NC}"
    echo -e "${CYAN}  La primera vez que lo abras, un asistente baja el SDK a $ANDROID_SDK${NC}"
    echo -e "${CYAN}  (si ya instalaste las herramientas para compilar APK, las usa).${NC}\n"
    echo -e "  ${BLUE}1)${NC} Versión oficial de Google (recomendado): en $ANDROID_STUDIO_DIR, se actualiza"
    echo -e "     desde el propio Android Studio (Ayuda → Buscar actualizaciones)"
    echo -e "  ${BLUE}2)${NC} Snap: se actualiza solo con el sistema (lo empaqueta la comunidad, no Google)"
    echo -e "  ${BLUE}0)${NC} 🔙 No instalar"
    local choice
    read -r -p "📌 Opción (0-2): " choice
    case $choice in
        1) install_android_studio_google || return 1 ;;
        2) install_android_studio_snap || return 1 ;;
        *) echo -e "${YELLOW}ℹ No se instaló Android Studio${NC}"; return 0 ;;
    esac
    check_kvm
}

# Quita Android Studio y/o el SDK (las claves de firma de ~/.android nunca se tocan)
remove_android() {
    local found=false
    if android_studio_installed; then
        found=true
        if confirm "${RED}¿Quitar Android Studio?${NC}"; then
            if snap list android-studio &> /dev/null; then
                run "No se pudo quitar el snap" sudo snap remove android-studio
            fi
            sudo rm -rf "$ANDROID_STUDIO_DIR"
            rm -f "$ANDROID_STUDIO_DESKTOP" "$ANDROID_STUDIO_STATE"
            log_success "Android Studio quitado (su configuración queda en ~/.config/Google por si lo reinstalas)"
        fi
    fi
    if [ -d "$ANDROID_SDK" ]; then
        found=true
        echo -e "${YELLOW}ℹ El SDK de Android ocupa $(du -sh "$ANDROID_SDK" 2>/dev/null | cut -f1) en $ANDROID_SDK (incluye los emuladores)${NC}"
        if confirm "${RED}¿Borrar el SDK de Android? (tus proyectos y tus claves de firma en ~/.android no se tocan)${NC}"; then
            [ "${NUCLEAR_ALL:-false}" = true ] || { [ -d "$HOME/.android" ] && make_backup android-claves "$HOME/.android"; }
            rm -rf "$ANDROID_SDK" "$ANDROID_ENV"
            sed -i "/$ANDROID_ENV_MARK\$/d" "$HOME/.bashrc" "$HOME/.profile" 2>/dev/null
            log_success "SDK de Android borrado"
            echo -e "${CYAN}ℹ El JDK y las reglas USB son paquetes: se quitan en 'Ver y quitar PROGRAMAS' (1)${NC}"
        fi
    fi
    $found || echo -e "${YELLOW}ℹ No hay Android Studio ni SDK de Android instalados${NC}"
}

install_flatpak() {
    if ! has_desktop; then
        log_warning "Flatpak es para apps de escritorio (este sistema no tiene)"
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
    run "No se pudo agregar Flathub" sudo flatpak remote-add --if-not-exists flathub \
        "$(origen flathub.url)" || return 1
    log_success "Flatpak y Flathub listos (cierra sesión y vuelve a entrar para ver las apps en el menú)"
    [ ${#pkgs[@]} -gt 1 ] && log_info "También puedes instalar Flatpaks desde la tienda de aplicaciones de tu escritorio"
    return 0
}

# Última versión de un SDK de Flathub (las versiones con letras o "-" se ignoran)
flatpak_latest_branch() {
    flatpak remote-ls --system flathub --runtime --columns=application,branch 2>/dev/null \
        | awk -v app="$1" '$1 == app {print $2}' | grep -E '^[0-9]+(\.[0-9]+)?$' | sort -V | tail -n1
}

install_flatpak_builder() {
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    apt_install_recorded flatpak-builder || return 1
    log_success "flatpak-builder instalado"

    if $AUTO_MODE; then return 0; fi
    echo -e "\n${BLUE}📦 ¿Para qué tipo de app vas a compilar? Cada SDK pesa entre 1 y 3 GB.${NC}"
    echo -e "${CYAN}  Usa el que diga el manifiesto de tu app (runtime: / sdk:). Puedes elegir varios: 1 2${NC}"
    echo -e "  ${BLUE}1)${NC} KDE / Qt         (org.kde.Sdk)"
    echo -e "  ${BLUE}2)${NC} GNOME / GTK      (org.gnome.Sdk)"
    echo -e "  ${BLUE}3)${NC} Básico           (org.freedesktop.Sdk: apps en C, C++, Rust, Python, juegos...)"
    echo -e "  ${BLUE}0)${NC} Ninguno por ahora"
    local choice c app branch refs=()
    read -r -p "📌 Opción: " choice
    for c in $choice; do
        case $c in
            1) app=org.kde ;;
            2) app=org.gnome ;;
            3) app=org.freedesktop ;;
            *) continue ;;
        esac
        branch=$(flatpak_latest_branch "$app.Sdk")
        if [ -z "$branch" ]; then
            log_error "No se pudo consultar la versión de $app.Sdk en Flathub"
            continue
        fi
        refs+=("$app.Sdk//$branch" "$app.Platform//$branch")
    done
    if [ ${#refs[@]} -gt 0 ]; then
        echo -e "${BLUE}⬇ Instalando ${refs[*]}...${NC}"
        if flatpak_install "No se pudieron instalar los SDK de Flatpak" \
            --system flathub "${refs[@]}"; then
            mkdir -p "$STATE_DIR"
            printf '%s\n' "${refs[@]}" >> "$FLATPAK_SDK_LIST"
            sort -u -o "$FLATPAK_SDK_LIST" "$FLATPAK_SDK_LIST"
            log_success "SDK instalados: ${refs[*]}"
        fi
    fi
    cat << 'GUIA'

  📖 CÓMO COMPILAR UN FLATPAK (en la carpeta donde está el manifiesto .yml)
     Probarlo en tu PC:
       flatpak-builder --user --install --force-clean compilacion com.ejemplo.App.yml
       flatpak run com.ejemplo.App
     Crear un archivo .flatpak para compartir (se instala con doble clic):
       flatpak-builder --repo=repo --force-clean compilacion com.ejemplo.App.yml
       flatpak build-bundle repo mi-app.flatpak com.ejemplo.App
GUIA
}

remove_flatpak_sdks() {
    local refs=()
    [ -f "$FLATPAK_SDK_LIST" ] && mapfile -t refs < "$FLATPAK_SDK_LIST"
    if [ ${#refs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay SDK de Flatpak instalados por el script${NC}"
        return 0
    fi
    printf "  ${RED}•${NC} %s\n" "${refs[@]}"
    confirm "${RED}¿Quitar estos SDK de Flatpak?${NC}" || return 0
    run "No se pudieron quitar los SDK" sudo flatpak uninstall -y --noninteractive --system "${refs[@]}"
    sudo flatpak uninstall -y --noninteractive --system --unused >> "$LOG_FILE" 2>&1
    rm -f "$FLATPAK_SDK_LIST"
    log_success "SDK de Flatpak quitados (Flatpak y flatpak-builder se quitan en 'Ver y quitar PROGRAMAS')"
}

# ------------------------------------------------------------
# Respaldos: antes de borrar algo que no se puede recuperar
# ------------------------------------------------------------

BACKUP_DIR="$HOME/respaldos-ubuntu-ultimate-tools"

# Guarda carpetas en un .tar.gz con fecha (también las de root). Uso: make_backup nombre ruta...
make_backup() {
    local name="$1" file paths=() p
    shift
    for p in "$@"; do sudo test -e "$p" && paths+=("${p#/}"); done
    [ ${#paths[@]} -gt 0 ] || return 0
    mkdir -p "$BACKUP_DIR"
    file="$BACKUP_DIR/$name-$(date +%Y%m%d-%H%M%S)"
    # Nunca se pisa un respaldo anterior
    [ -e "$file.tar.gz" ] && file="$file-$$-$RANDOM"
    file="$file.tar.gz"
    echo -e "${BLUE}💾 Guardando respaldo de: $*${NC}"
    if sudo tar -czf "$file" -C / "${paths[@]}" 2>> "$LOG_FILE"; then
        sudo chown "$(id -u):$(id -g)" "$file"
        log_success "Respaldo guardado: $file ($(du -h "$file" | cut -f1))"
        LAST_BACKUP="$file"
        return 0
    fi
    sudo rm -f "$file"
    log_error "No se pudo guardar el respaldo de $name"
    return 1
}

# ------------------------------------------------------------
# Docker: compilar con el Dockerfile de un proyecto (SDK, NDK... ya listos adentro)
# ------------------------------------------------------------

DOCKER_PKGS=(docker.io docker-buildx docker-compose-v2)

docker_installed() { command -v docker &> /dev/null; }

install_docker() {
    echo -e "${BLUE}🐳 DOCKER - compilar con el Dockerfile de un proyecto${NC}"
    echo -e "${CYAN}  Un Dockerfile es una receta: Docker arma un \"contenedor\" con todo lo que el proyecto${NC}"
    echo -e "${CYAN}  necesita (SDK, NDK, versiones exactas...) sin instalarlo en tu sistema.${NC}"
    echo -e "${CYAN}  Sirve también en un VPS sin escritorio.${NC}\n"

    # Otras instalaciones de Docker chocan con la de Ubuntu
    if [ -n "$(installed_pkgs docker-ce)" ]; then
        log_info "Ya tienes Docker de docker.com (docker-ce): no se instala el de Ubuntu"
    elif snap list docker &> /dev/null; then
        log_error "Tienes Docker en snap: chocaría con el de Ubuntu. Quítalo antes con: sudo snap remove docker"
        return 1
    else
        # Si había configuración de un Docker anterior, se respalda antes de tocar nada
        sudo test -d /etc/docker && make_backup docker-config /etc/docker
        apt_update
        local pkgs=()
        mapfile -t pkgs < <(available_pkgs "${DOCKER_PKGS[@]}")
        if ! printf '%s\n' "${pkgs[@]}" | grep -qx docker.io; then
            log_error "Tu Ubuntu no tiene el paquete docker.io"
            return 1
        fi
        apt_install_recorded "${pkgs[@]}" || return 1
    fi
    run "No se pudo iniciar Docker" sudo systemctl enable --now docker.service docker.socket || return 1
    log_success "Docker instalado y en marcha"

    # Usar docker sin sudo: cómodo, pero ese grupo equivale a ser administrador
    if ! id -nG | grep -qw docker; then
        echo -e "\n${YELLOW}ℹ Para usar docker sin escribir sudo, tu usuario entra al grupo 'docker'.${NC}"
        echo -e "${YELLOW}  Ojo: quien está en ese grupo tiene poder de administrador en la PC. En tu PC o${NC}"
        echo -e "${YELLOW}  en tu VPS personal está bien; en un servidor compartido, mejor usar sudo docker.${NC}"
        if confirm "${BLUE}¿Usar docker sin sudo?${NC}"; then
            run "No se pudo agregar al grupo docker" sudo usermod -aG docker "$USER" \
                && log_success "Listo (cierra sesión y vuelve a entrar, o en un VPS sal y vuelve a conectarte)"
        fi
    fi
    cat << 'GUIA'

  📖 COMPILAR UN PROYECTO QUE TRAE DOCKERFILE (por ejemplo, una app de Android)
     cd carpeta-del-proyecto
     docker build -t mi-compilador .                    → arma el contenedor (la 1.ª vez tarda)
     docker run --rm -v "$PWD":/home/source mi-compilador → compila (la ruta /home/source
                                                           la indica el README del proyecto)
     El APK queda en la carpeta del proyecto, como si lo hubieras compilado sin Docker.

  🔄 ACTUALIZAR: git pull y vuelve a ejecutar los 2 comandos.
  🧹 LIBERAR ESPACIO: docker system df  (ver)  ·  docker system prune  (borrar lo que sobra)
GUIA
}

# Tamaño ocupado por Docker (imágenes, contenedores, volúmenes)
docker_usage() {
    sudo docker system df 2>/dev/null | sed 's/^/   /'
    sudo du -sh /var/lib/docker 2>/dev/null | awk '{print "   Total en disco: " $1}'
}

# Quitar Docker. Normal: los programas (imágenes y volúmenes se conservan).
# Nuclear: además todos los datos, la configuración y el grupo, con respaldo antes.
remove_docker() {
    if ! docker_installed && ! sudo test -d /var/lib/docker; then
        echo -e "${YELLOW}ℹ Docker no está instalado${NC}"
        return 0
    fi
    echo -e "${RED}🐳 Quitar Docker${NC}\n"
    docker_usage
    echo ""
    echo -e "  ${RED}1)${NC} 📦 Quitar los programas y CONSERVAR imágenes, contenedores y volúmenes"
    echo -e "        (si lo reinstalas, todo vuelve a estar)"
    echo -e "  ${RED}2)${NC} 💥 ELIMINACIÓN NUCLEAR: programas + TODOS los datos + configuración + grupo"
    echo -e "        (antes se guarda un respaldo de la configuración y, si quieres, de tus volúmenes)"
    echo -e "  ${RED}0)${NC} 🔙 Volver sin cambiar nada"
    local choice
    read -r -p "📌 Opción (0-2): " choice
    case $choice in
        1) docker_remove_programs ;;
        2) docker_nuclear ;;
        *) echo -e "${YELLOW}ℹ No se cambió nada${NC}" ;;
    esac
}

docker_remove_programs() {
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs "${DOCKER_PKGS[@]}" docker-ce docker-ce-cli containerd.io)
    [ ${#pkgs[@]} -gt 0 ] || { echo -e "${YELLOW}ℹ No hay paquetes de Docker instalados${NC}"; return 0; }
    confirm "${RED}¿Quitar ${pkgs[*]}? (los datos en /var/lib/docker se conservan)${NC}" || return 0
    sudo systemctl stop docker.service docker.socket >> "$LOG_FILE" 2>&1
    run "No se pudo quitar Docker" sudo env DEBIAN_FRONTEND=noninteractive apt-get remove "${APT_OPTS[@]}" "${pkgs[@]}" || return 1
    forget_installed "${pkgs[@]}"
    log_success "Docker quitado (tus imágenes y volúmenes siguen en /var/lib/docker)"
}

docker_nuclear() {
    echo -e "\n${RED}${BOLD}⚠️  ELIMINACIÓN NUCLEAR DE DOCKER${NC}"
    echo -e "${RED}  Se borran para siempre: todos los contenedores, imágenes, volúmenes y redes,${NC}"
    echo -e "${RED}  /var/lib/docker, /var/lib/containerd, /etc/docker, ~/.docker y el grupo 'docker'.${NC}\n"
    if [ "${NUCLEAR_ALL:-false}" != true ]; then
        confirm "${RED}¿Seguro que quieres borrar Docker y TODOS sus datos?${NC}" || return 0
        confirm "${RED}ÚLTIMA ADVERTENCIA: ¿confirmar la eliminación total?${NC}" || return 0
    fi

    # Respaldos: la configuración siempre (es chica); los volúmenes (tus datos), si quieres
    make_backup docker-config /etc/docker "$HOME/.docker"
    if sudo test -d /var/lib/docker/volumes && [ -n "$(sudo ls -A /var/lib/docker/volumes 2>/dev/null | grep -vx metadata.db)" ]; then
        echo -e "${YELLOW}ℹ Tus volúmenes (datos de los contenedores) ocupan $(sudo du -sh /var/lib/docker/volumes | cut -f1)${NC}"
        if confirm "${BLUE}¿Guardar un respaldo de los volúmenes antes de borrarlos?${NC}"; then
            enough_space "$HOME" "$(( $(sudo du -s --block-size=1G /var/lib/docker/volumes | cut -f1) + 1 ))" \
                && make_backup docker-volumes /var/lib/docker/volumes
        fi
    fi

    echo -e "${RED}[1/4] Deteniendo y borrando contenedores...${NC}"
    if docker_installed; then
        sudo docker ps -aq 2>/dev/null | xargs -r sudo docker rm -f >> "$LOG_FILE" 2>&1
    fi
    sudo systemctl stop docker.service docker.socket containerd.service >> "$LOG_FILE" 2>&1

    echo -e "${RED}[2/4] Quitando los programas...${NC}"
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs "${DOCKER_PKGS[@]}" docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin containerd runc)
    if [ ${#pkgs[@]} -gt 0 ]; then
        apt_purge "${pkgs[@]}"
        forget_installed "${pkgs[@]}"
        run "Falló la limpieza de dependencias" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    fi

    echo -e "${RED}[3/4] Borrando datos y configuración...${NC}"
    sudo rm -rf /var/lib/docker /var/lib/containerd /etc/docker /run/docker.sock "$HOME/.docker"

    echo -e "${RED}[4/4] Quitando el grupo docker...${NC}"
    getent group docker > /dev/null && sudo groupdel docker >> "$LOG_FILE" 2>&1

    log_success "Docker eliminado por completo"
    [ -d "$BACKUP_DIR" ] && echo -e "${CYAN}💾 Respaldos en: $BACKUP_DIR${NC}"
}

# Todo lo de desarrollo que instala el script, de una vez
dev_nuclear() {
    echo -e "${RED}${BOLD}☢️  ELIMINACIÓN NUCLEAR DE LAS HERRAMIENTAS DE DESARROLLO${NC}\n"
    echo -e "${RED}📋 Se borra:${NC}"
    android_studio_installed && echo -e "  • Android Studio"
    [ -d "$ANDROID_SDK" ] && echo -e "  • SDK de Android ($(du -sh "$ANDROID_SDK" 2>/dev/null | cut -f1), con emuladores y NDK)"
    [ -s "$FLATPAK_SDK_LIST" ] && echo -e "  • SDK de Flatpak: $(paste -sd' ' "$FLATPAK_SDK_LIST")"
    { docker_installed || sudo test -d /var/lib/docker; } && echo -e "  • Docker con TODAS sus imágenes, contenedores y volúmenes"
    echo -e "  • Java (JDK), reglas USB de Android y flatpak-builder"
    echo -e "\n${GREEN}✓ No se tocan: tus proyectos, tus claves de firma (~/.android) ni tus apps Flatpak.${NC}"
    echo -e "${GREEN}  Antes se guardan respaldos en $BACKUP_DIR${NC}\n"
    confirm "${RED}¿Borrar todo lo anterior?${NC}" || return 0
    confirm "${RED}ÚLTIMA ADVERTENCIA: ¿confirmar la eliminación total?${NC}" || return 0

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
        run "Falló la limpieza de dependencias" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge
    fi
    echo ""
    log_success "Herramientas de desarrollo eliminadas"
    [ -d "$BACKUP_DIR" ] && echo -e "${CYAN}💾 Respaldos en: $BACKUP_DIR${NC}"
}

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
    echo -e "\n${BLUE}🌐 Red: Ubuntu Server usa systemd-networkd; el escritorio necesita NetworkManager${NC}"
    echo -e "${CYAN}   Sin el cambio internet sigue andando, pero el ícono de red y el Wi-Fi no se pueden manejar.${NC}"
    if [ -n "$SSH_CONNECTION" ]; then
        echo -e "${YELLOW}⚠ Estás conectado por SSH: no se cambia la red desde aquí (podrías perder la conexión).${NC}"
        echo -e "${YELLOW}  Hazlo desde el equipo mismo: opción $(menu_n software) → Instalar un ESCRITORIO de nuevo, o en la terminal:${NC}"
        echo -e "${YELLOW}  sudo netplan try   (tras crear $NETPLAN_NM_FILE con 'renderer: NetworkManager')${NC}"
        return 0
    fi
    confirm "${BLUE}¿Pasar la red a NetworkManager? (se prueba 60 s y vuelve atrás sola si algo falla)${NC}" || return 0
    local backup
    backup="/etc/netplan.antes-escritorio-$(date +%Y%m%d-%H%M%S)"
    sudo cp -a /etc/netplan "$backup" && log_info "Copia de la red en $backup"
    printf 'network:\n  version: 2\n  renderer: NetworkManager\n' | sudo tee "$NETPLAN_NM_FILE" > /dev/null
    sudo chmod 600 "$NETPLAN_NM_FILE"
    if ! sudo netplan generate >> "$LOG_FILE" 2>&1; then
        sudo rm -f "$NETPLAN_NM_FILE"
        log_error "La configuración de red no es válida: no se cambió nada"
        return 1
    fi
    echo -e "${YELLOW}👉 Si sigues teniendo internet, pulsa ENTER antes de 60 s para confirmar.${NC}"
    echo -e "${YELLOW}   Si no pulsas nada, la red vuelve sola a como estaba.${NC}"
    if sudo netplan try --timeout 60; then
        echo "netplan=$NETPLAN_NM_FILE" >> "$DESKTOP_STATE"
        log_success "La red ahora la maneja NetworkManager"
    else
        sudo rm -f "$NETPLAN_NM_FILE"
        sudo netplan apply >> "$LOG_FILE" 2>&1
        log_warning "No se confirmó el cambio: la red sigue como estaba"
    fi
}

install_escritorio() { install_desktop; }

install_desktop() {
    clear
    echo -e "${BLUE}${BOLD}🖥️ INSTALAR UN ESCRITORIO${NC}\n"

    # 1. Solo Ubuntu de verdad: en las derivadas el escritorio es parte de la distro
    if [ "$(os_release_value ID)" != ubuntu ]; then
        log_warning "$(os_release_value NAME) es una distro derivada: su escritorio es parte de ella."
        echo -e "${YELLOW}  Instalar otro podría romperla, así que el script no lo hace.${NC}"
        return 1
    fi
    if is_live_session; then
        log_warning "Esto es un Live USB: el escritorio se instala en el sistema ya instalado"
        return 1
    fi
    if [ -s "$DESKTOP_STATE" ]; then
        echo -e "${YELLOW}ℹ Ya instalaste un escritorio con el script: $(grep '^nombre=' "$DESKTOP_STATE" | cut -d= -f2-)${NC}"
        echo -e "${YELLOW}  Para cambiarlo, primero quítalo en la opción $(menu_n deshacer) → Quitar el escritorio.${NC}"
        netplan_uses_networkd && switch_netplan_to_nm
        return 0
    fi

    # 2. El sistema de paquetes tiene que estar sano antes de tocar nada
    if [ -n "$(sudo dpkg --audit 2>/dev/null)" ] || ! sudo apt-get check >> "$LOG_FILE" 2>&1; then
        log_error "Hay paquetes a medio instalar o rotos: arréglalo antes con la opción $(menu_n actualizar) (Actualizar)"
        return 1
    fi

    # 3. ¿Ya hay escritorio?
    local sessions old_dm
    sessions=$(installed_sessions | tr '\n' ' ')
    old_dm=$(current_display_manager)
    if [ -n "$sessions" ]; then
        echo -e "${YELLOW}⚠ Este sistema YA tiene escritorio (sesiones: ${sessions% }).${NC}"
        echo -e "${YELLOW}  Se puede agregar otro al lado, pero no se quita ni se cambia nada del actual:${NC}"
        echo -e "${YELLOW}  si apt quisiera quitar algo, se cancela.${NC}"
        [ -n "$old_dm" ] && echo -e "${YELLOW}  Se mantiene tu pantalla de inicio de sesión ($old_dm).${NC}"
        confirm "${YELLOW}¿Agregar otro escritorio igualmente?${NC}" || return 0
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
    echo -e "${CYAN}Tu equipo tiene ${ram} MB de RAM.${NC}"
    echo -e "${GREEN}🛡 Antes de instalar se simula: si apt quisiera quitar algo, no se instala nada.${NC}"
    echo -e "${GREEN}   Se quita en la opción $(menu_n deshacer) → 11 (solo lo que trajo).${NC}\n"
    local i=1 choice
    for entry in "${entries[@]}"; do
        printf "  ${CYAN}%d)${NC} %s\n" "$i" "${entry#*|}"
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} Volver"
    read -r -p "🔢 Escritorio (0-${#entries[@]}): " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#entries[@]} ] || return 0
    entry=${DESKTOP_CHOICES[$((choice - 1))]}
    IFS='|' read -r key name pkgs norec dm session minram <<< "$entry"
    if [[ " $sessions " == *" $session "* ]]; then
        echo -e "${GREEN}✓ $name ya está instalado${NC}"
        return 0
    fi
    if [ "$ram" -lt "$minram" ]; then
        log_warning "$name pide al menos $minram MB de RAM y tienes $ram MB: irá lento (mejor Xfce o LXQt)"
        confirm "${YELLOW}¿Seguir igualmente?${NC}" || return 0
    fi

    # 5. Paquetes: se usa la primera alternativa que existe en esta versión de Ubuntu
    apt_update
    local list=() p alt
    for p in $pkgs; do
        if [[ "$p" == */* ]]; then
            alt=""
            for alt in ${p//\// }; do [ -n "$(available_pkgs "$alt")" ] && break; alt=""; done
            [ -n "$alt" ] || { log_error "Esta versión de Ubuntu no tiene ${p//\// ni }"; return 1; }
            list+=("$alt")
        else
            [ -n "$(available_pkgs "$p")" ] || { log_error "Esta versión de Ubuntu no tiene $p"; return 1; }
            list+=("$p")
        fi
    done
    local opts=()
    [ "$norec" = norec ] && opts+=(--no-install-recommends)

    # 6. Simulación: nada de quitar paquetes, y tiene que entrar en el disco
    local sim removed new size_mb free_mb
    if ! sim=$(LC_ALL=C apt-get -s install "${opts[@]}" "${list[@]}" 2>&1); then
        log_error "apt no puede instalar $name sin conflictos (detalles en $LOG_FILE)"
        echo "$sim" >> "$LOG_FILE"
        return 1
    fi
    removed=$(awk '/^Remv / {print $2}' <<< "$sim")
    if [ -n "$removed" ]; then
        log_error "Instalar $name quitaría estos paquetes, así que NO se instala nada:"
        printf "  ${RED}•${NC} %s\n" $removed
        return 1
    fi
    new=$(awk '/^Inst / {print $2}' <<< "$sim")
    size_mb=$(LC_ALL=C sudo apt-get install --assume-no "${opts[@]}" "${list[@]}" 2>/dev/null \
        | sed -n 's/^After this operation, \(.*\) of additional disk space.*/\1/p')
    size_mb=$(apt_size_to_mb "${size_mb:-0 MB}")
    free_mb=$(df -Pm / | awk 'NR == 2 {print $4}')
    echo -e "\n${BLUE}📋 $name${NC}"
    echo -e "   Paquetes nuevos: $(wc -w <<< "$new")   Espacio: ~${size_mb} MB   Libre en /: ${free_mb} MB"
    echo -e "   ${GREEN}✓ No se quita ningún paquete del sistema${NC}"
    if [ "$free_mb" -lt $((size_mb + 1024)) ]; then
        log_error "No hay espacio suficiente (hace falta ~$((size_mb + 1024)) MB contando un margen de 1 GB)"
        return 1
    fi
    [ -n "$SSH_CONNECTION" ] && echo -e "${YELLOW}ℹ Estás por SSH: si se corta, la instalación se interrumpe. Mejor usar tmux o screen.${NC}"
    confirm "${BLUE}¿Instalar $name?${NC}" || return 0

    # 7. Si ya había pantalla de inicio de sesión, se queda la misma
    [ -n "$old_dm" ] && echo "$old_dm shared/default-x-display-manager select $old_dm" | sudo debconf-set-selections

    mkdir -p "$STATE_DIR"
    run_visible "No se pudo instalar $name" sudo env DEBIAN_FRONTEND=noninteractive \
        apt-get install "${APT_OPTS[@]}" "${opts[@]}" "${list[@]}" || {
        echo "$new" > "$DESKTOP_PKGS_LIST.parcial"
        log_error "Quedó a medias: vuelve a intentarlo o usa la opción $(menu_n actualizar) para reparar"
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
        run "No se pudo activar el inicio gráfico" sudo systemctl set-default graphical.target
        [ -n "$dm" ] && sudo systemctl enable "$dm" >> "$LOG_FILE" 2>&1
    fi
    netplan_uses_networkd && switch_netplan_to_nm
    log_success "$name instalado. Reinicia para entrar al escritorio (opción $(menu_n apagar))."
    echo -e "${CYAN}ℹ Al reiniciar, el script lo detecta y muestra las opciones de escritorio.${NC}"
    echo -e "${CYAN}  Se quita en la opción $(menu_n deshacer) → Quitar el escritorio instalado por el script.${NC}"
}

# Quita solo los paquetes que trajo el escritorio, y vuelve el arranque y la red a como estaban
remove_installed_desktop() {
    if [ ! -s "$DESKTOP_STATE" ] || [ ! -s "$DESKTOP_PKGS_LIST" ]; then
        echo -e "${YELLOW}ℹ El script no instaló ningún escritorio${NC}"
        return 0
    fi
    local name prev_target netplan_file pkgs=() sim removed extra
    name=$(grep '^nombre=' "$DESKTOP_STATE" | cut -d= -f2-)
    prev_target=$(grep '^arranque_anterior=' "$DESKTOP_STATE" | cut -d= -f2-)
    netplan_file=$(grep '^netplan=' "$DESKTOP_STATE" | cut -d= -f2-)
    # shellcheck disable=SC2046  # lista de paquetes: se separa a propósito
    mapfile -t pkgs < <(installed_pkgs $(cat "$DESKTOP_PKGS_LIST"))
    echo -e "${RED}🖥️ Quitar $name ($(grep '^fecha=' "$DESKTOP_STATE" | cut -d= -f2-)): ${#pkgs[@]} paquetes que trajo el script${NC}"
    if [ -n "$XDG_CURRENT_DESKTOP" ]; then
        echo -e "${YELLOW}⚠ Estás dentro de un escritorio: lo más seguro es hacerlo desde una terminal de texto (Ctrl+Alt+F3)${NC}"
    fi
    if [ ${#pkgs[@]} -gt 0 ]; then
        sim=$(LC_ALL=C apt-get -s purge "${pkgs[@]}" 2>/dev/null)
        removed=$(awk '/^(Purg|Remv) / {print $2}' <<< "$sim")
        extra=$(grep -vxF -f <(printf '%s\n' "${pkgs[@]}") <<< "$removed")
        if [ -n "$extra" ]; then
            log_error "Quitarlo arrastraría paquetes que ya tenías antes, así que no se quita:"
            printf "  ${RED}•${NC} %s\n" $extra
            return 1
        fi
    fi
    confirm "${RED}¿Quitar $name? (tus archivos y configuraciones personales no se tocan)${NC}" || return 0
    if [ ${#pkgs[@]} -gt 0 ]; then
        apt_purge "${pkgs[@]}" || return 1
    fi
    [ -n "$prev_target" ] && run "No se pudo restaurar el modo de arranque" sudo systemctl set-default "$prev_target"
    if [ -n "$netplan_file" ] && [ -e "$netplan_file" ]; then
        sudo rm -f "$netplan_file"
        if [ -n "$SSH_CONNECTION" ]; then
            log_warning "La red vuelve a systemd-networkd al reiniciar (no se aplica ahora por estar en SSH)"
        else
            run "No se pudo aplicar la red" sudo netplan apply && log_success "La red vuelve a systemd-networkd"
        fi
    fi
    rm -f "$DESKTOP_STATE" "$DESKTOP_PKGS_LIST"
    log_success "$name quitado. Reinicia para terminar (opción $(menu_n apagar))."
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
    echo -e "${RED}${BOLD}🖥️ QUITAR OTROS ESCRITORIOS${NC}\n"
    echo -e "${CYAN}Solo se ofrecen escritorios extra: nunca el original de ${FLAVOR_NAME} ni el que está abierto.${NC}"
    echo -e "${CYAN}Se simula antes: si se llevara algo que usa otro escritorio, no se quita nada.${NC}\n"

    local entry key name proc pkgs main script_key offer=() kept=() p
    script_key=$(grep '^clave=' "$DESKTOP_STATE" 2>/dev/null | cut -d= -f2-)
    script_key=${script_key%-min}
    for entry in "${EXTRA_DESKTOPS[@]}"; do
        IFS='|' read -r key name proc pkgs <<< "$entry"
        main=${pkgs%% *}
        installed_pkgs "$main" | grep -qx -- "$main" || continue
        if [ "$key" = "$DESKTOP" ]; then
            echo -e "  ${GREEN}🔒 $name: es el escritorio original de ${FLAVOR_NAME}${NC}"
            kept+=("$entry")
        elif pgrep -x "$proc" &> /dev/null; then
            echo -e "  ${GREEN}🔒 $name: está abierto ahora (ciérralo o entra en otro escritorio)${NC}"
            kept+=("$entry")
        elif [ "$key" = "$script_key" ]; then
            echo -e "  ${YELLOW}ℹ $name: lo instaló el script, se quita en $(menu_n deshacer) → 11${NC}"
            kept+=("$entry")
        else
            offer+=("$entry")
        fi
    done
    if [ ${#offer[@]} -eq 0 ]; then
        echo -e "\n${YELLOW}ℹ No hay escritorios extra para quitar${NC}"
        return 0
    fi

    echo ""
    local i=1 choice
    for entry in "${offer[@]}"; do
        IFS='|' read -r _ name _ _ <<< "$entry"
        printf "  ${RED}%d)${NC} %s\n" "$i" "$name"
        i=$((i + 1))
    done
    echo -e "  ${RED}0)${NC} Volver"
    read -r -p "🔢 Escritorio a quitar (0-${#offer[@]}): " choice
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
        log_error "apt no puede calcular cómo quitar $name: no se cambió nada"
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
        log_error "Quitar $name se llevaría piezas que usa el sistema u otro escritorio, así que no se quita nada:"
        printf "  ${RED}•${NC} %s\n" "${hit[@]}"
        return 1
    fi
    # Comprobación final: apt no puede quitar nada fuera de la lista
    mapfile -t extra < <(LC_ALL=C apt-get -s purge "${rm_set[@]}" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' \
        | grep -vxF -f <(printf '%s\n' "${rm_set[@]}"))
    if [ ${#extra[@]} -gt 0 ]; then
        log_error "Quitar $name arrastraría programas que ya tenías, así que no se quita nada:"
        printf "  ${RED}•${NC} %s\n" "${extra[@]}"
        return 1
    fi

    echo -e "\n${RED}📋 Se quitarán ${#rm_set[@]} paquetes de $name:${NC}"
    printf '%s\n' "${rm_set[@]}" | head -40 | tr '\n' ' ' | fold -s -w 94 | sed 's/^/   /'; echo
    [ ${#rm_set[@]} -gt 40 ] && echo -e "   ${YELLOW}... y $(( ${#rm_set[@]} - 40 )) más (lista completa en $LOG_FILE)${NC}"
    printf '%s\n' "${rm_set[@]}" >> "$LOG_FILE"
    [ -n "$dm" ] && echo -e "   ${GREEN}✓ Se mantiene tu pantalla de inicio de sesión ($dm)${NC}"
    echo -e "   ${GREEN}✓ Tus archivos y configuraciones personales no se tocan${NC}"
    confirm "${RED}¿Quitar $name?${NC}" || { echo -e "${YELLOW}ℹ Cancelado: no se quitó nada${NC}"; return 0; }

    apt_purge "${rm_set[@]}" || return 1
    mkdir -p "$STATE_DIR"
    echo "$(date '+%Y-%m-%d %H:%M')|$name|${rm_set[*]}" >> "$REMOVED_DESKTOPS_LIST"
    log_success "$name quitado (${#rm_set[@]} paquetes). Para volver a tenerlo: opción $(menu_n software) → Instalar un ESCRITORIO."
}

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
                && log_success "Perfil de $app copiado a ~/$dir (marcadores y contraseñas)"
        fi
    done
}

# Firefox .deb desde el repositorio oficial de Mozilla (el de Ubuntu instala el snap)
install_firefox_deb() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' firefox 2>/dev/null)
    # El paquete de Ubuntu es un "puente" al snap (versión 1:1snap1-...)
    if [[ "$status" == ?i* ]] && [[ "$status" != *snap* ]]; then
        echo -e "  ${GREEN}✓ Firefox .deb ya está instalado${NC}"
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
        log_error "No se pudo leer el repositorio de Mozilla: se quita"
        sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla /etc/apt/keyrings/packages.mozilla.org.asc
        apt_update force
        return 1
    fi
    apt_install --allow-downgrades firefox || return 1
    record_installed firefox "repositorio de Mozilla (packages.mozilla.org)"
    log_success "Firefox .deb instalado (se puede quitar en la opción $(menu_n deshacer) → Quitar programas)"
}

# ¿Firefox viene del repositorio de Mozilla? (lo puso este script)
firefox_mozilla_installed() {
    firefox_nosnap_installed && [ -f /etc/apt/sources.list.d/mozilla.list ]
}

# Quita el repositorio de Mozilla cuando ya no hay Firefox que lo use
remove_mozilla_repo() {
    sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla \
        /etc/apt/keyrings/packages.mozilla.org.asc
    log_success "Repositorio de Mozilla quitado"
}

# ¿Está el Firefox sin Snap? (el .deb de Mozilla o el de la distribución, no el puente al snap)
firefox_nosnap_installed() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' firefox 2>/dev/null)
    [[ "$status" == ?i* && "$status" != *snap* ]]
}

install_firefox() {
    echo -e "${BLUE}🦊 Firefox sin Snap (el .deb oficial de Mozilla, se actualiza con el sistema)${NC}"
    local had_snap=false
    command -v snap &> /dev/null && snap list firefox &> /dev/null && had_snap=true
    # Antes de nada se copian los marcadores y contraseñas del snap
    $had_snap && migrate_snap_profiles
    install_firefox_deb || return 1
    if $had_snap; then
        echo -e "${YELLOW}ℹ También sigue instalado el Firefox snap (tus datos ya se copiaron al nuevo)${NC}"
        if confirm "${BLUE}¿Quitar el Firefox snap para no tener dos?${NC}"; then
            run "No se pudo quitar el snap de Firefox" sudo snap remove firefox && log_success "Firefox snap quitado"
        fi
    fi
    if [ -n "$(installed_pkgs firefox-esr)" ]; then
        echo -e "${CYAN}ℹ Firefox ESR (el que trae Debian) queda instalado; puedes usar los dos o quitarlo después${NC}"
    fi
    echo -e "${CYAN}ℹ Si no lo ves en el menú, cierra sesión y vuelve a entrar${NC}"
}

BRAVE_KEYRING="/usr/share/keyrings/brave-browser-archive-keyring.gpg"
BRAVE_LIST="/etc/apt/sources.list.d/brave-browser-release.list"

brave_installed() {
    [ -n "$(installed_pkgs brave-browser)" ] \
        || { command -v flatpak &> /dev/null && flatpak info com.brave.Browser &> /dev/null; }
}

# Brave desde su repositorio oficial. Si no se puede (sin conexión, arquitectura), Flathub.
install_brave() {
    echo -e "${BLUE}🦁 Brave (navegador basado en Chromium, con bloqueo de anuncios y rastreadores)${NC}"
    if brave_installed; then
        echo -e "  ${GREEN}✓ Brave ya está instalado${NC}"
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
                log_warning "No se pudo instalar Brave desde su repositorio: se quita"
                sudo rm -f "$BRAVE_LIST" "$BRAVE_KEYRING"
                apt_update force
            fi
        fi
    else
        log_warning "Brave no tiene paquete para tu procesador ($arch)"
    fi
    if $ok; then
        log_success "Brave instalado (se actualiza con el sistema)"
        return 0
    fi
    # Alternativa: Flathub
    if confirm "${BLUE}¿Instalar Brave desde Flathub?${NC}"; then
        command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
        flatpak_install "No se pudo instalar Brave desde Flathub" flathub com.brave.Browser \
            && record_installed "flatpak:com.brave.Browser" "Flathub (com.brave.Browser)" \
            && log_success "Brave instalado desde Flathub"
        return
    fi
    return 1
}

# Chromium sin Snap
CHROMIUM_FLATPAK=org.chromium.Chromium
chromium_flatpak_installed() { command -v flatpak &> /dev/null && flatpak info "$CHROMIUM_FLATPAK" &> /dev/null; }
# El paquete chromium de verdad (no el puente al snap de Ubuntu)
chromium_deb_installed() {
    local status
    status=$(dpkg-query -W -f='${db:Status-Abbrev}|${Version}' chromium 2>/dev/null)
    [[ "$status" == ?i* && "$status" != *snap* ]]
}
chromium_installed() { chromium_deb_installed || chromium_flatpak_installed; }

install_chromium_flatpak() {
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    flatpak_install "No se pudo instalar Chromium desde Flathub" \
        flathub "$CHROMIUM_FLATPAK" || return 1
    record_installed "flatpak:$CHROMIUM_FLATPAK" "Flathub ($CHROMIUM_FLATPAK)"
    log_success "Chromium instalado desde Flathub (se actualiza con el sistema; se quita en 10 → Quitar programas)"
}

install_chromium() {
    echo -e "${BLUE}🌐 Chromium (la base libre de Chrome, sin cuenta de Google ni Snap)${NC}"
    if chromium_installed; then
        echo -e "  ${GREEN}✓ Chromium ya está instalado${NC}"
        return 0
    fi
    # En Ubuntu el paquete chromium de apt solo instala el snap: se usa Flathub
    echo -e "${CYAN}ℹ En Ubuntu, apt solo trae Chromium como Snap: se instala desde Flathub${NC}"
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

# Repositorio oficial de Microsoft para Edge (como el de Google para Chrome)
setup_edge_repo() {
    [ -f "$EDGE_LIST" ] && return 0
    [ "$(dpkg --print-architecture 2>/dev/null)" = amd64 ] || { log_error "Microsoft Edge solo existe para PC de 64 bits (amd64)"; return 1; }
    repo_key_install edge "$EDGE_KEYRING" || return 1
    echo "deb [arch=amd64 signed-by=$EDGE_KEYRING] $(origen edge.url) stable main" \
        | sudo tee "$EDGE_LIST" > /dev/null
}

# Tor Browser: torbrowser-launcher (repositorios oficiales) baja el navegador del sitio de Tor y
# verifica su firma; se actualiza solo. Si la distro no lo tiene (Debian sin contrib), desde Flathub.
TOR_FLATPAK=org.torproject.torbrowser-launcher
tor_installed() {
    command -v torbrowser-launcher &> /dev/null \
        || { command -v flatpak &> /dev/null && flatpak info "$TOR_FLATPAK" &> /dev/null; }
}
install_tor() {
    echo -e "${BLUE}🧅 Tor Browser (navegar de forma anónima por la red Tor)${NC}"
    if tor_installed; then
        echo -e "  ${GREEN}✓ Ya está instalado${NC}"
        return 0
    fi
    if declare -F available_pkgs > /dev/null && [ -n "$(available_pkgs torbrowser-launcher)" ]; then
        apt_install_recorded torbrowser-launcher || return 1
    elif declare -F pkg_install_recorded > /dev/null && ! declare -F apt_install_recorded > /dev/null; then
        pkg_install_recorded torbrowser-launcher || return 1
    else
        echo -e "${CYAN}ℹ Tu distribución no lo trae (en Debian está en 'contrib'): se instala desde Flathub${NC}"
        command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
        flatpak_install "No se pudo instalar Tor Browser desde Flathub" \
            flathub "$TOR_FLATPAK" || return 1
        record_installed "flatpak:$TOR_FLATPAK" "Flathub ($TOR_FLATPAK)" 2>/dev/null
    fi
    log_success "Tor Browser instalado: la primera vez que lo abras, descarga y verifica el navegador"
}

# Tor, el servicio (sin navegador): del repositorio oficial de Tor Project, o el de la distribución
TOR_KEYRING="/usr/share/keyrings/torproject.gpg"
TOR_LIST="/etc/apt/sources.list.d/torproject.list"

tor_service_installed() { [ -n "$(installed_pkgs tor)" ]; }

# Repositorio oficial de Tor Project (el que recomiendan: el de la distribución suele ir atrasado).
# Devuelve 1 si no sirve en este equipo (otra arquitectura o versión que no tienen): se usa el tor de la distribución
setup_tor_repo() {
    local arch cn
    [ -f "$TOR_LIST" ] && return 0
    arch=$(dpkg --print-architecture 2>/dev/null)
    if [[ " $(origen tor.arq) " != *" $arch "* ]]; then
        echo -e "${CYAN}ℹ Tor Project no tiene paquetes para $arch: se usa el tor de tu distribución${NC}"
        return 1
    fi
    cn=$(os_release_value UBUNTU_CODENAME)
    [ -n "$cn" ] || cn=$(os_release_value VERSION_CODENAME)
    if [ -z "$cn" ] || ! curl -fsSI --connect-timeout 10 -m 20 "$(origen tor.url)/dists/$cn/InRelease" > /dev/null 2>&1; then
        echo -e "${CYAN}ℹ Tor Project todavía no tiene paquetes para ${cn:-esta versión}: se usa el tor de tu distribución${NC}"
        return 1
    fi
    repo_key_install tor "$TOR_KEYRING" || return 1
    echo "deb [arch=$arch signed-by=$TOR_KEYRING] $(origen tor.url) $cn main" | sudo tee "$TOR_LIST" > /dev/null
}

# Tor (el servicio, «little-t tor»): la conexión a la red Tor para otros programas, sin navegador
install_tor_servicio() {
    echo -e "${BLUE}🧅 Tor (servicio de la red Tor)${NC}"
    if tor_service_installed; then
        echo -e "  ${GREEN}✓ Ya está instalado${NC}"
        return 0
    fi
    if setup_tor_repo; then
        apt_update force || { sudo rm -f "$TOR_LIST"; apt_update force; }
    fi
    apt_install_recorded tor || return 1
    tor_service_started
}

# Después de instalar tor: que quede corriendo y explicar para qué sirve
tor_service_started() {
    if [ -d /run/systemd/system ]; then
        run "No se pudo iniciar el servicio tor" sudo systemctl enable --now tor
    fi
    log_success "Tor instalado y corriendo"
    echo -e "${CYAN}ℹ Los programas que lo usen se conectan por SOCKS5 a ${BOLD}127.0.0.1:9050${NC}${CYAN} (por ejemplo: torsocks programa).${NC}"
    echo -e "${CYAN}  Para navegar de forma anónima usa Tor Browser, que trae su propio Tor.${NC}"
}

# SeaMonkey (navegador, correo, editor HTML y chat de la comunidad de Mozilla): no está en los
# repositorios de ninguna distribución, se baja la versión oficial a /opt/seamonkey
SEAMONKEY_DIR="/opt/seamonkey"
SEAMONKEY_PAGE=${ORIGEN[seamonkey.pagina]}
seamonkey_installed() { [ -x "$SEAMONKEY_DIR/seamonkey" ]; }

install_seamonkey() {
    echo -e "${BLUE}🐒 SeaMonkey (navegador, correo, editor HTML y chat, de la comunidad de Mozilla)${NC}"
    if seamonkey_installed; then
        echo -e "  ${GREEN}✓ Ya está instalado en $SEAMONKEY_DIR${NC}"
        return 0
    fi
    [ "$(uname -m)" = x86_64 ] || { log_error "SeaMonkey publica versiones solo para PC de 64 bits (x86_64)"; return 1; }
    echo -e "${CYAN}ℹ No está en los repositorios de ninguna distribución: se baja la versión oficial de${NC}"
    echo -e "${CYAN}  seamonkey-project.org a $SEAMONKEY_DIR (se quita en $(menu_n deshacer) → 1)${NC}"
    local page url root rel tmp sums expected got algo
    page=$(curl -fsSL -m 30 "$SEAMONKEY_PAGE") || { log_error "No se pudo leer $SEAMONKEY_PAGE"; return 1; }
    # Preferir la versión en castellano; si no, la en inglés
    url=$(grep -oE 'https?://[^"'"'"' ]+linux-x86_64/es-ES/[^"'"'"' ]+\.tar\.(bz2|xz)' <<< "$page" | head -1)
    [ -n "$url" ] || url=$(grep -oE 'https?://[^"'"'"' ]+linux-x86_64/en-US/[^"'"'"' ]+\.tar\.(bz2|xz)' <<< "$page" | head -1)
    if [ -z "$url" ]; then
        log_error "No se encontró la descarga para Linux en $SEAMONKEY_PAGE (puede haber cambiado la página)"
        return 1
    fi
    echo -e "   ${GREEN}$(basename "$url")${NC}"
    tmp=$(mktemp -d)
    if ! curl -fL --progress-bar -o "$tmp/seamonkey.tar" "$url"; then
        log_error "No se pudo descargar SeaMonkey"
        rm -rf -- "$tmp"
        return 1
    fi
    # Comprobación con la lista de sumas de la versión, si la publica
    root=${url%%/linux-x86_64/*}
    rel=${url#"$root/"}
    # SeaMonkey publica SHA512SUMS.txt («suma sha512 tamaño archivo»); también se aceptan las listas
    # clásicas («suma  archivo»). El nombre del archivo es siempre la última columna
    local list
    for list in SHA512SUMS.txt SHA512SUMS SHA256SUMS.txt SHA256SUMS; do
        algo=${list#SHA}; algo=${algo%%SUMS*}
        sums=$(curl -fsSL -m 30 "$root/$list" 2>/dev/null) || continue
        expected=$(awk -v f="$rel" '{n = $NF; sub(/^\*/, "", n)} n == f {print $1; exit}' <<< "$sums")
        [ -n "$expected" ] && break
    done
    if [ -n "$expected" ]; then
        got=$(sha${algo}sum "$tmp/seamonkey.tar" | awk '{print $1}')
        if [ "$got" != "$expected" ]; then
            log_error "La descarga no coincide con la suma oficial (SHA-$algo): no se instala"
            rm -rf -- "$tmp"
            return 1
        fi
        echo -e "   ${GREEN}✓ Verificada con la suma oficial (SHA-$algo)${NC}"
    else
        log_warning "SeaMonkey no publica una suma de verificación para esta versión: se bajó por HTTPS de su sitio"
        confirm "${YELLOW}¿Instalarla igualmente?${NC}" || { rm -rf -- "$tmp"; return 1; }
    fi
    sudo mkdir -p "$SEAMONKEY_DIR" \
        && sudo tar -xf "$tmp/seamonkey.tar" -C "$SEAMONKEY_DIR" --strip-components=1 --no-same-owner \
        || { log_error "No se pudo descomprimir SeaMonkey"; rm -rf -- "$tmp"; return 1; }
    rm -rf -- "$tmp"
    # A nombre de tu usuario, para que su propio actualizador pueda escribir
    sudo chown -R "$(id -un):$(id -gn)" "$SEAMONKEY_DIR"
    sudo ln -sf "$SEAMONKEY_DIR/seamonkey" /usr/local/bin/seamonkey
    sudo mkdir -p /usr/local/share/applications
    local icon=seamonkey
    for f in "$SEAMONKEY_DIR"/chrome/icons/default/default128.png "$SEAMONKEY_DIR"/chrome/icons/default/default48.png; do
        [ -f "$f" ] && { icon=$f; break; }
    done
    printf '[Desktop Entry]\nType=Application\nName=SeaMonkey\nGenericName=Navegador web\nComment=Navegador, correo, editor HTML y chat\nExec=%s %%u\nIcon=%s\nCategories=Network;WebBrowser;Email;\nMimeType=text/html;x-scheme-handler/http;x-scheme-handler/https;\n' \
        "$SEAMONKEY_DIR/seamonkey" "$icon" | sudo tee /usr/local/share/applications/seamonkey.desktop > /dev/null
    mkdir -p "$STATE_DIR"
    echo "$(date '+%Y-%m-%d %H:%M')|$(basename "$url")" > "$STATE_DIR/seamonkey.txt"
    log_success "SeaMonkey instalado (menú del escritorio o 'seamonkey' en la terminal)"
    echo -e "${CYAN}ℹ Se actualiza solo desde su menú Ayuda → Acerca de SeaMonkey${NC}"
}

remove_seamonkey() {
    seamonkey_installed || return 0
    [ "$SEAMONKEY_DIR" = /opt/seamonkey ] && sudo rm -rf -- /opt/seamonkey
    sudo rm -f /usr/local/bin/seamonkey /usr/local/share/applications/seamonkey.desktop
    rm -f "$STATE_DIR/seamonkey.txt"
    log_success "SeaMonkey quitado (tu perfil en ~/.mozilla/seamonkey no se toca)"
}

install_torbrowser_launcher() { install_tor; }

select_optional_software() {
    clear
    echo -e "${BLUE}${BOLD}"
    box_title "║                    📦 SOFTWARE OPCIONAL                          ║"
    echo -e "${NC}"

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
    if checklist_select "Software opcional" "Marca los programas que quieres INSTALAR" "${entries[@]}"; then
        SELECTED_OPTIONAL=("${CHOSEN[@]}")
    fi
    clear

    if [ ${#SELECTED_OPTIONAL[@]} -gt 0 ]; then
        echo -e "${BLUE}📋 Se instalarán:${NC}"
        printf "  ${BLUE}•${NC} %s\n" "${SELECTED_OPTIONAL[@]}"
        echo ""
    else
        echo -e "${YELLOW}ℹ No seleccionaste ningún programa${NC}"
    fi

    if [ ${#SELECTED_OPTIONAL[@]} -gt 0 ]; then
        echo ""
        if confirm "${BLUE}¿Instalar los ${#SELECTED_OPTIONAL[@]} programas seleccionados?${NC}"; then
            install_optional_with_progress "${SELECTED_OPTIONAL[@]}"
        fi
    fi

    pause
}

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

remove_apps_with_progress() {
    local installed=() safe=() app core extra=()

    echo ""
    echo -e "${CYAN}══════════════════════════════════════════════════════════════════${NC}"
    mapfile -t installed < <(installed_pkgs "$@")
    if ! $AUTO_MODE; then
        for app in "$@"; do
            printf '%s\n' "${installed[@]}" | grep -qx -- "$app" || echo -e "  ${YELLOW}⚠ No instalado: $app${NC}"
        done
    fi

    # Ninguna app se quita si arrastra el escritorio, la sesión, la red, el sonido...
    for app in "${installed[@]}"; do
        core=$(core_pkgs_removed_by "$app" | tr '\n' ' ')
        if [ -n "$core" ]; then
            echo -e "  ${RED}🛡 No se quita $app: arrastraría piezas esenciales del sistema (${core% })${NC}"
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
            echo -e "${YELLOW}⚠ También se quitarán porque dependen de ellas:${NC}"
            print_pkgs_described "${extra[@]}"
            if ! $AUTO_MODE && ! confirm "${CYAN}¿Continuar igualmente?${NC}"; then
                echo -e "${YELLOW}ℹ Cancelado: no se eliminó nada${NC}"
                return 0
            fi
        fi
    fi

    # De qué programa (paquete fuente) es cada app: después se quita lo que quedó sin uso de esos programas
    local app_sources
    app_sources=$(pkg_sources "${installed[@]}")

    if [ ${#installed[@]} -gt 0 ]; then
        echo -e "${CYAN}🗑 Eliminando ${#installed[@]} aplicaciones en una sola operación...${NC}"
        if purge_and_record "${installed[@]}"; then
            for app in "${installed[@]}"; do
                echo -e "  ${GREEN}✓ Eliminado: $app${NC}"
            done
        else
            log_warning "Reintentando una por una..."
            for app in "${installed[@]}"; do
                if purge_and_record "$app" > /dev/null; then
                    echo -e "  ${GREEN}✓ Eliminado: $app${NC}"
                else
                    echo -e "  ${RED}✗ No se pudo eliminar: $app${NC}"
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
            echo -e "${CYAN}🧹 Quedaron sin uso (eran parte de esas apps) y se quitan: ${orphans[*]}${NC}"
            purge_and_record "${orphans[@]}" > /dev/null
        fi
        # Comprobación: ¿quedó alguna instalada?
        local left=()
        mapfile -t left < <(installed_pkgs "${installed[@]}" "${orphans[@]}")
        if [ ${#left[@]} -gt 0 ]; then
            echo -e "  ${RED}✗ Siguen instaladas: ${left[*]} (motivo en $LOG_FILE)${NC}"
        else
            echo -e "  ${GREEN}🧪 ✓ Comprobado: ya no están instaladas${NC}"
        fi
    fi

    echo -e "${CYAN}══════════════════════════════════════════════════════════════════${NC}"
    $AUTO_MODE || echo -e "${CYAN}ℹ Para quitar los íconos del escritorio o del panel usa la opción $(menu_n accesos)${NC}"
    echo ""
}

setup_spotify_repo() {
    # La clave se renueva siempre: Spotify la cambia cada tanto y con la vieja apt update falla
    repo_key_install spotify /etc/apt/trusted.gpg.d/spotify.gpg || return 1
    [ -f /etc/apt/sources.list.d/spotify.list ] && return 0
    echo "deb $(origen spotify.url) stable non-free" | sudo tee /etc/apt/sources.list.d/spotify.list > /dev/null
}

# Wine: programas y juegos de Windows fuera de Steam. Del repositorio de la distro (estable), con
# la parte de 32 bits (muchos instaladores de Windows todavía son de 32 bits) y winetricks
install_wine() {
    local pkgs=(wine)
    if command -v wine &> /dev/null; then
        echo -e "  ${GREEN}✓ Wine ya está instalado ($(wine --version 2>/dev/null))${NC}"
        return 0
    fi
    echo -e "${BLUE}🍷 Instalando Wine...${NC}"
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        run "No se pudo activar la arquitectura de 32 bits" sudo dpkg --add-architecture i386 || return 1
        log_success "Arquitectura de 32 bits (i386) activada"
        apt_update force || return 1
    fi
    apt-cache policy wine32:i386 2>/dev/null | grep -q 'Candidate: [0-9]' && pkgs+=(wine32:i386)
    [ -n "$(available_pkgs winetricks)" ] && pkgs+=(winetricks)
    apt_install_recorded "${pkgs[@]}" || return 1
    log_success "Wine instalado: abre un programa de Windows con \"wine programa.exe\"$([[ " ${pkgs[*]} " == *" winetricks "* ]] && echo " (winetricks agrega lo que le falte)")"
}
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

flathub_fallback_id() {
    printf '%s\n' "${FLATHUB_FALLBACK[@]}" | awk -F'|' -v p="$1" '$1 == p { print $2; exit }'
}

# Instala apps de Flathub (agrega Flatpak y Flathub si hace falta); se quitan en la opción 4
install_flathub_apps() {
    local id ok=true
    command -v flatpak &> /dev/null && flatpak remotes 2>/dev/null | grep -qw flathub || install_flatpak || return 1
    for id in "$@"; do
        if flatpak_install "No se pudo instalar $id desde Flathub" flathub "$id"; then
            echo -e "  ${GREEN}✓ Instalado desde Flathub: $id${NC}"
        else
            ok=false
        fi
    done
    $ok
}

# Instala todo en una sola operación de apt. Los .deb externos (VSCode, Chrome,
# Discord) se descargan en paralelo mientras se actualiza la lista de paquetes.
install_optional_with_progress() {
    local repo=() deb_names=() deb_urls=() pids=() debs=() failed=() app i
    local repo_changed=false tmp want_steam=false want_wine=false want_ge=false want_extra=() flathub_apps=() fp
    tmp=$(mktemp -d)
    chmod 755 "$tmp"

    echo -e "${BLUE}📦 Instalando software...${NC}"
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
        echo -e "${BLUE}  ⬇ Descargando ${deb_names[$i]}...${NC}"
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
                    echo -e "${YELLOW}ℹ $app no está en tus repositorios: se instala desde Flathub ($fp, versión oficial)${NC}"
                    flathub_apps+=("$fp")
                else
                    log_error "No disponible en tus repositorios: $app"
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
                echo -e "${YELLOW}ℹ No se pudo descargar ${deb_names[$i]}: se instala desde Flathub ($fp)${NC}"
                flathub_apps+=("$fp")
            else
                log_error "No se pudo descargar ${deb_names[$i]}"
                failed+=("${deb_names[$i]}")
            fi
        fi
    done

    local all=("${repo[@]}" "${debs[@]}")
    if [ ${#all[@]} -gt 0 ]; then
        echo -e "${BLUE}📦 Instalando ${#all[@]} paquetes en una sola operación...${NC}"
        if apt_install_recorded "${all[@]}"; then
            for app in "${all[@]}"; do
                echo -e "  ${GREEN}✓ Instalado: $(basename "$app" .deb)${NC}"
            done
        else
            log_warning "Reintentando uno por uno..."
            for app in "${all[@]}"; do
                if apt_install_recorded "$app" > /dev/null; then
                    echo -e "  ${GREEN}✓ Instalado: $(basename "$app" .deb)${NC}"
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
        log_error "No se pudieron instalar: ${failed[*]}"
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
        echo -e "  ${GREEN}✓ No hay paquetes que bajar de versión${NC}"
        return 0
    fi
    echo -e "  ${RED}↓ Bajando ${#targets[@]} paquetes a la versión oficial (puede tardar)...${NC}"
    apt_install --allow-downgrades "${targets[@]}" && log_success "Paquetes de backports revertidos"
}

# Instala los paquetes que falten; si el lote falla, los intenta uno a uno
install_missing_pkgs() {
    local available=() missing=() failed=() p
    # shellcheck disable=SC2046  # listas de paquetes: se separan a propósito
    mapfile -t available < <(available_pkgs $(printf '%s\n' "$@" | sort -u) | sort -u)
    [ ${#available[@]} -gt 0 ] && mapfile -t missing < <(comm -23 \
        <(printf '%s\n' "${available[@]}") <(installed_pkgs "${available[@]}" | sort -u))

    if [ ${#missing[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ Todos los paquetes de ${FLAVOR_NAME} ya están instalados${NC}"
        return 0
    fi
    echo -e "  ${RED}📦 Instalando ${#missing[@]} paquetes: ${missing[*]}${NC}"
    if apt_install "${missing[@]}"; then
        log_success "Paquetes reinstalados"
        return 0
    fi

    log_warning "Reintentando los paquetes uno a uno..."
    for p in "${missing[@]}"; do
        apt_install "$p" > /dev/null || failed+=("$p")
    done
    if [ ${#failed[@]} -gt 0 ]; then
        log_error "No se pudieron reinstalar: ${failed[*]}"
        return 1
    fi
    log_success "Paquetes reinstalados"
}

# Vuelve el tema del escritorio al de antes de la opción 8 (Tokyo Night o modo oscuro)
restore_theme() {
    local kwrite value tool
    kwrite=$(command -v kwriteconfig6 || command -v kwriteconfig5)
    theme_session_env
    case $DESKTOP in
        kde)
            value=$(theme_value kde-iconos)
            if [ -n "$value" ]; then
                tool=$(ls /usr/lib/*/libexec/plasma-changeicons /usr/libexec/plasma-changeicons /usr/lib/libexec/plasma-changeicons 2>/dev/null | head -1)
                { [ -n "$tool" ] && "$tool" "$value" >> "$LOG_FILE" 2>&1; } \
                    || { [ -n "$kwrite" ] && "$kwrite" --file kdeglobals --group Icons --key Theme "$value"; }
                log_success "Íconos restaurados ($value)"
            fi
            value=$(theme_value kde-fondo)
            if [ -n "$value" ] && command -v plasma-apply-wallpaperimage &> /dev/null; then
                plasma-apply-wallpaperimage "${value#file://}" >> "$LOG_FILE" 2>&1 && log_success "Fondo de pantalla restaurado"
            fi
            value=$(theme_value kde-fondo-bloqueo)
            if [ -n "$value" ] && [ -n "$kwrite" ]; then
                if [ "$value" = - ]; then
                    "$kwrite" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image --delete
                else
                    "$kwrite" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$value"
                fi
            fi
            if [ "$(kde_color_scheme)" = TokyoNight ]; then
                value=$(theme_value kde-colores)
                run "No se pudieron restaurar los colores de Plasma" plasma-apply-colorscheme "${value:-BreezeLight}" \
                    && log_success "Colores de Plasma restaurados (${value:-BreezeLight})"
            else
                echo -e "  ${GREEN}✓ Plasma no usa Tokyo Night${NC}"
            fi
            if [ -n "$kwrite" ] && grep -qs '^DefaultProfile=TokyoNight.profile' "$HOME/.config/konsolerc"; then
                value=$(theme_value konsole-perfil)
                if [ -n "$value" ]; then
                    "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile "$value"
                else
                    "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile --delete
                fi
                log_success "Konsole vuelve a su perfil anterior"
            fi
            rm -f "$HOME/.local/share/color-schemes/TokyoNight.colors" \
                "$HOME/.local/share/konsole/TokyoNight.colorscheme" "$HOME/.local/share/konsole/TokyoNight.profile"
            ;;
        gnome)
            if grep -qs '^gnome-' "$THEME_BACKUP"; then
                for value in color-scheme:gnome-estilo gtk-theme:gnome-tema icon-theme:gnome-iconos; do
                    if [ -n "$(theme_value "${value#*:}")" ]; then
                        gsettings set org.gnome.desktop.interface "${value%%:*}" "$(theme_value "${value#*:}")"
                    fi
                done
                for value in picture-uri:gnome-fondo picture-uri-dark:gnome-fondo-oscuro; do
                    if [ -n "$(theme_value "${value#*:}")" ]; then
                        gsettings set org.gnome.desktop.background "${value%%:*}" "$(theme_value "${value#*:}")"
                    fi
                done
                value=$(theme_value gnome-terminal-perfil)
                [ -n "$value" ] && gsettings set org.gnome.Terminal.ProfilesList default "$value" 2>/dev/null
                log_success "Tema de GNOME restaurado"
            else
                echo -e "  ${GREEN}✓ El script no cambió el tema de GNOME${NC}"
            fi
            # Tema Tokyo Night: los enlaces de las apps nuevas de GNOME y el tema en ~/.themes
            local f
            for f in gtk.css gtk-dark.css assets; do
                if [ -L "$HOME/.config/gtk-4.0/$f" ] && [[ "$(readlink "$HOME/.config/gtk-4.0/$f")" == *Tokyonight* ]]; then
                    rm -f "$HOME/.config/gtk-4.0/$f"
                fi
                [ -e "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools" ] && ! [ -e "$HOME/.config/gtk-4.0/$f" ] \
                    && mv "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools" "$HOME/.config/gtk-4.0/$f"
            done
            if [ -f "$TOKYO_QT_ENV" ]; then
                rm -f "$TOKYO_QT_ENV"
                log_success "Las apps Qt vuelven a su aspecto anterior (desde el próximo inicio de sesión)"
            fi
            if compgen -G "$HOME/.themes/Tokyonight*" > /dev/null; then
                rm -rf -- "$HOME"/.themes/Tokyonight*
                log_success "Tema Tokyo Night quitado"
            fi
            ;;
        *) echo -e "  ${GREEN}✓ El script no cambia el tema de ${DESKTOP_NAME}${NC}" ;;
    esac
    rm -f "$THEME_BACKUP" "$HOME/.local/share/wallpapers/tokyo-night-ultimate-tools.svg"
}

# Quita el repositorio de Mozilla (Firefox .deb) y vuelve al Firefox de Ubuntu
restore_ubuntu_firefox() {
    sudo rm -f /etc/apt/sources.list.d/mozilla.list /etc/apt/preferences.d/mozilla \
        /etc/apt/keyrings/packages.mozilla.org.asc
    forget_installed firefox
    apt_update force
    # El paquete de Ubuntu instala el snap; los marcadores de ~/.mozilla se importan al abrirlo
    if installed_pkgs firefox | grep -qx firefox; then
        apt_install --allow-downgrades firefox && log_success "Firefox de Ubuntu reinstalado"
    fi
}

revert_changes() {
    clear
    echo -e "${RED}${BOLD}"
    box_title "║                ⏪ REVERTIR A DISTRIBUCIÓN ORIGINAL               ║"
    echo -e "${NC}"
    echo -e "${CYAN}🐧 Distribución detectada: ${FLAVOR_NAME} (${DESKTOP_NAME})${NC}"

    local removed_count=0 backports=false mozilla=false keep_firefox=false
    [ -f "$REMOVED_LIST" ] && removed_count=$(wc -l < "$REMOVED_LIST")
    grep -rqs 'kubuntu-ppa/backports' /etc/apt/sources.list /etc/apt/sources.list.d/ && backports=true
    [ -f /etc/apt/sources.list.d/mozilla.list ] && mozilla=true

    echo -e "\n${RED}📋 Esto hará:${NC}"
    $backports && echo -e "  • Quitar KDE Rolling Release (PPA backports) y volver Plasma a la versión oficial"
    echo -e "  • Desbloquear y reinstalar Snap y las apps snap que se quitaron"
    $mozilla && echo -e "  • Volver al Firefox de Ubuntu (se pregunta antes)"
    if [ -n "$FLAVOR_META" ]; then
        echo -e "  • Reinstalar ${FLAVOR_META} y todas las apps de ${FLAVOR_NAME}"
    fi
    [ "$removed_count" -gt 0 ] && echo -e "  • Reinstalar los $removed_count paquetes eliminados con este script"
    if has_desktop; then
        echo -e "  • Restaurar los accesos directos del escritorio y del panel"
        echo -e "  • Restaurar el tema del escritorio (si el script lo cambió)"
    fi
    echo -e "  • Volver a los valores de fábrica los ajustes del script (RAM, DNS, ZRAM, energía...)"
    echo -e "\n${YELLOW}ℹ No cambia el kernel (opción $(menu_n kernel)) ni el arranque (opción $(menu_n arranque)). Los programas que instaló${NC}"
    echo -e "${YELLOW}  el script se quitan desde la opción $(menu_n deshacer).${NC}"
    echo ""

    if ! confirm "${RED}⚠ ¿Revertir a la distribución original (${FLAVOR_NAME})?${NC}"; then
        return 0
    fi
    if $mozilla && ! confirm "${YELLOW}¿Volver al Firefox de Ubuntu (snap)? Si dices que no, sigues con el de Mozilla (.deb)${NC}"; then
        keep_firefox=true
    fi

    echo -e "${RED}[1/6] Repositorios...${NC}"
    if $backports; then
        run "No se pudo quitar el PPA backports" sudo add-apt-repository --remove -y ppa:kubuntu-ppa/backports
        apt_update force
        downgrade_orphaned_ppa_pkgs
    else
        echo -e "  ${GREEN}✓ KDE Rolling Release no está activo${NC}"
        apt_update
    fi

    echo -e "${RED}[2/6] Desbloqueando Snap...${NC}"
    # La ELIMINACIÓN NUCLEAR DE SNAP bloquea snapd; hay que desbloquearlo antes
    sudo apt-mark unhold snapd >> "$LOG_FILE" 2>&1
    sudo rm -f /etc/apt/preferences.d/nosnap.pref
    if $mozilla && ! $keep_firefox; then
        restore_ubuntu_firefox
    fi

    echo -e "${RED}[3/6] Reinstalando paquetes de ${FLAVOR_NAME}...${NC}"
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
    run "No se pudo iniciar snapd" sudo systemctl enable --now snapd.socket

    echo -e "${RED}[4/6] Reinstalando apps snap...${NC}"
    if $keep_firefox; then restore_removed_snaps firefox; else restore_removed_snaps; fi

    echo -e "${RED}[5/6] Restaurando escritorio...${NC}"
    if has_desktop; then
        restore_desktop_shortcuts
        restore_panel_launchers
        restore_theme
    else
        echo -e "  ${GREEN}✓ Sin escritorio: no hay accesos ni tema que restaurar${NC}"
    fi

    echo -e "${RED}[6/6] Restaurando ajustes y limpiando configuraciones...${NC}"
    restore_all_tweaks
    rm -rf ~/.config/alacritty
    rm -f "$HOME/.config/environment.d/90-mangohud.conf"

    echo ""
    echo -e "${GREEN}✓ ${FLAVOR_NAME} revertido a su estado original${NC}"
    echo -e "${YELLOW}⚠ Reinicia para completar${NC}"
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
        echo -e "  ${GREEN}✓ No hay apps snap que reinstalar${NC}"
        return 0
    fi
    command -v snap &> /dev/null || { log_warning "Snap no está instalado: no se reinstalan sus apps"; return 1; }
    sudo snap wait system seed.loaded >> "$LOG_FILE" 2>&1
    for name in "${wanted[@]}"; do
        read -r name mode <<< "$name"
        [[ "$skip" == *" $name "* ]] && continue
        if snap list "$name" &> /dev/null; then
            echo -e "  ${GREEN}✓ $name ya está instalado${NC}"
        elif sudo snap install "$name" ${mode:+--classic} >> "$LOG_FILE" 2>&1; then
            echo -e "  ${GREEN}✓ Reinstalado: $name${NC}"
        else
            failed+=("$name")
        fi
    done
    if [ ${#failed[@]} -gt 0 ]; then
        log_error "No se pudieron reinstalar los snaps: ${failed[*]}"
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
    echo -e "${CYAN}🔎 Snap en este sistema:${NC}"
    mapfile -t pkgs < <(installed_pkgs snapd gnome-software-plugin-snap snapd-xdg-open plasma-discover-backend-snap)
    if [ ${#pkgs[@]} -gt 0 ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} Paquetes del sistema: ${pkgs[*]}"
        if systemctl is-active --quiet snapd.service 2>/dev/null || systemctl is-active --quiet snapd.socket 2>/dev/null; then
            echo -e "  ${YELLOW}•${NC} Servicio snapd: ${GREEN}activo${NC}"
        else
            echo -e "  ${YELLOW}•${NC} Servicio snapd: detenido"
        fi
    else
        echo -e "  ${GREEN}✓${NC} El paquete snapd no está instalado"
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
        echo -e "  ${YELLOW}•${NC} Apps snap (${#apps[@]}): se anotan para poder reinstalarlas con la opción $(menu_n reinstalar_snap)"
        printf '      %s\n' "${apps[@]}"
    elif [ ${#pkgs[@]} -gt 0 ]; then
        echo -e "  ${GREEN}✓${NC} No hay apps snap instaladas"
    fi
    if [ ${#bases[@]} -gt 0 ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} Bases y bibliotecas snap (${#bases[@]}): ${bases[*]}"
    fi
    if [ -d /var/lib/snapd ] || [ -d /snap ]; then
        found=true
        echo -e "  ${YELLOW}•${NC} Espacio que ocupa: $(snap_space_mb) MB (/var/lib/snapd, /snap)"
    fi
    if [ -f /etc/apt/preferences.d/nosnap.pref ]; then
        echo -e "  ${GREEN}✓${NC} La reinstalación de snapd ya está bloqueada"
    fi
    if firefox_deb_installed; then
        echo -e "  ${GREEN}✓${NC} Firefox es .deb (no depende de Snap)"
    elif snap list firefox &> /dev/null; then
        echo -e "  ${YELLOW}•${NC} Firefox es snap: al quitar Snap se ofrece el .deb de Mozilla (se copian tus marcadores)"
    fi
    echo ""
    $found
}

do_snap_removal() {
    echo -e "${RED}☢️ Iniciando eliminación nuclear de Snap...${NC}\n"

    # Al borrar el snap se pierden marcadores y contraseñas: se copian antes a la ruta normal
    migrate_snap_profiles

    # Los snaps se eliminan mientras snapd sigue activo: sin el demonio 'snap remove' no funciona
    echo -e "${RED}[1/11] Eliminando paquetes snap de aplicaciones...${NC}"
    record_removed_snaps
    local snap_name
    for snap_name in $(snap list 2>/dev/null | awk 'NR>1 && $NF !~ /base|core|snapd/ {print $1}'); do
        if run "No se pudo eliminar el snap $snap_name" sudo snap remove --purge "$snap_name"; then
            echo -e "  ${GREEN}✓ $snap_name${NC}"
        fi
    done

    echo -e "${RED}[2/11] Eliminando snaps del sistema (bases y runtimes)...${NC}"
    # Se repite porque unas bases dependen de otras (p. ej. gtk-common-themes → core)
    local _
    for _ in 1 2 3; do
        for snap_name in $(snap list 2>/dev/null | awk 'NR>1 && $1 != "snapd" {print $1}'); do
            sudo snap remove --purge "$snap_name" >> "$LOG_FILE" 2>&1 && echo -e "  ${GREEN}✓ $snap_name${NC}"
        done
    done
    sudo snap remove --purge snapd >> "$LOG_FILE" 2>&1

    echo -e "${RED}[3/11] Deteniendo servicios snap...${NC}"
    sudo systemctl stop snapd.socket snapd.service >> "$LOG_FILE" 2>&1
    sudo systemctl disable snapd.socket snapd.service >> "$LOG_FILE" 2>&1

    echo -e "${RED}[4/11] Terminando procesos snap...${NC}"
    sudo pkill -x snapd 2>/dev/null

    echo -e "${RED}[5/11] Desmontando directorios loop...${NC}"
    for mnt in $(mount | grep -E 'snap|/snap/' | awk '{print $3}'); do
        sudo umount "$mnt" 2>/dev/null
    done

    echo -e "${RED}[6/11] Eliminando paquetes snapd...${NC}"
    local snap_pkgs
    mapfile -t snap_pkgs < <(installed_pkgs snapd gnome-software-plugin-snap snapd-xdg-open plasma-discover-backend-snap)
    if [ ${#snap_pkgs[@]} -gt 0 ]; then
        echo -e "  ${snap_pkgs[*]}"
        purge_and_record "${snap_pkgs[@]}"
    else
        echo -e "  ${GREEN}✓ No estaban instalados${NC}"
    fi
    run "Falló autoremove" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    echo -e "${RED}[7/11] Bloqueando reinstalación...${NC}"
    echo 'Package: snapd
Pin: release *
Pin-Priority: -1' | sudo tee /etc/apt/preferences.d/nosnap.pref > /dev/null

    echo -e "${RED}[8/11] Eliminando directorios de Snap...${NC}"
    sudo rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null
    sudo rm -rf /etc/systemd/system/snapd.* 2>/dev/null

    echo -e "${RED}[9/11] Eliminando configuraciones de usuario...${NC}"
    for user_home in /home/*; do
        if [ -d "$user_home" ]; then
            sudo rm -rf "$user_home/snap" "$user_home/.cache/snap" "$user_home/.config/snap" 2>/dev/null
        fi
    done
    sudo rm -rf ~/snap 2>/dev/null

    echo -e "${RED}[10/11] Eliminando binarios residuales...${NC}"
    sudo rm -rf /usr/bin/snap /usr/bin/snapctl /usr/lib/snapd 2>/dev/null

    echo -e "${RED}[11/11] Limpieza final...${NC}"
    run "Falló autoclean" sudo apt-get autoclean -y

}

nuclear_snap_removal() {
    clear
    echo -e "${RED}${BOLD}"
    box_title "║                    💥 ELIMINACIÓN NUCLEAR DE SNAP                ║"
    echo -e "${NC}"

    local before
    if ! snap_detect_report; then
        echo -e "${GREEN}✓ Snap no está instalado: no hay nada que eliminar${NC}"
        if [ ! -f /etc/apt/preferences.d/nosnap.pref ] && confirm "${BLUE}¿Bloquear que se instale snapd en el futuro?${NC}"; then
            printf 'Package: snapd\nPin: release *\nPin-Priority: -1\n' | sudo tee /etc/apt/preferences.d/nosnap.pref > /dev/null
            log_success "Reinstalación de snapd bloqueada (la opción $(menu_n reinstalar_snap) lo desbloquea)"
        fi
        pause
        return 0
    fi
    before=$(snap_space_mb)

    echo -e "${RED}${BOLD}⚠️ ⚠️ ⚠️  ADVERTENCIA  ⚠️ ⚠️ ⚠️${NC}"
    echo -e "${RED}Esta acción es IRREVERSIBLE y eliminará COMPLETAMENTE Snap${NC}\n"
    echo -e "${RED}📋 Lo que se eliminará:${NC}"
    echo -e "  • Todos los paquetes snap instalados"
    echo -e "  • El servicio snapd y su demonio"
    echo -e "  • Todos los directorios de Snap"
    echo -e "  • Configuraciones y cachés"
    echo ""

    if ! confirm "${RED}¿Estás ABSOLUTAMENTE seguro de eliminar Snap para siempre?${NC}"; then
        echo -e "${YELLOW}❌ Eliminación nuclear cancelada${NC}"
        pause
        return 1
    fi

    if ! confirm "${RED}ÚLTIMA ADVERTENCIA: ¿Confirmar eliminación TOTAL de Snap?${NC}"; then
        echo -e "${YELLOW}❌ Eliminación nuclear cancelada${NC}"
        pause
        return 1
    fi

    do_snap_removal

    if firefox_deb_installed; then
        echo -e "${GREEN}✓ Firefox ya es .deb: no depende de Snap${NC}"
    else
        echo -e "${CYAN}ℹ Sin Snap no queda Firefox. Puedes instalarlo como .deb del repositorio de Mozilla.${NC}"
        echo -e "${CYAN}  Si lo instalas y después no lo quieres: opción $(menu_n deshacer) → Quitar programas.${NC}"
        if confirm "${BLUE}¿Instalar Firefox .deb (repositorio oficial de Mozilla)?${NC}"; then
            install_firefox_deb
        fi
    fi
    echo ""
    echo -e "${CYAN}📋 Resultado:${NC}"
    if command -v snap &> /dev/null || installed_pkgs snapd | grep -qx snapd; then
        echo -e "  ${RED}✗ snapd sigue instalado (revisa $LOG_FILE)${NC}"
    else
        echo -e "  ${GREEN}✓ snapd quitado y bloqueado${NC}"
    fi
    [ -d /var/lib/snapd ] || [ -d /snap ] \
        && echo -e "  ${YELLOW}⚠ Quedaron carpetas de Snap${NC}" \
        || echo -e "  ${GREEN}✓ Carpetas de Snap borradas: ${before:-0} MB liberados${NC}"
    [ -s "$REMOVED_SNAPS" ] && echo -e "  ${GREEN}✓ Apps anotadas para reinstalar con la opción $(menu_n reinstalar_snap): $(cut -d' ' -f1 "$REMOVED_SNAPS" | tr '\n' ' ')${NC}"
    echo ""
    echo -e "${GREEN}✓ ¡ELIMINACIÓN NUCLEAR DE SNAP COMPLETADA!${NC}"
    echo -e "${YELLOW}⚠ Snap ha sido borrado y bloqueado (la opción $(menu_n reinstalar_snap) permite reinstalarlo)${NC}"
    pause
}

# ============================================================
# OPCIÓN 9: REINSTALAR SNAP (COLOR: VERDE)
# ============================================================

reinstall_snap() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "║                    🔄 REINSTALAR SNAP                            ║"
    echo -e "${NC}"

    echo -e "\n${YELLOW}⚠ Esta opción reinstalará Snap en el sistema${NC}\n"
    echo -e "${GREEN}📋 Lo que se reinstalará:${NC}"
    echo -e "  • snapd (servicio de Snap)"
    echo -e "  • ubuntu-advantage-tools (Ubuntu Pro)"
    echo -e "  • Directorios necesarios"
    echo ""

    if ! confirm "¿Reinstalar Snap?"; then
        return 0
    fi

    echo -e "${GREEN}🔄 Reinstalando Snap...${NC}\n"

    echo -e "${GREEN}[1/5] Eliminando bloqueos previos...${NC}"
    sudo apt-mark unhold snapd 2>/dev/null
    sudo rm -f /etc/apt/preferences.d/nosnap.pref 2>/dev/null

    echo -e "${GREEN}[2/5] Instalando snapd...${NC}"
    apt_update
    if ! apt_install snapd; then
        pause
        return 1
    fi

    echo -e "${GREEN}[3/5] Instalando Ubuntu Pro client...${NC}"
    apt_install ubuntu-advantage-tools

    echo -e "${GREEN}[4/5] Creando directorios necesarios...${NC}"
    sudo mkdir -p /snap /var/snap /var/lib/snapd

    echo -e "${GREEN}[5/5] Iniciando servicios...${NC}"
    run "No se pudo iniciar snapd" sudo systemctl enable --now snapd.socket snapd.service
    if [ -s "$REMOVED_SNAPS" ] && confirm "${GREEN}¿Reinstalar también las apps snap que se quitaron ($(wc -l < "$REMOVED_SNAPS"))?${NC}"; then
        restore_removed_snaps
    fi

    echo ""
    echo -e "${GREEN}✓ Snap reinstalado correctamente${NC}"
    echo -e "${BLUE}📦 Para instalar Firefox Snap: sudo snap install firefox${NC}"
    echo -e "${BLUE}🔑 Para Ubuntu Pro: sudo pro attach [token] (gratuito en ubuntu.com/pro/dashboard)${NC}"
    pause
}

# ============================================================
# OPCIÓN 19: REPARAR GRUB (COLOR: MAGENTA)
# ============================================================

# ------------------------------------------------------------
# Arranque en cualquier distribución: Ubuntu/Debian, Arch/Manjaro, Fedora y openSUSE.
# Todo lo de GRUB pasa por estas funciones, así el menú 19 sirve en todas.
# BOOT_ROOT vacío = el sistema que está corriendo; con una ruta = el sistema montado
# desde un Live USB (los comandos se ejecutan dentro de él con chroot).
# ------------------------------------------------------------

BOOT_ROOT=""
BOOT_FAMILY=""      # debian | arch | fedora | suse | otra
BOOT_DISTRO=""      # Nombre para mostrar (Ubuntu, Debian GNU/Linux, Arch Linux, Manjaro...)
BOOT_ID=""          # ID de os-release (ubuntu, debian, arch, manjaro, fedora...)
GRUB_PREFIX="grub"  # Fedora y openSUSE usan grub2-mkconfig, grub2-install...
GRUB_DIR="/boot/grub"
GRUB_CFG="/boot/grub/grub.cfg"
GRUB_REGEN=()       # Cómo se regenera el menú (update-grub o grub-mkconfig -o ...)
ESP_DIR="/boot/efi"  # Dónde está montada la partición EFI (/boot/efi, /efi o /boot)
EFI_ID="ubuntu"     # Carpeta de la distro dentro de EFI/ (ubuntu, debian, GRUB, manjaro, fedora...)

# Valor de /etc/os-release del sistema de arranque (el actual o el montado)
boot_os_value() {
    (. "$BOOT_ROOT/etc/os-release" 2>/dev/null && eval "echo \"\${$1:-}\"")
}

boot_has_cmd() {
    local d
    for d in /usr/sbin /usr/bin /sbin /bin; do
        [ -x "$BOOT_ROOT$d/$1" ] && return 0
    done
    return 1
}

# Ejecuta un comando como administrador en el sistema de arranque
on_target() {
    if [ -n "$BOOT_ROOT" ]; then
        sudo chroot "$BOOT_ROOT" "$@"
    else
        sudo "$@"
    fi
}

# Detecta la familia, los comandos de GRUB y la partición EFI. Uso: boot_detect [raíz]
boot_detect() {
    BOOT_ROOT="${1:-}"
    local like
    BOOT_ID=$(boot_os_value ID)
    like=" $BOOT_ID $(boot_os_value ID_LIKE) "
    BOOT_DISTRO=$(boot_os_value NAME)
    [ -n "$BOOT_DISTRO" ] || BOOT_DISTRO="Linux"
    # En Ubuntu, el sabor detectado es más preciso (Kubuntu también se llama "Ubuntu" en os-release)
    [ -z "$BOOT_ROOT" ] && [ -n "$FLAVOR_NAME" ] && [ "${BOOT_ONLY:-false}" = false ] && BOOT_DISTRO="$FLAVOR_NAME"
    case $like in
        *" ubuntu "*|*" debian "*) BOOT_FAMILY=debian ;;
        *" arch "*|*" archlinux "*|*" manjaro "*) BOOT_FAMILY=arch ;;
        *" fedora "*|*" rhel "*|*" centos "*) BOOT_FAMILY=fedora ;;
        *" suse "*|*" opensuse "*|*" sles "*) BOOT_FAMILY=suse ;;
        *) BOOT_FAMILY=otra ;;
    esac

    GRUB_PREFIX=grub
    if ! boot_has_cmd grub-mkconfig && boot_has_cmd grub2-mkconfig; then
        GRUB_PREFIX=grub2
    fi
    GRUB_DIR=/boot/grub
    [ "$GRUB_PREFIX" = grub2 ] && [ -d "$BOOT_ROOT/boot/grub2" ] && GRUB_DIR=/boot/grub2
    GRUB_CFG="$GRUB_DIR/grub.cfg"
    if boot_has_cmd update-grub; then
        GRUB_REGEN=(update-grub)
    else
        GRUB_REGEN=("$GRUB_PREFIX-mkconfig")
        # Fedora 38+: sin esta opción, los parámetros del kernel no llegan a las entradas BLS
        if [ "$BOOT_FAMILY" = fedora ] && on_target "$GRUB_PREFIX-mkconfig" --help 2>/dev/null | grep -q update-bls-cmdline; then
            GRUB_REGEN+=(--update-bls-cmdline)
        fi
        GRUB_REGEN+=(-o "$GRUB_CFG")
    fi

    ESP_DIR=$(boot_find_esp)
    EFI_ID=$(boot_find_efi_id)
}

# Punto de montaje de la partición EFI (FAT): primero el que dice fstab
boot_find_esp() {
    local mp
    for mp in /boot/efi /efi /boot; do
        if [ -n "$BOOT_ROOT" ]; then
            awk -v m="$mp" '$1 !~ /^#/ && $2 == m && $3 ~ /vfat|fat/ {f = 1} END {exit !f}' "$BOOT_ROOT/etc/fstab" 2>/dev/null \
                && { echo "$mp"; return; }
        elif [ "$(findmnt -no FSTYPE "$mp" 2>/dev/null)" = vfat ]; then
            echo "$mp"
            return
        fi
    done
    echo /boot/efi
}

# Carpeta de la distro dentro de EFI/: la que ya tiene GRUB, o la que usaría grub-install
boot_find_efi_id() {
    local id dir
    for id in "$BOOT_ID" $(boot_os_value ID_LIKE) ubuntu debian GRUB grub arch manjaro endeavouros fedora opensuse; do
        [ -n "$id" ] || continue
        dir=$(sudo find "$BOOT_ROOT$ESP_DIR/EFI" -maxdepth 1 -iname "$id" 2>/dev/null | head -n1)
        if [ -n "$dir" ] && sudo find "$dir" -maxdepth 1 \( -iname 'grubx64.efi' -o -iname 'shimx64.efi' \) 2>/dev/null | grep -q .; then
            basename "$dir"
            return
        fi
    done
    case $BOOT_FAMILY in
        debian) [ "$BOOT_ID" = debian ] && echo debian || echo ubuntu ;;
        arch) case $BOOT_ID in manjaro|endeavouros) echo "$BOOT_ID" ;; *) echo GRUB ;; esac ;;
        fedora) echo fedora ;;
        suse) echo opensuse ;;
        *) echo "${BOOT_ID:-GRUB}" ;;
    esac
}

# ¿Hay GRUB en este sistema? (Arch y EndeavourOS a veces usan systemd-boot)
grub_available() {
    boot_has_cmd "$GRUB_PREFIX-mkconfig" || boot_has_cmd update-grub
}

grub_required() {
    grub_available && return 0
    if on_target bootctl is-installed &> /dev/null; then
        log_warning "$(t '%s arranca con systemd-boot, no con GRUB: esta opción no aplica' "$BOOT_DISTRO")"
    else
        log_error "$(t 'GRUB no está instalado en %s' "$BOOT_DISTRO")"
    fi
    return 1
}

# Menú de GRUB con entradas BLS (Fedora): los kernels no están en grub.cfg
grub_uses_bls() {
    sudo grep -q '^[[:space:]]*blscfg' "$BOOT_ROOT$GRUB_CFG" 2>/dev/null
}

grub_update() { on_target "${GRUB_REGEN[@]}"; }
grub_set_default() { on_target "$GRUB_PREFIX-set-default" "$@"; }
grub_editenv_list() { on_target "$GRUB_PREFIX-editenv" "$GRUB_DIR/grubenv" list 2>/dev/null; }
grub_probe() { on_target "$GRUB_PREFIX-probe" "$@"; }

# Paquetes de GRUB de cada familia: uefi | bios
grub_packages() {
    case $BOOT_FAMILY:$1 in
        debian:uefi) echo grub-efi-amd64 grub-efi-amd64-signed shim-signed ;;
        debian:bios) echo grub-pc ;;
        arch:uefi) echo grub efibootmgr ;;
        arch:bios) echo grub ;;
        fedora:uefi) echo grub2-efi-x64 shim-x64 grub2-tools ;;
        fedora:bios) echo grub2-pc grub2-tools ;;
        suse:uefi) echo grub2-x86_64-efi shim ;;
        suse:bios) echo grub2-i386-pc ;;
    esac
}

boot_pkg_supported() {
    [ "$BOOT_FAMILY" != otra ] && return 0
    log_error "$(t 'No sé instalar paquetes en %s: hazlo con su gestor de paquetes' "$BOOT_DISTRO")"
    return 1
}

boot_pkg_installed() {
    case $BOOT_FAMILY in
        debian) installed_pkgs "$@" ;;
        arch) pacman -Qq "$@" 2>/dev/null ;;
        fedora|suse) rpm -q --qf '%{NAME}\n' "$@" 2>/dev/null | grep -v 'not installed' ;;
    esac
}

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

boot_pkg_remove() {
    boot_pkg_supported || return 1
    case $BOOT_FAMILY in
        debian) on_target env DEBIAN_FRONTEND=noninteractive apt-get purge -y "$@" ;;
        arch) on_target pacman -Rns --noconfirm "$@" ;;
        fedora) on_target dnf remove -y "$@" ;;
        suse) on_target zypper --non-interactive remove "$@" ;;
    esac
}

# Archivos de /etc/grub.d que instalan los paquetes: "paquete ruta" (aunque falten)
boot_grubd_owned() {
    case $BOOT_FAMILY in
        debian) dpkg-query -S '/etc/grub.d/*' 2>/dev/null | grep -v '^diversion' \
            | awk -F': ' '{n = split($1, p, ", "); for (i = 1; i <= n; i++) print p[i], $2}' ;;
        arch) pacman -Ql 2>/dev/null ;;
        fedora|suse) rpm -qa --filesbypkg 2>/dev/null ;;
    esac | awk '$2 ~ "^/etc/grub.d/[^/]+$" {print $1, $2}' | sort -u
}

# Instala GRUB en la partición EFI o en el disco (BIOS), según la distro
grub_install_uefi() {
    case $BOOT_FAMILY in
        # Fedora no usa grub2-install en UEFI: los archivos firmados vienen en los paquetes
        fedora) boot_pkg_reinstall shim-x64 grub2-efi-x64 ;;
        suse)
            if boot_has_cmd shim-install; then
                on_target shim-install --config-file="$GRUB_CFG"
            else
                on_target grub2-install --target=x86_64-efi --efi-directory="$ESP_DIR" --bootloader-id="$EFI_ID"
            fi ;;
        *)
            if [ "$BOOT_FAMILY" = arch ] && secure_boot_enabled 2>/dev/null; then
                log_warning "$(t 'Secure Boot está activo: el GRUB de %s no viene firmado y puede no arrancar' "$BOOT_DISTRO")"
                echo -e "${YELLOW}  $(t 'Desactiva Secure Boot en la BIOS, o firma GRUB (por ejemplo con sbctl).')${NC}"
            fi
            on_target "$GRUB_PREFIX-install" --target=x86_64-efi --efi-directory="$ESP_DIR" \
                --bootloader-id="$EFI_ID" --recheck ;;
    esac
}

grub_install_bios() {
    on_target "$GRUB_PREFIX-install" --target=i386-pc --recheck "$1"
}

# Nombre de la sesión Live: Ubuntu (casper), Debian (live), Arch, Manjaro y Fedora
is_live_session() {
    local cmdline
    # Dentro del sistema del disco montado desde el Live (live_chroot_run): se trabaja como si estuviera arrancado
    [ "${UT_EN_CHROOT:-}" = 1 ] && return 1
    cmdline=$(cat /proc/cmdline 2>/dev/null)
    [[ "$cmdline" == *boot=casper* || "$cmdline" == *boot=live* || "$cmdline" == *archisobasedir* \
        || "$cmdline" == *misobasedir* || "$cmdline" == *rd.live.image* ]] && return 0
    [ -d /cdrom/casper ] || [ -d /run/archiso ] || [ "$(findmnt -no FSTYPE / 2>/dev/null)" = overlay ]
}


# ¿La opción N del menú de arranque sirve en este equipo? (usa BOOT_LIVE, BOOT_UEFI y BOOT_GRUB)
# Los números no cambian aunque se oculten opciones: la tarjeta de rescate y las guías los usan.
boot_option_ok() {
    # Live USB con un sistema encontrado en el disco: se entra a ese sistema y la opción corre ahí
    if $BOOT_LIVE && [ -n "${BOOT_LIVE_SYSTEMS:-}" ]; then
        case $1 in 1|2|3|5|6|7|9|10|11|16|17|18) return 0 ;; esac
    fi
    case $1 in
        1|12|13|14|15) return 0 ;;
        5) $BOOT_UEFI && ! $BOOT_LIVE ;;
        8) $BOOT_UEFI ;;
        11) $BOOT_UEFI && ! $BOOT_LIVE ;;
        4) $BOOT_GRUB && ! $BOOT_LIVE && ! $BOOT_UEFI ;;
        17) $BOOT_GRUB && ! $BOOT_LIVE && $BOOT_UEFI ;;
        2|3|6|7|9|16|10) $BOOT_GRUB && ! $BOOT_LIVE ;;
        18) ! $BOOT_LIVE ;;
        *) return 1 ;;
    esac
}

# Por qué una opción no aparece (para quien escribe su número igual)
boot_option_reason() {
    if $BOOT_LIVE; then
        echo "$(t 'en un Live USB se repara con la opción 12 (las demás son para el sistema ya arrancado)')"
    elif [ "$1" = 4 ] && $BOOT_UEFI; then
        echo "$(t 'este equipo arranca en modo UEFI: GRUB va en la partición EFI (usa la 2 o la 3)')"
    elif [ "$1" = 5 ] || [ "$1" = 8 ] || [ "$1" = 17 ] || [ "$1" = 11 ] && ! $BOOT_UEFI; then
        echo "$(t 'este equipo arranca en modo BIOS (Legacy): no tiene partición EFI ni entradas UEFI')"
    else
        echo "$(t '%s no usa GRUB (¿systemd-boot?)' "$BOOT_DISTRO")"
    fi
}

# Imprime una opción solo si sirve en este equipo
boot_option() {
    # Las que no sirven en este equipo se muestran en gris (así los números no saltan)
    if ! boot_option_ok "$1"; then
        printf "  \033[2m%2s) %s  (%s)\033[0m\n" "$1" "${2%% - *}" "$(t 'no aplica en este equipo')"
        return 0
    fi
    printf "  ${PURPLE}%2s)${NC} %s\n" "$1" "$2"
    [ -n "${3:-}" ] && echo -e "         $3"
    return 0
}

# Imprime el título de una sección solo si alguna de sus opciones se muestra
boot_section() {
    echo -e "\n${PURPLE}$1${NC}"
}

grub_repair_menu() {
    # Desde el Live (live_chroot_run) se entra con una opción ya elegida: se hace esa y se vuelve
    # al menú del Live, sin mostrar otro menú de arranque adentro (si no, había que salir dos veces con 0)
    local once=false
    boot_detect
    while true; do
        $once && return 0
        BOOT_LIVE=false BOOT_UEFI=false BOOT_GRUB=false
        is_live_session && BOOT_LIVE=true
        [ -d /sys/firmware/efi ] && BOOT_UEFI=true
        grub_available && BOOT_GRUB=true

        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "$(box_line "🔧 $(t 'ARRANQUE: GRUB Y EFI')")"
        echo -e "${NC}"

        # Qué se detectó: así se entiende por qué hay opciones que no aparecen
        if $BOOT_LIVE; then
            echo -e "${GREEN}💿 $(t 'Live USB · modo %s' "$($BOOT_UEFI && echo UEFI || echo "BIOS (Legacy)")")${NC}"
            # Sistemas instalados en el disco (se busca una sola vez)
            if [ -z "${BOOT_LIVE_SYSTEMS+x}" ]; then
                echo -ne "${CYAN}🔎 $(t 'Buscando el sistema instalado en el disco...')${NC}\r"
                BOOT_LIVE_SYSTEMS=$(linux_partitions | awk -F'|' '$5 == "sistema" {print $1 "|" $6}')
                echo -ne "\033[2K"
            fi
            if [ -n "$BOOT_LIVE_SYSTEMS" ]; then
                while IFS='|' read -r _dev _name; do
                    echo -e "${GREEN}🐧 $(t 'En el disco:') ${BOLD}$_name${NC}${GREEN} ($_dev)${NC}"
                done <<< "$BOOT_LIVE_SYSTEMS"
                echo -e "${GREEN}${BOLD}   👉 $(t 'Opción 12: repara su arranque automáticamente (monta todo, reinstala GRUB y el orden UEFI)')${NC}"
                echo -e "${GREEN}   $(t 'Las demás opciones también funcionan: entran a ese sistema y se aplican ahí')${NC}"
            else
                echo -e "${YELLOW}⚠ $(t 'No se encontró un sistema Linux instalado en los discos (opción 12 para ver las particiones)')${NC}"
            fi
        else
            [ "${UT_EN_CHROOT:-}" = 1 ] && echo -e "${GREEN}${BOLD}💿 $(t 'Desde el Live USB, trabajando sobre el sistema del disco: %s' "${UT_LIVE_NOMBRE:-$BOOT_DISTRO}")${NC}"
            echo -e "${CYAN}🐧 $BOOT_DISTRO · $(t 'modo %s' "$($BOOT_UEFI && t 'UEFI (EFI en %s)' "$ESP_DIR" || echo "BIOS (Legacy)")")${NC}"
            if $BOOT_GRUB; then
                echo -e "${CYAN}   $(t 'GRUB: menú en %s · se regenera con %s' "$GRUB_CFG" "${GRUB_REGEN[0]}")${NC}"
            else
                echo -e "${YELLOW}⚠ $(t 'GRUB no está instalado (¿usas systemd-boot?): solo se muestra lo que sirve igual')${NC}"
            fi
        fi
        echo -e "${CYAN}ℹ $(t 'Las opciones en gris no se pueden usar en este equipo (elígelas para ver por qué)')${NC}"

        boot_section "🔍 $(t 'Diagnóstico:')" 1
        boot_option 1 "📊 $(t 'DIAGNÓSTICO - Estado del arranque (y guardar un informe)')"
        boot_section "🔧 $(t 'Reparar (con el sistema arrancado):')" 2 3 4 5
        boot_option 2 "🔧 $(t 'REPARACIÓN RÁPIDA - Reinstalar GRUB y regenerar el menú')"
        if $BOOT_UEFI; then
            boot_option 3 "🧰 $(t 'REPARACIÓN COMPLETA - EFI + paquetes de GRUB + reinstalación + orden UEFI')"
        else
            boot_option 3 "🧰 $(t 'REPARACIÓN COMPLETA - Paquetes de GRUB + reinstalación en el disco + menú')"
        fi
        boot_option 4 "💿 $(t 'INSTALAR GRUB EN OTRO DISCO - Elegir en qué disco va el arranque')"
        boot_option 5 "🩺 $(t 'PARTICIÓN EFI - Verificar, reparar y ver espacio libre')"
        boot_section "🎨 $(t 'Configurar el menú de arranque:')" 6 7 8 9 10 11
        boot_option 6 "📂 $(t 'SISTEMA POR DEFECTO - Qué arranca solo y cuánto espera el menú')"
        boot_option 7 "🪟 $(t 'OTROS SISTEMAS - Detectar Windows y otras distros')"
        boot_option 8 "🔢 $(t 'ORDEN DE ARRANQUE UEFI - Qué arranca primero / solo la próxima vez')"
        boot_option 9 "🎨 $(t 'PERSONALIZAR MENÚ - Ocultar entradas, orden, colores, fondo, parámetros')"
        if boot_verbose_active; then
            boot_option 10 "🐞 $(t 'ARRANQUE DETALLADO (verbose) - Activado: elige para restaurar la pantalla de carga')"
        else
            boot_option 10 "🐞 $(t 'ARRANQUE DETALLADO (verbose) - Quitar la pantalla de carga (splash) para ver errores')"
        fi
        boot_option 11 "🧹 $(t 'LIMPIAR EL MENÚ DE ARRANQUE DE LA BIOS (%s) - Quitar entradas de sistemas que ya no están' "$(boot_menu_key --texto)")"
        boot_section "🚑 $(t 'Cuando el sistema NO arranca:')" 12 13 14 15
        if $BOOT_LIVE; then
            boot_option 12 "🚑 $(t 'REPARAR EL SISTEMA DEL DISCO - Automático (chroot)')"
        else
            boot_option 12 "🚑 $(t 'REPARAR DESDE LIVE USB - Automático (chroot): se usa desde el USB')"
        fi
        boot_option 13 "📖 $(t 'GUÍA '\''grub>'\'' - Arrancar a mano desde el prompt de GRUB')"
        boot_option 14 "📖 $(t 'GUÍA '\''grub rescue>'\'' - Recuperar el menú de GRUB')"
        boot_option 15 "📖 $(t 'GUÍA LIVE USB - Reparación manual con comandos')"
        boot_section "🛟 $(t 'Prepárate ANTES de que falle (con el sistema funcionando):')" 16 17
        boot_option 16 "🪪 $(t 'TARJETA DE RESCATE - Los comandos exactos de TU PC para '\''grub>'\'' y')" \
            "$(t ''\''grub rescue>'\'', para fotografiar y copiar al USB junto con el script')"
        boot_option 17 "🛟 $(t 'ARRANQUE DE RESPALDO UEFI - Que la PC arranque aunque la BIOS')" \
            "$(t 'pierda la entrada de tu sistema (actualización de BIOS, reseteo...)')"
        boot_section "🖥 $(t 'Pantalla negra o trabada al arrancar (driver de video):')" 18
        boot_option 18 "🖥 $(t 'VIDEO - Modo seguro (nomodeset), recompilar o quitar el driver de NVIDIA')"
        if [ "${UT_EN_CHROOT:-}" = 1 ]; then
            echo -e "\n  ${PURPLE} 0)${NC} 🔙 $(t 'Volver al Live USB (se desmonta el sistema del disco)')"
        else
            echo -e "\n  ${PURPLE} 0)${NC} 🔙 $(t 'Volver al menú principal')"
        fi
        echo ""
        # Desde el Live se entra con la opción ya elegida
        if [ -n "${UT_ARRANQUE_OPCION:-}" ]; then
            grub_option=$UT_ARRANQUE_OPCION
            unset UT_ARRANQUE_OPCION
            [ "${UT_EN_CHROOT:-}" = 1 ] && once=true
        else
            read -r -p "📌 $(t 'Opción:') " grub_option
        fi

        if $BOOT_LIVE && [ -n "${BOOT_LIVE_SYSTEMS:-}" ] && [[ " 1 2 3 5 6 7 9 10 11 16 17 18 " == *" $grub_option "* ]]; then
            submenu_run live_chroot_run "$grub_option"
            continue
        fi

        if [[ "$grub_option" =~ ^[0-9]+$ ]] && [ "$grub_option" -ge 1 ] && [ "$grub_option" -le 18 ] \
            && ! boot_option_ok "$grub_option"; then
            echo -e "${YELLOW}ℹ $(t 'La opción %s no aplica: %s' "$grub_option" "$(boot_option_reason "$grub_option")")${NC}"
            sleep 3
            continue
        fi
        case $grub_option in
            1) submenu_run grub_diagnostic ;;
            2) submenu_run grub_normal_repair ;;
            3) submenu_run grub_full_repair; menu_pause ;;
            4) submenu_run grub_reinstall_to_disk ;;
            5) submenu_run esp_check_repair; menu_pause ;;
            6) submenu_run grub_default_entry_menu; menu_pause ;;
            7) submenu_run grub_os_prober_toggle; menu_pause ;;
            8) submenu_run uefi_boot_order_menu; menu_pause ;;
            9) submenu_run grub_customize_menu ;;
            12) submenu_run grub_live_repair ;;
            13) submenu_run grub_prompt_guide ;;
            14) submenu_run grub_rescue_guide ;;
            15) submenu_run grub_live_guide ;;
            16) submenu_run rescue_card_menu ;;
            17) submenu_run uefi_fallback_menu ;;
            10) submenu_run boot_verbose_menu; menu_pause ;;
            11) submenu_run uefi_cleanup_menu; menu_pause ;;
            18) submenu_run boot_video_menu; menu_pause ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1 ;;
        esac
    done
}

# Informe del arranque en texto plano (se muestra y se guarda para compartirlo)
boot_report() {
    echo "== $(t 'Fecha: %s' "$(date '+%Y-%m-%d %H:%M')")"
    echo "== $(t 'Sistema: %s · kernel en uso %s' "$(os_release_value PRETTY_NAME)" "$(uname -r)")"
    echo "   $(t 'Familia: %s · GRUB: %s-* · menú: %s · regenerar: %s' "$BOOT_FAMILY" "$GRUB_PREFIX" "$GRUB_CFG" "${GRUB_REGEN[*]}")"
    echo ""
    echo "== $(t 'MODO DE ARRANQUE')"
    if [ -d /sys/firmware/efi ]; then
        echo "  $(t 'UEFI · Secure Boot: %s' "$(secure_boot_enabled && echo activado || echo desactivado)")"
    else
        echo "  $(t 'BIOS (Legacy)')"
    fi
    echo ""
    echo "== $(t 'DISCOS Y PARTICIONES')"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS 2>/dev/null | grep -v loop | sed 's/^/  /'
    echo ""
    echo "== $(t 'ESPACIO EN /boot')"
    df -h /boot 2>/dev/null | sed 's/^/  /'
    echo ""
    echo "== $(t 'KERNELS INSTALADOS')"
    ls /boot/vmlinuz-* 2>/dev/null | sed 's|^/boot/vmlinuz-|  |' | sort -V
    echo ""
    echo "== GRUB"
    if command -v "$GRUB_PREFIX-install" &> /dev/null; then
        echo "  $("$GRUB_PREFIX-install" --version 2>/dev/null | head -1)"
        grub_uses_bls && echo "  $(t 'Entradas de kernels en formato BLS (/boot/loader/entries)')"
    elif bootctl is-installed &> /dev/null; then
        echo "  ✗ $(t 'GRUB no está instalado: el sistema usa systemd-boot')"
    else
        echo "  ✗ $(t 'GRUB NO está instalado')"
    fi
    grep -E '^GRUB_(DEFAULT|TIMEOUT|TIMEOUT_STYLE|SAVEDEFAULT|DISABLE_OS_PROBER|DISABLE_RECOVERY|CMDLINE_LINUX_DEFAULT|GFXMODE|BACKGROUND)=' \
        /etc/default/grub 2>/dev/null | sed 's/^/  /'
    echo "  $(t 'Entrada guardada: %s' "$(grub_editenv_list | sed -n 's/^saved_entry=//p')")"
    if grub_default_is_windows; then
        echo "  ⚠ $(t 'GRUB ARRANCA WINDOWS POR DEFECTO: si el menú pasa rápido parece que la PC va directo a Windows')"
        echo "    $(t 'Se arregla en el menú de arranque → 6 (sistema por defecto)')"
    fi
    [ -d /etc/grub.d/proxifiedScripts ] && echo "  ⚠ $(t 'Configuración modificada por Grub Customizer')"
    echo ""
    echo "== $(t 'MENÚ DE ARRANQUE')"
    grub_menu_entries | cut -d'|' -f2 | sed 's/^/  • /'
    if [ -d /sys/firmware/efi ]; then
        echo ""
        echo "== $(t 'ENTRADAS UEFI')"
        LC_ALL=C efibootmgr 2>/dev/null | sed 's/\t.*//; s/^/  /'
        if [ -n "$(uefi_windows_first)" ]; then
            echo "  ⚠ $(t 'WINDOWS ESTÁ PRIMERO en el orden de arranque de la placa: sin tocar nada arranca Windows')"
            echo "    $(t 'Se arregla en el menú de arranque → 8 (orden UEFI). Windows suele volver a ponerse primero')"
            echo "    $(t 'al actualizarse: en la BIOS, Boot Option #1 = tu sistema lo deja fijo')"
        fi
        echo ""
        echo "== $(t 'PARTICIÓN EFI')"
        if findmnt "$ESP_DIR" > /dev/null 2>&1; then
            df -h "$ESP_DIR" | sed 's/^/  /'
            echo "  $(t 'Carpetas: %s(la de esta distro: %s)' "$(sudo ls "$ESP_DIR/EFI" 2>/dev/null | tr '\n' ' ')" "$EFI_ID")"
        else
            echo "  ✗ $(t 'No hay partición EFI montada (en /boot/efi, /efi ni /boot)')"
        fi
    fi
}

# ¿La placa arranca primero Windows, habiendo una entrada de este sistema? Muestra el número de esa entrada
uefi_windows_first() {
    local out first
    [ -d /sys/firmware/efi ] && command -v efibootmgr &> /dev/null || return 0
    out=$(LC_ALL=C sudo efibootmgr -v 2>/dev/null) || return 0
    first=$(sed -n 's/^BootOrder: \([0-9A-Fa-f]\{4\}\).*/\1/p' <<< "$out")
    [ -n "$first" ] && grep -qiE "^Boot$first\*? +Windows Boot Manager" <<< "$out" || return 0
    grep -iE "^Boot[0-9A-Fa-f]{4}\*.*\\\\EFI\\\\$EFI_ID\\\\" <<< "$out" | head -n1 | cut -c5-8
}

# Pone la entrada $1 primera en el orden de arranque UEFI (el resto queda en el mismo orden)
uefi_put_first() {
    local id="$1" order rest
    order=$(LC_ALL=C sudo efibootmgr 2>/dev/null | sed -n 's/^BootOrder: //p')
    rest=$(tr ',' '\n' <<< "$order" | grep -vix "$id" | paste -sd, -)
    run "No se pudo cambiar el orden de arranque" sudo efibootmgr -o "$id${rest:+,$rest}"
}

# ¿GRUB arranca solo Windows? (GRUB_DEFAULT apunta a su entrada, o es "saved" y lo último fue Windows)
grub_default_is_windows() {
    local def
    def=$(grep -h '^GRUB_DEFAULT=' "$BOOT_ROOT/etc/default/grub" "$BOOT_ROOT"/etc/default/grub.d/*.cfg 2>/dev/null | tail -n1)
    def=${def#GRUB_DEFAULT=}; def=${def//\"/}; def=${def//\'/}
    [ "$def" = saved ] && def=$(grub_editenv_list | sed -n 's/^saved_entry=//p')
    [[ "$def" == *osprober* || "$def" == *[Ww]indows* || "$def" == *Microsoft* ]]
}

grub_diagnostic() {
    grub_guide_header "📊 $(t 'DIAGNÓSTICO DEL ARRANQUE')"
    local report="$HOME/diagnostico-arranque.txt"
    boot_report | tee "$report"
    echo -e "\n${GREEN}💾 $(t 'Informe guardado en: %s' "$report")${NC}"
    echo -e "${YELLOW}   ($(t 'sirve para pedir ayuda: compártelo si algo no arranca)')${NC}"
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

grub_normal_repair() {
    grub_guide_header "🔧 $(t 'REPARACIÓN RÁPIDA DE GRUB')"
    echo -e "${PURPLE}$(t 'Reinstala GRUB y regenera el menú. Si no alcanza, usa la REPARACIÓN COMPLETA (3).')${NC}\n"
    if ! confirm "${PURPLE}$(t '¿Reparar GRUB ahora?')${NC}"; then
        return 0
    fi

    local ok=true
    if [ -d /sys/firmware/efi ]; then
        echo -e "${PURPLE}🔄 $(t 'Reparando GRUB en modo UEFI (partición EFI en %s, carpeta %s)...' "$ESP_DIR" "$EFI_ID")${NC}"
        if ! findmnt "$ESP_DIR" > /dev/null 2>&1; then
            log_error "$(t 'La partición EFI no está montada (revisa la opción 5)')"
            ok=false
        else
            run_visible "Falló la instalación de GRUB" grub_install_uefi || ok=false
        fi
    else
        local root_dev boot_disk
        root_dev=$(findmnt -no SOURCE /)
        # Sube por la jerarquía (LVM/LUKS/partición) hasta el disco físico
        boot_disk=$(lsblk -rnso NAME,TYPE "$root_dev" 2>/dev/null | awk '$2 == "disk" {print $1; exit}')
        if [ -z "$boot_disk" ]; then
            log_error "$(t 'No se pudo detectar el disco del sistema; usa la opción 4')"
            ok=false
        else
            echo -e "${PURPLE}🔄 $(t 'Reparando GRUB en modo BIOS (disco: /dev/%s)...' "$boot_disk")${NC}"
            run_visible "Falló la instalación de GRUB" grub_install_bios "/dev/$boot_disk" || ok=false
        fi
    fi

    echo -e "${PURPLE}🔄 $(t 'Regenerando configuración (%s)...' "${GRUB_REGEN[*]}")${NC}"
    run_visible "No se pudo regenerar el menú" grub_update || ok=false

    if $ok; then
        log_success "$(t 'GRUB reparado correctamente')"
    else
        log_error "$(t 'La reparación tuvo errores: prueba la REPARACIÓN COMPLETA (opción 3)')"
    fi
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

grub_reinstall_to_disk() {
    grub_guide_header "💿 $(t 'INSTALAR GRUB EN OTRO DISCO')"
    if [ -d /sys/firmware/efi ]; then
        echo -e "${YELLOW}ℹ $(t 'Este equipo arranca en modo UEFI: GRUB no se instala en un disco sino en la')${NC}"
        echo -e "${YELLOW}  $(t 'partición EFI. Usa la REPARACIÓN RÁPIDA (2) o la COMPLETA (3).')${NC}"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
        read -r
        return 0
    fi

    echo -e "${PURPLE}[*] $(t 'Discos disponibles:')${NC}"
    lsblk -dpno NAME,SIZE,MODEL 2>/dev/null | grep -v "loop" | sed 's/^/  /'
    echo ""
    echo -e "  ${PURPLE}0)${NC} 🔙 $(t 'Volver (o Enter)')"
    read -r -p "📌 $(t 'Disco (ej: /dev/sda; el DISCO, no una partición como /dev/sda1):') " target_disk
    if [ -z "$target_disk" ] || [ "$target_disk" = 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"
        return 0
    fi

    if [ ! -b "$target_disk" ] || [ "$(lsblk -dno TYPE "$target_disk" 2>/dev/null)" != "disk" ]; then
        log_error "$(t '%s no es un disco' "$target_disk")"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
        read -r
        return 1
    fi

    echo -e "\n${RED}⚠ $(t 'Esto instalará GRUB en %s' "$target_disk")${NC}"
    if ! confirm "${PURPLE}$(t '¿Confirmar?')${NC}"; then
        return 0
    fi

    if run_visible "Falló la instalación de GRUB" grub_install_bios "$target_disk" \
        && run_visible "No se pudo regenerar el menú" grub_update; then
        log_success "$(t 'GRUB instalado en %s' "$target_disk")"
    fi
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

grub_guide_header() {
    clear
    echo -e "${PURPLE}${BOLD}"
    # Relleno según el ancho en pantalla: cada título empieza con un emoji, que ocupa 2 columnas
    local LC_ALL=C.UTF-8   # para contar letras y no bytes, sea cual sea el idioma del sistema
    local pad=$(( 46 - ${#1} - 1 ))
    [ "$pad" -lt 0 ] && pad=0
    local line
    printf -v line "║                    %s%*s║" "$1" "$pad" ""
    box_title "$line"
    echo -e "${NC}"
}

# Comandos calculados para esta PC (si el script corre en el sistema instalado)
guide_my_commands() {
    is_live_session && return 1
    rescue_card_collect 2>/dev/null && $rc_ok && ! $rc_crypt || return 1
    echo -e "${GREEN}${BOLD}⭐ $(t 'TUS COMANDOS (calculados para esta PC)')${NC}"
    case $1 in
        prompt)
            echo -e "${GREEN}  $(t 'Escribe estas líneas en '\''grub>'\'' y aparece el menú de siempre:')${NC}"
            $rc_lvm && echo -e "${CYAN}    insmod lvm${NC}"
            echo -e "${CYAN}    search --no-floppy --fs-uuid --set=root $rc_uuid"
            echo -e "    configfile $rc_grubpath/grub.cfg${NC}"
            echo -e "${GREEN}  $(t 'O, para arrancar directo sin menú:')${NC}"
            echo -e "${CYAN}    search --no-floppy --fs-uuid --set=root $rc_uuid"
            echo -e "    linux $rc_kernel $rc_root ro"
            echo -e "    initrd $rc_initrd"
            echo -e "    boot${NC}"
            ;;
        rescue)
            echo -e "${GREEN}  $(t 'Escribe estas 4 líneas en '\''grub rescue>'\'':')${NC}"
            echo -e "${CYAN}    set prefix=($rc_drive)$rc_grubpath"
            echo -e "    set root=($rc_drive)"
            echo -e "    insmod normal"
            echo -e "    normal${NC}"
            $rc_approx && echo -e "${YELLOW}  ($(t 'el número de disco es calculado: si falla, prueba hd0, hd1, hd2...)')${NC}"
            ;;
    esac
    echo -e "${YELLOW}  📷 $(t 'Sácales una foto, o guarda la tarjeta completa con la opción 16 (también al USB).')${NC}"
    echo -e "${YELLOW}  $(t 'Si ya estás frente a '\''grub>'\'' en otra PC o no tienes la foto, sigue la guía de abajo.')${NC}\n"
}

grub_prompt_guide() {
    grub_guide_header "📖 $(t 'ARRANQUE MANUAL DESDE '\''grub>'\''')"
    echo -e "Si al encender aparece ${BOLD}grub>${NC}, GRUB funciona pero no encuentra su menú."
    echo -e "$(t 'Desde ahí se puede arrancar escribiendo unos comandos.') ${BOLD}TAB${NC} $(t 'autocompleta.')\n"
    guide_my_commands prompt
    cat << 'EOF'
CAMINO RÁPIDO: QUE GRUB BUSQUE SOLO DÓNDE ESTÁ TU SISTEMA
  Escribe estas 2 líneas. La primera busca la partición que tiene el menú:
    search --no-floppy --file --set=root /boot/grub/grub.cfg
    configfile /boot/grub/grub.cfg
  • Si aparece el menú de siempre: elige tu sistema y ve al PASO FINAL.
  • Si dice "no such device": puede que /boot esté en su propia partición
    que uses btrfs o una distro con "grub2". Prueba cambiando /boot/grub/grub.cfg
    (en las 2 líneas) por:
        /grub/grub.cfg              (/boot en partición aparte)
        /@/boot/grub/grub.cfg       (btrfs, como Ubuntu o Fedora)
        /boot/grub2/grub.cfg        (Fedora, openSUSE)
  • Si tienes DOS Linux instalados, puede encontrar el otro primero:
    usa el CAMINO MANUAL.

CAMINO MANUAL: BUSCAR LA PARTICIÓN A MANO
  1. Lista los discos y particiones:
        ls
     Verás algo como: (hd0) (hd0,gpt1) (hd0,gpt2) ...  (o msdos1, msdos2)
  2. Mira cada una hasta encontrar la de tu sistema (muestra boot/, etc/, home/...):
        ls (hd0,gpt2)/
     Con "ls (hd0,gpt2)" (sin la barra) GRUB dice el tipo (ext*) y el tamaño.
  3. Arranca con ella (cambia hd0,gpt2 por la tuya):
        set root=(hd0,gpt2)
        linux /boot/vmlinuz root=/dev/sda2 ro
        initrd /boot/initrd.img
        boot
     • Los nombres del kernel cambian según la distro (TAB los autocompleta):
         Ubuntu y Debian:  /boot/vmlinuz           /boot/initrd.img
         Arch y Manjaro:   /boot/vmlinuz-linux     /boot/initramfs-linux.img
                           (en Manjaro: vmlinuz-6.x-x86_64 e initramfs-6.x-x86_64.img)
         Fedora:           /boot/vmlinuz-<versión> /boot/initramfs-<versión>.img
     • root= usa el nombre de LINUX, no el de GRUB: (hd0,gpt2) suele ser
       /dev/sda2 (SATA) o /dev/nvme0n1p2 (NVMe). Si te equivocas, verás
       "(initramfs)": reinicia y prueba con el otro nombre.
     • Con /boot en partición aparte: usa esa partición y quita "/boot":
       linux /vmlinuz ...  e  initrd /initrd.img

PASO FINAL: YA DENTRO DEL SISTEMA (repararlo de forma permanente)
  Ejecuta este script → ARRANQUE → 2 (REPARACIÓN RÁPIDA) o → 3 (COMPLETA).
EOF
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

grub_rescue_guide() {
    grub_guide_header "🆘 $(t 'GUÍA PARA '\''grub rescue>'\''')"
    echo -e "${BOLD}grub rescue>${NC} significa que GRUB arrancó pero no encuentra ni sus propios"
    echo -e "$(t 'archivos. Es un modo muy limitado: solo existen') ${BOLD}ls${NC}, ${BOLD}set${NC} e ${BOLD}insmod${NC}"
    echo -e "($(t 'no puede buscar solo). Hay que decirle dónde está su carpeta.')\n"
    guide_my_commands rescue
    cat << 'EOF'
PASO 1: VER LAS PARTICIONES
    ls
  Verás algo como: (hd0) (hd0,gpt1) (hd0,gpt2) (hd0,gpt3)

PASO 2: ENCONTRAR LA QUE TIENE GRUB
  Prueba cada una hasta que una muestre archivos (grub.cfg, fonts, x86_64-efi...):
    ls (hd0,gpt2)/boot/grub
  • "unknown filesystem": esa no es (suele ser la EFI o la de Windows), sigue.
  • /boot en partición aparte:  ls (hd0,gpt3)/grub
  • btrfs:                       ls (hd0,gpt2)/@/boot/grub
  • Fedora, openSUSE:            ls (hd0,gpt2)/boot/grub2

PASO 3: CARGAR GRUB (cambia hd0,gpt2 y la ruta por las que encontraste)
    set prefix=(hd0,gpt2)/boot/grub
    set root=(hd0,gpt2)
    insmod normal
    normal
  Aparece el menú de siempre (o "grub>": entonces sigue la guía 11).

PASO 4: YA DENTRO DEL SISTEMA
  Ejecuta este script → ARRANQUE → 2 (REPARACIÓN RÁPIDA) o → 3 (COMPLETA).

SI "insmod normal" FALLA
  Los archivos de GRUB están dañados: arranca desde un USB de tu distribución
  y usa la opción 12 (reparación automática desde Live USB).
EOF
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

grub_live_guide() {
    grub_guide_header "📖 $(t 'REPARACIÓN MANUAL DESDE LIVE USB')"
    cat << 'EOF'
Arranca desde un USB de instalación de tu distribución ("Probar Ubuntu", el Live
de Debian, el USB de Arch o de Manjaro, el Live de Fedora...) y abre una terminal.
La opción 12 de este menú hace todo esto automáticamente.

1. IDENTIFICAR LA PARTICIÓN DEL SISTEMA (y la EFI, si el equipo es UEFI)
    sudo fdisk -l            (o: lsblk -f)
  • Sistema: la partición ext4/btrfs/xfs grande (ej: /dev/sda2)
  • EFI: la partición FAT32 de ~100-1000 MB "EFI System" (ej: /dev/sda1)
  • ¿UEFI o BIOS? Si existe /sys/firmware/efi, es UEFI.

2. MONTAR EL SISTEMA
    sudo mount /dev/sda2 /mnt
    sudo mount /dev/sda1 /mnt/boot/efi            (solo UEFI)
  • La partición EFI va donde la monta tu sistema: mira /mnt/etc/fstab
    (Ubuntu, Debian y Fedora: /boot/efi · Arch y Manjaro: a veces /boot o /efi)
  • btrfs: sudo mount -o subvol=@ /dev/sda2 /mnt   (Fedora: subvol=root)
  • Cifrado (LUKS): sudo cryptsetup open /dev/sda3 cripta
                    sudo vgchange -ay   y monta el volumen que aparezca
  • /boot separado: sudo mount /dev/sdaX /mnt/boot (antes que la EFI)

3. PREPARAR EL ENTORNO PARA EL CHROOT
    for d in dev dev/pts proc sys run; do sudo mount --bind /$d /mnt/$d; done
    sudo mount -t efivarfs efivarfs /mnt/sys/firmware/efi/efivars   (solo UEFI)
  (En el USB de Arch o Manjaro, arch-chroot / manjaro-chroot hace este paso solo.)

4. ENTRAR AL SISTEMA DAÑADO
    sudo chroot /mnt

5. REINSTALAR GRUB Y REGENERAR EL MENÚ (dentro del chroot)
  Ubuntu y Debian:
    grub-install --target=x86_64-efi --efi-directory=/boot/efi     (UEFI)
    grub-install --target=i386-pc /dev/sda                          (BIOS: el DISCO)
    update-grub
  Arch y Manjaro (cambia /boot/efi por donde esté la EFI):
    grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB
    grub-mkconfig -o /boot/grub/grub.cfg
  Fedora (en UEFI no se usa grub2-install):
    dnf reinstall shim-x64 grub2-efi-x64                            (UEFI)
    grub2-install /dev/sda                                          (BIOS)
    grub2-mkconfig -o /boot/grub2/grub.cfg
  openSUSE:
    shim-install --config-file=/boot/grub2/grub.cfg                 (UEFI)
    grub2-mkconfig -o /boot/grub2/grub.cfg

  Si grub-install falla por archivos que faltan, reinstala GRUB (necesita internet):
    Ubuntu/Debian:  apt install --reinstall grub-efi-amd64-signed shim-signed  (BIOS: grub-pc)
    Arch/Manjaro:   pacman -S grub efibootmgr
    Fedora:         dnf reinstall grub2-efi-x64 shim-x64 grub2-tools         (BIOS: grub2-pc)

6. SALIR, DESMONTAR Y REINICIAR
    exit
    sudo umount -R /mnt      (desmonta todo lo de /mnt de una vez)
    reboot
EOF
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

# ------------------------------------------------------------
# Reparación automática desde Live USB
# ------------------------------------------------------------

RESCUE_MNT="/mnt/rescate-arranque"

# Particiones con sistema de archivos de Linux: "dispositivo|tamaño|tipo|etiqueta|clase|qué tiene"
# clase: sistema (tiene /etc/fstab y /boot), home (carpetas de usuarios), datos u ? (no se pudo mirar)
linux_partitions() {
    local dev fs probe
    while read -r dev; do
        fs=$(lsblk -dno FSTYPE "$dev" 2>/dev/null)
        case $fs in ext4|ext3|btrfs|xfs) ;; *) continue ;; esac
        probe=$(partition_probe "$dev" "$fs")
        echo "$dev|$(lsblk -dno SIZE "$dev" | tr -d ' ')|$fs|$(lsblk -dno LABEL "$dev")|$probe"
    done < <(lsblk -lnpo NAME,TYPE | awk '$2 == "part" || $2 == "lvm" || $2 == "crypt" {print $1}')
}

# Mira qué hay en la partición $1 (tipo $2) montándola solo para leer, sin tocar nada:
# "sistema|Kubuntu 26.04 LTS", "home|carpetas de: ana, juan", "datos|sin sistema ni carpetas de usuario" o "?|..."
partition_probe() {
    local dev="$1" fs="$2" mnt own=false mopts=ro name osr probe_users=() u
    mnt=$(findmnt -nro TARGET -S "$dev" 2>/dev/null | head -n1)
    if [ -z "$mnt" ]; then
        mnt=$(mktemp -d) || { echo "?|no se pudo revisar"; return 0; }
        own=true
        case $fs in ext*) mopts=ro,noload ;; xfs) mopts=ro,norecovery ;; esac
        if [ "$fs" = btrfs ]; then
            sudo mount -o ro,subvol=@ "$dev" "$mnt" 2>/dev/null || sudo mount -o ro "$dev" "$mnt" 2>/dev/null
        else
            sudo mount -o "$mopts" "$dev" "$mnt" 2>/dev/null
        fi || { rmdir "$mnt"; echo "?|no se pudo revisar (¿dañada o cifrada?)"; return 0; }
    fi
    if [ -f "$mnt/etc/fstab" ] && [ -d "$mnt/boot" ]; then
        name=""
        # os-release suele ser un enlace a /usr/lib/os-release: se lee el de la partición, no el del USB
        for osr in "$mnt/usr/lib/os-release" "$mnt/etc/os-release"; do
            [ -f "$osr" ] && ! [ -L "$osr" ] && name=$(sed -n 's/^PRETTY_NAME="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$osr" | head -n1)
            [ -n "$name" ] && break
        done
        echo "sistema|${name:-Linux (sin nombre)}"
    else
        for u in "$mnt"/*/; do
            [ -d "$u/.config" ] || [ -d "$u/.local" ] || [ -f "$u/.bashrc" ] || continue
            u=${u%/}; probe_users+=("${u##*/}")
        done
        if [ ${#probe_users[@]} -gt 0 ]; then
            echo "home|carpetas de usuario: ${probe_users[*]}"
        else
            echo "datos|sin sistema ni carpetas de usuario"
        fi
    fi
    if $own; then
        sudo umount "$mnt" 2>/dev/null
        rmdir "$mnt" 2>/dev/null
    fi
}

# Live USB: monta el sistema del disco y abre ahí el menú de arranque con la opción $1 ya elegida.
# Adentro el script corre como en el sistema arrancado (UT_EN_CHROOT=1), así sirven todas las opciones.
live_chroot_run() {
    local opt="$1" dev name fs uefi=false choice i=0 line mp spec esp d rel lines=()
    [ -d /sys/firmware/efi ] && uefi=true
    mapfile -t lines <<< "$BOOT_LIVE_SYSTEMS"
    if [ ${#lines[@]} -gt 1 ]; then
        echo -e "\n${PURPLE}🐧 $(t 'Sistemas en el disco:')${NC}\n"
        for line in "${lines[@]}"; do i=$((i + 1)); echo -e "  ${PURPLE}[$i]${NC} ${line#*|} (${line%%|*})"; done
        read -r -p "📌 $(t '¿Sobre cuál? (0 = volver):') " choice
        [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#lines[@]} ] || return 0
        line=${lines[choice - 1]}
    else
        line=${lines[0]}
    fi
    dev=${line%%|*}; name=${line#*|}
    fs=$(lsblk -dno FSTYPE "$dev" 2>/dev/null)
    echo -e "\n${PURPLE}🔓 $(t 'Entrando a') ${BOLD}$name${NC}${PURPLE} ($(t '%s) para usar la opción %s sobre ese sistema...' "$dev" "$opt")${NC}"
    rescue_umount
    sudo mkdir -p "$RESCUE_MNT"
    if [ "$fs" = btrfs ]; then
        sudo mount -o subvol=@ "$dev" "$RESCUE_MNT" 2>> "$LOG_FILE" || sudo mount -o subvol=root "$dev" "$RESCUE_MNT" 2>> "$LOG_FILE" \
            || run "No se pudo montar $dev" sudo mount "$dev" "$RESCUE_MNT" || return 1
    else
        run "No se pudo montar $dev" sudo mount "$dev" "$RESCUE_MNT" || return 1
    fi
    # /boot y la partición EFI, como los monta el sistema (su fstab)
    for mp in /boot /boot/efi /efi; do
        spec=$(awk -v m="$mp" '$1 !~ /^#/ && $2 == m {print $1; exit}' "$RESCUE_MNT/etc/fstab")
        [ -n "$spec" ] || continue
        sudo mkdir -p "$RESCUE_MNT$mp"
        run "No se pudo montar $mp ($spec)" sudo mount "$spec" "$RESCUE_MNT$mp" || { rescue_umount; return 1; }
    done
    boot_detect "$RESCUE_MNT"
    if $uefi && [ "$(findmnt -no FSTYPE "$RESCUE_MNT$ESP_DIR" 2>/dev/null)" != vfat ]; then
        esp=$(lsblk -lnpo NAME,PARTTYPE | awk 'tolower($2) == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" || $2 == "0xef" {print $1; exit}')
        [ -n "$esp" ] && sudo mkdir -p "$RESCUE_MNT$ESP_DIR" && sudo mount "$esp" "$RESCUE_MNT$ESP_DIR" 2>> "$LOG_FILE"
    fi
    for d in dev dev/pts proc sys run; do
        run "No se pudo montar /$d" sudo mount --bind "/$d" "$RESCUE_MNT/$d" || { rescue_umount; return 1; }
    done
    $uefi && sudo mount -t efivarfs efivarfs "$RESCUE_MNT/sys/firmware/efi/efivars" 2>> "$LOG_FILE"
    # Para bajar paquetes desde adentro (si hace falta reinstalar GRUB)
    [ -f "$RESCUE_MNT/etc/resolv.conf" ] && [ ! -L "$RESCUE_MNT/etc/resolv.conf" ] \
        && sudo mount --bind /etc/resolv.conf "$RESCUE_MNT/etc/resolv.conf" 2>> "$LOG_FILE"
    rel="tmp/linux-ultimate-tools-arranque-$$.sh"
    sudo install -m 755 "$(readlink -f "$0")" "$RESCUE_MNT/$rel" || { rescue_umount; return 1; }
    sudo chroot "$RESCUE_MNT" /usr/bin/env -i HOME=/root TERM="${TERM:-xterm-256color}" LANG="${LANG:-C.UTF-8}" \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        UT_EN_CHROOT=1 UT_SIN_ACTUALIZAR=1 UT_ARRANQUE_OPCION="$opt" UT_LIVE_NOMBRE="$name" \
        bash "/$rel" --entiendo
    sudo rm -f "$RESCUE_MNT/$rel"
    echo -e "\n${PURPLE}🔒 $(t 'Desmontando %s...' "$name")${NC}"
    rescue_umount
    boot_detect
    return 0
}

unlock_encrypted_partitions() {
    local dev
    for dev in $(lsblk -lnpo NAME,FSTYPE | awk '$2 == "crypto_LUKS" {print $1}'); do
        lsblk -lnpo TYPE "$dev" | grep -q crypt && continue
        if confirm "${PURPLE}🔐 $(t '%s está cifrada. ¿Desbloquearla?' "$dev")${NC}"; then
            sudo cryptsetup open "$dev" "rescate_$(basename "$dev")" \
                || log_error "$(t 'No se pudo desbloquear %s' "$dev")"
        fi
    done
    command -v vgchange &> /dev/null && sudo vgchange -ay >> "$LOG_FILE" 2>&1
}

rescue_umount() {
    # De vuelta al sistema que está corriendo (el USB)
    [ "$BOOT_ROOT" = "$RESCUE_MNT" ] && boot_detect
    findmnt "$RESCUE_MNT" > /dev/null 2>&1 || return 0
    sudo umount -R "$RESCUE_MNT" 2>> "$LOG_FILE" || sudo umount -lR "$RESCUE_MNT" 2>> "$LOG_FILE"
}

rescue_grub_install() {
    local uefi="$1" disk="$2"
    if $uefi; then
        run_visible "Falló la instalación de GRUB" grub_install_uefi
    else
        run_visible "Falló la instalación de GRUB" grub_install_bios "$disk"
    fi
}

grub_live_repair() {
    grub_guide_header "🚑 REPARAR GRUB DESDE LIVE USB"

    if ! is_live_session; then
        log_warning "Esto no parece una sesión Live USB"
        echo -e "${YELLOW}  Esta opción es para cuando el sistema no arranca: inicia desde un USB de instalación${NC}"
        echo -e "${YELLOW}  de tu distribución (modo \"Probar\" o Live), abre una terminal y ejecuta este script.${NC}"
        echo -e "${YELLOW}  Si el sistema arranca, usa la opción 2 (RÁPIDA) o 3 (COMPLETA).${NC}\n"
        if ! confirm "${PURPLE}¿Continuar de todos modos?${NC}"; then
            return 0
        fi
    fi

    local uefi=false
    [ -d /sys/firmware/efi ] && uefi=true
    if $uefi; then
        echo -e "${PURPLE}🖥️ Modo de arranque: UEFI${NC}"
    else
        echo -e "${PURPLE}🖥️ Modo de arranque: BIOS (Legacy)${NC}"
    fi
    echo -e "${YELLOW}ℹ El USB debe haber arrancado en el mismo modo que el sistema instalado${NC}\n"

    unlock_encrypted_partitions

    local parts=() part i=0 choice root_dev root_fs disk label kind what systems=() idx
    echo -e "${CYAN}🔎 Revisando qué hay en cada partición (solo lectura, no se cambia nada)...${NC}"
    mapfile -t parts < <(linux_partitions)
    if [ ${#parts[@]} -eq 0 ]; then
        log_error "No se encontraron particiones de Linux"
        echo -e "\n${YELLOW}📌 Presiona Enter para volver...${NC}"
        read -r
        return 1
    fi
    echo -e "\033[1A\033[2K${PURPLE}💾 Particiones de Linux encontradas:${NC}\n"
    for part in "${parts[@]}"; do
        i=$((i + 1))
        IFS='|' read -r root_dev disk root_fs label kind what <<< "$part"
        case $kind in
            sistema) systems+=("$i"); what="${GREEN}${BOLD}🐧 $what${NC} ${GREEN}(sistema instalado)${NC}" ;;
            home) what="${CYAN}🏠 tus archivos (/home): ${what#carpetas de usuario: }${NC}" ;;
            datos) what="${CYAN}📁 datos: $what${NC}" ;;
            *) what="${YELLOW}$what${NC}" ;;
        esac
        printf "  ${PURPLE}[%s]${NC} %-18s %7s  %-6s %b %s\n" "$i" "$root_dev" "$disk" "$root_fs" "$what" "${label:+· $label}"
    done
    # La partición EFI no se elige acá (no es la raíz): se monta sola en el paso 2, según el fstab del sistema
    local esps
    esps=$(lsblk -lnpo NAME,PARTTYPE,SIZE | awk 'tolower($2) == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" || $2 == "0xef" {printf "%s%s (%s)", (n++ ? ", " : ""), $1, $3}')
    [ -n "$esps" ] && echo -e "\n  ${CYAN}🔑 Partición EFI (FAT32): $esps → no se elige acá: se monta sola en el paso 2${NC}"
    echo -e "\n  ${PURPLE}[0]${NC} 🔙 Volver"
    echo ""
    if [ ${#systems[@]} -eq 1 ]; then
        # Un solo sistema instalado: no hay nada que adivinar
        idx=${systems[0]}
        IFS='|' read -r root_dev _ _ _ _ what <<< "${parts[$((idx - 1))]}"
        echo -e "${GREEN}✅ Se usa el único sistema instalado: $what ($root_dev)${NC}"
        read -r -p "📌 Enter para seguir con [$idx], otro número para elegir otra, 0 para volver: " choice
        choice=${choice:-$idx}
    else
        [ ${#systems[@]} -eq 0 ] && log_warning "No se reconoció ningún sistema instalado: elige la partición raíz (/) a mano"
        [ ${#systems[@]} -gt 1 ] && echo -e "${YELLOW}ℹ Hay ${#systems[@]} sistemas instalados: elige el que no arranca${NC}"
        read -r -p "📌 ¿Cuál es la partición del sistema (la raíz /)? " choice
    fi
    if [ -z "$choice" ] || [ "$choice" = 0 ]; then
        echo -e "${YELLOW}ℹ No se cambió nada${NC}"
        return 0
    fi
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#parts[@]} ]; then
        log_error "Opción inválida"
        sleep 1
        return 1
    fi
    IFS='|' read -r root_dev _ root_fs _ <<< "${parts[$((choice - 1))]}"
    # Disco físico que contiene la partición (atravesando LVM/LUKS)
    disk="/dev/$(lsblk -rnso NAME,TYPE "$root_dev" | awk '$2 == "disk" {print $1; exit}')"

    echo -e "\n${PURPLE}[1/5] Montando $root_dev...${NC}"
    rescue_umount
    sudo mkdir -p "$RESCUE_MNT"
    if [ "$root_fs" = "btrfs" ]; then
        # Ubuntu, Debian, Arch y Manjaro usan el subvolumen @; Fedora, "root"
        sudo mount -o subvol=@ "$root_dev" "$RESCUE_MNT" 2>> "$LOG_FILE" \
            || sudo mount -o subvol=root "$root_dev" "$RESCUE_MNT" 2>> "$LOG_FILE" \
            || run "No se pudo montar $root_dev" sudo mount "$root_dev" "$RESCUE_MNT" || return 1
    else
        run "No se pudo montar $root_dev" sudo mount "$root_dev" "$RESCUE_MNT" || return 1
    fi
    if [ ! -f "$RESCUE_MNT/etc/fstab" ] || [ ! -d "$RESCUE_MNT/boot" ]; then
        log_error "$root_dev no contiene un sistema instalado (no tiene /etc/fstab ni /boot)"
        rescue_umount
        echo -e "\n${YELLOW}📌 Presiona Enter para volver...${NC}"
        read -r
        return 1
    fi

    boot_detect "$RESCUE_MNT"
    echo -e "${GREEN}🐧 Sistema encontrado: $BOOT_DISTRO${NC}"
    if [ "$BOOT_FAMILY" = otra ]; then
        log_warning "No conozco esta distribución: se intentará igual con los comandos estándar de GRUB"
    fi

    echo -e "${PURPLE}[2/5] Montando /boot y la partición EFI...${NC}"
    local mp spec esp
    # Particiones separadas según el fstab del sistema instalado (primero /boot)
    for mp in /boot /boot/efi /efi; do
        spec=$(awk -v m="$mp" '$1 !~ /^#/ && $2 == m {print $1; exit}' "$RESCUE_MNT/etc/fstab")
        if [ -n "$spec" ]; then
            sudo mkdir -p "$RESCUE_MNT$mp"
            run "No se pudo montar $mp ($spec)" sudo mount "$spec" "$RESCUE_MNT$mp" || { rescue_umount; return 1; }
            log_success "$mp montado ($spec)"
        fi
    done
    boot_detect "$RESCUE_MNT"   # con la EFI montada se sabe qué carpeta usa la distro
    if $uefi && [ "$(findmnt -no FSTYPE "$RESCUE_MNT$ESP_DIR" 2>/dev/null)" != vfat ]; then
        esp=$(lsblk -lnpo NAME,PARTTYPE | awk 'tolower($2) == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" || $2 == "0xef" {print $1; exit}')
        if [ -z "$esp" ]; then
            log_error "No se encontró la partición EFI (FAT32, tipo 'EFI System')"
            rescue_umount
            return 1
        fi
        sudo mkdir -p "$RESCUE_MNT$ESP_DIR"
        run "No se pudo montar la partición EFI $esp" sudo mount "$esp" "$RESCUE_MNT$ESP_DIR" || { rescue_umount; return 1; }
        log_success "Partición EFI montada en $ESP_DIR ($esp)"
        boot_detect "$RESCUE_MNT"
    fi

    echo -e "${PURPLE}[3/5] Preparando el entorno chroot...${NC}"
    local d
    for d in dev dev/pts proc sys run; do
        run "No se pudo montar /$d" sudo mount --bind "/$d" "$RESCUE_MNT/$d" || { rescue_umount; return 1; }
    done
    $uefi && sudo mount -t efivarfs efivarfs "$RESCUE_MNT/sys/firmware/efi/efivars" 2>> "$LOG_FILE"

    if ! $uefi; then
        echo -e "\n${PURPLE}💿 Discos:${NC}"
        lsblk -dpno NAME,SIZE,MODEL | grep -v loop | sed 's/^/  /'
        read -r -p "📌 Disco donde instalar GRUB [Enter = $disk]: " d
        [ -n "$d" ] && disk="$d"
        if [ ! -b "$disk" ]; then
            log_error "El disco $disk no existe"
            rescue_umount
            return 1
        fi
    fi

    echo -e "\n${PURPLE}📋 Resumen:${NC}"
    echo -e "  • Sistema: $BOOT_DISTRO en $root_dev ($root_fs)"
    $uefi && echo -e "  • Modo: UEFI (partición EFI en $ESP_DIR, carpeta $EFI_ID)" || echo -e "  • Modo: BIOS, GRUB en $disk"
    echo -e "  • Menú: ${GRUB_REGEN[*]}"
    if ! grub_available; then
        log_error "El sistema instalado no tiene GRUB (¿usa systemd-boot?): no se puede reparar con esta opción"
        rescue_umount
        return 1
    fi
    if ! confirm "${PURPLE}¿Reinstalar GRUB ahora?${NC}"; then
        rescue_umount
        return 0
    fi

    echo -e "${PURPLE}[4/5] Reinstalando GRUB...${NC}"
    local ok=0
    if ! rescue_grub_install "$uefi" "$disk"; then
        ok=1
        local grub_pkgs
        read -r -a grub_pkgs <<< "$(grub_packages "$($uefi && echo uefi || echo bios)")"
        if [ ${#grub_pkgs[@]} -gt 0 ] \
            && confirm "${PURPLE}¿Reinstalar los paquetes de GRUB (${grub_pkgs[*]}) y reintentar? (necesita internet)${NC}"; then
            # Sin esto, el gestor de paquetes no resuelve nombres dentro del chroot
            [ -f "$RESCUE_MNT/etc/resolv.conf" ] && [ ! -L "$RESCUE_MNT/etc/resolv.conf" ] \
                && sudo mount --bind /etc/resolv.conf "$RESCUE_MNT/etc/resolv.conf" 2>> "$LOG_FILE"
            run_visible "No se pudieron reinstalar los paquetes de GRUB" boot_pkg_reinstall "${grub_pkgs[@]}" \
                && rescue_grub_install "$uefi" "$disk" && ok=0
        fi
    fi

    if [ $ok -eq 0 ]; then
        run_visible "No se pudo regenerar el menú" grub_update
        ok=$?
    fi

    # Si GRUB arranca Windows por defecto, parece que la PC no arranca el sistema aunque GRUB esté bien
    local windows_default=false
    grub_default_is_windows && windows_default=true

    echo -e "${PURPLE}[5/5] Desmontando...${NC}"
    rescue_umount
    if $windows_default; then
        echo ""
        log_warning "GRUB está bien, pero arranca WINDOWS por defecto (lo último que se eligió, o así se configuró)"
        echo -e "${YELLOW}  Si el menú pasa rápido, parece que la PC va directo a Windows.${NC}"
        echo -e "${YELLOW}  Arreglo: en este menú de arranque → 6 (sistema por defecto) → tu sistema.${NC}"
    fi

    echo ""
    if [ $ok -eq 0 ]; then
        # Windows suele ponerse primero en la placa: sin tocar nada arrancaría Windows
        local own
        own=$(uefi_windows_first)
        if $uefi && [ -n "$own" ] && uefi_put_first "$own"; then
            log_success "Windows estaba primero en el orden de arranque de la placa: ahora va primero $BOOT_DISTRO (Boot$own)"
            echo -e "${CYAN}  Si Windows vuelve a ponerse primero al actualizarse: en la BIOS, Boot Option #1 = $BOOT_DISTRO${NC}"
        fi
        log_success "GRUB reparado. Quita el USB y reinicia"
        if confirm "${PURPLE}¿Reiniciar ahora?${NC}"; then
            sudo reboot
        fi
    else
        log_error "La reparación no terminó. Revisa: $LOG_FILE"
    fi
    echo -e "\n${YELLOW}📌 Presiona Enter para volver...${NC}"
    read -r
}

# ------------------------------------------------------------
# Menú de arranque y EFI
# ------------------------------------------------------------

# Cambia (o agrega) una variable de /etc/default/grub
set_grub_var() {
    local key="$1" value="$2" escaped
    backup_grub_config
    # Escapa los caracteres especiales del reemplazo de sed (\ & |)
    escaped=${value//\\/\\\\}
    escaped=${escaped//&/\\&}
    escaped=${escaped//|/\\|}
    if grep -q "^${key}=" /etc/default/grub; then
        sudo sed -i "s|^${key}=.*|${key}=${escaped}|" /etc/default/grub
    else
        echo "${key}=${value}" | sudo tee -a /etc/default/grub > /dev/null
    fi
}

# Entradas del menú de GRUB: "ruta para grub-set-default|título visible"
grub_menu_entries() {
    local cfg="$BOOT_ROOT$GRUB_CFG" sub_line entry_line sub_title entry_title sub_id entry_id
    # Separador \037: con un tabulador, read se come el campo vacío de las entradas sin submenú
    while IFS=$'\037' read -r sub_line entry_line; do
        entry_id=$(grub_line_id "$entry_line")
        entry_title=$(grep -oP "^\s*menuentry ['\"]\K[^'\"]+" <<< "$entry_line")
        if [ -n "$sub_line" ]; then
            sub_id=$(grub_line_id "$sub_line")
            sub_title=$(grep -oP "^\s*submenu ['\"]\K[^'\"]+" <<< "$sub_line")
            echo "${sub_id}>${entry_id}|${sub_title} › ${entry_title}"
        else
            echo "${entry_id}|${entry_title}"
        fi
    done < <(sudo awk '
        /^submenu / { s = $0; next }
        /^}/ { s = ""; next }
        /menuentry / && tolower($0) !~ /recovery|recuperaci/ { print s "\037" $0 }
    ' "$cfg" 2>/dev/null)
}

grub_default_entry_menu() {
    grub_guide_header "📂 $(t 'SISTEMA POR DEFECTO Y TIEMPO DEL MENÚ')"
    local entries=() entry i=0 choice timeout
    # Fedora (BLS): los kernels no están en grub.cfg; se leen con grubby ("bls:índice|título")
    if grub_uses_bls && command -v grubby &> /dev/null; then
        mapfile -t entries < <(sudo grubby --info=ALL 2>/dev/null | awk -F= '
            /^index=/ {i = $2}
            /^title=/ {t = substr($0, 7); gsub(/^"|"$/, "", t); print "bls:" i "|" t}')
    fi
    mapfile -t -O "${#entries[@]}" entries < <(grub_menu_entries)
    if [ ${#entries[@]} -eq 0 ]; then
        log_error "$(t 'No se pudo leer el menú de GRUB (%s)' "$GRUB_CFG")"
        return 1
    fi

    echo -e "${PURPLE}📋 $(t 'Entradas del menú de arranque:')${NC}\n"
    for entry in "${entries[@]}"; do
        i=$((i + 1))
        printf "  ${PURPLE}[%2s]${NC} %s\n" "$i" "${entry#*|}"
    done
    echo ""
    read -r -p "📌 $(t '¿Cuál arranca por defecto? (Enter = no cambiar):') " choice
    if [ -n "$choice" ]; then
        if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#entries[@]} ]; then
            log_error "$(t 'Opción inválida')"
            return 1
        fi
        entry=${entries[$((choice - 1))]}
        if [[ "$entry" == bls:* ]]; then
            entry=${entry#bls:}
            run "No se pudo cambiar el sistema por defecto" sudo grubby --set-default-index="${entry%%|*}" \
                && log_success "$(t 'Por defecto: %s' "${entry#*|}")"
        else
            ensure_grub_saved
            [ $? -eq 1 ] && return 1
            run "No se pudo cambiar el sistema por defecto" grub_set_default "${entry%%|*}" \
                && log_success "$(t 'Por defecto: %s' "${entry#*|}")"
        fi
    fi

    timeout=$(sed -n 's/^GRUB_TIMEOUT=//p' /etc/default/grub | tr -d '"')
    echo ""
    read -r -p "⏱ $(t 'Segundos que espera el menú (actual: %s; 0 = no mostrarlo; Enter = no cambiar):' "${timeout:-?}") " choice
    if [ -n "$choice" ]; then
        if ! [[ "$choice" =~ ^[0-9]+$ ]]; then
            log_error "$(t 'Escribe un número de segundos')"
            return 1
        fi
        set_grub_var GRUB_TIMEOUT "$choice"
        if [ "$choice" -eq 0 ]; then
            set_grub_var GRUB_TIMEOUT_STYLE hidden
        else
            set_grub_var GRUB_TIMEOUT_STYLE menu
        fi
        run_visible "No se pudo regenerar el menú" grub_update \
            && log_success "$(t 'El menú de GRUB espera %s segundos' "$choice")"
    fi
}

GRUB_OTHERS_FIRST="/etc/grub.d/09_ubuntu_ultimate_tools_otros_primero"

others_visible() {
    grep -q '^GRUB_DISABLE_OS_PROBER=false' /etc/default/grub || [ -f "$GRUB_OTHERS_FIRST" ]
}

grub_os_prober_toggle() {
    grub_guide_header "🪟 $(t 'DETECTAR OTROS SISTEMAS')"
    if others_visible; then
        echo -e "${GREEN}✓ $(t 'La detección de otros sistemas ya está activada')${NC}\n"
        if confirm "${PURPLE}$(t '¿Desactivarla? (los otros sistemas desaparecerán del menú)')${NC}"; then
            sudo rm -f "$GRUB_OTHERS_FIRST"
            set_grub_var GRUB_DISABLE_OS_PROBER true
            run_visible "No se pudo regenerar el menú" grub_update && log_success "$(t 'Detección de otros sistemas desactivada')"
        fi
        return 0
    fi

    echo -e "${PURPLE}$(t 'Desde GRUB 2.06, muchas distros (Ubuntu, Debian, Arch...) no buscan otros sistemas por seguridad.')${NC}"
    echo -e "${PURPLE}$(t 'Al activarlo, aparecerán en el menú de arranque.')${NC}\n"
    confirm "${PURPLE}$(t '¿Activar la detección de otros sistemas?')${NC}" || return 0
    command -v os-prober &> /dev/null || boot_pkg_install os-prober || return 1
    set_grub_var GRUB_DISABLE_OS_PROBER false
    echo -e "${PURPLE}🔍 $(t 'Buscando otros sistemas...')${NC}"
    local found
    found=$(sudo os-prober 2>> "$LOG_FILE")
    if [ -n "$found" ]; then
        echo -e "${GREEN}$(t 'Encontrados:')${NC}"
        cut -d: -f2 <<< "$found" | sed 's/^/  • /'
    else
        log_warning "$(t 'No se encontró otro sistema (si está en otro disco, conéctalo y vuelve a intentarlo)')"
    fi
    run_visible "No se pudo regenerar el menú" grub_update && log_success "$(t 'Detección activada')"
    echo -e "${YELLOW}ℹ $(t 'Si el menú no aparece al encender, usa la opción 6 para darle unos segundos')${NC}"
}

uefi_boot_order_menu() {
    grub_guide_header "🔢 $(t 'ORDEN DE ARRANQUE UEFI')"
    if [ ! -d /sys/firmware/efi ]; then
        log_warning "$(t 'Este equipo arranca en modo BIOS (Legacy): el orden se cambia en la BIOS')"
        return 0
    fi
    command -v efibootmgr &> /dev/null || boot_pkg_install efibootmgr || return 1

    local out entries=() order current entry i=0 choice action num
    out=$(LC_ALL=C efibootmgr 2>> "$LOG_FILE")
    order=$(sed -n 's/^BootOrder: //p' <<< "$out")
    current=$(sed -n 's/^BootCurrent: //p' <<< "$out")
    mapfile -t entries < <(sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} \{1,\}\([^\t]*\).*/\1|\2/p' <<< "$out")
    if [ ${#entries[@]} -eq 0 ]; then
        log_error "$(t 'No se pudieron leer las entradas UEFI')"
        return 1
    fi

    echo -e "${PURPLE}📋 $(t 'Entradas de arranque (orden actual: %s):' "$order")${NC}\n"
    for entry in "${entries[@]}"; do
        i=$((i + 1))
        num=${entry%%|*}
        printf "  ${PURPLE}[%2s]${NC} %s %s" "$i" "$num" "${entry#*|}"
        [ "$num" = "$current" ] && printf " ${GREEN}(arrancado ahora)${NC}"
        [ "$num" = "${order%%,*}" ] && printf " ${CYAN}(primero)${NC}"
        echo ""
    done
    echo -e "\n  ${PURPLE}[ 0]${NC} 🔙 $(t 'Volver sin cambiar nada')"
    echo ""
    read -r -p "📌 $(t 'Entrada:') " choice
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#entries[@]} ]; then
        echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"
        return 0
    fi
    entry=${entries[$((choice - 1))]}
    num=${entry%%|*}

    echo -e "\n  ${PURPLE}1)${NC} $(t 'Ponerla primera (siempre)')"
    echo -e "  ${PURPLE}2)${NC} $(t 'Arrancarla solo la próxima vez (p. ej. entrar a Windows una vez)')"
    echo -e "  ${PURPLE}0)${NC} 🔙 $(t 'Volver sin cambiar nada')"
    read -r -p "📌 $(t 'Opción:') " action
    case $action in
        1)
            local new_order
            new_order=$(tr ',' '\n' <<< "$order" | grep -vix "$num" | paste -sd, -)
            new_order="$num${new_order:+,$new_order}"
            run "No se pudo cambiar el orden" sudo efibootmgr -o "$new_order" \
                && log_success "$(t 'Primero: %s (orden: %s)' "${entry#*|}" "$new_order")"
            ;;
        2)
            run "No se pudo programar el próximo arranque" sudo efibootmgr -n "$num" \
                && log_success "$(t 'El próximo arranque será: %s' "${entry#*|}")"
            confirm "${PURPLE}$(t '¿Reiniciar ahora?')${NC}" && sudo reboot
            ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}" ;;
    esac
}

# Entradas de arranque UEFI (las del menú de arranque de la placa madre: F8, F11, F12... según la marca) que apuntan a un archivo .efi de un disco:
# "número|nombre|partuuid|ruta|estado". Estado: vieja-particion, vieja-archivo, repetida, en-uso, windows,
# otro-disco u ok. Las que agrega la placa sola (discos, USB, "Enter Setup") no se listan.
uefi_entries_info() {
    local out current esp_uuid line num name uuid path state seen_keys=" " key real
    out=$(LC_ALL=C efibootmgr -v 2>/dev/null) || return 1
    current=$(sed -n 's/^BootCurrent: //p' <<< "$out")
    esp_uuid=$(findmnt -no PARTUUID "$ESP_DIR" 2>/dev/null | tr 'A-F' 'a-f')
    while IFS= read -r line; do
        [[ "$line" =~ ^Boot([0-9A-Fa-f]{4})\*?\ +(.*)$ ]] || continue
        num=${BASH_REMATCH[1]}
        name=$(sed 's/\t.*//; s/ *HD(.*//' <<< "${BASH_REMATCH[2]}")
        # HD(1,GPT,<partuuid>,...)/File(\EFI\debian\shimx64.efi)  o  HD(...)/\EFI\debian\shimx64.efi
        [[ "$line" =~ HD\([0-9]+,GPT,([0-9A-Fa-f-]+), ]] || continue
        uuid=$(tr 'A-F' 'a-f' <<< "${BASH_REMATCH[1]}")
        path=$(sed -n 's/.*HD([^)]*)\/\(File(\)\{0,1\}\([^)\t ]*\).*/\2/p' <<< "$line" | tr '\\' '/')
        [ -n "$path" ] || continue
        key="$uuid$path"
        if [ "$num" = "$current" ]; then
            state=en-uso
        elif [[ "$path" == */Microsoft/* ]]; then
            state=windows
        elif [[ "$seen_keys" == *" ${key,,} "* ]]; then
            state=repetida
        elif [ ! -e "${PARTUUID_DIR:-/dev/disk/by-partuuid}/$uuid" ]; then
            state=vieja-particion
        elif [ "$uuid" = "$esp_uuid" ]; then
            real=$(find "$ESP_DIR" -ipath "$ESP_DIR$path" 2>/dev/null | head -n1)
            if [ -n "$real" ]; then state=ok; else state=vieja-archivo; fi
        else
            state=otro-disco
        fi
        seen_keys+="${key,,} "
        echo "$num|$name|$uuid|$path|$state"
    done <<< "$out"
}

# Arranque → 11: limpiar el menú de arranque de la BIOS (F8, F11, F12... según la marca): quitar entradas de sistemas que ya no están
uefi_cleanup_menu() {
    grub_guide_header "🧹 $(t 'LIMPIAR EL MENÚ DE ARRANQUE DE LA BIOS (%s)' "$(boot_menu_key --texto)")"
    if ! $BOOT_UEFI; then
        log_warning "$(t 'Este equipo arranca en modo BIOS (Legacy): no tiene entradas UEFI')"
        return 0
    fi
    command -v efibootmgr &> /dev/null || boot_pkg_install efibootmgr || return 1
    echo -e "${CYAN}$(t 'Cada sistema que instalas agrega su entrada a ese menú; al borrarlo, la entrada queda.')${NC}"
    echo -e "${CYAN}$(t 'Aquí se quitan las que ya no sirven. No se tocan: la de este sistema, la de Windows ni las')${NC}"
    echo -e "${CYAN}$(t 'que agrega la placa sola (discos, USB, '\''Enter Setup'\'').')${NC}\n"

    local info=() entries=() line num name uuid path state label backup
    mapfile -t info < <(uefi_entries_info)
    if [ ${#info[@]} -eq 0 ]; then
        log_error "$(t 'No se pudieron leer las entradas UEFI')"
        return 1
    fi
    for line in "${info[@]}"; do
        IFS='|' read -r num name uuid path state <<< "$line"
        case $state in
            en-uso) echo -e "  ${GREEN}✓ $name${NC}  ($(t 'con esta arrancaste ahora: se queda)')"; continue ;;
            windows) echo -e "  ${GREEN}✓ $name${NC}  ($(t 'Windows: se queda)')"; continue ;;
            vieja-particion) label="$name  ⚠ VIEJA: su partición ya no existe" ;;
            vieja-archivo) label="$name  ⚠ VIEJA: su archivo $path ya no está" ;;
            repetida) label="$name  ⚠ REPETIDA: igual a otra entrada" ;;
            otro-disco) label="$name  (en otro disco: $path)" ;;
            *) label="$name  ($path existe; quítala si ese sistema ya no está)" ;;
        esac
        entries+=("$num|$label")
    done
    echo ""
    if [ ${#entries[@]} -eq 0 ]; then
        log_success "$(t 'No hay entradas para quitar')"
        return 0
    fi
    checklist_select "$(t 'Menú de arranque de la BIOS (%s)' "$(boot_menu_key)")" "$(t 'Marca las entradas que quieres QUITAR')" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || { echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"; return 0; }
    confirm "${YELLOW}$(t '¿Quitar %s entrada(s) del menú de arranque?' "${#CHOSEN[@]}")${NC}" || return 2

    # Respaldo de la lista completa, por si hace falta volver a crear alguna
    mkdir -p "$STATE_DIR"
    backup="$STATE_DIR/entradas-uefi-$(date '+%Y%m%d-%H%M%S').txt"
    LC_ALL=C efibootmgr -v > "$backup" 2>&1
    echo -e "${CYAN}💾 $(t 'Respaldo de la lista: %s' "$backup")${NC}"

    local folders=() f
    for num in "${CHOSEN[@]}"; do
        line=$(printf '%s\n' "${info[@]}" | grep "^$num|")
        IFS='|' read -r _ name uuid path state <<< "$line"
        if run "No se pudo quitar la entrada $num" sudo efibootmgr -b "$num" -B; then
            echo -e "  ${GREEN}✓ $(t 'Quitada: %s' "$name")${NC}"
            # Carpeta de esa entrada en la partición EFI de este equipo (p. ej. EFI/debian)
            f=$(cut -d/ -f1-2 <<< "${path#/}")
            [[ "$f" =~ ^[Ee][Ff][Ii]/ ]] && [ "$uuid" = "$(findmnt -no PARTUUID "$ESP_DIR" 2>/dev/null | tr 'A-F' 'a-f')" ] \
                && folders+=("$f")
        else
            echo -e "  ${RED}✗ $(t 'No se pudo quitar: %s' "$name")${NC}"
        fi
    done

    # Carpetas viejas en la partición EFI: solo si ya ninguna entrada las usa y no son de este sistema ni de Windows
    local left d real
    left=$(uefi_entries_info | cut -d'|' -f4 | tr 'A-Z' 'a-z')
    mapfile -t folders < <(printf '%s\n' "${folders[@]}" | sort -fu | grep .)
    for d in "${folders[@]}"; do
        real=$(find "$ESP_DIR" -maxdepth 2 -ipath "$ESP_DIR/$d" -type d 2>/dev/null | head -n1)
        [ -n "$real" ] || continue
        case ${d,,} in
            efi/boot|efi/microsoft|"efi/${EFI_ID,,}") continue ;;
        esac
        grep -q "^/${d,,}/" <<< "$left" && continue
        if confirm "${YELLOW}$(t '¿Borrar también la carpeta %s de la partición EFI? (queda una copia en el respaldo)' "$d")${NC}"; then
            sudo tar -czf "$backup.${d##*/}.tar.gz" -C "$(dirname "$real")" "$(basename "$real")" 2>> "$LOG_FILE" \
                && sudo chown "$(id -u):$(id -g)" "$backup.${d##*/}.tar.gz" \
                && run "No se pudo borrar $d" sudo rm -r -- "${real:?}" \
                && echo -e "  ${GREEN}✓ $(t 'Carpeta borrada: %s (copia en %s.%s.tar.gz)' "$d" "$backup" "${d##*/}")${NC}"
        fi
    done
    echo ""
    log_success "$(t 'Listo: la próxima vez que abras el menú de arranque (%s) ya no aparecen' "$(boot_menu_key)")"
}

esp_check_repair() {
    grub_guide_header "🩺 $(t 'PARTICIÓN EFI')"
    local dev
    dev=$(findmnt -no SOURCE "$ESP_DIR" 2>/dev/null)
    if [ -z "$dev" ]; then
        log_warning "$(t 'No hay partición EFI montada en /boot/efi, /efi ni /boot (¿el equipo arranca en modo BIOS?)')"
        return 0
    fi
    echo -e "${PURPLE}💾 $(t 'Partición EFI: %s' "$dev")${NC}"
    df -h "$ESP_DIR" | sed 's/^/  /'
    echo -e "\n${PURPLE}📁 $(t 'Sistemas registrados en ella:')${NC}"
    sudo ls "$ESP_DIR/EFI" 2>/dev/null | sed 's/^/  • /'
    echo -e "\n${YELLOW}ℹ $(t 'Windows con '\''inicio rápido'\'' o un apagado brusco pueden dañarla y dejar GRUB sin arrancar')${NC}\n"
    confirm "${PURPLE}$(t '¿Verificar y reparar la partición EFI? (se desmonta unos segundos)')${NC}" || return 0

    esp_fsck "$dev"
}

# Desmonta la partición EFI, la verifica con fsck.vfat y la vuelve a montar
esp_fsck() {
    local dev="$1"
    command -v fsck.vfat &> /dev/null || boot_pkg_install dosfstools || return 1
    run "No se pudo desmontar $ESP_DIR (¿la está usando otro programa?)" sudo umount "$ESP_DIR" || return 1
    sudo fsck.vfat -a "$dev" 2>&1 | tee -a "$LOG_FILE"
    local rc=${PIPESTATUS[0]}
    run "No se pudo volver a montar $ESP_DIR" sudo mount "$ESP_DIR" || return 1
    # fsck: 0 = sin errores, 1 = errores corregidos, más = quedaron errores
    case $rc in
        0) log_success "$(t 'Partición EFI sin errores')" ;;
        1) log_success "$(t 'Partición EFI reparada')" ;;
        *) log_error "$(t 'Quedaron errores en la partición EFI (código %s)' "$rc")"; return 1 ;;
    esac
}

# ------------------------------------------------------------
# Personalizar el menú de GRUB (sin programas externos)
# ------------------------------------------------------------

GRUB_LOOK_FILE="/etc/grub.d/42_ubuntu_ultimate_tools_apariencia"

# Regenera grub.cfg. Si falla, muestra el error en pantalla: grub-mkconfig solo
# reemplaza el menú cuando termina bien, así que el anterior sigue intacto.
regen_grub() {
    # La primera versión de este script buscaba os-prober solo en su sitio y hacía
    # fallar update-grub si Grub Customizer lo había movido: se reemplaza por la nueva
    if [ -f "$GRUB_OTHERS_FIRST" ] && grep -q '^exec sh /etc/grub.d/30_os-prober$' "$GRUB_OTHERS_FIRST"; then
        write_others_first_script
    fi
    # El filtro de entradas ocultas se reescribe siempre con la versión actual del script
    # (la primera dejaba bloques "if" vacíos y update-grub fallaba)
    [ -f "$GRUB_FILTER_AWK" ] && write_grub_filter
    echo -e "${PURPLE}🔄 $(t 'Regenerando el menú de GRUB...')${NC}"
    local out rc
    out=$(grub_update 2>&1)
    rc=$?
    echo "[$(date '+%H:%M:%S')] \$ ${GRUB_REGEN[*]}" >> "$LOG_FILE"
    echo "$out" >> "$LOG_FILE"
    if [ $rc -eq 0 ]; then
        rescue_card_refresh
        return 0
    fi

    log_error "$(t 'Falló %s (código %s). El menú de arranque anterior sigue intacto.' "${GRUB_REGEN[0]}" "$rc")"
    echo -e "${YELLOW}$(t 'Últimas líneas del error:')${NC}"
    tail -8 <<< "$out" | sed 's/^/   /'
    if [ -d /etc/grub.d/proxifiedScripts ]; then
        echo -e "${YELLOW}⚠ $(t 'Grub Customizer cambió los scripts de /etc/grub.d: suele ser la causa de este error.')${NC}"
        echo -e "${YELLOW}  $(t 'Deshazlo en: opción %s → 9 (Personalizar menú) → 7' "$(menu_n arranque)")${NC}"
    fi
    return $rc
}

# Scripts de /etc/grub.d cuyo nombre contiene el texto dado, con cualquier número
# delante: Grub Customizer los renumera (37_uefi-firmware) o los cambia por *_proxy
grub_scripts() {
    local f
    for f in /etc/grub.d/[0-9][0-9]_*"$1"*; do
        [ -f "$f" ] && echo "$f"
    done
}

# Oculto = existe y ninguno de sus scripts es ejecutable
grub_scripts_hidden() {
    local f found=false
    while IFS= read -r f; do
        found=true
        [ -x "$f" ] && return 1
    done < <(grub_scripts "$1")
    $found
}

grub_scripts_chmod() {
    local mode="$1" f
    while IFS= read -r f; do
        sudo chmod "$mode" "$f"
    done < <(grub_scripts "$2")
}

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

# Entradas del grub.cfg actual: "script|ruta visible|título"
grub_cfg_entries() {
    sudo awk -v q="'" '
        /^### BEGIN / { src = $3; next }
        /^submenu / { s = $0; sub("^submenu[ \t]+[" q "\"]", "", s); sub("[" q "\"].*", "", s); next }
        /^}/ { s = ""; next }
        /^[ \t]*menuentry / {
            t = $0; sub("^[ \t]*menuentry[ \t]+[" q "\"]", "", t); sub("[" q "\"].*", "", t)
            print src "|" (s != "" ? s " › " t : t) "|" t
        }
    ' "$GRUB_CFG" 2>/dev/null
}

grub_hide_entries() {
    # Con Grub Customizer activo sus *_proxy duplican las entradas y aplican sus
    # propias reglas: hay que deshacerlo antes de filtrar
    if [ -d /etc/grub.d/proxifiedScripts ]; then
        echo -e "${YELLOW}⚠ Grub Customizer está activo: genera cada entrada dos veces y aplica sus propias${NC}"
        echo -e "${YELLOW}  reglas, así que primero hay que deshacer sus cambios (se guarda una copia).${NC}\n"
        undo_grub_customizer || return 1
        [ -d /etc/grub.d/proxifiedScripts ] && return 0
        echo ""
    fi
    local entries=() tags=() line src shown title i=0 hidden=()
    on() { if "$@"; then echo "|ON"; fi; }
    if grub_uses_bls; then
        echo -e "${YELLOW}ℹ En ${BOOT_DISTRO} los kernels van en formato BLS: no aparecen en esta lista y no se ocultan.${NC}"
        echo -e "${YELLOW}  Sí se pueden ocultar Windows, otros sistemas, memtest y la configuración UEFI.${NC}\n"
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

    CHECKLIST_NOTAGS=true checklist_select "Ocultar entradas" \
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
        log_error "No puedes ocultar todas las entradas de ${BOOT_DISTRO}: no podrías arrancarlo. No se cambió nada."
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
        log_success "Menú actualizado: ${#new_hidden[@]} entradas ocultas"
        return 0
    fi
    # Seguro: si el menú nuevo no se pudo generar, se vuelve a la lista anterior
    log_warning "Se deshace este último cambio para que el menú siga funcionando"
    printf '%s\n' "$previous" | sed '/^$/d' | sudo tee "$GRUB_HIDDEN_LIST" > /dev/null
    regen_grub && log_success "Menú de arranque como estaba antes de este cambio"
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

# Otros sistemas antes que Ubuntu: un script que corre antes que 10_linux llama a
# 30_os-prober, y el original queda desactivado con GRUB_DISABLE_OS_PROBER=true.
grub_others_first_toggle() {
    if [ -f "$GRUB_OTHERS_FIRST" ]; then
        confirm "${PURPLE}$(t 'Los otros sistemas ya aparecen primero. ¿Volver a mostrar %s primero?' "${BOOT_DISTRO}")${NC}" || return 0
        sudo rm -f "$GRUB_OTHERS_FIRST"
        set_grub_var GRUB_DISABLE_OS_PROBER false
        regen_grub && log_success "$(t '%s vuelve a estar primero en el menú' "${BOOT_DISTRO}")"
        return
    fi
    confirm "${PURPLE}$(t '¿Mostrar Windows y los otros sistemas ANTES que %s en el menú?' "${BOOT_DISTRO}")${NC}" || return 0
    command -v os-prober &> /dev/null || boot_pkg_install os-prober || return 1
    write_others_first_script
    set_grub_var GRUB_DISABLE_OS_PROBER true
    # Que el orden no cambie lo que arranca solo: Ubuntu sigue siendo el predeterminado
    ensure_grub_saved
    [ $? -eq 1 ] && return 1
    regen_grub || return 1
    local saved kubuntu
    saved=$(grub_editenv_list | sed -n 's/^saved_entry=//p')
    if [ -z "$saved" ] || [ "$saved" = "0" ]; then
        kubuntu=$(grub_menu_entries | grep -m1 '^gnulinux-simple-' | cut -d'|' -f1)
        [ -n "$kubuntu" ] && grub_set_default "$kubuntu"
    fi
    log_success "$(t 'Los otros sistemas aparecen primero (%s sigue arrancando por defecto; cámbialo con la opción 6)' "${BOOT_DISTRO}")"
}

grub_remember_last_toggle() {
    if grep -q '^GRUB_SAVEDEFAULT=true' /etc/default/grub; then
        confirm "${PURPLE}$(t 'GRUB recuerda el último sistema elegido. ¿Desactivarlo?')${NC}" || return 0
        set_grub_var GRUB_SAVEDEFAULT false
        regen_grub && log_success "$(t 'GRUB arrancará siempre la entrada por defecto (opción 6)')"
        return
    fi
    confirm "${PURPLE}$(t '¿Que GRUB arranque solo el último sistema que elegiste en el menú?')${NC}" || return 0
    ensure_grub_saved
    [ $? -eq 1 ] && return 1
    set_grub_var GRUB_SAVEDEFAULT true
    regen_grub && log_success "$(t 'GRUB recordará el último sistema elegido')"
}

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
    echo -e "  ${PURPLE}1)${NC} Colores Tokyo Night (azul y lila)"
    echo -e "  ${PURPLE}2)${NC} Colores alto contraste (blanco y negro)"
    echo -e "  ${PURPLE}3)${NC} Colores verde terminal"
    echo -e "  ${PURPLE}4)${NC} Colores originales de tu distribución"
    echo -e "  ${PURPLE}5)${NC} Imagen de fondo (PNG o JPG)"
    echo -e "  ${PURPLE}6)${NC} Quitar la imagen de fondo"
    echo -e "  ${PURPLE}7)${NC} Resolución del menú"
    echo -e "\n  ${PURPLE}0)${NC} 🔙 Volver"
    echo ""
    read -r -p "📌 Opción: " option
    case $option in
        1) grub_set_colors light-blue/black black/light-magenta ;;
        2) grub_set_colors white/black black/white ;;
        3) grub_set_colors light-green/black black/light-green ;;
        4) sudo rm -f "$GRUB_LOOK_FILE" ;;
        5)
            read -r -p "🖼 Ruta de la imagen (puedes arrastrarla desde Dolphin; Enter = volver): " file
            if [ -z "$file" ] || [ "$file" = 0 ]; then
                echo -e "${YELLOW}ℹ No se cambió nada${NC}"
                return 0
            fi
            file=${file//\'/}
            file=${file/#\~/$HOME}
            ext=$(tr '[:upper:]' '[:lower:]' <<< "${file##*.}")
            if [ ! -f "$file" ] || [[ ! "$ext" =~ ^(png|jpg|jpeg|tga)$ ]]; then
                log_error "No es una imagen PNG, JPG o TGA: $file"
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
            echo -e "  1) Automática  2) 1920x1080  3) 1366x768  4) 1280x1024  5) 1024x768  0) Volver"
            read -r -p "📌 Resolución: " option
            case $option in
                1) set_grub_var GRUB_GFXMODE auto ;;
                2) set_grub_var GRUB_GFXMODE 1920x1080 ;;
                3) set_grub_var GRUB_GFXMODE 1366x768 ;;
                4) set_grub_var GRUB_GFXMODE 1280x1024 ;;
                5) set_grub_var GRUB_GFXMODE 1024x768 ;;
                *) echo -e "${YELLOW}ℹ No se cambió nada${NC}"; return 0 ;;
            esac
            ;;
        *) echo -e "${YELLOW}ℹ No se cambió nada${NC}"; return 0 ;;
    esac
    regen_grub && log_success "Apariencia del menú actualizada (se ve al reiniciar)"
    if grep -q '^GRUB_TIMEOUT_STYLE=hidden' /etc/default/grub; then
        echo -e "${YELLOW}ℹ El menú está oculto al arrancar: dale unos segundos con la opción 6 para verlo${NC}"
    fi
}

# Parámetros con los que arranca el kernel (GRUB_CMDLINE_LINUX_DEFAULT)
# ------------------------------------------------------------
# Arranque detallado (verbose): quita la pantalla de carga (splash, Plymouth) y el arranque silencioso
# (quiet) para ver los errores que el inicio decorado tapa.
# Sirve en todas las distros del menú de arranque (Ubuntu, Debian, Arch, Manjaro, Fedora, openSUSE)
# y recuerda cómo estaba, para volver exactamente a eso.
# ------------------------------------------------------------
BOOT_VERBOSE_STATE="$STATE_DIR/arranque-con-mensajes.txt"
BOOT_VERBOSE_DROPIN="/etc/default/grub.d/99-ultimate-tools-ver-arranque.cfg"
# Palabras que esconden los mensajes: logo (splash, rhgb en Fedora, splash=silent en openSUSE),
# modo silencioso (quiet), y niveles de registro bajos (loglevel=3 en Arch, udev, systemd)
BOOT_QUIET_RE='^(quiet|splash|splash=.*|rhgb|loglevel=[0-3]|rd\.udev\.log_level=.*|udev\.log_level=.*|udev\.log_priority=.*|rd\.systemd\.show_status=.*|systemd\.show_status=.*|vt\.global_cursor_default=0)$'

boot_strip_quiet() {
    local w words=() out=()
    read -r -a words <<< "$1"
    for w in "${words[@]}"; do
        [[ "$w" =~ $BOOT_QUIET_RE ]] || out+=("$w")
    done
    echo "${out[*]}"
}

# Valor real de una variable de GRUB. En Ubuntu y Debian los archivos de /etc/default/grub.d
# se leen después y pueden pisarlo (pasa en imágenes de la nube); el archivo de este script no cuenta.
grub_effective_var() {
    (
        # shellcheck disable=SC1091
        . /etc/default/grub 2> /dev/null
        if [ "$BOOT_FAMILY" = debian ]; then
            for f in /etc/default/grub.d/*.cfg; do
                # shellcheck disable=SC1090
                [ -e "$f" ] && [ "$f" != "$BOOT_VERBOSE_DROPIN" ] && [ "$f" != "$BOOT_NOMODESET_DROPIN" ] && . "$f"
            done
        fi
        eval "printf '%s' \"\${$1}\""
    )
}

# Lo anotado por el script, o su archivo en /etc/default/grub.d (desde un Live no está la nota del usuario)
boot_verbose_active() { [ -f "$BOOT_VERBOSE_STATE" ] || [ -f "$BOOT_VERBOSE_DROPIN" ]; }

# Valor entre comillas dobles, escapado para /etc/default/grub (parámetros como acpi_osi="Windows 2020")
grub_quote() {
    local v="$1"
    v=${v//\\/\\\\}
    v=${v//\"/\\\"}
    v=${v//\$/\\\$}
    v=${v//\`/\\\`}
    printf '"%s"' "$v"
}

boot_verbose_on() {
    local cur_def cur_lin new_def new_lin w removed=""
    cur_def=$(grub_effective_var GRUB_CMDLINE_LINUX_DEFAULT)
    cur_lin=$(grub_effective_var GRUB_CMDLINE_LINUX)
    new_def=$(boot_strip_quiet "$cur_def")
    new_lin=$(boot_strip_quiet "$cur_lin")
    local words=()
    read -r -a words <<< "$cur_def $cur_lin"
    for w in "${words[@]}"; do
        [[ "$w" =~ $BOOT_QUIET_RE ]] && [[ " $removed " != *" $w "* ]] && removed+="$w "
    done
    removed=${removed% }
    if [ -z "$removed" ] && ! boot_verbose_active; then
        echo -e "${GREEN}✓ $(t 'El arranque ya es detallado (no hay pantalla de carga ni quiet)')${NC}"
        return 0
    fi
    echo -e "${PURPLE}$(t 'Se quita:')${NC} ${removed:-nada nuevo}"
    mkdir -p "$STATE_DIR"
    if [ "$BOOT_FAMILY" = debian ] && [ -d /etc/default/grub.d ]; then
        # Un archivo propio que se lee al final: /etc/default/grub no se toca y se deshace borrándolo
        {
            echo "# Ubuntu Ultimate Tools: arranque detallado (se deshace en el menú de arranque → 16)"
            [ "$new_def" != "$cur_def" ] && echo "GRUB_CMDLINE_LINUX_DEFAULT=$(grub_quote "$new_def")"
            [ "$new_lin" != "$cur_lin" ] && echo "GRUB_CMDLINE_LINUX=$(grub_quote "$new_lin")"
        } | sudo tee "$BOOT_VERBOSE_DROPIN" > /dev/null
        boot_verbose_active || echo "modo=archivo" > "$BOOT_VERBOSE_STATE"
    else
        # Se anotan los valores originales una sola vez, para volver exactamente a ellos
        if ! boot_verbose_active; then
            {
                echo "modo=default"
                [ "$new_def" != "$cur_def" ] && echo "orig_default=$cur_def"
                [ "$new_lin" != "$cur_lin" ] && echo "orig_linux=$cur_lin"
            } > "$BOOT_VERBOSE_STATE"
        fi
        [ "$new_def" != "$cur_def" ] && set_grub_var GRUB_CMDLINE_LINUX_DEFAULT "$(grub_quote "$new_def")"
        [ "$new_lin" != "$cur_lin" ] && set_grub_var GRUB_CMDLINE_LINUX "$(grub_quote "$new_lin")"
    fi
    # Fedora y openSUSE con BLS: cada kernel guarda sus parámetros, se cambian con grubby
    if [ -n "$removed" ] && grub_uses_bls && command -v grubby &> /dev/null; then
        run "No se pudieron cambiar los parámetros de los kernels" sudo grubby --update-kernel=ALL --remove-args="$removed" \
            && echo "bls_quitados=$removed" >> "$BOOT_VERBOSE_STATE"
    fi
    regen_grub || return 1
    log_success "$(t 'Arranque detallado activado: al reiniciar vas a ver cada paso y los errores, sin pantalla de carga')"
    echo -e "${CYAN}ℹ $(t 'Si el arranque se queda trabado, la última línea es la pista de qué falla (sácale una foto).')${NC}"
    echo -e "${CYAN}  $(t 'Para restaurar la pantalla de carga: esta misma opción.')${NC}"
}

boot_verbose_off() {
    local mode orig_def orig_lin bls
    mode=$(sed -n 's/^modo=//p' "$BOOT_VERBOSE_STATE" 2>/dev/null)
    orig_def=$(sed -n 's/^orig_default=//p' "$BOOT_VERBOSE_STATE" 2>/dev/null)
    orig_lin=$(sed -n 's/^orig_linux=//p' "$BOOT_VERBOSE_STATE" 2>/dev/null)
    bls=$(sed -n 's/^bls_quitados=//p' "$BOOT_VERBOSE_STATE" 2>/dev/null | head -1)
    # Sin la nota (otro usuario, o desde un Live USB): alcanza con borrar el archivo propio
    if [ "$mode" = archivo ] || { [ -z "$mode" ] && [ -f "$BOOT_VERBOSE_DROPIN" ]; }; then
        sudo rm -f "$BOOT_VERBOSE_DROPIN"
    else
        grep -qs '^orig_default=' "$BOOT_VERBOSE_STATE" && set_grub_var GRUB_CMDLINE_LINUX_DEFAULT "$(grub_quote "$orig_def")"
        grep -qs '^orig_linux=' "$BOOT_VERBOSE_STATE" && set_grub_var GRUB_CMDLINE_LINUX "$(grub_quote "$orig_lin")"
    fi
    if [ -n "$bls" ] && command -v grubby &> /dev/null; then
        run "No se pudieron restaurar los parámetros de los kernels" sudo grubby --update-kernel=ALL --args="$bls"
    fi
    rm -f "$BOOT_VERBOSE_STATE"
    regen_grub && log_success "$(t 'Pantalla de carga restaurada: el arranque vuelve a como estaba')"
}

boot_verbose_menu() {
    echo -e "${PURPLE}🐞 $(t 'ARRANQUE DETALLADO (verbose)')${NC}\n"
    echo -e "   $(t 'Muchas distros arrancan con una pantalla de carga decorada (splash, la dibuja Plymouth) y en')"
    echo -e "   $(t 'modo silencioso (quiet): eso tapa los errores. En arranque detallado ves cada paso y cada fallo.')"
    echo -e "   $(t 'La pantalla de carga se puede restaurar cuando quieras desde esta misma opción.')\n"
    echo -e "   $(t 'Parámetros ahora:') ${CYAN}$(grub_effective_var GRUB_CMDLINE_LINUX) $(grub_effective_var GRUB_CMDLINE_LINUX_DEFAULT)${NC}"
    echo -e "   ${CYAN}💡 $(t 'Solo para un arranque: en el menú de GRUB pulsa '\''e'\'', borra '\''quiet splash'\'' y pulsa Ctrl+X;')${NC}"
    echo -e "   ${CYAN}   $(t 'en Ubuntu también puedes pulsar Esc mientras se ve el logo.')${NC}\n"
    if boot_verbose_active; then
        echo -e "   $(t 'Estado:') ${GREEN}$(t 'arranque detallado activado')${NC} ($(t 'lo cambió el script)')\n"
        confirm "${PURPLE}$(t '¿Restaurar la pantalla de carga (splash) y el arranque silencioso?')${NC}" && boot_verbose_off
    else
        echo -e "   $(t 'Estado:') ${YELLOW}$(t 'arranque con pantalla de carga (como viene de fábrica)')${NC}\n"
        confirm "${PURPLE}$(t '¿Activar el arranque detallado (quitar la pantalla de carga)?')${NC}" && boot_verbose_on
    fi
}

# ------------------------------------------------------------
# Video: pantalla negra o trabada al arrancar (opción 18 del menú de arranque)
# Modo seguro de video (nomodeset) y rescate del driver de NVIDIA: recompilarlo para los kernels
# instalados o quitarlo y volver al driver libre (nouveau). Sirve con el sistema arrancado y desde
# un Live USB (entra al sistema del disco). Cada familia usa sus comandos (apt, dnf, pacman, zypper)
# ------------------------------------------------------------
# En Ubuntu y Debian, un archivo propio que agrega nomodeset (se lee después del de arranque detallado)
BOOT_NOMODESET_DROPIN="/etc/default/grub.d/99-ultimate-tools-video-seguro.cfg"
# Parámetros que deja el driver de NVIDIA (RPM Fusion los pone en Fedora) y que molestan sin él
BOOT_NVIDIA_ARGS_RE='^(rd\.driver\.blacklist=nouveau|modprobe\.blacklist=nouveau|nouveau\.modeset=0|nvidia-drm\.modeset=.*|nvidia-drm\.fbdev=.*)$'

# Los parámetros de una variable de GRUB sin las palabras que cumplen la expresión
boot_cmdline_without() {
    local w words=() out=()
    read -r -a words <<< "$1"
    for w in "${words[@]}"; do
        [[ "$w" =~ $2 ]] || out+=("$w")
    done
    echo "${out[*]}"
}

boot_nomodeset_active() {
    [ -f "$BOOT_NOMODESET_DROPIN" ] && return 0
    [[ " $(grub_effective_var GRUB_CMDLINE_LINUX) $(grub_effective_var GRUB_CMDLINE_LINUX_DEFAULT) " == *" nomodeset "* ]]
}

boot_nomodeset_on() {
    local cur
    if boot_nomodeset_active; then
        echo -e "${GREEN}✓ $(t 'El modo seguro de video ya está activado')${NC}"
        return 0
    fi
    if [ "$BOOT_FAMILY" = debian ] && [ -d /etc/default/grub.d ]; then
        # Se suma a lo que haya (no se toca /etc/default/grub) y se deshace borrando el archivo
        printf '%s\n' "# Linux Ultimate Tools: modo seguro de video (se quita en el menú de arranque → 18)" \
            'GRUB_CMDLINE_LINUX="$GRUB_CMDLINE_LINUX nomodeset"' | sudo tee "$BOOT_NOMODESET_DROPIN" > /dev/null
    else
        cur=$(grub_effective_var GRUB_CMDLINE_LINUX)
        set_grub_var GRUB_CMDLINE_LINUX "$(grub_quote "$(xargs <<< "$cur nomodeset")")"
    fi
    # Fedora y openSUSE con BLS: cada kernel guarda sus parámetros
    if grub_uses_bls && command -v grubby &> /dev/null; then
        run "No se pudo agregar nomodeset a los kernels" sudo grubby --update-kernel=ALL --args=nomodeset
    fi
    regen_grub || return 1
    log_success "$(t 'Modo seguro de video activado: arranca con video básico, sin el driver de la placa')"
    echo -e "${CYAN}ℹ $(t 'La imagen puede verse con baja resolución y sin aceleración: es para poder entrar y arreglar el driver.')${NC}"
    echo -e "${CYAN}  $(t 'Cuando esté arreglado, quítalo desde esta misma opción.')${NC}"
}

boot_nomodeset_off() {
    local var cur new
    sudo rm -f "$BOOT_NOMODESET_DROPIN"
    for var in GRUB_CMDLINE_LINUX GRUB_CMDLINE_LINUX_DEFAULT; do
        cur=$(sed -n "s/^$var=//p" /etc/default/grub 2>/dev/null | tail -n1)
        cur=${cur#[\"\']}; cur=${cur%[\"\']}
        new=$(boot_cmdline_without "$cur" '^nomodeset$')
        [ "$new" != "$(xargs <<< "$cur")" ] && set_grub_var "$var" "$(grub_quote "$new")"
    done
    if grub_uses_bls && command -v grubby &> /dev/null; then
        run "No se pudo quitar nomodeset de los kernels" sudo grubby --update-kernel=ALL --remove-args=nomodeset
    fi
    regen_grub && log_success "$(t 'Modo seguro de video quitado: vuelve a arrancar con el driver de la placa')"
}

# ¿Hay una placa NVIDIA en el equipo? (se lee del hardware: sirve igual desde el Live)
boot_nvidia_gpu() {
    local d
    for d in /sys/bus/pci/devices/*; do
        [ "$(cat "$d/vendor" 2>/dev/null)" = 0x10de ] && [[ "$(cat "$d/class" 2>/dev/null)" == 0x03* ]] && return 0
    done
    return 1
}

# Paquetes del driver de NVIDIA instalados (no el firmware que usa el driver libre)
boot_nvidia_pkgs() {
    case $BOOT_FAMILY in
        debian)
            dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null \
                | awk '$1 ~ /^.i/ && $2 ~ /^(nvidia-|libnvidia-|xserver-xorg-video-nvidia|linux-modules-nvidia-|linux-objects-nvidia-|linux-signatures-nvidia-)/ {print $2}' ;;
        fedora|suse)
            rpm -qa --qf '%{NAME}\n' 2>/dev/null \
                | grep -E '^(akmod-nvidia|kmod-nvidia|xorg-x11-drv-nvidia|nvidia-|libnvidia-)' | grep -vE '^nvidia-gpu-firmware' ;;
        arch)
            pacman -Qq 2>/dev/null | grep -E '^(lib32-)?(nvidia|opencl-nvidia)' ;;
    esac | sort -u
}

# Kernels instalados en el sistema (sus carpetas de módulos)
boot_kernels() {
    local d
    for d in /lib/modules/*/; do
        [ -f "${d}modules.dep" ] || [ -d "${d}kernel" ] || continue
        basename "$d"
    done | sort -V
}

# Vuelve a armar el initramfs de todos los kernels (lleva o no el driver de video adentro)
boot_initramfs_rebuild() {
    echo -e "${PURPLE}🔄 $(t 'Rearmando el initramfs de los kernels...')${NC}"
    case $BOOT_FAMILY in
        debian) run_visible "No se pudo rearmar el initramfs" sudo update-initramfs -u -k all ;;
        fedora|suse) run_visible "No se pudo rearmar el initramfs" sudo dracut --force --regenerate-all ;;
        arch) run_visible "No se pudo rearmar el initramfs" sudo mkinitcpio -P ;;
    esac
}

# Recompila el driver para cada kernel instalado (akmods en Fedora, DKMS en las demás)
boot_nvidia_rebuild() {
    local k ok=0 fail=0
    if [ "$BOOT_FAMILY" = fedora ] && command -v akmods &> /dev/null; then
        for k in $(boot_kernels); do
            echo -e "\n${PURPLE}🔧 $(t 'Kernel %s' "$k")${NC}"
            if run_visible "No se pudo compilar el driver para $k" sudo akmods --force --kernels "$k"; then ok=$((ok + 1)); else fail=$((fail + 1)); fi
        done
    elif command -v dkms &> /dev/null && dkms status 2>/dev/null | grep -qi nvidia; then
        for k in $(boot_kernels); do
            echo -e "\n${PURPLE}🔧 $(t 'Kernel %s' "$k")${NC}"
            if [ ! -e "/lib/modules/$k/build" ]; then
                echo -e "${YELLOW}  ⚠ $(t 'Faltan los encabezados (headers) de %s: no se puede compilar para ese kernel' "$k")${NC}"
                fail=$((fail + 1))
                continue
            fi
            if run_visible "No se pudo compilar el driver para $k" sudo dkms autoinstall -k "$k"; then ok=$((ok + 1)); else fail=$((fail + 1)); fi
        done
    else
        case $BOOT_FAMILY in
            debian) echo -e "${YELLOW}ℹ $(t 'Tu driver viene ya armado para cada kernel (paquetes linux-modules-nvidia): no se compila.')${NC}"
                    echo -e "${YELLOW}  $(t 'Si con un kernel nuevo no arranca, elige el anterior (menú de arranque → 6) o quita el driver (opción 3).')${NC}" ;;
            arch) echo -e "${YELLOW}ℹ $(t 'Tu driver viene armado para el kernel de Arch (nvidia / nvidia-open): no se compila.')${NC}"
                  echo -e "${YELLOW}  $(t 'Tiene que ser de la misma actualización que el kernel: se arregla con '\''sudo pacman -Syu'\''')${NC}"
                  echo -e "${YELLOW}  $(t 'con el sistema arrancado (con nomodeset), o quitando el driver (opción 3).')${NC}" ;;
            *) echo -e "${YELLOW}ℹ $(t 'No encontré cómo recompilar el driver en %s (ni akmods ni DKMS).' "$BOOT_DISTRO")${NC}"
               echo -e "${YELLOW}  $(t 'Arráncalo con el modo seguro de video (opción 1) y reinstala el driver desde el sistema.')${NC}" ;;
        esac
        return 1
    fi
    [ $ok -gt 0 ] && boot_initramfs_rebuild
    if [ $fail -eq 0 ]; then
        log_success "$(t 'Driver de NVIDIA compilado para %s kernel(s)' "$ok")"
    else
        log_warning "$(t 'Compilado para %s kernel(s); falló en %s (si no arranca: modo seguro de video o quitar el driver)' "$ok" "$fail")"
    fi
}

# Quita el driver de NVIDIA y lo que bloquea al driver libre (nouveau)
boot_nvidia_remove() {
    local pkgs f var cur new changed=false
    mapfile -t pkgs < <(boot_nvidia_pkgs)
    [ ${#pkgs[@]} -gt 0 ] || { echo -e "${GREEN}✓ $(t 'No hay paquetes del driver de NVIDIA instalados')${NC}"; return 0; }
    echo -e "${PURPLE}$(t 'Se quitan:')${NC} ${pkgs[*]}"
    confirm "${YELLOW}$(t '¿Quitar el driver de NVIDIA? El equipo va a usar el driver libre (nouveau); después lo puedes volver a instalar')${NC}" || return 0
    case $BOOT_FAMILY in
        debian) run_visible "No se pudo quitar el driver" sudo apt-get purge -y "${pkgs[@]}" || return 1 ;;
        fedora) run_visible "No se pudo quitar el driver" sudo dnf remove -y "${pkgs[@]}" || return 1 ;;
        suse) run_visible "No se pudo quitar el driver" sudo zypper --non-interactive remove "${pkgs[@]}" || return 1 ;;
        arch) run_visible "No se pudo quitar el driver" sudo pacman -Rns --noconfirm "${pkgs[@]}" || return 1 ;;
        *) log_error "$(t 'No sé quitar paquetes en %s' "$BOOT_DISTRO")"; return 1 ;;
    esac
    # Bloqueos de nouveau que quedaron sueltos (hechos a mano o por otros programas): se apagan, no se borran
    for f in /etc/modprobe.d/*.conf; do
        [ -f "$f" ] && grep -Eq '^[[:space:]]*(blacklist[[:space:]]+nouveau|options[[:space:]]+nouveau[[:space:]]+modeset=0)' "$f" || continue
        sudo mv "$f" "$f.desactivado-ultimate-tools" && echo -e "  ${GREEN}✓${NC} $(t 'Desactivado %s (queda como %s.desactivado-ultimate-tools)' "$f" "$f")"
    done
    # Parámetros del kernel que dejó el driver (bloquear nouveau, nvidia-drm.modeset...)
    for var in GRUB_CMDLINE_LINUX GRUB_CMDLINE_LINUX_DEFAULT; do
        cur=$(sed -n "s/^$var=//p" /etc/default/grub 2>/dev/null | tail -n1)
        cur=${cur#[\"\']}; cur=${cur%[\"\']}
        new=$(boot_cmdline_without "$cur" "$BOOT_NVIDIA_ARGS_RE")
        [ "$new" != "$(xargs <<< "$cur")" ] && { set_grub_var "$var" "$(grub_quote "$new")"; changed=true; }
    done
    if grub_uses_bls && command -v grubby &> /dev/null; then
        sudo grubby --update-kernel=ALL --remove-args="rd.driver.blacklist=nouveau modprobe.blacklist=nouveau nouveau.modeset=0 nvidia-drm.modeset=1 nvidia-drm.fbdev=1" >> "$LOG_FILE" 2>&1
        changed=true
    fi
    boot_initramfs_rebuild
    $changed && grub_available && regen_grub
    log_success "$(t 'Driver de NVIDIA quitado: al reiniciar usa el driver libre (nouveau)')"
    boot_nomodeset_active && echo -e "${CYAN}ℹ $(t 'El modo seguro de video sigue activado: si arranca bien, quítalo (opción 1) para tener la resolución completa.')${NC}"
}

boot_video_menu() {
    local option pkgs has_grub=false nv=false
    grub_available && has_grub=true
    boot_nvidia_gpu && nv=true
    pkgs=$(boot_nvidia_pkgs | tr '\n' ' ')
    echo -e "${PURPLE}🖥 $(t 'VIDEO: PANTALLA NEGRA O TRABADA AL ARRANCAR')${NC}\n"
    echo -e "   $(t 'Suele pasar con el driver de la placa de video, sobre todo NVIDIA después de actualizar el kernel:')"
    echo -e "   $(t 'el driver no se armó para el kernel nuevo y la pantalla queda negra o trabada.')"
    echo -e "   ${CYAN}💡 $(t 'Para un solo arranque: en el menú de GRUB pulsa '\''e'\'', agrega '\''nomodeset'\'' al final de la línea')${NC}"
    echo -e "   ${CYAN}   $(t 'que empieza con '\''linux'\'' y pulsa Ctrl+X.')${NC}\n"
    echo -e "   Placa NVIDIA: $($nv && echo "${GREEN}sí${NC}" || echo "no detectada")"
    if [ -n "$pkgs" ]; then
        echo -e "   Driver de NVIDIA instalado: ${GREEN}sí${NC} ($(wc -w <<< "$pkgs") paquetes)"
    else
        echo -e "   $(t 'Driver de NVIDIA instalado: no')"
    fi
    if $has_grub; then
        echo -e "   Modo seguro de video: $(boot_nomodeset_active && echo "${YELLOW}activado${NC}" || echo "no")"
    fi
    echo ""
    if $has_grub; then
        if boot_nomodeset_active; then
            echo -e "  ${PURPLE}1)${NC} $(t 'Quitar el modo seguro de video (volver a usar el driver de la placa)')"
        else
            echo -e "  ${PURPLE}1)${NC} $(t 'Modo seguro de video (nomodeset): arrancar con video básico para poder entrar')"
        fi
    else
        echo -e "  \033[2m 1) $(t 'Modo seguro de video  (no aplica: el sistema no usa GRUB)')\033[0m"
    fi
    if [ -n "$pkgs" ]; then
        echo -e "  ${PURPLE}2)${NC} $(t 'Recompilar el driver de NVIDIA para los kernels instalados (%s)' "$(boot_kernels | xargs)")"
        echo -e "  ${PURPLE}3)${NC} $(t 'Quitar el driver de NVIDIA y volver al driver libre (nouveau)')"
    else
        echo -e "  \033[2m 2) $(t 'Recompilar el driver de NVIDIA  (no hay driver de NVIDIA instalado)')\033[0m"
        echo -e "  \033[2m 3) $(t 'Quitar el driver de NVIDIA  (no hay driver de NVIDIA instalado)')\033[0m"
    fi
    echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Opción:') " option
    case $option in
        1)
            $has_grub || { echo -e "${YELLOW}ℹ $(t 'Sin GRUB no se puede agregar nomodeset desde aquí')${NC}"; return 0; }
            if boot_nomodeset_active; then
                confirm "${PURPLE}$(t '¿Quitar el modo seguro de video?')${NC}" && boot_nomodeset_off
            else
                confirm "${PURPLE}$(t '¿Activar el modo seguro de video (nomodeset)?')${NC}" && boot_nomodeset_on
            fi ;;
        2)
            [ -n "$pkgs" ] || { echo -e "${YELLOW}ℹ $(t 'No hay driver de NVIDIA instalado')${NC}"; return 0; }
            confirm "${PURPLE}$(t '¿Recompilar el driver de NVIDIA para cada kernel instalado?')${NC}" && boot_nvidia_rebuild ;;
        3)
            [ -n "$pkgs" ] || { echo -e "${YELLOW}ℹ $(t 'No hay driver de NVIDIA instalado')${NC}"; return 0; }
            boot_nvidia_remove ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}" ;;
    esac
}

grub_kernel_params_menu() {
    local current option params word
    current=$(sed -n 's/^GRUB_CMDLINE_LINUX_DEFAULT=//p' /etc/default/grub | tr -d '"')
    echo -e "${PURPLE}⚙ $(t 'Parámetros actuales:')${NC} ${current:-(ninguno)}\n"
    echo -e "  ${PURPLE}1)${NC} $(t 'Arranque detallado (verbose): quitar la pantalla de carga para ver errores')"
    echo -e "  ${PURPLE}2)${NC} $(t 'Restaurar la pantalla de carga y el arranque silencioso (como estaba, o '\''quiet splash'\'')')"
    echo -e "  ${PURPLE}3)${NC} $(t 'Escribirlos a mano')"
    if boot_nomodeset_active; then
        echo -e "  ${PURPLE}4)${NC} $(t 'Quitar el modo seguro de video (nomodeset)')"
    else
        echo -e "  ${PURPLE}4)${NC} $(t 'Modo seguro de video (nomodeset): para la pantalla negra por el driver de video')"
    fi
    echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Opción:') " option
    case $option in
        1) boot_verbose_on; return ;;
        4) if boot_nomodeset_active; then boot_nomodeset_off; else boot_nomodeset_on; fi; return ;;
        2) if boot_verbose_active; then boot_verbose_off; return; fi ;;&
        2)
            params=""
            for word in $current; do
                [[ "$word" == "quiet" || "$word" == "splash" ]] || params+="$word "
            done
            [ "$option" = 2 ] && params="quiet splash $params"
            ;;
        3)
            read -r -e -i "$current" -p "✏ Parámetros: " params
            ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}"; return 0 ;;
    esac
    params=$(xargs <<< "$params")
    set_grub_var GRUB_CMDLINE_LINUX_DEFAULT "\"$params\""
    regen_grub && log_success "$(t 'Parámetros del kernel: %s (se aplican al reiniciar)' "${params:-(ninguno)}")"
}

# Deshace los cambios de Grub Customizer en /etc/grub.d sin usar el programa:
# cada script original de un paquete vuelve a su nombre (desde su copia renumerada,
# desde proxifiedScripts o reinstalando el paquete) y se quita todo lo demás.
# Antes se guarda una copia completa de /etc/grub.d.
undo_grub_customizer() {
    if [ ! -d /etc/grub.d/proxifiedScripts ]; then
        echo -e "${GREEN}✓ Grub Customizer no modificó /etc/grub.d${NC}"
        return 0
    fi
    echo -e "${PURPLE}Grub Customizer cambió los scripts de GRUB: los renumeró, los movió a${NC}"
    echo -e "${PURPLE}proxifiedScripts y puso los suyos (*_proxy). Esto los deja como los instala ${BOOT_DISTRO}.${NC}\n"
    confirm "${PURPLE}¿Deshacer los cambios de Grub Customizer?${NC}" || return 0

    local backup
    backup="/etc/grub.d.antes-de-deshacer-grub-customizer-$(date +%Y%m%d-%H%M%S)"
    run "No se pudo hacer la copia de seguridad" sudo cp -a /etc/grub.d "$backup" || return 1
    log_success "Copia de seguridad: $backup"

    # Scripts que instalan los paquetes (grub-common, memtest86+, fwupd...)
    local owned=() owners=() pkgs=() path name candidate missing_pkgs=()
    mapfile -t owners < <(boot_grubd_owned)
    mapfile -t owned < <(printf '%s\n' "${owners[@]}" | awk 'NF == 2 {print $2}' | sort -u)
    # Seguro: sin la lista de los originales no se toca nada (se borraría todo)
    if ! printf '%s\n' "${owned[@]}" | grep -q '/00_header$' \
        || ! printf '%s\n' "${owned[@]}" | grep -q '/10_linux$'; then
        log_error "No se pudo saber qué scripts instalan los paquetes de ${BOOT_DISTRO}: no se cambió nada"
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
            echo -e "  ${GREEN}✓ ${path##*/} vuelve a su lugar${NC}"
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
        echo -e "${PURPLE}📦 Recuperando del paquete: ${missing_pkgs[*]}${NC}"
        run "No se pudieron recuperar los scripts originales" boot_pkg_reinstall "${missing_pkgs[@]}"
    fi

    if regen_grub; then
        log_success "Cambios de Grub Customizer deshechos"
    else
        log_error "${GRUB_REGEN[0]} sigue fallando: la copia de /etc/grub.d está en $backup"
        return 1
    fi
    if boot_pkg_installed grub-customizer | grep -qx grub-customizer \
        && confirm "${PURPLE}¿Desinstalar Grub Customizer para que no vuelva a cambiar el menú?${NC}"; then
        run "No se pudo desinstalar Grub Customizer" boot_pkg_remove grub-customizer && forget_installed grub-customizer
    fi
}

grub_restore_original() {
    if [ ! -f "$GRUB_DEFAULT_BACKUP" ] && [ ! -f "$GRUB_LOOK_FILE" ] && [ ! -f "$GRUB_OTHERS_FIRST" ] \
        && [ ! -f "$GRUB_HIDDEN_LIST" ] && ! boot_verbose_active; then
        echo -e "${GREEN}✓ El menú de GRUB no tiene cambios del script${NC}"
        return 0
    fi
    confirm "${PURPLE}¿Volver el menú de GRUB a como estaba antes de usar el script?${NC}" || return 0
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
    regen_grub && run "No se pudo fijar el kernel por defecto" grub_set_default 0 \
        && log_success "Menú de GRUB restaurado"
}

grub_customize_menu() {
    local entry
    while true; do
        grub_guide_header "🎨 $(t 'PERSONALIZAR MENÚ DE GRUB')"
        echo -e "${PURPLE}📋 $(t 'Así se ve ahora el menú:')${NC}"
        while IFS= read -r entry; do
            echo "   • ${entry#*|}"
        done < <(grub_menu_entries)
        if [ -d /etc/grub.d/proxifiedScripts ]; then
            echo -e "\n${YELLOW}⚠ $(t 'Grub Customizer modificó este menú: usa la opción 7 para deshacerlo.')${NC}"
        fi
        echo ""
        echo -e "  ${PURPLE}1)${NC} $(t 'Ocultar o mostrar entradas: marca cada una (kernels, Windows, memtest...)')"
        echo -e "  ${PURPLE}2)${NC} $(t 'Orden: otros sistemas (Windows...) antes o después de %s' "${BOOT_DISTRO}")"
        echo -e "  ${PURPLE}3)${NC} $(t 'Recordar el último sistema elegido')"
        echo -e "  ${PURPLE}4)${NC} $(t 'Apariencia: colores, imagen de fondo y resolución')"
        echo -e "  ${PURPLE}5)${NC} $(t 'Parámetros de arranque del kernel')"
        echo -e "  ${PURPLE}6)${NC} $(t 'Restaurar el menú original (deshace los cambios de este script)')"
        echo -e "  ${PURPLE}7)${NC} $(t 'Deshacer los cambios de Grub Customizer')"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
        echo -e "\n${YELLOW}ℹ $(t 'Qué arranca por defecto y cuánto espera el menú: opción 6 del menú de GRUB')${NC}\n"
        read -r -p "📌 $(t 'Opción (0-7):') " custom_option
        case $custom_option in
            1) submenu_run grub_hide_entries ;;
            2) submenu_run grub_others_first_toggle ;;
            3) submenu_run grub_remember_last_toggle ;;
            4) submenu_run grub_appearance_menu ;;
            5) submenu_run grub_kernel_params_menu ;;
            6) submenu_run grub_restore_original ;;
            7) submenu_run undo_grub_customizer ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# ------------------------------------------------------------
# Reparación completa (sin programas externos)
# ------------------------------------------------------------

# Quita rEFInd (versiones anteriores del script podían instalarlo) y vuelve a GRUB
remove_refind() {
    run "No se pudo desinstalar rEFInd" boot_pkg_remove refind && forget_installed refind
    # Su entrada UEFI y sus archivos en la partición EFI no se borran con el paquete
    local num
    for num in $(LC_ALL=C efibootmgr 2>/dev/null | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} \{1,\}rEFInd.*/\1/p'); do
        run "No se pudo quitar la entrada UEFI de rEFInd" sudo efibootmgr -b "$num" -B
    done
    sudo rm -rf "$ESP_DIR/EFI/refind"
    log_success "$(t 'rEFInd quitado')"
}

# Pone primera la entrada UEFI de esta distro (su etiqueta es la carpeta EFI: ubuntu, debian, GRUB...)
uefi_distro_first() {
    local out order num new_order
    out=$(LC_ALL=C efibootmgr 2>/dev/null)
    order=$(sed -n 's/^BootOrder: //p' <<< "$out")
    num=$(awk -v id="$EFI_ID" -v name="$BOOT_DISTRO" '
        match($0, /^Boot[0-9A-Fa-f]{4}\*? +/) {
            label = substr($0, RLENGTH + 1); sub(/\t.*/, "", label)
            if (tolower(label) == tolower(id) || tolower(label) == tolower(name)) { print substr($0, 5, 4); exit }
        }' <<< "$out")
    [ -n "$num" ] || return 0
    [ "${order%%,*}" = "$num" ] && return 0
    new_order=$(tr ',' '\n' <<< "$order" | grep -vix "$num" | paste -sd, -)
    run "No se pudo cambiar el orden de arranque" sudo efibootmgr -o "$num${new_order:+,$new_order}"
}

grub_full_repair() {
    grub_guide_header "🧰 $(t 'REPARACIÓN COMPLETA DEL ARRANQUE')"
    local uefi=false disk step=0 total=4 failed=()
    [ -d /sys/firmware/efi ] && { uefi=true; total=7; }

    echo -e "${PURPLE}📋 $(t 'Se hará, en orden:')${NC}"
    $uefi && echo -e "  • $(t 'Verificar y reparar la partición EFI')"
    echo -e "  • $(t 'Reinstalar los paquetes de GRUB: %s' "$(grub_packages "$($uefi && echo uefi || echo bios)")")"
    echo -e "  • Reinstalar GRUB en $($uefi && echo "la partición EFI" || echo "el disco del sistema")"
    echo -e "  • $(t 'Regenerar el menú de arranque')"
    $uefi && echo -e "  • $(t 'Poner %s primero en el orden de arranque UEFI' "${BOOT_DISTRO}")"
    $uefi && echo -e "  • $(t 'Arranque de respaldo UEFI (se pregunta; si ya está, se actualiza)')"
    echo -e "  • $(t 'Comprobar el resultado y actualizar la tarjeta de rescate')"
    echo -e "\n${YELLOW}ℹ $(t 'Para un sistema que NO arranca, usa la opción 12 desde un Live USB')${NC}\n"
    confirm "${PURPLE}$(t '¿Empezar la reparación completa?')${NC}" || return 0

    if boot_pkg_installed refind | grep -qx refind \
        && confirm "${PURPLE}$(t 'rEFInd está instalado y puede tapar a GRUB. ¿Quitarlo?')${NC}"; then
        remove_refind
    fi

    if $uefi; then
        step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Partición EFI...' "$step" "$total")${NC}"
        if findmnt "$ESP_DIR" > /dev/null 2>&1; then
            esp_fsck "$(findmnt -no SOURCE "$ESP_DIR")" || failed+=("partición EFI")
        else
            log_error "$(t 'No hay partición EFI montada (en /boot/efi, /efi ni /boot)')"
            failed+=("partición EFI")
        fi
    fi

    step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Reinstalando los paquetes de GRUB...' "$step" "$total")${NC}"
    local pkgs=()
    read -r -a pkgs <<< "$(grub_packages "$($uefi && echo uefi || echo bios)")"
    if [ ${#pkgs[@]} -gt 0 ]; then
        run_visible "No se pudieron reinstalar los paquetes de GRUB" boot_pkg_reinstall "${pkgs[@]}" \
            || failed+=("paquetes de GRUB")
    else
        log_warning "$(t 'No sé qué paquetes de GRUB usa %s: se reinstala solo GRUB' "${BOOT_DISTRO}")"
    fi

    step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Reinstalando GRUB...' "$step" "$total")${NC}"
    if $uefi; then
        run_visible "Falló la instalación de GRUB" grub_install_uefi || failed+=("instalar GRUB")
    else
        disk=$(lsblk -rnso NAME,TYPE "$(findmnt -no SOURCE /)" 2>/dev/null | awk '$2 == "disk" {print $1; exit}')
        if [ -n "$disk" ]; then
            run_visible "Falló la instalación de GRUB" grub_install_bios "/dev/$disk" || failed+=("instalar GRUB")
        else
            log_error "$(t 'No se pudo detectar el disco del sistema (usa la opción 4)')"
            failed+=("instalar GRUB")
        fi
    fi

    step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Regenerando el menú...' "$step" "$total")${NC}"
    run_visible "No se pudo regenerar el menú" grub_update || failed+=("regenerar el menú")

    if $uefi; then
        step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Orden de arranque UEFI...' "$step" "$total")${NC}"
        uefi_distro_first || failed+=("orden UEFI")
        step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Arranque de respaldo UEFI...' "$step" "$total")${NC}"
        if [ "$(uefi_fallback_state)" = nuestro ]; then
            install_uefi_fallback || failed+=("arranque de respaldo")
        elif [ "$(uefi_fallback_state)" = vacio ]; then
            echo -e "${CYAN}ℹ $(t 'Si la BIOS pierde la entrada de %s (al actualizarla o resetearla), la PC no arranca.' "${BOOT_DISTRO}")${NC}"
            echo -e "${CYAN}  $(t 'El arranque de respaldo lo evita: arranca igual por la ruta de emergencia.')${NC}"
            if confirm "${PURPLE}$(t '¿Instalar el arranque de respaldo? (recomendado)')${NC}"; then
                install_uefi_fallback || failed+=("arranque de respaldo")
            fi
        else
            echo -e "${CYAN}ℹ $(t 'La ruta de respaldo la usa otro sistema: no se toca (opción 17 para más detalles)')${NC}"
        fi
    fi

    step=$((step + 1)); echo -e "\n${PURPLE}[$(t '%s/%s] Comprobando...' "$step" "$total")${NC}"
    local entry_count
    entry_count=$(grub_menu_entries | wc -l)
    if [ -s "$GRUB_CFG" ] && [ "$entry_count" -gt 0 ]; then
        log_success "$(t 'El menú de GRUB tiene %s entradas' "$entry_count")"
    else
        log_error "$(t 'El menú de GRUB quedó vacío')"
        failed+=("comprobación")
    fi
    if $uefi && ! LC_ALL=C efibootmgr 2>/dev/null | grep -qiE "^Boot[0-9A-F]{4}\*? +($EFI_ID|$BOOT_DISTRO)"; then
        log_error "$(t 'No hay entrada UEFI de %s (carpeta %s)' "${BOOT_DISTRO}" "$EFI_ID")"
        failed+=("entrada UEFI")
    fi
    if [ -f "$RESCUE_CARD" ]; then
        rescue_card_refresh && log_success "$(t 'Tarjeta de rescate actualizada (%s)' "$RESCUE_CARD")"
    else
        echo -e "${CYAN}💡 $(t 'Consejo: genera tu tarjeta de rescate (opción 16) para estar preparado si falla otra vez')${NC}"
    fi

    echo ""
    if [ ${#failed[@]} -eq 0 ]; then
        log_success "$(t 'Reparación completa terminada sin errores')"
    else
        log_error "$(t 'Pasos con problemas: %s. Detalles en: %s' "${failed[*]}" "$LOG_FILE")"
    fi
}

# ------------------------------------------------------------
# Prepararse antes de que falle: tarjeta de rescate y arranque de respaldo
# ------------------------------------------------------------

RESCUE_CARD="$HOME/tarjeta-rescate-arranque.txt"
RESCUE_CARD_ESP="/boot/efi/tarjeta-rescate-arranque.txt"   # se ajusta a la partición EFI de cada distro

# Datos del arranque de ESTA PC, como los ve GRUB. Deja variables rc_* listas para la tarjeta.
rescue_card_collect() {
    local grubdir="$GRUB_DIR" mnt fsroot rel dev part disk pnum pttype idx name
    rc_ok=false rc_approx=false rc_crypt=false rc_lvm=false
    [ -d "$grubdir" ] || return 1
    dev=$(findmnt -no SOURCE -T "$grubdir" 2>/dev/null | sed 's/\[.*//')
    [ -b "$dev" ] || return 1
    mnt=$(findmnt -no TARGET -T "$grubdir")
    fsroot=$(findmnt -no FSROOT -T "$grubdir")
    rel=${grubdir#"${mnt%/}"}
    # Ruta de /boot/grub DENTRO de su partición (con /boot aparte es /grub; con btrfs @ es /@/boot/grub)
    rc_grubpath="${fsroot%/}$rel"
    rc_bootpath="${rc_grubpath%/*}"   # /boot/grub → /boot · /grub2 (boot aparte) → vacío
    rc_uuid=$(lsblk -no UUID "$dev" 2>/dev/null | head -n1)
    rc_fstype=$(lsblk -no FSTYPE "$dev" 2>/dev/null | head -n1)
    rc_size=$(lsblk -no SIZE "$dev" 2>/dev/null | head -n1 | tr -d ' ')
    rc_dev=$dev

    local abstraction
    abstraction=$(grub_probe --target=abstraction "$grubdir" 2>/dev/null)
    [[ "$abstraction" == *crypt* || "$abstraction" == *luks* ]] && rc_crypt=true
    [[ "$abstraction" == *lvm* ]] && rc_lvm=true
    if lsblk -no TYPE "$dev" 2>/dev/null | grep -qx crypt; then rc_crypt=true; fi

    # Nombre de la partición para GRUB, p. ej. (hd0,gpt2)
    name=$(grub_probe --target=drive "$grubdir" 2>/dev/null)
    if [[ "$name" =~ ^\((hd[0-9]+,(gpt|msdos)[0-9]+|lvm/[^\)]+)\)$ ]]; then
        rc_drive=${name:1:-1}
    else
        # grub-probe no lo sabe: se calcula (el número de disco puede variar)
        part=$(basename "$(readlink -f "$dev")")
        disk=$(lsblk -no PKNAME "/dev/$part" 2>/dev/null | head -n1)
        pnum=$(cat "/sys/class/block/$part/partition" 2>/dev/null)
        pttype=$(lsblk -dno PTTYPE "/dev/$disk" 2>/dev/null)
        [ "$pttype" = dos ] && pttype=msdos
        [ -n "$disk" ] && [ -n "$pnum" ] && [ -n "$pttype" ] || return 1
        idx=$(lsblk -dno NAME,TYPE,RM 2>/dev/null | awk '$2 == "disk" && $3 == 0 {print $1}' | grep -nx "$disk" | cut -d: -f1)
        rc_drive="hd$(( ${idx:-1} - 1 )),$pttype$pnum"
        rc_approx=true
    fi

    # Parámetros del kernel con los que arrancó este sistema (root= y, si hay, rootflags=)
    rc_root=$(tr ' ' '\n' < /proc/cmdline | grep -E '^(root|rootflags)=' | paste -sd' ')
    # Nombres del kernel e initramfs. Ubuntu y openSUSE tienen enlaces fijos (siempre el más
    # nuevo); Arch usa vmlinuz-linux; Fedora y Debian, la versión. Se toma el que arrancó.
    local img k ver f
    img=$(tr ' ' '\n' < /proc/cmdline | sed -n 's/^BOOT_IMAGE=//p' | sed 's/^([^)]*)//')
    k=${img##*/}
    [ -n "$k" ] || k="vmlinuz-$(uname -r)"
    [ -e /boot/vmlinuz ] && k=vmlinuz
    ver=${k#vmlinuz}; ver=${ver#-}
    rc_initrd=""
    for f in initrd.img initrd "initramfs-$ver.img" "initrd.img-$ver" "initrd-$ver"; do
        [ "$k" != vmlinuz ] && { [ "$f" = initrd.img ] || [ "$f" = initrd ]; } && continue
        [ -e "/boot/$f" ] && { rc_initrd="$rc_bootpath/$f"; break; }
    done
    rc_kernel="$rc_bootpath/$k"
    [ -n "$rc_initrd" ] || rc_initrd="$rc_bootpath/initrd.img"
    [ -n "$rc_uuid" ] && [ -n "$rc_root" ] && rc_ok=true
}

# La tarjeta en texto plano (para guardar, imprimir o fotografiar)
rescue_card_text() {
    local mode=BIOS
    [ -d /sys/firmware/efi ] && mode=UEFI
    echo "================================================================"
    echo " TARJETA DE RESCATE DEL ARRANQUE - $(os_release_value PRETTY_NAME)"
    echo " Generada el $(date '+%d/%m/%Y') con Linux Ultimate Tools"
    echo "================================================================"
    echo ""
    echo " Partición de arranque: $rc_dev ($rc_fstype, $rc_size) - modo $mode"
    $rc_crypt || echo " GRUB la llama: ($rc_drive)$($rc_approx && echo "  (calculado: si falla, prueba hd0, hd1, hd2...)")"
    echo " Su UUID (identificador único): $rc_uuid"
    echo ""
    if $rc_crypt; then
        echo " ATENCIÓN: /boot está en un disco cifrado. Desde 'grub>' o"
        echo " 'grub rescue>' no se puede arrancar a mano: usa un Live USB y"
        echo " este script, opción $(menu_n arranque) -> 12 (reparación automática)."
        echo ""
    else
        echo "----------------------------------------------------------------"
        echo " A) SI AL ENCENDER VES  grub>"
        echo "----------------------------------------------------------------"
        echo " Escribe estas 2 líneas (Enter después de cada una):"
        echo ""
        $rc_lvm && echo "    insmod lvm"
        echo "    search --no-floppy --fs-uuid --set=root $rc_uuid"
        echo "    configfile $rc_grubpath/grub.cfg"
        echo ""
        echo " Aparece el menú de siempre: elige tu sistema."
        echo " Si dice 'no such device' o no aparece el menú, arranca directo:"
        echo ""
        echo "    search --no-floppy --fs-uuid --set=root $rc_uuid"
        echo "    linux $rc_kernel $rc_root ro"
        echo "    initrd $rc_initrd"
        echo "    boot"
        echo ""
        echo "----------------------------------------------------------------"
        echo " B) SI VES  grub rescue>"
        echo "----------------------------------------------------------------"
        echo " Escribe estas 4 líneas:"
        echo ""
        echo "    set prefix=($rc_drive)$rc_grubpath"
        echo "    set root=($rc_drive)"
        echo "    insmod normal"
        echo "    normal"
        echo ""
        echo " Si dice 'no such partition' o 'unknown filesystem', el número"
        echo " cambió (por ejemplo, porque hay un USB conectado). Escribe:"
        echo "    ls"
        echo " y prueba con cada partición hasta que una muestre archivos:"
        echo "    ls (hd0,${rc_drive#*,})$rc_grubpath"
        echo "    ls (hd1,${rc_drive#*,})$rc_grubpath      ...y así"
        echo " Usa esa en las 4 líneas de arriba."
        echo ""
    fi
    echo "----------------------------------------------------------------"
    echo " C) CUANDO VUELVAS A ENTRAR AL SISTEMA"
    echo "----------------------------------------------------------------"
    echo " Arréglalo de forma permanente: este script, opción $(menu_n arranque) -> 2"
    echo " (reparación rápida) o 19 -> 3 (reparación completa)."
    echo ""
    echo "----------------------------------------------------------------"
    echo " D) SI NADA DE ESTO FUNCIONA"
    echo "----------------------------------------------------------------"
    echo " Arranca con un USB de instalación de tu distribución (modo Live),"
    echo " abre este script desde el USB y usa la opción $(menu_n arranque) -> 12."
    echo "    bash /media/\$USER/<USB>/ubuntu-ultimate-tools.sh"
    echo "================================================================"
}

# Guarda la tarjeta en la carpeta personal y en la partición EFI (sin preguntas)
rescue_card_write() {
    RESCUE_CARD_ESP="$ESP_DIR/tarjeta-rescate-arranque.txt"
    rescue_card_collect && $rc_ok || return 1
    rescue_card_text > "$RESCUE_CARD" || return 1
    # En la partición EFI se puede leer desde un Live USB o desde Windows
    if [ "$(findmnt -no FSTYPE "$ESP_DIR" 2>/dev/null)" = vfat ]; then
        sudo cp "$RESCUE_CARD" "$RESCUE_CARD_ESP" 2>> "$LOG_FILE"
    fi
    return 0
}

# USB montados: "carpeta|tamaño libre"
mounted_usb_drives() {
    findmnt -rno TARGET,SOURCE 2>/dev/null | awk '$1 ~ "^(/media/|/run/media/)" {print $1}' | while read -r dir; do
        dir=$(printf '%b' "$dir")   # findmnt escapa los espacios como \x20
        echo "$dir|$(df -h --output=avail "$dir" 2>/dev/null | tail -1 | tr -d ' ') libres"
    done
}

# Copia la tarjeta y el script a un USB (para usarlos desde un Live USB)
rescue_copy_to_usb() {
    local drives=() i=0 d choice dir
    mapfile -t drives < <(mounted_usb_drives)
    if [ ${#drives[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay ningún USB conectado. Conéctalo, ábrelo en el gestor de archivos${NC}"
        echo -e "${YELLOW}  (así queda montado) y vuelve a esta opción.${NC}"
        return 0
    fi
    echo -e "${PURPLE}💾 USB conectados:${NC}"
    for d in "${drives[@]}"; do
        i=$((i + 1))
        echo -e "  ${PURPLE}$i)${NC} ${d%%|*} (${d#*|})"
    done
    echo -e "  ${PURPLE}0)${NC} 🔙 No copiar"
    read -r -p "📌 ¿En cuál copiar? " choice
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#drives[@]} ]; then
        echo -e "${YELLOW}ℹ No se copió nada${NC}"
        return 0
    fi
    dir=${drives[$((choice - 1))]%%|*}
    if cp "$RESCUE_CARD" "$dir/" 2>> "$LOG_FILE" && cp "$SCRIPT_PATH" "$dir/ubuntu-ultimate-tools.sh" 2>> "$LOG_FILE"; then
        sync
        log_success "Copiados en $dir: el script y la tarjeta de rescate"
        echo -e "${CYAN}ℹ Desde el Live USB: bash /media/\$USER/$(basename "$dir")/ubuntu-ultimate-tools.sh → $(menu_n arranque) → 12${NC}"
    else
        log_error "No se pudo copiar al USB (¿está lleno o protegido contra escritura?)"
    fi
}

rescue_card_menu() {
    grub_guide_header "🪪 $(t 'TARJETA DE RESCATE DE ESTA PC')"
    if is_live_session; then
        log_warning "$(t 'Esto es un Live USB: la tarjeta se genera desde tu sistema instalado, cuando arranca bien')"
        echo -e "${YELLOW}  $(t 'Si tu sistema no arranca, usa la opción 12.')${NC}"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"; read -r
        return 0
    fi
    cat << 'EXPL'
Cuando GRUB se rompe, en lugar del menú aparece "grub>" o "grub rescue>" y hay
que escribir comandos con el nombre exacto de TU disco. Ahí no se puede abrir
este script ni buscar en internet desde la PC.

Esta tarjeta trae esos comandos ya calculados para esta PC. Guárdala ahora,
mientras todo funciona:
  📷 sácale una FOTO con el celular (es lo más seguro: la tienes siempre),
  💾 y cópiala al USB junto con este script (opción de abajo).
Se guarda también en tu carpeta personal y en la partición EFI, y se actualiza
sola cada vez que el script cambia GRUB.
EXPL
    echo ""
    if ! rescue_card_write; then
        log_error "$(t 'No se pudieron leer los datos del arranque (¿falta %s?). Usa el diagnóstico (opción 1)' "$GRUB_DIR")"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"; read -r
        return 1
    fi
    echo -e "${YELLOW}📌 $(t 'Presiona Enter para ver la tarjeta...')${NC}"; read -r
    clear
    # Los comandos para escribir, resaltados (líneas con sangría)
    sed -E "s/^(    .*)$/$(printf '\033[1;36m')\1$(printf '\033[0m')/" "$RESCUE_CARD"
    echo ""
    echo -e "${GREEN}💾 $(t 'Guardada en: %s' "$RESCUE_CARD")${NC}"
    [ "$(findmnt -no FSTYPE "$ESP_DIR" 2>/dev/null)" = vfat ] && echo -e "${GREEN}💾 $(t 'Copia en la partición EFI: %s' "$RESCUE_CARD_ESP")${NC}"
    echo ""
    if confirm "${PURPLE}$(t '¿Copiar la tarjeta y este script a un USB?')${NC}"; then
        rescue_copy_to_usb
    fi
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

# Actualiza la tarjeta si ya existe (después de cambiar GRUB o el kernel)
rescue_card_refresh() {
    [ -f "$RESCUE_CARD" ] || return 0
    is_live_session && return 0
    rescue_card_write 2>/dev/null || true
}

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

# Estado de \EFI\BOOT\BOOTX64.EFI: vacio | nuestro | sistema | windows | otro
# "sistema": lo puso la propia distro (Fedora y openSUSE lo instalan y mantienen con shim)
uefi_fallback_state() {
    local cur own
    cur=$(sudo find "$ESP_DIR/EFI" -maxdepth 2 -ipath '*/boot/bootx64.efi' 2>/dev/null | head -n1)
    own=$(sudo find "$ESP_DIR/EFI" -maxdepth 2 -ipath "*/$EFI_ID/shimx64.efi" 2>/dev/null | head -n1)
    if [ -z "$cur" ]; then
        echo vacio
    elif [ -f "$UEFI_FALLBACK_MARK" ] && [ "$(sudo sha256sum < "$cur" | cut -d' ' -f1)" = "$(cat "$UEFI_FALLBACK_MARK")" ]; then
        echo nuestro
    elif [ -n "$own" ] && sudo cmp -s "$cur" "$own"; then
        echo sistema
    elif sudo grep -qa 'Microsoft Corporation' "$cur" && ! sudo grep -qa -i 'shim' "$cur"; then
        echo windows
    else
        echo otro
    fi
}

install_uefi_fallback() {
    local state
    state=$(uefi_fallback_state)
    # Fedora y openSUSE: el paquete shim pone y actualiza la ruta de respaldo por su cuenta
    if [ "$BOOT_FAMILY" = fedora ] || [ "$BOOT_FAMILY" = suse ]; then
        if [ "$state" = sistema ]; then
            log_success "$(t '%s ya instala y mantiene su arranque de respaldo: no hace falta nada' "${BOOT_DISTRO}")"
            return 0
        fi
        if [ "$state" = vacio ]; then
            local shim=shim-x64
            [ "$BOOT_FAMILY" = suse ] && shim=shim
            run_visible "No se pudo reinstalar $shim" boot_pkg_reinstall "$shim" || return 1
            [ "$(uefi_fallback_state)" = sistema ] && log_success "$(t 'Arranque de respaldo repuesto por %s' "${BOOT_DISTRO}")" \
                || log_warning "$(t 'El paquete %s no puso la ruta de respaldo: revisa la partición EFI (opción 5)' "$shim")"
            return 0
        fi
    fi
    case $state in
        nuestro)
            write_uefi_fallback_tool
            sudo "$UEFI_FALLBACK_TOOL" --forzar
            log_success "$(t 'El arranque de respaldo ya estaba puesto: se actualizó')"
            return 0 ;;
        sistema)
            log_success "$(t '%s ya puso su arranque de respaldo: no hace falta nada' "${BOOT_DISTRO}")"
            return 0 ;;
        windows)
            echo -e "${YELLOW}⚠ $(t 'La ruta de respaldo la tiene Windows (una copia de su cargador).')${NC}"
            echo -e "${CYAN}  $(t 'Si la PC va directo a Windows aunque elijas %s en el menú de la BIOS (%s),' "$EFI_ID" "$(boot_menu_key --texto)")${NC}"
            echo -e "${CYAN}  $(t 'la placa ignora esa entrada y solo arranca esta ruta: poner GRUB ahí lo resuelve.')${NC}"
            echo -e "${CYAN}  $(t 'Windows sigue arrancando igual: desde el menú de GRUB y con su propia entrada')${NC}"
            echo -e "${CYAN}  ($(t '«Windows Boot Manager»), que no se toca. Se guarda una copia para volver atrás (opción 2).')${NC}"
            confirm "${PURPLE}$(t '¿Poner el arranque de %s en la ruta de respaldo?' "${BOOT_DISTRO}")${NC}" || return 0
            sudo rm -rf "$UEFI_FALLBACK_BACKUP"
            sudo cp -r "$(sudo find "$ESP_DIR/EFI" -maxdepth 1 -iname boot | head -n1)" "$UEFI_FALLBACK_BACKUP" \
                || { log_error "$(t 'No se pudo guardar la copia: no se cambió nada')"; return 1; } ;;
        otro)
            echo -e "${YELLOW}⚠ $(t 'La ruta de respaldo ya tiene el arranque de otro sistema (otra distro o un programa).')${NC}"
            confirm "${PURPLE}$(t '¿Reemplazarlo por el de %s? (se guarda una copia para volver atrás)' "${BOOT_DISTRO}")${NC}" || return 0
            sudo rm -rf "$UEFI_FALLBACK_BACKUP"
            sudo cp -r "$(sudo find "$ESP_DIR/EFI" -maxdepth 1 -iname boot | head -n1)" "$UEFI_FALLBACK_BACKUP" \
                || { log_error "$(t 'No se pudo guardar la copia: no se cambió nada')"; return 1; } ;;
    esac
    write_uefi_fallback_tool
    echo "nuevo" | sudo tee "$UEFI_FALLBACK_MARK" > /dev/null
    sudo "$UEFI_FALLBACK_TOOL" --forzar
    if [ "$(uefi_fallback_state)" = nuestro ]; then
        log_success "$(t 'Arranque de respaldo instalado en la ruta de respaldo EFI/BOOT (se actualiza solo con cada actualización de GRUB)')"
        [ "$BOOT_FAMILY" = debian ] || [ "$BOOT_FAMILY" = arch ] \
            || log_info "$(t 'En %s no se actualiza solo: vuelve a usar esta opción después de actualizar GRUB' "${BOOT_DISTRO}")"
    else
        log_error "$(t 'No se pudo instalar el arranque de respaldo (¿falta la carpeta EFI/%s? Prueba la reparación completa)' "$EFI_ID")"
        sudo rm -f "$UEFI_FALLBACK_MARK" "$UEFI_FALLBACK_HOOK" "$UEFI_FALLBACK_HOOK_PACMAN"
        return 1
    fi
}

remove_uefi_fallback() {
    local dir state
    state=$(uefi_fallback_state)
    if [ "$state" != nuestro ]; then
        echo -e "${GREEN}✓ $(t 'El arranque de respaldo no lo puso este script: no se toca')${NC}"
        sudo rm -f "$UEFI_FALLBACK_MARK" "$UEFI_FALLBACK_HOOK" "$UEFI_FALLBACK_HOOK_PACMAN" "$UEFI_FALLBACK_TOOL"
        return 0
    fi
    confirm "${PURPLE}$(t '¿Quitar el arranque de respaldo?')${NC}" || return 0
    dir=$(sudo find "$ESP_DIR/EFI" -maxdepth 1 -iname boot | head -n1)
    # Solo los archivos que copia el script; si había otros, se quedan
    sudo find "$dir" -maxdepth 1 -type f \( -iname bootx64.efi -o -iname grubx64.efi -o -iname mmx64.efi \
        -o -iname fbx64.efi -o -iname grub.cfg \) -delete
    if [ -d "$UEFI_FALLBACK_BACKUP" ]; then
        sudo cp -r "$UEFI_FALLBACK_BACKUP/." "$dir/" && sudo rm -rf "$UEFI_FALLBACK_BACKUP" \
            && log_success "$(t 'Se restauró el arranque de respaldo que había antes')"
    fi
    sudo rmdir "$dir" 2>/dev/null
    sudo rm -f "$UEFI_FALLBACK_MARK" "$UEFI_FALLBACK_HOOK" "$UEFI_FALLBACK_HOOK_PACMAN" "$UEFI_FALLBACK_TOOL"
    log_success "$(t 'Arranque de respaldo quitado')"
}

uefi_fallback_menu() {
    grub_guide_header "🛟 $(t 'ARRANQUE DE RESPALDO UEFI')"
    if [ ! -d /sys/firmware/efi ]; then
        log_warning "$(t 'Este equipo arranca en modo BIOS (Legacy): esto es solo para UEFI')"
        echo -e "${YELLOW}  $(t 'En BIOS, GRUB vive en el propio disco y no depende de entradas del firmware.')${NC}"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"; read -r
        return 0
    fi
    if [ "$(findmnt -no FSTYPE "$ESP_DIR" 2>/dev/null)" != vfat ]; then
        log_error "$(t 'La partición EFI no está montada (revisa la opción 5)')"
        echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"; read -r
        return 1
    fi
    cat << 'EXPL'
El firmware (la BIOS UEFI) guarda una lista de sistemas para arrancar. A veces
esa lista se borra: al actualizar la BIOS, al quitar la pila, al cambiar el disco
de PC o por un reseteo. Entonces la PC dice "no hay sistema" o va directo a
Windows, aunque tu sistema y GRUB estén perfectos.

El arranque de respaldo es una copia del arranque de tu sistema en la "ruta de
emergencia" (\EFI\BOOT\BOOTX64.EFI), la que el firmware prueba cuando no
encuentra nada en su lista. Si la entrada se borra, la PC arranca igual por esa
ruta (y en Ubuntu, Debian y Fedora la entrada se vuelve a crear sola).

  • Con Secure Boot usa los mismos archivos firmados de tu distribución.
    (En Arch y Manjaro GRUB no viene firmado: con Secure Boot no arranca.)
  • Se actualiza solo con cada actualización de GRUB (apt o pacman).
  • Fedora y openSUSE ya lo traen: el script solo lo comprueba.
  • Si esa ruta la usa Windows, se pregunta antes (Windows sigue arrancando
    con su propia entrada y desde el menú de GRUB).
EXPL
    local state
    state=$(uefi_fallback_state)
    echo ""
    case $state in
        nuestro) echo -e "${GREEN}✓ $(t 'Estado: INSTALADO (lo puso este script)')${NC}" ;;
        sistema) echo -e "${GREEN}✓ $(t 'Estado: INSTALADO por %s' "${BOOT_DISTRO}")${NC}" ;;
        vacio) echo -e "${YELLOW}○ $(t 'Estado: no hay arranque de respaldo')${NC}" ;;
        windows) echo -e "${CYAN}ℹ $(t 'Estado: la ruta de respaldo es de Windows')${NC}" ;;
        *) echo -e "${YELLOW}ℹ $(t 'Estado: la ruta de respaldo tiene el arranque de otro sistema')${NC}" ;;
    esac
    echo -e "${CYAN}  $(t 'Partición EFI: %s · carpeta de %s: EFI/%s' "$ESP_DIR" "${BOOT_DISTRO}" "$EFI_ID")${NC}"
    echo ""
    echo -e "  ${PURPLE}1)${NC} $([ "$state" = nuestro ] && echo "Actualizarlo ahora" || echo "Instalarlo")"
    echo -e "  ${PURPLE}2)${NC} $(t 'Quitarlo (vuelve a como estaba)')"
    echo -e "  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
    local choice
    read -r -p "📌 $(t 'Opción (0-2):') " choice
    case $choice in
        1) install_uefi_fallback ;;
        2) remove_uefi_fallback ;;
        *) return 0 ;;
    esac
    echo -e "\n${YELLOW}📌 $(t 'Presiona Enter para volver...')${NC}"
    read -r
}

# ============================================================
# OPCIÓN 20: APAGAR O REINICIAR (COLOR: AMARILLO)
# ============================================================

shutdown_menu() {
    clear
    echo -e "${YELLOW}${BOLD}"
    box_title "║                    🔌 APAGAR / REINICIAR SISTEMA                 ║"
    echo -e "${NC}"

    echo -e "\n${YELLOW}📋 Opciones:${NC}\n"
    echo -e "  ${YELLOW}1)${NC} Apagar sistema ahora"
    echo -e "  ${YELLOW}2)${NC} Reiniciar sistema ahora"
    echo -e "\n  ${YELLOW}0)${NC} 🔙 Volver"
    echo ""
    read -r -p "📌 Opción (0-2): " power_option

    case $power_option in
        1)
            echo -e "\n${RED}🔴 Apagando el sistema...${NC}"
            sudo shutdown -h now
            ;;
        2)
            echo -e "\n${GREEN}🟢 Reiniciando el sistema...${NC}"
            sudo reboot
            ;;
        0)
            return 0
            ;;
        *)
            echo -e "${RED}❌ Opción inválida${NC}"
            sleep 1
            ;;
    esac
}

# ============================================================
# OPCIÓN 6: QUITAR ACCESOS DIRECTOS (COLOR: CIAN)
# ============================================================

PLASMA_APPLETSRC="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

# Carpeta del escritorio (en español suele ser ~/Escritorio, no ~/Desktop)
desktop_dir() {
    local dir
    dir=$(xdg-user-dir DESKTOP 2>/dev/null)
    if [ -z "$dir" ] || [ "$dir" = "$HOME" ] || [ ! -d "$dir" ]; then
        for dir in "$HOME/Escritorio" "$HOME/Desktop" ""; do
            [ -d "$dir" ] && break
        done
    fi
    echo "$dir"
}

# Plasma guarda su configuración al cerrarse: hay que pararlo antes de editarla
stop_plasmashell() {
    pgrep -x plasmashell > /dev/null || return 0
    kquitapp6 plasmashell >> "$LOG_FILE" 2>&1 || kquitapp5 plasmashell >> "$LOG_FILE" 2>&1
    local i
    for i in $(seq 20); do
        pgrep -x plasmashell > /dev/null || return 0
        sleep 0.5
    done
    pkill -x plasmashell
    sleep 1
}

start_plasmashell() {
    pgrep -x plasmashell > /dev/null && return 0
    if command -v kstart &> /dev/null; then
        kstart plasmashell >> "$LOG_FILE" 2>&1
    elif command -v kstart5 &> /dev/null; then
        kstart5 plasmashell >> "$LOG_FILE" 2>&1
    else
        setsid plasmashell >> "$LOG_FILE" 2>&1 < /dev/null &
    fi
}

# IDs "contenedor applet" de los gestores de tareas del panel
taskmanager_applets() {
    [ -f "$PLASMA_APPLETSRC" ] || return 0
    awk '
        /^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/ { g = $0; next }
        /^\[/ { g = "" }
        g != "" && /^plugin=org\.kde\.plasma\.(icontasks|taskmanager)$/ { gsub(/[^0-9]+/, " ", g); print g }
    ' "$PLASMA_APPLETSRC"
}

remove_desktop_shortcuts() {
    local dir items=() item i=0 input selected=() kind
    dir=$(desktop_dir)
    if [ -z "$dir" ]; then
        log_warning "No se encontró la carpeta del escritorio"
        return 1
    fi

    mapfile -t items < <(find "$dir" -mindepth 1 -maxdepth 1 ! -name '.*' -printf '%f\n' | sort)
    if [ ${#items[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay accesos en $dir${NC}"
        echo -e "${YELLOW}  Si aún ves íconos, son widgets: clic derecho sobre ellos → Eliminar${NC}"
        return 0
    fi

    echo -e "${CYAN}📁 Contenido de $dir:${NC}\n"
    for item in "${items[@]}"; do
        i=$((i + 1))
        kind="archivo"
        [[ "$item" == *.desktop ]] && kind="acceso directo"
        [ -L "$dir/$item" ] && kind="enlace"
        [ -d "$dir/$item" ] && kind="carpeta"
        printf "  ${CYAN}[%2s]${NC} %-40s ${YELLOW}(%s)${NC}\n" "$i" "$item" "$kind"
    done
    echo -e "\n${CYAN}📝 Números separados por espacio, 't' = todos los accesos directos (.desktop y enlaces), 0 o Enter = volver${NC}"
    read -r -p "🔢 Quitar: " input
    if [ -z "${input// /}" ] || [ "${input// /}" = 0 ]; then
        echo -e "${YELLOW}ℹ No se quitó nada${NC}"
        return 0
    fi

    if [ "$input" = "t" ] || [ "$input" = "T" ]; then
        for item in "${items[@]}"; do
            [[ "$item" == *.desktop ]] || [ -L "$dir/$item" ] && selected+=("$item")
        done
    else
        for i in $input; do
            [[ "$i" =~ ^[0-9]+$ ]] && [ "$i" -ge 1 ] && [ "$i" -le ${#items[@]} ] && selected+=("${items[$((i - 1))]}")
        done
    fi
    if [ ${#selected[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No seleccionaste nada${NC}"
        return 0
    fi

    # Se mueven a una copia de seguridad en lugar de borrarlos, para poder restaurarlos
    mkdir -p "$SHORTCUTS_BACKUP/escritorio"
    for item in "${selected[@]}"; do
        if run "No se pudo quitar $item" mv --backup=numbered "$dir/$item" "$SHORTCUTS_BACKUP/escritorio/"; then
            echo -e "  ${GREEN}✓ Quitado: $item${NC}"
        fi
    done
    echo -e "${CYAN}ℹ Guardados en $SHORTCUTS_BACKUP/escritorio (se restauran con 'Revertir')${NC}"
}

GNOME_FAVORITES_BACKUP="$SHORTCUTS_BACKUP/gnome-favoritas"

# Apps fijadas en el dock de GNOME (Ubuntu): se guardan antes de vaciarlo
remove_gnome_favorites() {
    local current
    current=$(gsettings get org.gnome.shell favorite-apps 2>/dev/null)
    if [ -z "$current" ] || [ "$current" = "@as []" ] || [ "$current" = "[]" ]; then
        echo -e "${YELLOW}ℹ No hay apps fijadas en el dock${NC}"
        return 0
    fi
    echo -e "${CYAN}📌 Apps fijadas en el dock:${NC}"
    tr -d "[]'" <<< "$current" | tr ',' '\n' | sed 's/^ *//; s/\.desktop$//; s/^/  • /'
    echo ""
    confirm "${CYAN}¿Quitar todas las apps fijadas del dock?${NC}" || return 0
    mkdir -p "$SHORTCUTS_BACKUP"
    [ -f "$GNOME_FAVORITES_BACKUP" ] || echo "$current" > "$GNOME_FAVORITES_BACKUP"
    run "No se pudo cambiar el dock" gsettings set org.gnome.shell favorite-apps "[]" \
        && log_success "Apps fijadas quitadas del dock"
}

restore_gnome_favorites() {
    if [ ! -f "$GNOME_FAVORITES_BACKUP" ]; then
        echo -e "  ${YELLOW}ℹ No hay copia del dock guardada${NC}"
        return 0
    fi
    run "No se pudo restaurar el dock" gsettings set org.gnome.shell favorite-apps "$(cat "$GNOME_FAVORITES_BACKUP")" \
        && rm -f "$GNOME_FAVORITES_BACKUP" && log_success "Dock restaurado"
}

remove_panel_launchers() {
    case $DESKTOP in
        gnome) remove_gnome_favorites; return ;;
        kde) ;;
        *) log_warning "Quitar las apps fijadas del panel solo está disponible en KDE Plasma y GNOME"; return 0 ;;
    esac
    local applets launchers kwrite
    mapfile -t applets < <(taskmanager_applets)
    if [ ${#applets[@]} -eq 0 ]; then
        log_warning "No se encontró la barra de tareas de Plasma en $PLASMA_APPLETSRC"
        return 1
    fi
    kwrite=$(command -v kwriteconfig6 || command -v kwriteconfig5)
    if [ -z "$kwrite" ]; then
        log_error "No se encontró kwriteconfig6/kwriteconfig5"
        return 1
    fi

    launchers=$(grep '^launchers=' "$PLASMA_APPLETSRC" | cut -d= -f2- | tr ',' '\n' | sed '/^$/d')
    echo -e "${CYAN}📌 Aplicaciones fijadas en el panel:${NC}"
    if [ -n "$launchers" ]; then
        sed 's/^/  • /' <<< "$launchers"
    else
        echo -e "  • (las predeterminadas de Plasma: Discover, Dolphin, navegador...)"
    fi
    echo ""
    confirm "${CYAN}¿Quitar todas las aplicaciones fijadas del panel?${NC}" || return 0

    mkdir -p "$SHORTCUTS_BACKUP"
    [ -f "$SHORTCUTS_BACKUP/panel-appletsrc" ] || cp "$PLASMA_APPLETSRC" "$SHORTCUTS_BACKUP/panel-appletsrc"

    echo -e "${CYAN}🔄 Reiniciando el escritorio (la pantalla parpadeará)...${NC}"
    stop_plasmashell
    local entry ids
    for entry in "${applets[@]}"; do
        read -r -a ids <<< "$entry"
        # Si la clave no existe, Plasma usa sus lanzadores por defecto: se escribe vacía
        "$kwrite" --file "$PLASMA_APPLETSRC" --group Containments --group "${ids[0]}" --group Applets \
            --group "${ids[1]}" --group Configuration --group General --key launchers ""
    done
    start_plasmashell
    log_success "Aplicaciones fijadas quitadas del panel"
}

restore_desktop_shortcuts() {
    local dir src="$SHORTCUTS_BACKUP/escritorio"
    dir=$(desktop_dir)
    [ -n "$dir" ] || dir="$HOME/Desktop"
    if [ -d "$src" ] && [ -n "$(ls -A "$src")" ]; then
        mkdir -p "$dir"
        run "No se pudieron restaurar los íconos del escritorio" mv -n "$src"/* "$dir/" \
            && log_success "Íconos del escritorio restaurados"
        rmdir "$src" 2>/dev/null
    else
        echo -e "  ${YELLOW}ℹ No hay íconos del escritorio guardados${NC}"
    fi
}

restore_panel_launchers() {
    [ -f "$GNOME_FAVORITES_BACKUP" ] && restore_gnome_favorites
    local backup="$SHORTCUTS_BACKUP/panel-appletsrc"
    if [ ! -f "$backup" ]; then
        echo -e "  ${YELLOW}ℹ No hay copia del panel guardada${NC}"
        return 0
    fi
    stop_plasmashell
    if cp "$backup" "$PLASMA_APPLETSRC"; then
        rm -f "$backup"
        log_success "Panel restaurado"
    fi
    start_plasmashell
}

# Opción 6 → 3
restore_all_shortcuts() { restore_desktop_shortcuts; restore_panel_launchers; }

remove_shortcuts_menu() {
    if ! has_desktop; then
        log_warning "Los accesos directos necesitan un escritorio (este sistema no tiene)"
        pause
        return 0
    fi
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "║                    🧹 QUITAR ACCESOS DIRECTOS                    ║"
        echo -e "${NC}"

        echo -e "\n${CYAN}📋 Opciones:${NC}\n"
        echo -e "  ${CYAN}1)${NC} Íconos del escritorio"
        echo -e "  ${CYAN}2)${NC} Aplicaciones fijadas en el panel o el dock"
        echo -e "  ${CYAN}3)${NC} Restaurar los accesos quitados"
        echo -e "\n  ${CYAN}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-3): " shortcut_option

        case $shortcut_option in
            1) submenu_run remove_desktop_shortcuts ;;
            2) submenu_run remove_panel_launchers ;;
            3) submenu_run restore_all_shortcuts ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# ============================================================
# OPCIÓN 16: RED, DNS Y DRIVERS (COLOR: AZUL)
# ============================================================

RESOLVED_DNS_CONF="/etc/systemd/resolved.conf.d/99-ubuntu-ultimate-tools-dns.conf"
NM_WIFI_CONF="/etc/NetworkManager/conf.d/99-ubuntu-ultimate-tools-wifi.conf"

# nombre|servidores (IPv4 e IPv6, con el nombre para DNS cifrado)|descripción
DNS_PROVIDERS=(
    "cloudflare|1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com 2606:4700:4700::1111#cloudflare-dns.com 2606:4700:4700::1001#cloudflare-dns.com|Cloudflare: el más rápido en casi todo el mundo, privado"
    "cloudflare-seguro|1.1.1.2#security.cloudflare-dns.com 1.0.0.2#security.cloudflare-dns.com 2606:4700:4700::1112#security.cloudflare-dns.com 2606:4700:4700::1002#security.cloudflare-dns.com|Cloudflare + bloqueo de malware"
    "google|8.8.8.8#dns.google 8.8.4.4#dns.google 2001:4860:4860::8888#dns.google 2001:4860:4860::8844#dns.google|Google Public DNS: muy estable"
    "quad9|9.9.9.9#dns.quad9.net 149.112.112.112#dns.quad9.net 2620:fe::fe#dns.quad9.net 2620:fe::9#dns.quad9.net|Quad9: bloquea dominios maliciosos, sin registros"
    "adguard|94.140.14.14#dns.adguard-dns.com 94.140.15.15#dns.adguard-dns.com 2a10:50c0::ad1:ff#dns.adguard-dns.com 2a10:50c0::ad2:ff#dns.adguard-dns.com|AdGuard: bloquea anuncios y rastreadores"
)

dns_provider_field() {
    local name="$1" field="$2" entry
    for entry in "${DNS_PROVIDERS[@]}"; do
        if [ "${entry%%|*}" = "$name" ]; then
            cut -d'|' -f"$field" <<< "$entry"
            return 0
        fi
    done
    return 1
}

current_dns() {
    if [ -f "$RESOLVED_DNS_CONF" ]; then
        sed -n 's/^# Proveedor: //p' "$RESOLVED_DNS_CONF"
    else
        echo "automático (el del router)"
    fi
}

# Aplica el DNS globalmente con systemd-resolved (usado por Ubuntu) y DNS cifrado
# cuando el servidor lo permite. Si después no resuelve nombres, se deshace solo.
set_dns() {
    local name="$1" servers
    servers=$(dns_provider_field "$name" 2) || { log_error "Proveedor DNS desconocido: $name"; return 1; }
    if ! systemctl is-active --quiet systemd-resolved; then
        log_error "systemd-resolved no está activo; no se puede cambiar el DNS de forma segura"
        return 1
    fi

    sudo install -d -m 0755 /etc/systemd/resolved.conf.d
    # Domains=~. hace que se use este DNS para todo, en lugar del que da el router
    printf '# Proveedor: %s\n[Resolve]\nDNS=%s\nDomains=~.\nDNSOverTLS=opportunistic\n' "$name" "$servers" \
        | sudo tee "$RESOLVED_DNS_CONF" > /dev/null
    run "No se pudo reiniciar systemd-resolved" sudo systemctl restart systemd-resolved || return 1

    sleep 1
    if getent hosts ubuntu.com > /dev/null; then
        log_success "DNS cambiado a $name (cifrado si el servidor lo permite)"
    else
        log_error "Con $name no se resuelven nombres: se vuelve al DNS automático"
        reset_dns
        return 1
    fi
}

reset_dns() {
    sudo rm -f "$RESOLVED_DNS_CONF"
    run "No se pudo reiniciar systemd-resolved" sudo systemctl restart systemd-resolved \
        && log_success "DNS automático restaurado"
}

# Mide la latencia a cada proveedor (ping al primer servidor IPv4) y deja el
# nombre del más rápido en FASTEST_DNS
measure_dns() {
    local entry name ip avg best=999999
    FASTEST_DNS=""
    echo -e "${BLUE}⏱ Midiendo latencia de cada DNS...${NC}"
    for entry in "${DNS_PROVIDERS[@]}"; do
        name=${entry%%|*}
        ip=$(cut -d'|' -f2 <<< "$entry" | cut -d' ' -f1 | cut -d'#' -f1)
        avg=$(LC_ALL=C ping -c 3 -W 1 -q "$ip" 2>/dev/null | awk -F'/' '/^rtt|^round-trip/ {print $5}')
        if [ -n "$avg" ]; then
            printf "  %-18s %8s ms\n" "$name" "$avg"
            if awk -v a="$avg" -v b="$best" 'BEGIN {exit !(a < b)}'; then
                best=$avg
                FASTEST_DNS=$name
            fi
        else
            printf "  %-18s %8s\n" "$name" "sin respuesta"
        fi
    done
    [ -n "$FASTEST_DNS" ]
}

set_fastest_dns() {
    if ! measure_dns; then
        log_error "Ningún DNS respondió (¿hay conexión a internet?)"
        return 1
    fi
    echo -e "${GREEN}🏆 Más rápido: $FASTEST_DNS${NC}"
    set_dns "$FASTEST_DNS"
}

# BBR: algoritmo de congestión TCP de Google. Mejora la velocidad y la latencia
# sobre todo en Wi-Fi y conexiones con pérdidas.
# Versión de BBR que ofrece el kernel: bbr (Ubuntu, XanMod), bbr3 (Liquorix) o bbr2
bbr_algorithm() {
    local algo
    for algo in bbr bbr3 bbr2; do
        if grep -qw "$algo" /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
            echo "$algo"
            return 0
        fi
    done
    return 1
}

enable_bbr() {
    local kernel algo
    kernel=$(uname -r)
    # Algunos kernels (XanMod, Liquorix...) traen BBR incluido: no hay módulo que cargar
    if ! algo=$(bbr_algorithm); then
        if ! sudo modprobe tcp_bbr >> "$LOG_FILE" 2>&1 || ! algo=$(bbr_algorithm); then
            if [ ! -d "/lib/modules/$kernel/kernel" ]; then
                log_error "Faltan los módulos del kernel en uso ($kernel): reinicia y vuelve a intentarlo"
            else
                log_error "El kernel $kernel no incluye BBR (disponibles: $(cat /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null))"
            fi
            return 1
        fi
    fi
    # Si BBR es un módulo, se carga en cada arranque
    if [ "$algo" = "bbr" ] && modinfo tcp_bbr &> /dev/null; then
        echo tcp_bbr | sudo tee "$BBR_MODULES_FILE" > /dev/null
    fi
    set_sysctl net.core.default_qdisc fq
    set_sysctl net.ipv4.tcp_congestion_control "$algo"
    log_success "TCP BBR activado ($algo)"
}

disable_bbr() {
    sudo rm -f "$BBR_MODULES_FILE"
    sudo sed -i '/^net\.core\.default_qdisc/d; /^net\.ipv4\.tcp_congestion_control/d' "$SYSCTL_FILE" 2>/dev/null
    # Valores por defecto de Ubuntu
    run "No se pudo restaurar TCP" sudo sysctl -w net.ipv4.tcp_congestion_control=cubic net.core.default_qdisc=fq_codel \
        && log_success "TCP vuelve a la configuración por defecto (cubic)"
}

# El ahorro de energía del Wi-Fi causa picos de latencia y microcortes
disable_wifi_powersave() {
    printf '[connection]\nwifi.powersave = 2\n' | sudo tee "$NM_WIFI_CONF" > /dev/null
    run "No se pudo recargar NetworkManager" sudo systemctl reload NetworkManager \
        && log_success "Ahorro de energía del Wi-Fi desactivado (se aplica al reconectar)"
}

enable_wifi_powersave() {
    sudo rm -f "$NM_WIFI_CONF"
    run "No se pudo recargar NetworkManager" sudo systemctl reload NetworkManager \
        && log_success "Ahorro de energía del Wi-Fi restaurado"
}

# Drivers privados recomendados por Ubuntu (NVIDIA, Wi-Fi Broadcom, etc.)
install_recommended_drivers() {
    echo -e "${BLUE}🔍 Buscando drivers recomendados para tu hardware...${NC}"
    apt_update
    apt_install ubuntu-drivers-common || return 1
    local list
    list=$(ubuntu-drivers list 2>/dev/null)
    if [ -z "$list" ]; then
        log_success "Tu hardware no necesita drivers adicionales"
        return 0
    fi
    echo -e "${BLUE}📋 Drivers disponibles:${NC}"
    sed 's/^/  • /' <<< "$list"
    run_visible "No se pudieron instalar los drivers" sudo ubuntu-drivers install \
        && log_success "Drivers recomendados instalados (requiere reinicio)"
}

# Firmware de BIOS/UEFI, SSD, docks, etc. desde LVFS
update_firmware() {
    apt_update
    command -v fwupdmgr &> /dev/null || apt_install fwupd || return 1
    run "No se pudo consultar el servicio de firmware" fwupdmgr refresh --force
    echo -e "${BLUE}📋 Actualizaciones de firmware disponibles:${NC}"
    if ! fwupdmgr get-updates 2>&1 | tee -a "$LOG_FILE"; then
        echo -e "${GREEN}✓ No hay actualizaciones de firmware${NC}"
        return 0
    fi
    if confirm "${BLUE}¿Instalar las actualizaciones de firmware? (no apagues el equipo durante el proceso)${NC}"; then
        run_visible "Falló la actualización de firmware" sudo fwupdmgr update -y --no-reboot-check \
            && log_success "Firmware actualizado (puede requerir reinicio)"
    fi
}

# Opción 16 → 4: activa BBR, o lo desactiva si ya está activo
toggle_bbr() {
    if [[ "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)" == bbr* ]]; then
        confirm "${BLUE}BBR ya está activo. ¿Desactivarlo?${NC}" && disable_bbr
    else
        enable_bbr
    fi
}

# Opción 16 → 5: quita el ahorro de energía del Wi-Fi, o lo restaura si ya estaba quitado
toggle_wifi_powersave() {
    if [ -f "$NM_WIFI_CONF" ]; then
        confirm "${BLUE}El ahorro del Wi-Fi ya está desactivado. ¿Restaurarlo?${NC}" && enable_wifi_powersave
    else
        disable_wifi_powersave
    fi
}

network_menu() {
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "║                    🌐 RED, DNS Y DRIVERS                         ║"
        echo -e "${NC}"

        echo -e "${BLUE}🌐 DNS actual: ${BOLD}$(current_dns)${NC}"
        echo -e "${BLUE}📶 TCP: $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)${NC}"
        echo -e "${YELLOW}ℹ Un DNS rápido acelera el inicio de cada página; no aumenta los Mbps contratados${NC}\n"
        echo -e "  ${BLUE}1)${NC} Elegir DNS (Cloudflare, Google, Quad9, AdGuard)"
        echo -e "  ${BLUE}2)${NC} Medir qué DNS es más rápido desde tu conexión y usarlo"
        echo -e "  ${BLUE}3)${NC} Restaurar DNS automático (el del router)"
        echo -e "  ${BLUE}4)${NC} Activar/desactivar TCP BBR (mejor velocidad en Wi-Fi y conexiones inestables)"
        echo -e "  ${BLUE}5)${NC} Activar/desactivar ahorro de energía del Wi-Fi (menos latencia y cortes)"
        echo -e "  ${BLUE}6)${NC} Drivers: detectar e instalar los recomendados (GPU, Wi-Fi...)"
        echo -e "  ${BLUE}7)${NC} Actualizar firmware (BIOS, SSD...)"
        echo -e "  ${BLUE}8)${NC} 🔁 Reinstalar los controladores (video, Wi-Fi y firmware) y probar"
        echo -e "\n  ${BLUE}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-8): " net_option

        case $net_option in
            1)
                local i=0 entry choice
                echo ""
                for entry in "${DNS_PROVIDERS[@]}"; do
                    i=$((i + 1))
                    echo -e "  ${BLUE}${i})${NC} $(cut -d'|' -f3 <<< "$entry")"
                done
                echo -e "  ${BLUE}0)${NC} 🔙 Volver"
                echo -e "\n${YELLOW}⚠ Si usas una VPN de trabajo con nombres internos, puede que necesites el DNS automático${NC}"
                read -r -p "📌 Proveedor: " choice
                if [ -z "$choice" ] || [ "$choice" = 0 ]; then
                    continue
                elif [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#DNS_PROVIDERS[@]} ]; then
                    entry=${DNS_PROVIDERS[$((choice - 1))]}
                    submenu_run set_dns "${entry%%|*}"
                else
                    log_error "Opción inválida"
                fi
                ;;
            2) submenu_run set_fastest_dns ;;
            3) submenu_run reset_dns ;;
            4) submenu_run toggle_bbr ;;
            5) submenu_run toggle_wifi_powersave ;;
            6) submenu_run install_drivers_tested ;;
            7) submenu_run update_firmware ;;
            8) submenu_run reinstall_system_drivers ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# ============================================================
# OPCIÓN 17: ENERGÍA Y RENDIMIENTO (COLOR: AMARILLO)
# ============================================================

is_laptop() {
    ls /sys/class/power_supply/BAT* &> /dev/null
}

current_power_profile() {
    if command -v tlp &> /dev/null && systemctl is-enabled --quiet tlp 2>/dev/null; then
        echo "TLP"
    elif command -v powerprofilesctl &> /dev/null; then
        powerprofilesctl get 2>/dev/null
    else
        echo "desconocido"
    fi
}

# Perfiles de power-profiles-daemon: performance | balanced | power-saver
power_profiles_available() {
    powerprofilesctl list 2>/dev/null | grep -oE '^[ *]*[a-z-]+:' | tr -d ' *:' | tr '\n' ' '
}

# Perfil de rendimiento para juegos. Si el equipo no lo ofrece (depende de la CPU y la
# BIOS) no es un error: GameMode ya pone la CPU al máximo mientras hay un juego abierto.
set_gaming_power() {
    if command -v powerprofilesctl &> /dev/null && powerprofilesctl list 2>/dev/null | grep -q 'performance:'; then
        set_power_profile performance
        return
    fi
    log_warning "Tu equipo no ofrece el perfil de energía 'rendimiento' (depende de la CPU y la BIOS)"
    echo -e "  ${YELLOW}ℹ No hace falta: GameMode pone la CPU al máximo automáticamente mientras juegas${NC}"
}

set_power_profile() {
    local profile="$1"
    if ! command -v powerprofilesctl &> /dev/null; then
        if installed_pkgs tlp | grep -qx tlp; then
            log_error "Usas TLP: los perfiles de energía los maneja TLP (quítalo en la opción $(menu_n deshacer) para usar estos)"
            return 1
        fi
        # Xubuntu, Lubuntu y otros no lo traen: es el servicio estándar de perfiles de energía
        echo -e "${YELLOW}📦 Instalando power-profiles-daemon (perfiles de energía)...${NC}"
        apt_update
        apt_install_recorded power-profiles-daemon || return 1
        run "No se pudo iniciar power-profiles-daemon" sudo systemctl enable --now power-profiles-daemon || return 1
    fi
    if ! powerprofilesctl list 2>/dev/null | grep -q "$profile:"; then
        log_error "Tu equipo no admite el perfil '$profile' (disponibles: $(power_profiles_available))"
        return 1
    fi
    run "No se pudo cambiar el perfil de energía" powerprofilesctl set "$profile" \
        && log_success "Perfil de energía: $profile"
}

install_tlp() {
    echo -e "${YELLOW}ℹ TLP reemplaza a power-profiles-daemon: el selector de perfiles del escritorio desaparecerá${NC}"
    apt_update
    apt_install_recorded tlp tlp-rdw || return 1
    run "No se pudo activar TLP" sudo systemctl enable --now tlp \
        && log_success "TLP activado (para volver: sudo apt install power-profiles-daemon)"
}

# Portátil: TLP. Escritorio: perfil de ahorro de power-profiles-daemon
enable_power_saving() {
    if is_laptop; then
        install_tlp
    else
        set_power_profile power-saver
    fi
}

baloo_cmd() {
    command -v balooctl6 || command -v balooctl
}

# Baloo indexa todos los archivos para la búsqueda: consume CPU, disco y batería
disable_baloo() {
    local cmd
    cmd=$(baloo_cmd) || { echo -e "  ${YELLOW}ℹ Baloo no está instalado${NC}"; return 0; }
    run "No se pudo desactivar Baloo" "$cmd" disable && log_success "Indexador de archivos Baloo desactivado"
}

# Servicio del indexador de GNOME (LocalSearch en versiones nuevas, Tracker en las anteriores)
gnome_indexer_unit() {
    local unit
    for unit in localsearch-3.service tracker-miner-fs-3.service; do
        if systemctl --user cat "$unit" &> /dev/null; then
            echo "$unit"
            return 0
        fi
    done
    return 1
}

indexer_disabled() {
    local cmd unit
    if cmd=$(baloo_cmd); then
        "$cmd" status 2>/dev/null | grep -qi 'disabled\|desactivad'
    elif unit=$(gnome_indexer_unit); then
        [ "$(systemctl --user is-enabled "$unit" 2>/dev/null)" = masked ]
    else
        return 1
    fi
}

# El indexador recorre todos los archivos para la búsqueda: consume CPU, disco y batería
disable_indexer() {
    local unit
    if baloo_cmd > /dev/null; then
        disable_baloo
    elif unit=$(gnome_indexer_unit); then
        run "No se pudo desactivar el indexador" systemctl --user mask --now "$unit" \
            && log_success "Indexador de archivos desactivado (${unit%%-*})"
    else
        echo -e "  ${YELLOW}ℹ No hay indexador de archivos activo en ${DESKTOP_NAME}${NC}"
    fi
}

enable_indexer() {
    local unit
    if baloo_cmd > /dev/null; then
        enable_baloo
    elif unit=$(gnome_indexer_unit); then
        run "No se pudo activar el indexador" systemctl --user unmask "$unit" \
            && systemctl --user start "$unit" 2>> "$LOG_FILE"
        log_success "Indexador de archivos activado (${unit%%-*})"
    else
        echo -e "  ${YELLOW}ℹ No hay indexador de archivos en ${DESKTOP_NAME}${NC}"
    fi
}

enable_baloo() {
    local cmd
    cmd=$(baloo_cmd) || { log_error "Baloo no está instalado"; return 1; }
    run "No se pudo activar Baloo" "$cmd" enable && log_success "Indexador de archivos Baloo activado"
}

install_gaming_tools() {
    apt_update
    # GameMode: el juego pide máximo rendimiento al sistema. MangoHud: FPS y temperaturas en pantalla
    apt_install_recorded gamemode mangohud || return 1
    # Valor que usan SteamOS y Fedora: evita cierres en juegos modernos (Proton)
    set_sysctl vm.max_map_count 1048576
    configure_mangohud
    log_success "GameMode y MangoHud instalados (en Steam: gamemoderun mangohud %command%)"
}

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
        log_success "MangoHud configurado: $MANGOHUD_CONF"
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
            log_success "MangoHud: registro de FPS activado (copia en $MANGOHUD_CONF.bak)"
        else
            rm -f "$MANGOHUD_CONF.bak"
        fi
    fi

    # Global: todos los juegos Vulkan y Proton/DXVK usan MangoHud sin tocar Steam.
    # En el perfil 'gaming' se activa directamente; en el menú se pregunta.
    if [ -f "$MANGOHUD_ENV" ]; then
        log_info "MangoHud ya está activo en todos los juegos Vulkan/Proton"
    elif [[ "$ACTIVE_PROFILE" == gaming* ]] || confirm "${YELLOW}¿Activar MangoHud en todos los juegos Vulkan/Proton (sin configurar cada juego)?${NC}"; then
        mkdir -p "$(dirname "$MANGOHUD_ENV")"
        echo "MANGOHUD=1" > "$MANGOHUD_ENV"
        log_success "MangoHud activo en todos los juegos Vulkan/Proton (tras cerrar sesión y volver a entrar)"
    fi
    log_info "Juegos OpenGL o nativos sin Vulkan: abrirlos con 'mangohud juego' o en Steam 'mangohud %command%'"
    log_info "Shift derecho + F12 oculta el panel en el juego · Shift izquierdo + F2 pausa/reanuda la grabación"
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

steam_installed() {
    [ -n "$(installed_pkgs steam-launcher steam-installer steam)" ] \
        || flatpak info com.valvesoftware.Steam &> /dev/null
}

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

steam_supported() {
    if ! has_desktop; then
        log_warning "Steam necesita un escritorio (este sistema no tiene)"
        return 1
    fi
    if [ "$(dpkg --print-architecture)" != amd64 ]; then
        log_warning "Steam solo existe para PC de 64 bits (amd64)"
        return 1
    fi
}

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

install_steam() {
    steam_supported || return 1
    if steam_installed; then
        echo -e "  ${GREEN}✓ Steam ya está instalado${NC}"
        enable_steam_play
        return 0
    fi

    echo -e "${BLUE}🎮 Instalando Steam...${NC}"
    # Steam y los juegos de Windows usan librerías de 32 bits
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        run "No se pudo activar la arquitectura de 32 bits" sudo dpkg --add-architecture i386 || return 1
        log_success "Arquitectura de 32 bits (i386) activada"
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
        log_warning "No se pudo descargar el instalador de Valve: se usa el paquete de Ubuntu"
        apt_install_recorded steam-installer || { rm -rf "$tmp"; return 1; }
    else
        log_error "No se pudo descargar Steam y tu Ubuntu no tiene el paquete (activa el repositorio multiverse)"
        rm -rf "$tmp"
        return 1
    fi
    rm -rf "$tmp"
    steam_i386_libs || log_warning "Faltan librerías de 32 bits: Steam las pedirá al abrirlo"
    log_success "Steam instalado (Proton viene incluido)"
    enable_steam_play
}

# Activa Proton para todos los juegos (Steam → Configuración → Compatibilidad).
# El ajuste vive en config.vdf, que Steam crea la primera vez que se abre.
enable_steam_play() {
    local cfg tmp
    cfg="$(steam_dir)/config/config.vdf"
    if [ ! -f "$cfg" ]; then
        log_info "Abre Steam una vez e inicia sesión. Proton ya está activo para los juegos verificados;"
        log_info "para todos: Steam → Configuración → Compatibilidad → 'Activar Steam Play para todos los demás títulos'"
        log_info "(o, con Steam cerrado, usa la opción $(menu_n energia) → 6 y se activa solo)"
        return 0
    fi
    if pgrep -x steam &> /dev/null; then
        log_warning "Steam está abierto: ciérralo y usa la opción $(menu_n energia) → 6 para activar Proton en todos los juegos"
        return 0
    fi
    tmp=$(mktemp)
    if steam_play_vdf < "$cfg" > "$tmp"; then
        cp "$cfg" "$cfg.bak"
        mv "$tmp" "$cfg"
        log_success "Proton activado para todos los juegos (Proton Experimental; copia en config.vdf.bak)"
    else
        rm -f "$tmp"
        log_info "Steam ya tiene elegida una versión de Proton para todos los juegos: no se cambia"
    fi
}

# Agrega a config.vdf la versión de Proton para "todos los demás títulos" (la entrada "0").
# Falla (sin salida útil) si ya hay una elegida o si el archivo no tiene la forma esperada.
steam_play_vdf() {
    awk '
        function path(   s, i) { s = ""; for (i = 1; i <= d; i++) s = s "/" tolower(st[i]); return s }
        function tabs(n,   s) { s = ""; while (n-- > 0) s = s "\t"; return s }
        function entry(t) {
            print t "\"0\""; print t "{"
            print t "\t\"name\"\t\t\"proton_experimental\""
            print t "\t\"config\"\t\t\"\""
            print t "\t\"priority\"\t\t\"75\""
            print t "}"
        }
        { lines[NR] = $0 }
        END {
            base = "/installconfigstore/software/valve/steam"
            # Primera pasada: ¿ya existe la entrada "0"? ¿existe CompatToolMapping?
            d = 0
            for (n = 1; n <= NR; n++) {
                l = lines[n]
                if (l ~ /^[ \t]*"[^"]*"[ \t]*$/) { k = l; gsub(/^[ \t]*"|"[ \t]*$/, "", k); pend = k }
                else if (l ~ /^[ \t]*\{[ \t]*$/) { st[++d] = pend; p = path()
                    if (p == base "/compattoolmapping") mapping = 1
                    if (p == base "/compattoolmapping/0") exit 1 }
                else if (l ~ /^[ \t]*\}[ \t]*$/) d--
            }
            if (d != 0) exit 1
            # Segunda pasada: copia el archivo e inserta lo que falta
            for (n = 1; n <= NR; n++) {
                l = lines[n]; print l
                if (l ~ /^[ \t]*"[^"]*"[ \t]*$/) { k = l; gsub(/^[ \t]*"|"[ \t]*$/, "", k); pend = k }
                else if (l ~ /^[ \t]*\{[ \t]*$/) { st[++d] = pend; p = path(); t = tabs(d)
                    if (!done && mapping && p == base "/compattoolmapping") { entry(t); done = 1 }
                    if (!done && !mapping && p == base) {
                        print t "\"CompatToolMapping\""; print t "{"; entry(t "\t"); print t "}"; done = 1 } }
                else if (l ~ /^[ \t]*\}[ \t]*$/) d--
            }
            exit !done
        }'
}

# Proton-GE: versión de la comunidad con arreglos para juegos y vídeos que el oficial aún no tiene
install_proton_ge() {
    steam_supported || return 1
    command -v wget &> /dev/null || { apt_update; apt_install wget; }
    local tag dir tmp
    tag=$(wget -qO- "${ORIGEN[proton_ge.api]}" 2>> "$LOG_FILE" \
        | grep -m1 '"tag_name"' | cut -d'"' -f4)
    if [[ ! "$tag" =~ ^GE-Proton[0-9A-Za-z.-]+$ ]]; then
        log_error "No se pudo consultar la última versión de Proton-GE (¿sin internet?)"
        return 1
    fi
    dir="$(steam_dir)/compatibilitytools.d"
    if [ -d "$dir/$tag" ]; then
        echo -e "  ${GREEN}✓ $tag ya está instalado (es la última versión)${NC}"
        return 0
    fi

    echo -e "${BLUE}⬇ Descargando $tag (unos 500 MB)...${NC}"
    mkdir -p "$dir" "${XDG_CACHE_HOME:-$HOME/.cache}"
    tmp=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}")
    local base
    base=$(origen proton_ge.descarga tag="$tag") || return 1
    if ! wget -q --show-progress -O "$tmp/$tag.tar.gz" "$base.tar.gz" \
        || ! wget -qO "$tmp/$tag.sha512sum" "$base.sha512sum"; then
        log_error "No se pudo descargar $tag"
        rm -rf "$tmp"
        return 1
    fi
    # Se comprueba que el archivo llegó entero y es el publicado
    if ! (cd "$tmp" && sha512sum -c --status "$tag.sha512sum"); then
        log_error "La descarga de $tag está dañada (la suma de comprobación no coincide)"
        rm -rf "$tmp"
        return 1
    fi
    if ! tar -xzf "$tmp/$tag.tar.gz" -C "$dir" >> "$LOG_FILE" 2>&1 || [ ! -d "$dir/$tag" ]; then
        log_error "No se pudo descomprimir $tag"
        rm -rf "$tmp" "${dir:?}/$tag"
        return 1
    fi
    rm -rf "$tmp"
    mkdir -p "$STATE_DIR"
    echo "$dir/$tag" >> "$PROTON_GE_LIST"
    log_success "$tag instalado"
    log_info "Para usarlo en un juego: Propiedades → Compatibilidad → $tag (reinicia Steam si estaba abierto)"
}

# Quita las versiones de Proton-GE que instaló el script
remove_proton_ge() {
    local dirs=() d
    [ -f "$PROTON_GE_LIST" ] && mapfile -t dirs < <(sort -u "$PROTON_GE_LIST")
    mapfile -t dirs < <(for d in "${dirs[@]}"; do [ -d "$d" ] && [[ "$(basename "$d")" == GE-Proton* ]] && echo "$d"; done)
    if [ ${#dirs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay versiones de Proton-GE instaladas por el script${NC}"
        rm -f "$PROTON_GE_LIST"
        return 0
    fi
    printf "  ${RED}•${NC} %s\n" "${dirs[@]##*/}"
    confirm "${RED}¿Quitar estas versiones de Proton-GE? Los juegos que las usen vuelven al Proton oficial${NC}" || return 0
    rm -rf "${dirs[@]}"
    rm -f "$PROTON_GE_LIST"
    log_success "Proton-GE quitado"
}

# Opción 17 → 4
install_tlp_confirm() { confirm "${YELLOW}¿Instalar TLP?${NC}" && install_tlp; }

# Opción 17 → 5: desactiva el indexador de archivos, o lo vuelve a activar
toggle_indexer() {
    if indexer_disabled; then
        enable_indexer
    else
        disable_indexer
    fi
}

# Opción 17 → 6: GameMode y MangoHud, y si quieres Steam y Proton-GE
install_gaming_set() {
    install_gaming_tools
    if steam_installed; then
        enable_steam_play
    elif has_desktop && confirm "${YELLOW}¿Instalar Steam (incluye Proton para juegos de Windows)?${NC}"; then
        install_steam
    fi
    if has_desktop && confirm "${YELLOW}¿Instalar Proton-GE (versión de la comunidad, más compatible)?${NC}"; then
        install_proton_ge
    fi
}

power_menu() {
    while true; do
        clear
        echo -e "${YELLOW}${BOLD}"
        box_title "║                    🔋 ENERGÍA Y RENDIMIENTO                      ║"
        echo -e "${NC}"

        echo -e "${YELLOW}⚡ Perfil actual: ${BOLD}$(current_power_profile)${NC}"
        is_laptop && echo -e "${YELLOW}💻 Portátil detectado${NC}"
        echo ""
        echo -e "  ${YELLOW}1)${NC} Rendimiento máximo"
        echo -e "  ${YELLOW}2)${NC} Equilibrado"
        echo -e "  ${YELLOW}3)${NC} Ahorro de energía"
        echo -e "  ${YELLOW}4)${NC} TLP: ahorro avanzado de batería para portátiles"
        echo -e "  ${YELLOW}5)${NC} Activar/desactivar el indexador de archivos (Baloo / Tracker)"
        echo -e "  ${YELLOW}6)${NC} Herramientas de juego (GameMode, MangoHud, Steam y Proton)"
        echo -e "\n  ${YELLOW}0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-6): " power_option

        case $power_option in
            1) submenu_run set_power_profile performance ;;
            2) submenu_run set_power_profile balanced ;;
            3) submenu_run set_power_profile power-saver ;;
            4) submenu_run install_tlp_confirm ;;
            5) submenu_run toggle_indexer ;;
            6) submenu_run install_gaming_set ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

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
        && run "No se pudo agregar tu usuario al grupo gamemode" sudo usermod -aG gamemode "$USER"
    log_success "GameMode da prioridad alta al juego (en Steam: opciones de lanzamiento \"gamemoderun %command%\")"
}

# Prioridad automática para los juegos: ananicy-cpp con las reglas de CachyOS si está en los
# repositorios de tu Ubuntu; si no, GameMode con prioridad alta
enable_game_priority() {
    if [ -n "$(available_pkgs ananicy-cpp)" ]; then
        apt_install_recorded ananicy-cpp || return 1
        if install_cachyos_ananicy_rules; then
            run "No se pudo activar ananicy-cpp" sudo systemctl enable --now ananicy-cpp
            log_success "ananicy-cpp con las reglas de CachyOS: los juegos tienen prioridad sobre lo de fondo"
            return 0
        fi
        log_warning "No se pudieron bajar las reglas de CachyOS: se usa GameMode"
    else
        echo -e "${YELLOW}ℹ ananicy-cpp no está en los repositorios de tu Ubuntu: se usa GameMode con prioridad alta${NC}"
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
    log_success "Ajustes de memoria y kernel para juegos aplicados"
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
    log_success "Planificador de disco según el tipo (NVMe, SSD o disco rígido)"
}

# ntsync: Wine y Proton sincronizan más rápido (módulo de kernels 6.14 o más nuevos)
enable_ntsync() {
    if ! find /lib/modules/ -name 'ntsync.ko*' 2>/dev/null | grep -q .; then
        echo -e "${YELLOW}ℹ Tus kernels no traen ntsync (llega con el 6.14 o más nuevo): se omite${NC}"
        return 0
    fi
    echo ntsync | sudo tee "$EXTREME_NTSYNC_CONF" > /dev/null
    sudo modprobe ntsync 2>/dev/null
    log_success "ntsync activado$([ -e /dev/ntsync ] || echo " (desde el próximo reinicio)")"
}

# Planificador de CPU para juegos (sched-ext, scx_lavd), solo si algún kernel instalado lo permite y
# los planificadores están en los repositorios oficiales. Si falla, el kernel vuelve solo al suyo
enable_scx_lavd() {
    local bin
    if ! [ -d /sys/kernel/sched_ext ] && ! grep -qs '^CONFIG_SCHED_CLASS_EXT=y' /boot/config-*; then
        echo -e "${YELLOW}ℹ Tus kernels no permiten sched-ext: se omite${NC}"
        return 0
    fi
    if ! command -v scx_lavd &> /dev/null; then
        if [ -n "$(available_pkgs scx)" ]; then
            apt_install_recorded scx || return 1
        else
            echo -e "${YELLOW}ℹ Los planificadores sched-ext no están en los repositorios oficiales de tu Ubuntu: se omite${NC}"
            return 0
        fi
    fi
    bin=$(command -v scx_lavd) || { echo -e "${YELLOW}ℹ No se encontró scx_lavd: se omite${NC}"; return 0; }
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
    run "No se pudo activar scx_lavd" sudo systemctl enable --now "$(basename "$EXTREME_SCX_UNIT")" || return 1
    log_success "scx_lavd activado$([ -d /sys/kernel/sched_ext ] || echo " (desde que arranques con un kernel que lo permita)")"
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
        echo -e "  ${GREEN}✓ scx_lavd desactivado (vuelve el planificador del kernel)${NC}"
        changed=true
    fi
    if [ -f "$EXTREME_IOSCHED_RULES" ]; then
        sudo rm -f "$EXTREME_IOSCHED_RULES"
        sudo udevadm control --reload 2>/dev/null
        echo -e "  ${GREEN}✓ Planificador de disco: vuelve el de fábrica (al reiniciar)${NC}"
        changed=true
    fi
    if [ -f "$EXTREME_NTSYNC_CONF" ]; then
        sudo rm -f "$EXTREME_NTSYNC_CONF"
        echo -e "  ${GREEN}✓ ntsync ya no se carga al iniciar${NC}"
        changed=true
    fi
    if [ -f "$STATE_DIR/ananicy-cachyos" ]; then
        sudo systemctl disable --now ananicy-cpp 2>/dev/null
        sudo rm -rf "$EXTREME_ANANICY_DIR"
        [ -d "$EXTREME_ANANICY_BACKUP" ] && sudo mv "$EXTREME_ANANICY_BACKUP" "$EXTREME_ANANICY_DIR"
        rm -f "$STATE_DIR/ananicy-cachyos"
        echo -e "  ${GREEN}✓ ananicy-cpp desactivado y reglas de CachyOS quitadas (el programa se quita en $(menu_n deshacer) → 1)${NC}"
        changed=true
    fi
    if [ -f "$STATE_DIR/gamemode-ini" ]; then
        if [ -f "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools" ]; then
            sudo mv -f "$EXTREME_GAMEMODE_INI.antes-de-ultimate-tools" "$EXTREME_GAMEMODE_INI"
        else
            sudo rm -f "$EXTREME_GAMEMODE_INI"
        fi
        rm -f "$STATE_DIR/gamemode-ini"
        echo -e "  ${GREEN}✓ GameMode vuelve a su configuración de antes${NC}"
        changed=true
    fi
    if [ -f "$SYSCTL_FILE" ]; then
        for key in "${EXTREME_SYSCTL_KEYS[@]}"; do
            if grep -q "^${key//./\\.} *=" "$SYSCTL_FILE"; then
                sudo sed -i "/^${key//./\\.} *=/d" "$SYSCTL_FILE"
                changed=true sysctl_changed=true
            fi
        done
        $sysctl_changed && echo -e "  ${GREEN}✓ Ajustes de memoria y kernel para juegos quitados (vuelven los de fábrica al reiniciar)${NC}"
    fi
    $changed || echo -e "  ${GREEN}✓ No hay ajustes del perfil gaming-extremo aplicados${NC}"
    return 0
}

PROFILES=(
    "productividad|Oficina y uso diario: herramientas, RAM, DNS rápido, sin juegos"
    "gaming|Juegos: Steam + Proton, drivers, kernel Liquorix, GameMode, red de baja latencia"
    "gaming-extremo|Al estilo CachyOS (parecido, no idéntico): gaming + kernel para tu CPU y más"
    "ahorro|Ahorro de energía: TLP en portátiles, sin indexador, ZRAM"
    "desarrollo|Programación: git, compiladores, Python, VSCode, SDK de Android para APK"
    "minimalista|Mínimo: sin meta-paquete, apps extra ni Snap; Firefox .deb de Mozilla"
)

# Pasos de cada perfil: "Descripción|función [argumentos]"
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
    echo -e "${PURPLE}📋 Perfiles disponibles:${NC}\n"
    for entry in "${PROFILES[@]}"; do
        printf "  ${PURPLE}%-14s${NC} %s\n" "${entry%%|*}" "${entry#*|}"
    done
}

run_profile() {
    local name="$1" steps=() line desc cmd i=0 ok=0 results=() start
    mapfile -t steps < <(profile_steps "$name")
    if [ ${#steps[@]} -eq 0 ]; then
        log_error "Perfil desconocido: $name"
        list_profiles
        return 1
    fi

    clear
    echo -e "${PURPLE}${BOLD}"
    local box_line
    printf -v box_line "║                    🚀 PERFIL: %-35s║" "${name^^}"
    box_title "$box_line"
    echo -e "${NC}"
    echo -e "${PURPLE}📋 Se aplicará lo siguiente:${NC}\n"
    for line in "${steps[@]}"; do
        i=$((i + 1))
        echo -e "  ${PURPLE}$(printf '%2s' "$i").${NC} ${line%%|*}"
    done
    echo ""

    if ! $ASSUME_YES; then
        local response
        echo -e -n "${PURPLE}¿Aplicar el perfil $name? Puede tardar varios minutos (s/n): ${NC}"
        read -r response
        [[ "$response" =~ ^([sSyY]|[sS][iI]|[sS]í|[sS]Í)$ ]] || return 0
    fi

    # Durante el perfil no hay preguntas: las confirmaciones internas responden "no"
    local was_auto=$AUTO_MODE
    AUTO_MODE=true
    ACTIVE_PROFILE="$name"
    start=$(date +%s)
    i=0
    for line in "${steps[@]}"; do
        i=$((i + 1))
        desc=${line%%|*}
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
    echo -e "${PURPLE}${BOLD}📊 Resumen del perfil $name ($(( ($(date +%s) - start) / 60 )) min):${NC}\n"
    printf '  %b\n' "${results[@]}"
    echo ""
    if [ "$ok" -eq ${#steps[@]} ]; then
        log_success "Perfil $name aplicado por completo"
    else
        log_warning "$ok de ${#steps[@]} pasos completados. Detalles en: $LOG_FILE"
    fi
    echo -e "${YELLOW}⚠ Reinicia para aplicar todos los cambios${NC}"
    [ "$ok" -eq ${#steps[@]} ]
}

profiles_menu() {
    local i entry choice
    clear
    echo -e "${PURPLE}${BOLD}"
    box_title "║                    🚀 PERFILES AUTOMÁTICOS                       ║"
    echo -e "${NC}"
    echo -e "${PURPLE}Aplican varias optimizaciones de una vez, sin preguntas intermedias.${NC}\n"
    i=0
    for entry in "${PROFILES[@]}"; do
        i=$((i + 1))
        printf "  ${PURPLE}%s)${NC} %-14s %s\n" "$i" "${entry%%|*}" "${entry#*|}"
    done
    echo -e "\n  ${PURPLE}0)${NC} 🔙 Volver"
    echo -e "\n${YELLOW}💡 También desde terminal: ./ubuntu-ultimate-tools.sh --perfil gaming${NC}\n"
    read -r -p "📌 Opción: " choice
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
        entries+=("$p|(sin registro: puede que ya lo tuvieras) $(dpkg-query -W -f='${binary:Summary}' "$p" 2>/dev/null)")
    done

    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ No hay programas instalados por el script${NC}"
        return 0
    fi
    if ! checklist_select "Quitar programas" "Marca los programas que quieres DESINSTALAR" "${entries[@]}" \
        || [ ${#CHOSEN[@]} -eq 0 ]; then
        clear
        echo -e "${YELLOW}ℹ No seleccionaste ningún programa${NC}"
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
        echo -e "${RED}📋 Se desinstalará de Flathub:${NC} $fp${origin:+ ${CYAN}($origin)${NC}}"
        if confirm "${RED}¿Desinstalar $fp?${NC}"; then
            run "No se pudo quitar $fp" sudo flatpak uninstall -y --noninteractive "$fp" \
                && forget_installed "flatpak:$fp" && log_success "Desinstalado: $fp (tus datos en ~/.var/app/$fp no se borran)"
        fi
    done
    [ ${#CHOSEN[@]} -gt 0 ] || return 0

    # Lo que apt quitaría de verdad: puede arrastrar otros paquetes que dependen de estos
    local extra=()
    mapfile -t extra < <(LC_ALL=C apt-get -s purge "${CHOSEN[@]}" 2>/dev/null \
        | awk '/^(Purg|Remv) / {print $2}' | grep -vxF -f <(printf '%s\n' "${CHOSEN[@]}"))
    echo -e "${RED}📋 Se desinstalarán:${NC}"
    for p in "${CHOSEN[@]}"; do
        origin=$(install_origin "$p")
        echo -e "  ${RED}•${NC} $p${origin:+ ${CYAN}($origin)${NC}}"
    done
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx firefox; then
        echo -e "\n${YELLOW}ℹ Tus marcadores y contraseñas de ~/.mozilla no se borran${NC}"
        { [ -n "$(installed_pkgs firefox-esr brave-browser google-chrome-stable microsoft-edge-stable)" ] || chromium_installed || brave_installed || seamonkey_installed; } || echo -e "${YELLOW}⚠ No tienes otro navegador instalado: te quedarás sin ninguno${NC}"
    fi
    if [ ${#extra[@]} -gt 0 ]; then
        echo -e "\n${YELLOW}⚠ También se quitarán porque dependen de ellos:${NC}"
        print_pkgs_described "${extra[@]}"
    fi
    echo ""
    if ! confirm "${RED}¿Desinstalar?${NC}"; then
        echo -e "${YELLOW}ℹ Cancelado: no se desinstaló nada${NC}"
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
    log_success "Desinstalado: ${CHOSEN[*]}"
    run "Falló la limpieza de dependencias" sudo env DEBIAN_FRONTEND=noninteractive apt-get "${APT_OPTS[@]}" autoremove --purge

    # Sin TLP, el selector de energía del escritorio necesita power-profiles-daemon
    if printf '%s\n' "${CHOSEN[@]}" | grep -qx tlp; then
        apt_update
        apt_install power-profiles-daemon \
            && run "No se pudo activar power-profiles-daemon" sudo systemctl enable --now power-profiles-daemon \
            && log_success "Vuelve el selector de energía del escritorio"
    fi
}

# Valor de fábrica de los ajustes que cambia el script (los demás vuelven al reiniciar)
sysctl_default() {
    case $1 in
        vm.swappiness) echo 60 ;;
        vm.vfs_cache_pressure) echo 100 ;;
        net.ipv4.tcp_congestion_control) echo cubic ;;
        net.core.default_qdisc) echo fq_codel ;;
        *) return 1 ;;
    esac
}

restore_sysctl_defaults() {
    if [ ! -s "$SYSCTL_FILE" ]; then
        echo -e "  ${GREEN}✓ No hay ajustes del sistema cambiados por el script${NC}"
        return 0
    fi
    local key value def
    echo -e "${YELLOW}📋 Ajustes que vuelven a su valor original:${NC}"
    while read -r key _ value; do
        [ -n "$key" ] || continue
        if def=$(sysctl_default "$key"); then
            sudo sysctl -w "$key=$def" >> "$LOG_FILE" 2>&1
            echo -e "  • $key: $value → $def"
        else
            echo -e "  • $key: $value → valor de fábrica (al reiniciar)"
        fi
    done < "$SYSCTL_FILE"
    sudo rm -f "$SYSCTL_FILE" "$BBR_MODULES_FILE"
    # Vuelve a aplicar los valores que definen Ubuntu y los demás paquetes
    run "No se pudieron recargar los ajustes del sistema" sudo sysctl --system \
        && log_success "Ajustes del sistema restaurados"
}

disable_zram() {
    if ! installed_pkgs zram-tools | grep -qx zram-tools; then
        echo -e "  ${GREEN}✓ ZRAM no está instalado${NC}"
        return 0
    fi
    run "No se pudo detener ZRAM" sudo systemctl disable --now zramswap.service \
        && log_success "ZRAM desactivado"
    if confirm "${YELLOW}¿Desinstalar también zram-tools?${NC}"; then
        apt_purge zram-tools && forget_installed zram-tools
    fi
}

remove_tlp() {
    if ! installed_pkgs tlp | grep -qx tlp; then
        echo -e "  ${GREEN}✓ TLP no está instalado${NC}"
        return 0
    fi
    local pkgs=()
    mapfile -t pkgs < <(installed_pkgs tlp tlp-rdw)
    apt_purge "${pkgs[@]}" || return 1
    forget_installed tlp tlp-rdw
    apt_update
    apt_install power-profiles-daemon \
        && run "No se pudo activar power-profiles-daemon" sudo systemctl enable --now power-profiles-daemon \
        && log_success "TLP quitado: vuelve el selector de energía del escritorio"
}

# Muestra qué ajustes del script están activos. Devuelve 1 si no hay ninguno.
show_tweaks_status() {
    local changed=0 cmd
    changed_line() { echo -e "  ${YELLOW}⚙ $1${NC}"; changed=$((changed + 1)); }
    factory_line() { echo -e "  ${GREEN}✓ $1${NC}"; }

    echo -e "${YELLOW}📋 Estado actual de los ajustes:${NC}\n"
    if [ -s "$SYSCTL_FILE" ]; then
        changed_line "Ajustes del sistema cambiados:"
        sed 's/^/      /' "$SYSCTL_FILE"
    else
        factory_line "Ajustes del sistema (RAM, inotify, BBR): de fábrica"
    fi
    if [ -f "$RESOLVED_DNS_CONF" ]; then changed_line "DNS: $(current_dns)"; else factory_line "DNS: automático (el del router)"; fi
    if [ -f "$NM_WIFI_CONF" ]; then changed_line "Wi-Fi: ahorro de energía desactivado"; else factory_line "Wi-Fi: de fábrica"; fi
    if installed_pkgs zram-tools | grep -qx zram-tools; then changed_line "ZRAM: instalado"; else factory_line "ZRAM: no instalado"; fi
    if installed_pkgs tlp | grep -qx tlp; then
        changed_line "Energía: TLP instalado"
    elif command -v powerprofilesctl &> /dev/null && [ "$(powerprofilesctl get 2>/dev/null)" != "balanced" ]; then
        changed_line "Energía: perfil $(powerprofilesctl get 2>/dev/null)"
    else
        factory_line "Energía: equilibrado"
    fi
    if indexer_disabled; then
        changed_line "Indexador de archivos: desactivado"
    else
        factory_line "Indexador de archivos: activo (o no hay)"
    fi
    if [ -e /var/lib/man-db/auto-update ]; then factory_line "Indexación de manuales: activa"; else changed_line "Indexación de manuales: desactivada"; fi
    if extreme_gaming_active; then changed_line "Perfil gaming-extremo: prioridades, disco, ntsync o sched-ext cambiados"; else factory_line "Ajustes del perfil gaming-extremo: no aplicados"; fi
    echo ""
    [ "$changed" -gt 0 ]
}

# Todo lo que el script cambia en la configuración, sin desinstalar programas
restore_all_tweaks() {
    echo -e "${YELLOW}🔧 Ajustes del sistema (RAM, inotify, BBR...)${NC}"
    restore_sysctl_defaults
    echo -e "${YELLOW}🌐 DNS y Wi-Fi${NC}"
    if [ -f "$RESOLVED_DNS_CONF" ]; then reset_dns; else echo -e "  ${GREEN}✓ El DNS ya es el automático${NC}"; fi
    if [ -f "$NM_WIFI_CONF" ]; then enable_wifi_powersave; else echo -e "  ${GREEN}✓ El ahorro del Wi-Fi ya está como de fábrica${NC}"; fi
    echo -e "${YELLOW}💾 ZRAM${NC}"
    disable_zram
    echo -e "${YELLOW}🔋 Energía${NC}"
    if installed_pkgs tlp | grep -qx tlp; then
        confirm "${YELLOW}¿Quitar TLP y volver al selector de energía del escritorio?${NC}" && remove_tlp
    elif command -v powerprofilesctl &> /dev/null; then
        set_power_profile balanced
    fi
    echo -e "${YELLOW}🔎 Indexadores${NC}"
    local cmd
    if indexer_disabled; then
        enable_indexer
    else
        echo -e "  ${GREEN}✓ El indexador de archivos ya está activo (o no hay)${NC}"
    fi
    if [ -e /var/lib/man-db/auto-update ]; then
        echo -e "  ${GREEN}✓ La indexación de manuales ya está activa${NC}"
    else
        enable_mandb
    fi
    echo -e "${YELLOW}🎮 Perfil gaming-extremo${NC}"
    remove_extreme_gaming
}

# Deshacer → 5: muestra qué ajustes están cambiados y ofrece restaurarlos todos
restore_all_tweaks_menu() {
    if ! show_tweaks_status; then
        echo -e "${GREEN}✓ No hay ajustes cambiados: todo está como de fábrica${NC}"
    elif confirm "${RED}¿Restaurar a fábrica los ajustes marcados con ⚙?${NC}"; then
        restore_all_tweaks
    else
        echo -e "${YELLOW}ℹ Cancelado: no se cambió nada${NC}"
    fi
}

undo_menu() {
    while true; do
        clear
        echo -e "${RED}${BOLD}"
        box_title "║                    🩹 DESHACER OPTIMIZACIONES                    ║"
        echo -e "${NC}"

        echo -e "  ${RED} 1)${NC} 📦 Ver y quitar PROGRAMAS instalados por el script"
        echo -e "  ${RED} 2)${NC} 🔧 Restaurar ajustes del sistema (RAM, inotify, BBR...) a sus valores de fábrica"
        echo -e "  ${RED} 3)${NC} 💾 Desactivar ZRAM"
        echo -e "  ${RED} 4)${NC} 🔋 Quitar TLP y volver al selector de energía del escritorio"
        echo -e "  ${RED} 5)${NC} 📋 Ver qué AJUSTES están cambiados y restaurarlos todos (no toca programas)"
        echo -e "  ${RED} 6)${NC} 🍷 Quitar Proton-GE"
        echo -e "  ${RED} 7)${NC} 🤖 Quitar Android Studio y/o el SDK de Android"
        echo -e "  ${RED} 8)${NC} 📦 Quitar los SDK de Flatpak (KDE, GNOME, Freedesktop)"
        echo -e "  ${RED} 9)${NC} 🐳 Quitar Docker (conservando tus datos, o eliminación nuclear)"
        echo -e "  ${RED}10)${NC} 💥 ELIMINACIÓN NUCLEAR de todo lo de desarrollo (Android, Flatpak SDK, Docker)"
        echo -e "         con respaldos antes de borrar"
        echo -e "  ${RED}11)${NC} 🖥️ Quitar el escritorio instalado por el script"
        echo -e "  ${RED}12)${NC} 🖥️ Quitar OTROS escritorios (no el original ni el que está abierto)"
        echo -e "  ${RED}13)${NC} 📝 Quitar el registro de auditoría (auditd)"
        echo -e "  ${RED}14)${NC} 🎮 Quitar los ajustes del perfil gaming-extremo (prioridades, disco, ntsync, sched-ext...)"
        echo -e "\n  ${RED} 0)${NC} 🔙 Volver"
        echo -e "\n${YELLOW}ℹ Otros cambios se deshacen en su menú: kernel ($(menu_n kernel)), distribución original ($(menu_n revertir)),${NC}"
        echo -e "${YELLOW}  Snap ($(menu_n reinstalar_snap)), accesos directos ($(menu_n accesos)), DNS/BBR/Wi-Fi ($(menu_n red)), energía e indexador ($(menu_n energia))${NC}\n"
        read -r -p "📌 Opción (0-14): " undo_option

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
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# ============================================================
# OPCIÓN 3: INFORMACIÓN DEL SISTEMA Y HARDWARE (COLOR: CIAN)
# ============================================================

# Cada sección imprime texto sin colores: así sirve para la pantalla, para buscar
# y para guardar el informe. Con INFO_QUIET=true no pregunta ni descarga nada.
INFO_QUIET=false

info_title() {
    echo ""
    echo "▶ $1"
}

# Temperatura de la CPU desde el kernel (no necesita programas extra)
cpu_temperature() {
    local dir name temp
    for dir in /sys/class/hwmon/hwmon*; do
        name=$(cat "$dir/name" 2>/dev/null)
        case $name in
            k10temp|coretemp|zenpower|cpu_thermal|acpitz)
                temp=$(cat "$dir/temp1_input" 2>/dev/null) || continue
                echo "$((temp / 1000))°C"
                return 0 ;;
        esac
    done
    return 1
}

info_summary() {
    local temp
    info_title "RESUMEN"
    echo "  Sistema:    $(os_release_value PRETTY_NAME) · ${FLAVOR_NAME} (${DESKTOP_NAME}, sesión ${XDG_SESSION_TYPE:-sin escritorio})"
    echo "  Kernel:     $(uname -r)"
    echo "  Encendido:  $(LC_ALL=C uptime -p | sed -e 's/^up //' -e 's/weeks/semanas/; s/week/semana/' \
        -e 's/days/días/; s/day/día/; s/hours/horas/; s/hour/hora/; s/minutes/minutos/; s/minute/minuto/')"
    echo "  CPU:        $(LC_ALL=C lscpu | sed -n 's/^Model name: *//p' | head -1) ($(nproc) hilos)"
    LC_ALL=C lspci 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | sed 's/^[^ ]* [^:]*: /  GPU:        /'
    free -h | awk '/^Mem:/ {print "  RAM:        " $3 " en uso de " $2} /^Swap:/ {print "  Swap/ZRAM:  " $3 " en uso de " $2}'
    df -h / | awk 'NR == 2 {print "  Disco (/):  " $3 " en uso de " $2 " (" $5 ")"}'
    temp=$(cpu_temperature) && echo "  Temp. CPU:  $temp"
}

# Ejecuta fastfetch: el instalado o uno temporal que se borra al terminar
info_fastfetch() {
    if command -v fastfetch &> /dev/null; then
        fastfetch
        return
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ fastfetch no está instalado. Se puede ver sin instalar: se descarga (~1,5 MB) a una${NC}"
    echo -e "${CYAN}  carpeta temporal desde su página oficial y se borra al terminar.${NC}"
    confirm "${CYAN}¿Verlo sin instalar?${NC}" || return 0
    local tmp arch
    arch=$(dpkg --print-architecture)
    [ "$arch" = arm64 ] && arch=aarch64
    tmp=$(mktemp -d)
    if run "No se pudo descargar fastfetch" wget -qO "$tmp/ff.tar.gz" \
        "$(origen fastfetch.tgz arch="$arch")" \
        && tar -xzf "$tmp/ff.tar.gz" -C "$tmp"; then
        local ffbin=("$tmp"/fastfetch-linux-*/usr/bin/fastfetch)
        "${ffbin[0]}"
    fi
    rm -rf "$tmp"
}

# Ejecuta inxi: el instalado o el paquete oficial de Ubuntu, usado sin instalar
info_inxi() {
    local flags="$1" tmp
    if command -v inxi &> /dev/null; then
        # shellcheck disable=SC2086  # varias opciones
        inxi $flags
        return
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ inxi no está instalado. Se puede ver sin instalar: se descarga el paquete oficial de${NC}"
    echo -e "${CYAN}  Ubuntu (~350 KB) a una carpeta temporal y se borra al terminar.${NC}"
    confirm "${CYAN}¿Verlo sin instalar?${NC}" || return 0
    tmp=$(mktemp -d)
    apt_update
    if (cd "$tmp" && run "No se pudo descargar inxi" apt-get download inxi) \
        && dpkg-deb -x "$tmp"/inxi_*.deb "$tmp/x"; then
        # shellcheck disable=SC2086  # varias opciones
        perl "$tmp/x/usr/bin/inxi" $flags
    fi
    rm -rf "$tmp"
}

info_cpu_ram() {
    info_title "CPU"
    LC_ALL=C lscpu | grep -E '^(Model name|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket|CPU max MHz|CPU min MHz|L3 cache|Virtualization):' \
        | sed -e 's/^Model name:/Modelo:/' -e 's/^CPU(s):/Hilos:/' -e 's/^Thread(s) per core:/Hilos por núcleo:/' \
              -e 's/^Core(s) per socket:/Núcleos:/' -e 's/^CPU max MHz:/Frecuencia máxima (MHz):/' \
              -e 's/^CPU min MHz:/Frecuencia mínima (MHz):/' -e 's/^L3 cache:/Caché L3:/' -e 's/^Virtualization:/Virtualización:/' \
              -e 's/  */ /g; s/^/  /'
    info_title "MEMORIA RAM"
    free -h | awk '/^Mem:/ {print "  Total " $2 " · en uso " $3 " · disponible " $7}'
    if command -v dmidecode &> /dev/null; then
        # Un bloque "Memory Device" por ranura de la placa
        LC_ALL=C sudo dmidecode -t memory 2>/dev/null | awk -F': ' '
            /^Memory Device/ { if (slot != "") out(); size = type = speed = maker = slot = ""; next }
            /^\tSize:/ { size = $2 }
            /^\tType:/ { type = $2 }
            /^\tConfigured Memory Speed:/ { speed = $2 }
            /^\tSpeed:/ { if (speed == "" || speed == "Unknown") speed = $2 }
            /^\tManufacturer:/ { maker = $2 }
            /^\tLocator:/ { slot = $2 }
            function out() {
                if (size ~ /No Module|^$/) printf "  Ranura %-12s vacía\n", slot
                else printf "  Ranura %-12s %s %s a %s (%s)\n", slot, size, type, speed, maker
            }
            END { if (slot != "") out() }'
    fi
}

info_gpu() {
    info_title "TARJETA GRÁFICA"
    LC_ALL=C lspci -k 2>/dev/null | awk '
        /^[^\t]/ { show = ($0 ~ /VGA|3D controller|Display controller/) }
        show && /^[^\t]/ { sub(/^[^ ]+ [^:]+: /, ""); print "  " $0 }
        show && /Kernel driver in use/ { sub(/.*: /, ""); print "    Driver en uso: " $0 }'
    if LC_ALL=C lspci -k 2>/dev/null | grep -A3 -i nvidia | grep -q 'driver in use: nouveau'; then
        echo "  ⚠ La NVIDIA usa el driver libre 'nouveau': para juegos instala el de NVIDIA (opción $(menu_n red) → 6)"
    fi
}

info_disks() {
    local disk
    info_title "DISCOS Y PARTICIONES"
    lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL 2>/dev/null | grep -v -E 'loop|zram' | sed 's/^/  /'
    info_title "ESPACIO"
    df -h -x tmpfs -x devtmpfs -x squashfs -x overlay -x efivarfs 2>/dev/null | sed 's/^/  /'
    info_title "SALUD DE LOS DISCOS (SMART)"
    if ! command -v smartctl &> /dev/null; then
        if $INFO_QUIET; then
            echo "  (smartmontools no está instalado)"
            return 0
        fi
        echo -e "${CYAN}ℹ Para leer la salud de los discos hace falta smartmontools (se puede quitar en la opción $(menu_n deshacer))${NC}"
        confirm "${CYAN}¿Instalarlo?${NC}" || return 0
        apt_update
        apt_install_recorded smartmontools || return 1
    fi
    for disk in $(lsblk -dnpo NAME,TYPE | awk '$2 == "disk" && $1 !~ /zram/ {print $1}'); do
        echo "  $disk"
        LC_ALL=C sudo smartctl -H -A "$disk" 2>/dev/null | grep -E \
            'overall-health|Percentage Used|Power On Hours|Power_On_Hours|^Temperature:|Temperature_Celsius|Media and Data Integrity|Reallocated_Sector|Wear_Leveling|Percent_Lifetime|Unsafe Shutdowns|Available Spare:' \
            | sed -e 's/SMART overall-health self-assessment test result:/Estado general:/' -e 's/  */ /g; s/^/    /'
    done
}

info_temps() {
    local dir name file label value found=false
    info_title "TEMPERATURAS Y VENTILADORES"
    for dir in /sys/class/hwmon/hwmon*; do
        name=$(cat "$dir/name" 2>/dev/null) || continue
        for file in "$dir"/temp*_input "$dir"/fan*_input; do
            [ -f "$file" ] || continue
            value=$(cat "$file" 2>/dev/null) || continue
            label=$(cat "${file%_input}_label" 2>/dev/null || basename "${file%_input}")
            if [[ "$file" == *temp* ]]; then
                printf "  %-14s %-12s %3s°C\n" "$name" "$label" "$((value / 1000))"
            else
                printf "  %-14s %-12s %s RPM\n" "$name" "$label" "$value"
            fi
            found=true
        done
    done
    $found || echo "  No hay sensores disponibles"
}

info_network() {
    local iface speed
    info_title "RED"
    ip -br addr 2>/dev/null | grep -v '^lo ' | sed 's/^/  /'
    echo "  Salida a internet por: $(ip route show default 2>/dev/null | awk '{print $5; exit}')"
    for iface in /sys/class/net/*; do
        speed=$(cat "$iface/speed" 2>/dev/null) || continue
        [ "${speed:-0}" -gt 0 ] 2>/dev/null && echo "  Velocidad del enlace de ${iface##*/}: $speed Mb/s"
    done
    if command -v nmcli &> /dev/null; then
        LC_ALL=C nmcli -t -f ACTIVE,SSID,SIGNAL,RATE,SECURITY dev wifi 2>/dev/null | awk -F: '$1 == "yes" {
            print "  Wi-Fi conectado: " $2 " · señal " $3 "% · " $4 " · " $5 }'
    fi
    echo "  DNS: $(current_dns) · TCP: $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)"
}

info_battery() {
    local bat full design health found=false
    info_title "BATERÍA"
    for bat in /sys/class/power_supply/BAT*; do
        [ -d "$bat" ] || continue
        found=true
        full=$(cat "$bat/energy_full" 2>/dev/null || cat "$bat/charge_full" 2>/dev/null)
        design=$(cat "$bat/energy_full_design" 2>/dev/null || cat "$bat/charge_full_design" 2>/dev/null)
        echo "  ${bat##*/}: $(cat "$bat/manufacturer" 2>/dev/null) $(cat "$bat/model_name" 2>/dev/null)"
        echo "    Carga: $(cat "$bat/capacity" 2>/dev/null)% · estado: $(cat "$bat/status" 2>/dev/null)"
        if [ -n "$full" ] && [ -n "$design" ] && [ "$design" -gt 0 ]; then
            health=$((full * 100 / design))
            echo "    Salud: ${health}% de la capacidad original"
        fi
        [ -f "$bat/cycle_count" ] && echo "    Ciclos de carga: $(cat "$bat/cycle_count")"
    done
    $found || echo "  No hay batería (equipo de escritorio)"
}

info_usb() {
    info_title "USB Y PERIFÉRICOS"
    if command -v lsusb &> /dev/null; then
        lsusb | sed 's/^Bus [0-9]* Device [0-9]*: ID [0-9a-f:]* /  /' | grep -vi 'root hub'
    else
        echo "  (usbutils no está instalado)"
    fi
}

info_diagnostics() {
    info_title "SERVICIOS QUE FALLARON"
    { LC_ALL=C systemctl --failed --no-legend --plain 2>/dev/null; LC_ALL=C systemctl --user --failed --no-legend --plain 2>/dev/null; } \
        | sed 's/^/  /' | grep . || echo "  Ninguno"
    info_title "ERRORES DEL ÚLTIMO ARRANQUE (los 15 más recientes)"
    LC_ALL=C sudo journalctl -b -p err --no-pager -q 2>/dev/null | tail -15 | cut -c1-160 | sed 's/^/  /' | grep . || echo "  Ninguno"
    info_title "TIEMPO DE ARRANQUE"
    LC_ALL=C systemd-analyze 2>/dev/null | head -1 | sed 's/^/  /'
    echo "  Lo que más tarda:"
    LC_ALL=C systemd-analyze blame 2>/dev/null | head -8 | sed 's/^ */    /'
    info_title "PROCESOS QUE MÁS CONSUMEN"
    echo "  Por CPU:"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -6 | sed 's/^/    /'
    echo "  Por memoria:"
    ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -6 | sed 's/^/    /'
}

info_script_changes() {
    local custom count
    info_title "CAMBIOS HECHOS POR ESTE SCRIPT"
    echo "  Kernel en uso: $(uname -r)"
    custom=$(installed_pkgs 'linux-image-[0-9]*' | grep -E 'liquorix|xanmod' | sed 's/^linux-image-//' | tr '\n' ' ')
    [ -n "$custom" ] && echo "  Kernels de terceros instalados: $custom"
    [ -n "$FLAVOR_META" ] && ! installed_pkgs "$FLAVOR_META" | grep -qx -- "$FLAVOR_META" \
        && echo "  Meta-paquete $FLAVOR_META: quitado"
    [ -f /etc/default/grub ] && echo "  GRUB: $(grep -E '^GRUB_(DEFAULT|TIMEOUT)=' /etc/default/grub | tr '\n' ' ')"
    if [ -s "$GRUB_HIDDEN_LIST" ]; then
        echo "  Entradas ocultas en GRUB: $(wc -l < "$GRUB_HIDDEN_LIST")"
    fi
    [ -f "$GRUB_OTHERS_FIRST" ] && echo "  GRUB: otros sistemas antes que ${FLAVOR_NAME}"
    [ -f "$GRUB_LOOK_FILE" ] && echo "  GRUB: colores personalizados"
    if [ -f "$REMOVED_LIST" ]; then
        count=$(wc -l < "$REMOVED_LIST")
        echo "  Paquetes eliminados: $count"
    fi
    if [ -f "$INSTALLED_LIST" ]; then
        echo "  Programas instalados: $(tr '\n' ' ' < "$INSTALLED_LIST")"
        [ -s "$INSTALL_ORIGIN" ] && awk -F'|' '{print "    • " $1 ": " $3 " (" $2 ")"}' "$INSTALL_ORIGIN"
    fi
    show_tweaks_status | sed 's/\x1b\[[0-9;]*m//g' | grep -v '^$' | grep -v 'Estado actual' | sed 's/^ */  /'
    return 0
}

# Informe completo en texto, sin preguntas ni descargas
info_full_report() {
    local was=$INFO_QUIET
    INFO_QUIET=true
    echo "Informe de Linux Ultimate Tools (Ubuntu) · $(date '+%Y-%m-%d %H:%M')"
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

# Quita datos personales antes de compartir: números de serie, MAC, IP, UUID,
# nombre de usuario, nombre del equipo y red Wi-Fi
privacy_filter() {
    local host
    host=$(hostname)
    sed -E \
        -e 's/(Serial( Number)?|serial)( *[:=] *).*/\1\3(oculto)/' \
        -e 's/([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/XX:XX:XX:XX:XX:XX/g' \
        -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}(\/[0-9]+)?\b/x.x.x.x/g' \
        -e 's/\b([0-9a-fA-F]{0,4}:){3,7}[0-9a-fA-F]{1,4}(\/[0-9]+)?\b/x:x:x:x/g' \
        -e 's/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/uuid-oculto/g' \
        -e 's/(Wi-Fi conectado: )[^·]*/\1(oculta) /' \
        -e "s/\\b${USER}\\b/usuario/g" \
        -e "s/\\b${host}\\b/equipo/g"
}

info_search() {
    local report term
    report=$(mktemp)
    echo -e "${CYAN}⏳ Reuniendo toda la información...${NC}"
    info_full_report > "$report" 2>/dev/null
    while true; do
        echo ""
        read -r -p "🔎 Palabra a buscar (por ejemplo nvidia, temp, wifi, error; Enter = volver): " term
        [ -n "$term" ] || break
        local matches
        # Solo en el contenido, no en los títulos de las secciones
        matches=$(awk -v t="$term" 'BEGIN {t = tolower(t)}
            /^▶ / {sec = substr($0, 5); next}
            index(tolower($0), t) {print "[" sec "]\t" $0}' "$report")
        if [ -z "$matches" ]; then
            echo -e "${YELLOW}  No aparece \"$term\"${NC}"
            continue
        fi
        echo -e "${GREEN}  $(wc -l <<< "$matches") resultados:${NC}"
        local sec line
        while IFS=$'\t' read -r sec line; do
            printf "  ${CYAN}%s${NC} %s\n" "$sec" "$(GREP_COLORS='mt=01;33' grep --color=always -i -F -- "$term" <<< "${line# }")"
        done <<< "$matches"
    done
    rm -f "$report"
}

info_save_report() {
    local file
    file="$HOME/informe-sistema-$(date +%Y%m%d-%H%M).txt"
    echo -e "${CYAN}⏳ Reuniendo toda la información...${NC}"
    info_full_report 2>/dev/null | privacy_filter > "$file"
    log_success "Informe guardado en: $file"
    echo -e "${CYAN}ℹ Se ocultaron números de serie, MAC, IP, UUID, usuario, nombre del equipo y red Wi-Fi.${NC}"
    echo -e "${CYAN}  Revísalo antes de compartirlo.${NC}"
}

# Prueba rápida: velocidad del disco del usuario y de internet
info_benchmark() {
    local file free out
    info_title "VELOCIDAD DEL DISCO (carpeta personal)"
    free=$(df -Pm "$HOME" | awk 'NR == 2 {print $4}')
    if [ "${free:-0}" -lt 2048 ]; then
        echo "  No hay espacio libre suficiente para la prueba (hace falta 2 GB)"
    else
        file="$HOME/.prueba-velocidad-uut"
        out=$(LC_ALL=C dd if=/dev/zero of="$file" bs=1M count=1024 oflag=direct conv=fdatasync 2>&1 | tail -1)
        echo "  Escritura: ${out##*, }"
        out=$(LC_ALL=C dd if="$file" of=/dev/null bs=1M iflag=direct 2>&1 | tail -1)
        echo "  Lectura:   ${out##*, }"
        rm -f "$file"
    fi

    info_title "INTERNET"
    local avg start end bytes=50000000
    avg=$(LC_ALL=C ping -c 4 -q 1.1.1.1 2>/dev/null | awk -F'/' '/^rtt/ {print $5}')
    echo "  Latencia (ping a 1.1.1.1): ${avg:+$avg ms}${avg:-sin respuesta}"
    start=$(date +%s.%N)
    if wget -qO /dev/null "https://speed.cloudflare.com/__down?bytes=$bytes" 2>> "$LOG_FILE"; then
        end=$(date +%s.%N)
        awk -v b="$bytes" -v t="$(awk -v a="$start" -v z="$end" 'BEGIN {print z - a}')" \
            'BEGIN {printf "  Descarga: %.0f Mb/s (50 MB desde Cloudflare)\n", b * 8 / t / 1000000}'
    else
        echo "  Descarga: no se pudo medir (¿hay conexión a internet?)"
    fi
    echo "  (Valores aproximados: repítela si el equipo estaba ocupado)"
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

# Resumen en castellano del informe de Lynis
lynis_summary() {
    local report="$1" index warnings suggestions
    index=$(sed -n 's/^hardening_index=//p' "$report")
    warnings=$(grep -c '^warning\[\]=' "$report")
    suggestions=$(grep -c '^suggestion\[\]=' "$report")
    echo -e "\n${CYAN}══════════════════ 🛡️ RESUMEN DE LA AUDITORÍA ══════════════════${NC}"
    if [ -n "$index" ]; then
        if [ "$index" -ge 75 ]; then
            echo -e "  Puntaje de seguridad: ${GREEN}${BOLD}$index/100${NC} (bueno)"
        elif [ "$index" -ge 60 ]; then
            echo -e "  Puntaje de seguridad: ${YELLOW}${BOLD}$index/100${NC} (aceptable)"
        else
            echo -e "  Puntaje de seguridad: ${RED}${BOLD}$index/100${NC} (mejorable)"
        fi
    fi
    echo -e "  ${RED}⚠ Advertencias: $warnings${NC}   ${YELLOW}💡 Sugerencias: $suggestions${NC}"
    if [ "$warnings" -gt 0 ]; then
        echo -e "\n${RED}Advertencias (lo más importante):${NC}"
        grep '^warning\[\]=' "$report" | cut -d'|' -f1,2 | sed 's/^warning\[\]=/  • [/; s/|/] /'
    fi
    if [ "$suggestions" -gt 0 ]; then
        echo -e "\n${YELLOW}Primeras sugerencias (en inglés, como las da Lynis):${NC}"
        grep '^suggestion\[\]=' "$report" | grep -v '^suggestion\[\]=LYNIS|' | head -12 \
            | cut -d'|' -f1,2 | sed 's/^suggestion\[\]=/  • [/; s/|/] /' | cut -c1-96
    fi
    echo -e "\n${CYAN}ℹ Cada código (por ejemplo SSH-7408) se explica en https://cisofy.com/lynis/controls/${NC}"
    echo -e "${CYAN}  Lynis solo revisa: no cambia nada del sistema.${NC}"
}

security_audit_lynis() {
    clear
    echo -e "${CYAN}${BOLD}🛡️ AUDITORÍA DE SEGURIDAD CON LYNIS${NC}\n"
    echo -e "Lynis (de CISOfy, licencia GPL-3.0) revisa cientos de puntos de seguridad: usuarios,"
    echo -e "contraseñas, SSH, cortafuegos, servicios, permisos, kernel... y da un puntaje con consejos."
    echo -e "${GREEN}Solo mira: no cambia nada. Tarda unos minutos.${NC}\n"

    local stamp out lynis_cmd=() tmp="" choice
    stamp=$(date +%Y%m%d-%H%M)
    out="$SECURITY_DIR/$stamp"

    if command -v lynis &> /dev/null; then
        lynis_cmd=(lynis)
    else
        echo -e "  ${CYAN}1)${NC} Usarlo SIN INSTALAR (se baja el paquete oficial, ~230 KB, y se borra al terminar)"
        echo -e "  ${CYAN}2)${NC} Instalarlo (para usarlo cuando quieras; se quita en $(menu_n deshacer) → 1)"
        echo -e "  ${CYAN}0)${NC} Volver"
        read -r -p "🔢 Opción: " choice
        case $choice in
            1)
                tmp=$(mktemp -d)
                apt_update
                if ! (cd "$tmp" && run "No se pudo descargar Lynis" apt-get download lynis); then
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
    echo -e "\n${BLUE}🔍 Revisando el sistema (puede tardar unos minutos)...${NC}\n"
    sudo "${lynis_cmd[@]}" audit system --quick --logfile "$out/lynis.log" --report-file "$out/lynis-informe.dat"
    [ -n "$tmp" ] && sudo rm -rf "$tmp"
    if [ ! -s "$out/lynis-informe.dat" ]; then
        log_error "Lynis no generó el informe (detalles en $out)"
        return 1
    fi
    sudo chown -R "$(id -u):$(id -g)" "$out"
    lynis_summary "$out/lynis-informe.dat" | tee "$out/resumen.txt"
    echo -e "\n${GREEN}📁 Informe completo en $out${NC}"
    echo -e "${YELLOW}  Contiene datos de tu sistema: no lo compartas en público.${NC}"
    [ -n "$tmp" ] && echo -e "${GREEN}✓ Lynis se borró: no quedó nada instalado${NC}"
}

# ------------------------------------------------------------
# auditd con reglas propias
# ------------------------------------------------------------
audit_rules_active() { [ -f "$AUDIT_RULES_FILE" ]; }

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

enable_audit() {
    echo -e "${CYAN}📝 Registro de auditoría (auditd, Linux Audit, GPL-2.0)${NC}"
    echo -e "   Anota quién y cuándo cambia usuarios, contraseñas, sudo, SSH, la hora, la red,"
    echo -e "   tareas programadas, servicios, repositorios y módulos del kernel."
    echo -e "   ${GREEN}No protege por sí solo: sirve para saber qué pasó si algo cambia.${NC}"
    echo -e "   Los registros van a /var/log/audit (auditd los rota solo, ~40 MB como máximo).\n"
    if ! command -v auditctl &> /dev/null; then
        confirm "${CYAN}¿Instalar auditd (~1 MB, se quita desde aquí mismo)?${NC}" || return 0
        apt_update
        apt_install_recorded auditd || return 1
        record_installed auditd "repositorios oficiales de la distro"
    fi
    local tmp
    tmp=$(mktemp)
    build_audit_rules > "$tmp"
    sudo install -D -m 0640 "$tmp" "$AUDIT_RULES_FILE"
    rm -f "$tmp"
    run "No se pudo activar auditd" sudo systemctl enable --now auditd
    if sudo auditctl -s 2>/dev/null | grep -q '^enabled 2'; then
        log_warning "Las reglas de auditoría están bloqueadas hasta reiniciar (las puso otro programa): se aplican al reiniciar"
        return 0
    fi
    if sudo augenrules --load >> "$LOG_FILE" 2>&1 && sudo auditctl -l 2>/dev/null | grep -q -- '-k identidad'; then
        log_success "Registro de auditoría activo ($(sudo auditctl -l | grep -c -- ' -k ') reglas)"
        echo -e "${CYAN}ℹ Para verlo: opción 2 → 4 (Ver qué se registró)${NC}"
    else
        sudo rm -f "$AUDIT_RULES_FILE"
        sudo augenrules --load >> "$LOG_FILE" 2>&1
        log_error "auditd no aceptó las reglas en este sistema (¿contenedor o WSL?): se quitaron, todo queda como estaba"
        return 1
    fi
}

show_audit_events() {
    if ! command -v aureport &> /dev/null; then
        echo -e "${YELLOW}ℹ El registro de auditoría no está activo${NC}"
        return 0
    fi
    echo -e "${CYAN}📝 Cambios registrados por categoría (desde que se activó):${NC}\n"
    sudo aureport -k --summary -i 2>/dev/null | sed 's/^/  /'
    echo -e "\n${CYAN}Últimos cambios en usuarios, sudo y SSH:${NC}"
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
    echo -e "\n${CYAN}ℹ Detalle completo: sudo ausearch -k identidad -i   (categorías: identidad, sudo, ssh,${NC}"
    echo -e "${CYAN}  hora, red, tareas, servicios, repositorios, modulos, montajes, sesiones)${NC}"
}

disable_audit() {
    if ! audit_rules_active && ! grep -qx auditd "$INSTALLED_LIST" 2>/dev/null; then
        echo -e "${YELLOW}ℹ El script no activó el registro de auditoría${NC}"
        return 0
    fi
    confirm "${RED}¿Quitar el registro de auditoría del script?${NC}" || return 0
    if audit_rules_active; then
        sudo rm -f "$AUDIT_RULES_FILE"
        command -v augenrules &> /dev/null && sudo augenrules --load >> "$LOG_FILE" 2>&1
        log_success "Reglas de auditoría del script quitadas"
    fi
    if grep -qx auditd "$INSTALLED_LIST" 2>/dev/null \
        && confirm "${RED}¿Desinstalar también auditd (lo instaló el script)?${NC}"; then
        apt_purge auditd && forget_installed auditd && log_success "auditd desinstalado"
        if [ -d /var/log/audit ] && confirm "${RED}¿Borrar también los registros guardados en /var/log/audit?${NC}"; then
            sudo rm -rf /var/log/audit && log_success "Registros borrados"
        fi
    fi
}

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

# Borra la carpeta temporal de compilación (solo si es una de las creadas en /var/tmp/linaudit.*)
linaudit_cleanup() {
    case "$1" in
        /var/tmp/linaudit.?*) [ -d "$1" ] && rm -rf -- "$1" ;;
    esac
}
LINAUDIT_BIN="/usr/local/bin/linaudit"
LINAUDIT_STATE="$STATE_DIR/linaudit.txt"
LINAUDIT_MIN_RUST="1.85"

# ¿La versión $1 es igual o más nueva que $2?
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

# Compilador de C (Rust lo necesita para enlazar): se instala y queda registrado si falta
linaudit_need_cc() {
    command -v cc &> /dev/null && return 0
    echo -e "${YELLOW}ℹ Para compilar hace falta un compilador de C (gcc, ~40 MB; se quita en $(menu_n deshacer) → 1)${NC}"
    confirm "${CYAN}¿Instalar gcc?${NC}" || return 1
    if declare -F apt_install_recorded > /dev/null; then
        apt_update
        apt_install_recorded gcc libc6-dev
    else
        pkg_install_recorded gcc
    fi
}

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
    echo -e "${BLUE}⬇ Bajando Rust temporal (rustup oficial, se borra al terminar)...${NC}"
    if ! curl -sSfL -o "$tmp/rustup-init" "$url" || ! curl -sSfL -o "$tmp/rustup-init.sha256" "$url.sha256"; then
        log_error "No se pudo descargar Rust (static.rust-lang.org)"
        return 1
    fi
    if [ "$(sha256sum "$tmp/rustup-init" | awk '{print $1}')" != "$(awk '{print $1}' "$tmp/rustup-init.sha256")" ]; then
        log_error "La descarga de Rust no coincide con su suma de comprobación: no se usa"
        return 1
    fi
    chmod +x "$tmp/rustup-init"
    export RUSTUP_HOME="$tmp/rustup" CARGO_HOME="$tmp/cargo"
    run_visible "No se pudo preparar Rust" "$tmp/rustup-init" -y --quiet --profile minimal \
        --default-toolchain stable --no-modify-path || return 1
    LINAUDIT_CARGO=("$tmp/cargo/bin/cargo")
}

# Compila linaudit en $1; deja el programa en $1/src/target/release/linaudit
linaudit_build() {
    local tmp="$1" free_mb
    free_mb=$(df -Pm "$tmp" | awk 'NR == 2 {print $4}')
    if [ "$free_mb" -lt 3000 ]; then
        log_error "Hacen falta ~3 GB libres en $(dirname "$tmp") para compilar (hay ${free_mb} MB)"
        return 1
    fi
    command -v curl &> /dev/null || { log_error "Falta curl"; return 1; }
    linaudit_need_cc || return 1
    linaudit_get_cargo "$tmp" || return 1
    echo -e "${BLUE}⬇ Bajando el código de linaudit (github.com/alexiarstein/linaudit)...${NC}"
    LINAUDIT_COMMIT=""
    if command -v git &> /dev/null && git clone -q --depth 1 "$LINAUDIT_GIT" "$tmp/src" >> "$LOG_FILE" 2>&1; then
        LINAUDIT_COMMIT=$(git -C "$tmp/src" rev-parse --short HEAD)
    else
        [ -d "$tmp/src/.git" ] && rm -rf -- "$tmp/src"
        mkdir -p "$tmp/src"
        if ! curl -sSfL "$LINAUDIT_SRC_URL" | tar -xz -C "$tmp/src" --strip-components=1; then
            log_error "No se pudo descargar el código de linaudit"
            return 1
        fi
    fi
    echo -e "${BLUE}🔨 Compilando (varios minutos la primera vez)...${NC}"
    export CARGO_HOME="${CARGO_HOME:-$tmp/cargo}" CARGO_TARGET_DIR="$tmp/src/target"
    (cd "$tmp/src" && run_visible "No se pudo compilar linaudit" "${LINAUDIT_CARGO[@]}" build --release --locked -p linaudit) \
        || return 1
    [ -x "$tmp/src/target/release/linaudit" ]
}

linaudit_run() {
    local bin="$1"
    echo -e "\n${CYAN}ℹ linaudit solo mira: no cambia nada. Pregunta qué tipo de equipo es (servidor, escritorio${NC}"
    echo -e "${CYAN}  o contenedor). En la pantalla final: ? muestra los atajos, y copia el arreglo, q sale.${NC}"
    pause
    sudo "$bin" --lang es
}

security_audit_linaudit() {
    clear
    echo -e "${CYAN}${BOLD}🔎 AUDITORÍA CON LINAUDIT${NC}\n"
    echo -e "linaudit, de ${BOLD}Alexia Michelle${NC} (licencia AGPL-3.0, https://lexiworks.dev/linaudit), revisa más de"
    echo -e "100 puntos en castellano: cuentas y sudo, SSH, permisos, contraseñas guardadas en texto, red y"
    echo -e "cortafuegos, actualizaciones, indicios de intrusión y apps de servidor. Da un puntaje de 1 a 10"
    echo -e "y explica cómo arreglar cada cosa. ${GREEN}Solo mira: no cambia nada.${NC}\n"

    if command -v linaudit &> /dev/null; then
        linaudit_run "$(command -v linaudit)"
        return
    fi
    # Cuando esté en los repositorios de la distro, se usa el paquete oficial
    if declare -F available_pkgs > /dev/null && [ -n "$(available_pkgs linaudit)" ]; then
        confirm "${CYAN}linaudit está en los repositorios oficiales. ¿Instalarlo? (se quita en $(menu_n deshacer) → 1)${NC}" || return 0
        apt_install_recorded linaudit || return 1
        record_installed linaudit "repositorios oficiales de la distro"
        linaudit_run "$(command -v linaudit)"
        return
    fi

    echo -e "${YELLOW}ℹ linaudit todavía no publica programas listos ni está en los repositorios: hay que compilarlo.${NC}"
    echo -e "   • Se baja su código oficial y se compila en una carpeta temporal (5 a 15 minutos, ~3 GB)."
    echo -e "   • Si tu Rust es viejo o no lo tienes, se usa uno temporal. Todo se borra al terminar."
    echo -e "   • Al final puedes dejarlo instalado para la próxima vez (se quita en 2 → 6).\n"
    confirm "${CYAN}¿Compilar y ejecutar linaudit?${NC}" || return 0

    local tmp
    tmp=$(mktemp -d /var/tmp/linaudit.XXXXXX) || return 1
    if ! linaudit_build "$tmp"; then
        linaudit_cleanup "$tmp"
        unset RUSTUP_HOME CARGO_HOME CARGO_TARGET_DIR
        return 1
    fi
    unset RUSTUP_HOME CARGO_HOME CARGO_TARGET_DIR
    log_success "linaudit compilado"
    linaudit_run "$tmp/src/target/release/linaudit"

    echo ""
    if confirm "${CYAN}¿Dejar linaudit instalado para usarlo cuando quieras (sudo linaudit)? (se quita en 2 → 6)${NC}"; then
        sudo install -m 0755 "$tmp/src/target/release/linaudit" "$LINAUDIT_BIN" \
            && sudo install -D -m 0644 "$tmp/src/doc/linaudit.1" /usr/local/share/man/man1/linaudit.1 \
            && sudo install -D -m 0644 "$tmp/src/doc/linaudit.es.1" /usr/local/share/man/es/man1/linaudit.1 \
            && { mkdir -p "$STATE_DIR"; echo "$(date '+%Y-%m-%d %H:%M')|compilado de github.com/alexiarstein/linaudit (rama main${LINAUDIT_COMMIT:+, commit $LINAUDIT_COMMIT})" > "$LINAUDIT_STATE"; } \
            && log_success "linaudit instalado en $LINAUDIT_BIN"
    fi
    linaudit_cleanup "$tmp"
    echo -e "${GREEN}✓ Carpeta temporal de compilación borrada (código, Rust temporal y archivos intermedios)${NC}"
}

remove_linaudit() {
    if [ ! -f "$LINAUDIT_STATE" ] && [ ! -x "$LINAUDIT_BIN" ]; then
        if grep -qx linaudit "$INSTALLED_LIST" 2>/dev/null; then
            echo -e "${YELLOW}ℹ linaudit vino de los repositorios: se quita en $(menu_n deshacer) → 1${NC}"
        else
            echo -e "${YELLOW}ℹ El script no instaló linaudit${NC}"
        fi
        return 0
    fi
    echo -e "linaudit instalado: $(cut -d'|' -f1 "$LINAUDIT_STATE" 2>/dev/null) ($(cut -d'|' -f2 "$LINAUDIT_STATE" 2>/dev/null))"
    confirm "${RED}¿Quitar linaudit?${NC}" || return 0
    sudo rm -f "$LINAUDIT_BIN" /usr/local/share/man/man1/linaudit.1 /usr/local/share/man/es/man1/linaudit.1
    rm -f "$LINAUDIT_STATE"
    log_success "linaudit quitado (tu elección de idioma en ~/.config/linaudit no se toca)"
}

security_menu() {
    local option
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "║                    🔒 AUDITORÍA DE SEGURIDAD                     ║"
        echo -e "${NC}"
        echo -e "${CYAN}🔍 Revisar:${NC}"
        echo -e "  ${CYAN}1)${NC} Revisar la seguridad con Lynis (puntaje y consejos; solo mira, no cambia nada)"
        echo -e "  ${CYAN}2)${NC} Revisar con linaudit, de Alexia Michelle (en castellano, puntaje de 1 a 10)"
        echo -e "\n${CYAN}📝 Registro de auditoría (auditd): quién y cuándo cambió usuarios, sudo, SSH...${NC}"
        if audit_rules_active; then
            echo -e "     Estado: ${GREEN}activo${NC} (reglas del script en $AUDIT_RULES_FILE)"
        else
            echo -e "     Estado: ${YELLOW}no activado${NC}"
        fi
        echo -e "  ${CYAN}3)${NC} Activar (o actualizar las reglas)"
        echo -e "  ${CYAN}4)${NC} Ver qué se registró"
        echo -e "  ${CYAN}5)${NC} Quitar (reglas y, si lo instaló el script, auditd)"
        echo -e "\n${CYAN}🧹 Herramientas:${NC}"
        echo -e "  ${CYAN}6)${NC} Quitar linaudit (si lo dejaste instalado)"
        echo -e "\n  ${CYAN}0)${NC} 🔙 Volver\n"
        read -r -p "📌 Opción (0-6): " option
        case $option in
            1) submenu_run security_audit_lynis ;;
            2) submenu_run security_audit_linaudit ;;
            3) submenu_run enable_audit ;;
            4) submenu_run show_audit_events ;;
            5) submenu_run disable_audit ;;
            6) submenu_run remove_linaudit ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# Procesos en vivo: htop si está (o se ofrece instalar, ~400 KB); si no, top, que viene siempre
info_htop() {
    if ! command -v htop &> /dev/null && ! $INFO_QUIET; then
        echo -e "${CYAN}ℹ htop muestra los procesos en vivo con colores, la CPU por núcleo y la memoria (~400 KB).${NC}"
        if confirm "${CYAN}¿Instalar htop? (se quita en $(menu_n deshacer) → 1)${NC}"; then
            if declare -F apt_install_recorded > /dev/null; then
                apt_update
                apt_install_recorded htop
            else
                pkg_install_recorded htop
            fi
        fi
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ Para salir pulsa q (F9 cierra un proceso, F6 cambia el orden)${NC}"
    sleep 2
    if command -v htop &> /dev/null; then
        htop
    else
        top
    fi
}

# SysMonitorPro: monitor de sistema en vivo del mismo autor (github.com/george0884/sysmonitorpro).
# Es un solo archivo de Python que necesita psutil (se usa el paquete de la distribución, sin venv)
SYSMON_URL=${ORIGEN[sysmonitorpro.url]}
SYSMON_DIR="/opt/sysmonitorpro"
# ¿Lo instaló este script? (el instalador propio de SysMonitorPro deja otro 'sysmonitor')
sysmon_installed() { [ -f "$SYSMON_DIR/sysmonitorpro.py" ]; }
# Paquete de psutil de esta distribución
sysmon_psutil_pkg() { if declare -F apt_install_recorded > /dev/null; then echo python3-psutil; else echo python-psutil; fi; }

# Baja sysmonitorpro.py a $1 y comprueba que sea Python válido
sysmon_download() {
    curl -fsSL --connect-timeout 5 -m 60 -o "$1" "$SYSMON_URL" 2>> "$LOG_FILE" \
        && python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$1" 2>> "$LOG_FILE"
}

# psutil sin instalar: el paquete oficial de la distribución, descomprimido en $1.
# Imprime la carpeta que hay que poner en PYTHONPATH
sysmon_temp_psutil() {
    local tmp="$1" url dir file
    mkdir -p "$tmp/x"
    if declare -F apt_install_recorded > /dev/null; then
        apt_update > /dev/null
        (cd "$tmp" && apt-get download python3-psutil >> "$LOG_FILE" 2>&1) || return 1
        dpkg-deb -x "$tmp"/python3-psutil_*.deb "$tmp/x" || return 1
    else
        url=$(pacman -Sp python-psutil 2>/dev/null | tail -n1)
        [ -n "$url" ] || return 1
        # Con el nombre original (.pkg.tar.zst) para que tar sepa cómo descomprimirlo
        file="$tmp/$(basename "$url")"
        if [[ "$url" == file://* ]]; then
            cp "${url#file://}" "$file" || return 1
        else
            curl -fsSL -m 120 -o "$file" "$url" 2>> "$LOG_FILE" || return 1
        fi
        tar -xf "$file" -C "$tmp/x" 2>> "$LOG_FILE" || return 1
    fi
    dir=$(find "$tmp/x" -type d -name psutil -path '*-packages/psutil' | head -n1)
    [ -n "$dir" ] && dirname "$dir"
}

# Instalación definitiva: psutil de los repositorios, el programa en /opt, comando y acceso en el menú
install_sysmonitor() {
    local tmp pkg
    pkg=$(sysmon_psutil_pkg)
    if ! python3 -c 'import psutil' 2> /dev/null; then
        if declare -F apt_install_recorded > /dev/null; then
            apt_update
            apt_install_recorded "$pkg" || return 1
        else
            pkg_install_recorded "$pkg" || return 1
        fi
    fi
    tmp=$(mktemp -d)
    if ! sysmon_download "$tmp/sysmonitorpro.py"; then
        log_error "No se pudo descargar SysMonitorPro de GitHub"
        rm -rf -- "$tmp"
        return 1
    fi
    sudo install -Dm644 "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py" || { rm -rf -- "$tmp"; return 1; }
    rm -rf -- "$tmp"
    printf '#!/bin/sh\n# Instalado por Linux Ultimate Tools\nexec python3 %s/sysmonitorpro.py "$@"\n' "$SYSMON_DIR" \
        | sudo tee /usr/local/bin/sysmonitor > /dev/null
    sudo chmod 755 /usr/local/bin/sysmonitor
    sudo mkdir -p /usr/local/share/applications
    printf '[Desktop Entry]\nType=Application\nName=SysMonitorPro\nGenericName=Monitor del sistema\nComment=CPU, RAM, temperaturas, GPU, red, discos, procesos y FPS en vivo\nExec=/usr/local/bin/sysmonitor\nIcon=utilities-system-monitor\nTerminal=true\nCategories=System;Monitor;\n' \
        | sudo tee /usr/local/share/applications/sysmonitorpro.desktop > /dev/null
    mkdir -p "$STATE_DIR"
    date '+%Y-%m-%d %H:%M' > "$STATE_DIR/sysmonitorpro.txt"
    log_success "SysMonitorPro instalado: menú de aplicaciones o 'sysmonitor' en la terminal (se quita en $(menu_n deshacer) → 1)"
}

remove_sysmonitor() {
    sysmon_installed || return 0
    [ "$SYSMON_DIR" = /opt/sysmonitorpro ] && sudo rm -rf -- /opt/sysmonitorpro
    # El comando solo si es el de este script (el instalador propio deja otro)
    grep -q 'Linux Ultimate Tools' /usr/local/bin/sysmonitor 2> /dev/null && sudo rm -f /usr/local/bin/sysmonitor
    sudo rm -f /usr/local/share/applications/sysmonitorpro.desktop
    rm -f "$STATE_DIR/sysmonitorpro.txt"
    log_success "SysMonitorPro quitado (tu configuración en ~/.config/sysmonitorpro no se toca)"
}

# Monitor en vivo SysMonitorPro: el instalado, uno temporal o instalarlo
info_sysmonitor() {
    local tmp option pp=""
    $INFO_QUIET && return 0
    if command -v sysmonitor &> /dev/null; then
        # Instalado por el script: si hay una versión nueva en GitHub, se ofrece
        if sysmon_installed; then
            tmp=$(mktemp -d)
            if sysmon_download "$tmp/sysmonitorpro.py" && ! cmp -s "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py" \
                && confirm "${CYAN}Hay una versión nueva de SysMonitorPro. ¿Actualizarla?${NC}"; then
                sudo install -m644 "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py" && log_success "SysMonitorPro actualizado"
            fi
            rm -rf -- "$tmp"
        fi
        echo -e "${CYAN}ℹ Para salir pulsa q${NC}"
        sleep 1
        sysmonitor
        return
    fi
    command -v python3 &> /dev/null || { log_error "SysMonitorPro necesita Python 3"; return 1; }
    echo -e "${CYAN}ℹ SysMonitorPro muestra en vivo CPU por núcleo, temperaturas, RAM, GPU, red, discos, procesos${NC}"
    echo -e "${CYAN}  y los FPS de los juegos (con MangoHud). Es del mismo autor: github.com/george0884/sysmonitorpro${NC}\n"
    echo -e "  ${CYAN}1)${NC} Usarlo ahora sin instalar (se baja a una carpeta temporal y se borra al salir)"
    echo -e "  ${CYAN}2)${NC} Instalarlo (menú de aplicaciones y comando 'sysmonitor'; se quita en $(menu_n deshacer) → 1)"
    echo -e "  ${CYAN}0)${NC} Volver"
    read -r -p "📌 Opción (0-2): " option
    case $option in
        1)
            tmp=$(mktemp -d)
            if ! sysmon_download "$tmp/sysmonitorpro.py"; then
                log_error "No se pudo descargar SysMonitorPro de GitHub"
                rm -rf -- "$tmp"
                return 1
            fi
            # psutil: el del sistema o el paquete oficial usado sin instalar
            if ! python3 -c 'import psutil' 2> /dev/null; then
                echo -e "${CYAN}⏳ Bajando psutil (paquete oficial de tu distribución, sin instalarlo)...${NC}"
                if ! pp=$(sysmon_temp_psutil "$tmp") || [ -z "$pp" ]; then
                    log_error "No se pudo bajar psutil: instálalo con la opción 2"
                    rm -rf -- "$tmp"
                    return 1
                fi
            fi
            echo -e "${CYAN}ℹ Para salir pulsa q${NC}"
            sleep 1
            if [ -n "$pp" ]; then
                PYTHONPATH="$pp${PYTHONPATH:+:$PYTHONPATH}" python3 "$tmp/sysmonitorpro.py"
            else
                python3 "$tmp/sysmonitorpro.py"
            fi
            rm -rf -- "$tmp"
            ;;
        2) install_sysmonitor && { echo -e "${CYAN}ℹ Para salir pulsa q${NC}"; sleep 1; sysmonitor; } ;;
        *) return 0 ;;
    esac
}

sysinfo_menu() {
    local option level
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "║                    📊 INFORMACIÓN DEL SISTEMA                    ║"
        echo -e "${NC}"
        echo -e "${CYAN}👀 Vistas rápidas:${NC}"
        echo -e "  ${CYAN} 1)${NC} Resumen rápido (sin internet ni instalar nada)"
        echo -e "  ${CYAN} 2)${NC} Fastfetch (el instalado o uno temporal)"
        echo -e "  ${CYAN} 3)${NC} inxi: informe completo (el instalado o uno temporal)"
        echo -e "  ${CYAN} 4)${NC} htop: procesos en vivo (qué consume CPU y memoria)"
        echo -e "  ${CYAN} 5)${NC} SysMonitorPro: todo en vivo, con temperaturas, GPU y FPS (temporal o instalado)"
        echo -e "\n${CYAN}🔩 Hardware en detalle:${NC}"
        echo -e "  ${CYAN} 6)${NC} CPU y memoria RAM (cada módulo y ranuras libres)"
        echo -e "  ${CYAN} 7)${NC} Tarjeta gráfica y driver en uso"
        echo -e "  ${CYAN} 8)${NC} Discos, espacio y salud (SMART)"
        echo -e "  ${CYAN} 9)${NC} Temperaturas y ventiladores"
        echo -e "  ${CYAN}10)${NC} Red: IP, Wi-Fi, velocidad del enlace y DNS"
        echo -e "  ${CYAN}11)${NC} Batería: salud y ciclos"
        echo -e "  ${CYAN}12)${NC} USB y periféricos"
        echo -e "\n${CYAN}🩺 Estado del sistema:${NC}"
        echo -e "  ${CYAN}13)${NC} Diagnóstico: servicios fallidos, errores, arranque y procesos"
        echo -e "  ${CYAN}14)${NC} Qué cambió este script"
        echo -e "\n${CYAN}🧰 Herramientas:${NC}"
        echo -e "  ${CYAN}15)${NC} Buscar en toda la información"
        echo -e "  ${CYAN}16)${NC} Guardar informe completo para compartir (sin datos personales)"
        echo -e "  ${CYAN}17)${NC} Prueba de rendimiento (disco e internet)"
        echo -e "\n  ${CYAN} 0)${NC} 🔙 Volver"
        echo ""
        read -r -p "📌 Opción (0-17): " option
        case $option in
            1) submenu_run info_summary ;;
            2) submenu_run info_fastfetch ;;
            3)
                read -r -p "  Nivel: 1) normal  2) muy detallado [1]: " level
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
            *) echo -e "${RED}❌ Opción inválida${NC}"; sleep 1; continue ;;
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
    log_success "Configuración de \"Kubuntu Lite\" pasada a \"Linux Ultimate Tools\""
    if $grub_changed; then
        regen_grub || log_warning "Revisa el menú de GRUB en la opción $(menu_n arranque)"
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
        echo -e "  ${CYAN} 0)${NC} $(t '❌ Salir')"
        echo ""
        read -r -p "🔢 $(t 'Opción (0-%s): ' 3)" option
        case $option in
            1|"$(menu_n arranque)") ( MENU_SUBSHELL=1; grub_repair_menu ) ;;
            2|"$(menu_n descargar)") ( MENU_SUBSHELL=1; create_usb_menu ) ;;
            3|"$(menu_n apagar)") ( MENU_SUBSHELL=1; shutdown_menu ) ;;
            l|L) language_menu ;;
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

# ============================================================
# CREAR USB DE INSTALACIÓN (con dd), fácil y a prueba de errores
# - La ISO: una que ya tengas (la busca sola) o la descarga oficial, siempre verificada con
#   la suma (SHA-256 o SHA-512) que publica la propia distribución: sin suma, no se descarga
# - El USB: solo discos USB (o tarjetas SD), nunca el disco del sistema; si no hay,
#   espera a que lo conectes y lo detecta solo
# - Muestra qué tiene el USB y pide escribir BORRAR antes de grabar
# - Graba con dd, comprueba que se copió bien y lo expulsa
# ============================================================

# Distribuciones que se pueden descargar: clave|nombre|tipo|datos del tipo
# (las líneas que empiezan con "#" son los grupos del menú: "#título|ejemplos")
#   ubuntu:  carpeta|patrón (la última LTS se detecta sola)
#   lista:   url de la carpeta|archivo de sumas|patrón
#   fijo:    url de la carpeta|nombre de la ISO|archivo con su suma
#   carpeta: url|patrón de la subcarpeta de la versión (- = ninguna)|patrón|archivo de sumas,
#            o ".extensión" si cada ISO tiene su propio archivo de suma al lado (varias: ".sha256,.sha512")
#   sf:      proyecto de SourceForge|carpeta|patrón|extensión del archivo de suma de cada ISO
#   pop:     variantes a probar, separadas por coma (generic, intel, nvidia)|patrón (API oficial de System76)
#   neon:    edición (user, testing o unstable)|patrón (files.kde.org; KDE cambió de carpeta en 2026)
#   goldendog: release.json del sitio oficial|patrón (trae la ISO y su suma; se compara con el .sha256 del CDN)
#   fedora:  subvariante|patrón (releases.json oficial de Fedora)
#   zorin:   edición|patrón (sumas de la página oficial de ayuda de Zorin)
#   gentoo:  carpeta de autobuilds|patrón (latest-iso.txt dice cuál es la última)
#   slackware: espejo oficial|patrón (suma MD5 y firma GPG oficial de Slackware)
#   nixos:   variante|patrón (la última versión estable, de channels.nixos.org)
#   tails:   img (para USB) o iso (máquina virtual o DVD)|patrón (API oficial de Tails, con su SHA-256;
#            además se comprueba la firma GPG con la llave de Tails y su huella fijada en origenes.conf)
#   enlace:  página de descarga|patrón (pide iniciar sesión: se explica cómo bajarla a mano)
#   windows: código de la edición|página de Microsoft|idioma|patrón (enlace temporal de 24 h que da la misma
#            API que usa la página; la suma SHA-256 de cada idioma está publicada en la página)
# La subcarpeta de "carpeta" puede seguir con una ruta fija: "[0-9]+/isos/x86_64"
# Navegador de Linux: así la página de Microsoft ofrece la ISO (a Windows le ofrece la herramienta)
USB_WIN_UA="Mozilla/5.0 (X11; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0"
USB_DISTROS=(
    "#Ubuntu y sus derivadas|Ubuntu y sus sabores, KDE neon, Linux Mint, Zorin OS, Pop!_OS"
    "ubuntu|Ubuntu (GNOME), última LTS|ubuntu|releases|ubuntu-[0-9.]+-desktop-amd64\\.iso"
    "kubuntu|Kubuntu (KDE Plasma), última LTS|ubuntu|kubuntu|kubuntu-[0-9.]+-desktop-amd64\\.iso"
    "xubuntu|Xubuntu (Xfce, liviano), última LTS|ubuntu|xubuntu|xubuntu-[0-9.]+-desktop-amd64\\.iso"
    "lubuntu|Lubuntu (LXQt, el más liviano), última LTS|ubuntu|lubuntu|lubuntu-[0-9.]+-desktop-amd64\\.iso"
    "ubuntu-mate|Ubuntu MATE (escritorio clásico), última LTS|ubuntu|ubuntu-mate|ubuntu-mate-[0-9.]+-desktop-amd64\\.iso"
    "ubuntu-budgie|Ubuntu Budgie (moderno y sencillo), última LTS|ubuntu|ubuntu-budgie|ubuntu-budgie-[0-9.]+-desktop-amd64\\.iso"
    "server|Ubuntu Server, última LTS|ubuntu|releases|ubuntu-[0-9.]+-live-server-amd64\\.iso"
    "kdeneon|KDE neon User (el KDE Plasma más nuevo y estable, sobre Ubuntu LTS)|neon|user|neon-user(-desk(top)?)?-.+\\.iso"
    "kdeneon-testing|KDE neon Testing (Plasma en prueba, antes de salir: para probar)|neon|testing|neon-testing(-desk(top)?)?-.+\\.iso"
    "kdeneon-unstable|KDE neon Unstable (lo último en desarrollo: puede fallar)|neon|unstable|neon-unstable(-desk(top)?)?-.+\\.iso"
    "mint|Linux Mint Cinnamon (la más fácil si vienes de Windows)|carpeta|https://mirror.rackspace.com/linuxmint/iso/stable|[0-9.]+|linuxmint-[0-9.]+-cinnamon-64bit\\.iso|sha256sum.txt"
    "mint-xfce|Linux Mint Xfce (liviano)|carpeta|https://mirror.rackspace.com/linuxmint/iso/stable|[0-9.]+|linuxmint-[0-9.]+-xfce-64bit\\.iso|sha256sum.txt"
    "mint-mate|Linux Mint MATE (clásico)|carpeta|https://mirror.rackspace.com/linuxmint/iso/stable|[0-9.]+|linuxmint-[0-9.]+-mate-64bit\\.iso|sha256sum.txt"
    "zorin|Zorin OS Core (se parece a Windows o macOS)|zorin|Core|Zorin-OS-[0-9.]+-Core-64-bit(-r[0-9]+)?\\.iso"
    "pop|Pop!_OS (de System76, escritorio COSMIC)|pop|generic,intel|pop-os_[0-9.]+_amd64_[gi][a-z]+_[0-9]+\\.iso"
    "pop-nvidia|Pop!_OS para placas NVIDIA (trae el driver)|pop|nvidia|pop-os_[0-9.]+_amd64_nvidia_[0-9]+\\.iso"
    "#Debian y sus derivadas|Debian estable y testing, LMDE, MX Linux, GoldenDog, Kali"
    "debian-kde|Debian estable con KDE Plasma (live)|lista|https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid|SHA256SUMS|debian-live-[0-9.]+-amd64-kde\\.iso"
    "debian-gnome|Debian estable con GNOME (live)|lista|https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid|SHA256SUMS|debian-live-[0-9.]+-amd64-gnome\\.iso"
    "debian-net|Debian estable netinst (instalador mínimo, baja el resto de internet)|lista|https://cdimage.debian.org/debian-cd/current/amd64/iso-cd|SHA256SUMS|debian-[0-9.]+-amd64-netinst\\.iso"
    "debian-testing-kde|Debian testing con KDE Plasma (live: la próxima versión, se arma cada semana)|lista|https://cdimage.debian.org/cdimage/weekly-live-builds/amd64/iso-hybrid|SHA256SUMS|debian-live-testing-amd64-kde\\.iso"
    "debian-testing-net|Debian testing netinst (la próxima versión, se arma cada semana)|lista|https://cdimage.debian.org/cdimage/weekly-builds/amd64/iso-cd|SHA256SUMS|debian-testing-amd64-netinst\\.iso"
    "lmde|LMDE: Linux Mint sobre Debian (Cinnamon)|lista|https://mirror.rackspace.com/linuxmint/iso/debian|sha256sum.txt|lmde-[0-9.]+-cinnamon-64bit\\.iso"
    "mx|MX Linux Xfce (liviano y muy estable)|sf|mx-linux|Final/Xfce|MX-[0-9.]+_Xfce_x64\\.iso|sha256"
    "mx-kde|MX Linux KDE Plasma|sf|mx-linux|Final/KDE|MX-[0-9.]+_KDE_x64\\.iso|sha256"
    "goldendog|GoldenDog Linux (KDE Plasma sobre Debian, simple y amigable)|goldendog|https://raw.githubusercontent.com/goldendoglinux/goldendoglinux.github.io/main/src/data/release.json|goldendog-[0-9.]+-amd64\\.iso"
    "kali|Kali Linux (seguridad y pruebas de intrusión, instalador)|lista|https://cdimage.kali.org/current|SHA256SUMS|kali-linux-[0-9.]+[a-z]?-installer-amd64\\.iso"
    "#Arch y sus derivadas|Arch, Manjaro, CachyOS, EndeavourOS"
    "arch|Arch Linux (instalación por terminal)|lista|https://geo.mirror.pkgbuild.com/iso/latest|sha256sums.txt|archlinux-[0-9.]+-x86_64\\.iso"
    "manjaro-kde|Manjaro KDE Plasma (Arch fácil, con instalador gráfico)|sf|manjarolinux|kde|manjaro-kde-[0-9.]+-[0-9]+-linux[0-9]+\\.iso|sha256"
    "manjaro-gnome|Manjaro GNOME|sf|manjarolinux|gnome|manjaro-gnome-[0-9.]+-[0-9]+-linux[0-9]+\\.iso|sha256"
    "manjaro-xfce|Manjaro Xfce (liviano)|sf|manjarolinux|xfce|manjaro-xfce-[0-9.]+-[0-9]+-linux[0-9]+\\.iso|sha256"
    "cachyos|CachyOS (Arch optimizado para velocidad, instalador gráfico)|sf|cachyos-arch|gui-installer/desktop|cachyos-desktop-linux-[0-9]+\\.iso|sha256"
    "endeavouros|EndeavourOS (Arch casi puro, con instalador gráfico)|carpeta|https://mirror.alpix.eu/endeavouros/iso|-|EndeavourOS_[A-Za-z_-]+-[0-9.]+\\.iso|.sha512sum"
    "#Fedora y la familia Red Hat|Fedora, CentOS Stream, AlmaLinux, Rocky Linux, Red Hat"
    "fedora|Fedora Workstation (GNOME)|fedora|Workstation|Fedora-Workstation-Live-.+\\.iso"
    "fedora-kde|Fedora KDE Plasma|fedora|KDE|Fedora-KDE-.+\\.iso"
    "centos|CentOS Stream (lo que será la próxima Red Hat, instalador completo ~10 GB)|carpeta|https://mirror.stream.centos.org|[0-9]+-stream/BaseOS/x86_64/iso|CentOS-Stream-[0-9]+-[0-9.]+-x86_64-dvd1\\.iso|.SHA256SUM"
    "alma|AlmaLinux (compatible con Red Hat, gratis; instalador completo ~10 GB)|carpeta|https://repo.almalinux.org/almalinux|[0-9]+/isos/x86_64|AlmaLinux-[0-9]+\\.[0-9]+-x86_64-dvd\\.iso|CHECKSUM"
    "rocky|Rocky Linux (compatible con Red Hat, gratis; instalador completo ~10 GB)|carpeta|https://download.rockylinux.org/pub/rocky|[0-9]+/isos/x86_64|Rocky-[0-9]+\\.[0-9]+-x86_64-dvd1?\\.iso|CHECKSUM"
    "rhel|Red Hat Enterprise Linux (pide iniciar sesión: te explico cómo)|enlace|https://developers.redhat.com/products/rhel/download|rhel-[0-9.]+-x86_64-[a-z]+\\.iso"
    "#openSUSE|Tumbleweed y Leap"
    "opensuse|openSUSE Tumbleweed (siempre al día)|fijo|https://download.opensuse.org/tumbleweed/iso|openSUSE-Tumbleweed-DVD-x86_64-Current.iso|openSUSE-Tumbleweed-DVD-x86_64-Current.iso.sha256"
    "leap|openSUSE Leap (estable, versión fija)|carpeta|https://download.opensuse.org/distribution/leap|[0-9]+\\.[0-9]+/offline|Leap-[0-9.]+-offline-installer-x86_64\\.install\\.iso|.sha256,.sha512"
    "#Independientes e históricas|Slackware, Gentoo, Void Linux, NixOS"
    "slackware|Slackware (la más antigua que sigue viva, desde 1993)|slackware|https://mirrors.slackware.com/slackware|slackware64-[0-9.]+-install-dvd\\.iso"
    "gentoo|Gentoo LiveGUI (KDE Plasma; todo se compila a tu medida)|gentoo|https://distfiles.gentoo.org/releases/amd64/autobuilds|livegui-amd64-[0-9TZ]+\\.iso"
    "gentoo-min|Gentoo mínima (instalación por terminal)|gentoo|https://distfiles.gentoo.org/releases/amd64/autobuilds|install-amd64-minimal-[0-9TZ]+\\.iso"
    "void|Void Linux Xfce (independiente, sin systemd)|lista|https://repo-default.voidlinux.org/live/current|sha256sum.txt|void-live-x86_64-[0-9]+-xfce\\.iso"
    "nixos|NixOS (todo el sistema en un archivo de configuración)|nixos|graphical|nixos-graphical-.+-x86_64-linux\\.iso"
    "#Privacidad y anonimato|Tails (todo pasa por Tor y no deja rastro en la PC)"
    "tails|Tails para USB (anonimato: todo pasa por Tor y al apagar no queda nada; de 8 GB o más)|tails|img|tails-amd64-[0-9.~a-z]+\\.img"
    "tails-iso|Tails en ISO (para una máquina virtual o un DVD; para USB, la de arriba)|tails|iso|tails-amd64-[0-9.~a-z]+\\.iso"
    "#Windows|Windows 11 y 10 en español latinoamericano (solo descargar)"
    "windows11|Windows 11 en español latinoamericano|windows|3813|windows11|Spanish (Mexico)|Win11_.*Spanish_?Mexico.*x64.*\\.iso"
    "windows10|Windows 10 en español latinoamericano (sin soporte de Microsoft desde octubre de 2025)|windows|2618|windows10ISO|Spanish (Mexico)|Win10_.*Spanish_?Mexico.*x64.*\\.iso"
)

usb_download_dir() {
    local d
    d=$(xdg-user-dir DOWNLOAD 2>/dev/null)
    [ -n "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Descargas"
    [ -d "$d" ] || d="$HOME/Downloads"
    [ -d "$d" ] || { d="$HOME/Descargas"; mkdir -p "$d"; }
    echo "$d"
}

# Las listas en formato BSD ("SHA256 (archivo) = hash", Fedora, Rocky, Void...) pasan a "hash  archivo"
usb_norm_sums() {
    sed -E 's/^(SHA|MD)[0-9]* \(([^)]+)\) = ([0-9a-fA-F]+)[[:space:]]*$/\3  \2/'
}

# "hash archivo" de la versión más nueva que coincide con el patrón, dentro de una lista de sumas
usb_pick_from_sums() {
    local sums
    sums=$(usb_norm_sums <<< "$1")
    local pattern="$2"
    awk -v re="^${pattern}\$" '{f = $2; sub(/^\*/, "", f); if (f ~ re) print $1, f}' <<< "$sums" \
        | sort -k2,2V | tail -1
}

# Primera suma SHA-256 o SHA-512 de un archivo de suma (lo lee por la entrada)
usb_first_hash() {
    usb_norm_sums | grep -oiE '^[0-9a-f]+' | awk 'length($0) == 64 || length($0) == 128 {print; exit}'
}

# Suma de un archivo según el largo de la oficial: 128 = SHA-512, 32 = MD5 (Slackware), si no SHA-256
usb_hash_of() {
    case ${2:-64} in
        128) sha512sum "$1" ;;
        32) md5sum "$1" ;;
        *) sha256sum "$1" ;;
    esac | awk '{print $1}'
}

usb_hash_name() {
    case $1 in 128) echo SHA-512 ;; 32) echo MD5 ;; *) echo SHA-256 ;; esac
}

# Firma GPG de la ISO (Slackware): se comprueba con la llave oficial y su huella conocida
usb_check_signature() {
    [ -n "$USB_ISO_SIG" ] || return 0
    if ! command -v gpg &> /dev/null; then
        log_warning "$(t 'No está gpg: solo se comprobó la suma %s' "$(usb_hash_name ${#USB_ISO_SHA})")"
        return 0
    fi
    local g status=""
    g=$(mktemp -d)
    echo -e "${BLUE}🔏 $(t 'Comprobando la firma oficial (GPG)...')${NC}"
    if curl -sSfL -m 30 -o "$g/firma.asc" "$USB_ISO_SIG" && curl -sSfL -m 30 -o "$g/llave" "$USB_ISO_KEY" \
        && gpg --homedir "$g" --batch --quiet --import "$g/llave" 2>/dev/null; then
        status=$(gpg --homedir "$g" --batch --status-fd 1 --verify "$g/firma.asc" "$USB_ISO" 2>/dev/null)
    fi
    gpgconf --homedir "$g" --kill all &> /dev/null
    rm -rf -- "$g"
    if grep -q "^\[GNUPG:\] VALIDSIG .*$USB_ISO_KEYID" <<< "$status"; then
        log_success "$(t 'Firma oficial correcta')"
        return 0
    fi
    # Firma que no corresponde (ISO alterada o de otra llave): no se usa
    if grep -qE "^\[GNUPG:\] (BADSIG|VALIDSIG)" <<< "$status"; then
        log_error "$(t 'La firma no es la oficial: la ISO no se usa')"
        return 1
    fi
    log_warning "$(t 'No se pudo comprobar la firma (sin internet o gpg no la acepta): queda comprobada solo con %s' "$(usb_hash_name ${#USB_ISO_SHA})")"
    return 0
}

# Lee una página o archivo de texto (curl -sSfL -m 30 más lo que se agregue). Si la conexión se
# corta o no responde (pasa a veces con los mirrors), reintenta hasta 3 veces; un 404 no se reintenta
usb_get() {
    local try out rc=0
    for try in 1 2 3; do
        out=$(curl -sSfL -m 30 "$@" 2>/dev/null) && { printf '%s\n' "$out"; return 0; }
        rc=$?
        case $rc in 5|6|7|16|18|28|35|52|55|56|92) sleep "$try" ;; *) return "$rc" ;; esac
    done
    return "$rc"
}

# Nombres de los enlaces de una página índice de un servidor (las carpetas sin la "/" final)
usb_index_names() {
    usb_get "$1/" | grep -oiE 'href="[^"?#]+"' \
        | sed -E 's/^href="//I; s/"$//; s#/$##; s#.*/##'
}

# De los nombres o rutas que llegan por la entrada, los que coinciden con el patrón (en su
# último tramo), ordenados de la versión más vieja a la más nueva según los números del nombre
usb_sorted() {
    local re="^$1\$" n base
    sort -u | while IFS= read -r n; do
        base=${n##*/}
        [[ "$base" =~ $re ]] && printf '%s\t%s\n' "$(sed 's/[^0-9.]//g' <<< "$base")" "$n"
    done | sort -t$'\t' -k1,1V | cut -f2
}

# Suma SHA-256 de la ISO de 64 bits de un idioma, de la tabla que publica la página de Microsoft
usb_windows_sum() {
    local page="$1" lang re
    re=$(sed 's/[][().*+?^$|]/\\&/g' <<< "$2")
    usb_get -A "$USB_WIN_UA" "https://www.microsoft.com/en-us/software-download/$page" \
        | sed 's/<[^>]*>/ /g; s/&nbsp;/ /g' | tr -s ' \n\t' ' ' \
        | grep -oE "$re 64-bit[^0-9A-Fa-f]{0,40}[0-9A-Fa-f]{64}" | head -1 | grep -oE '[0-9A-Fa-f]{64}$'
}

# Deja en USB_ISO_URL, USB_ISO_FILE y USB_ISO_SHA la descarga elegida
usb_resolve_download() {
    local entry="$1" key name type a b c d dist sums base="" picked="" url="" dirs=() iso rel json ver h
    USB_ISO_SIG="" USB_ISO_KEY="" USB_ISO_KEYID=""
    local tokens=() i
    IFS='|' read -r key name type a b c d <<< "$entry"
    case $type in
        ubuntu)
            # Las LTS de la más nueva a la más vieja: si un sabor todavía no sacó (o no saca)
            # la última LTS, se usa la anterior
            mapfile -t dirs < <(usb_get "${ORIGEN[ubuntu_lts.url]}" \
                | awk '/^Dist:/ {print $2}' | tac | head -2)
            [ ${#dirs[@]} -gt 0 ] || { log_error "$(t 'No se pudo saber cuál es la última versión LTS de Ubuntu')"; return 1; }
            for dist in "${dirs[@]}"; do
                if [ "$a" = releases ]; then
                    base="https://releases.ubuntu.com/$dist"
                else
                    base="https://cdimage.ubuntu.com/$a/releases/$dist/release"
                fi
                sums=$(usb_get "$base/SHA256SUMS") || continue
                picked=$(usb_pick_from_sums "$sums" "$b")
                [ -n "$picked" ] && break
            done ;;
        fijo)
            # Una sola ISO con su archivo de suma (que puede nombrarla con la fecha en vez de "current")
            base="$a"
            sums=$(usb_get "$base/$c") || sums=$(usb_get "$base/SHA256SUMS")
            h=$(usb_first_hash <<< "$sums")
            [ -n "$h" ] && picked="$h $b" ;;
        lista)
            base="$a"
            sums=$(usb_get "$base/$b") || { log_error "$(t 'No se pudo leer la lista de %s' "$name")"; return 1; }
            picked=$(usb_pick_from_sums "$sums" "$c") ;;
        carpeta)
            # La subcarpeta de la versión más nueva (si recién salió y aún no tiene la lista
            # de sumas, se prueba con la anterior)
            if [ "$b" = - ]; then
                dirs=("$a")
            else
                # "[0-9]+/isos/x86_64": la versión más nueva y, dentro, siempre la misma ruta
                local sub=${b%%/*} rest=""
                [[ "$b" == */* ]] && rest="/${b#*/}"
                mapfile -t dirs < <(usb_index_names "$a" | usb_sorted "$sub" | tail -3 | tac | sed "s#^#$a/#; s#\$#$rest#")
            fi
            for base in "${dirs[@]}"; do
                if [[ "$d" == .* ]]; then
                    iso=$(usb_index_names "$base" | usb_sorted "$c" | tail -1)
                    [ -n "$iso" ] || continue
                    local ext
                    for ext in ${d//,/ }; do
                        h=$(usb_get "$base/$iso$ext" | usb_first_hash)
                        [ -n "$h" ] && { picked="$h $iso"; break; }
                    done
                else
                    sums=$(usb_get "$base/$d") || continue
                    picked=$(usb_pick_from_sums "$sums" "$c")
                fi
                [ -n "$picked" ] && break
            done ;;
        sf)
            # La lista de archivos de SourceForge (RSS) trae también las subcarpetas de versión
            rel=$(usb_get "https://sourceforge.net/projects/$a/rss?path=/$b&limit=100" \
                | grep -oE "https://sourceforge\\.net/projects/$a/files/[^<\"]+/download" \
                | sed -E "s#^https://sourceforge\\.net/projects/$a/files/##; s#/download\$##" \
                | usb_sorted "$c" | tail -1)
            if [ -n "$rel" ]; then
                base="https://downloads.sourceforge.net/project/$a/${rel%/*}"
                iso=${rel##*/}
                h=$(usb_get "$base/$iso.$d" | usb_first_hash)
                [ -n "$h" ] && picked="$h $iso"
            fi ;;
        pop)
            # La API de System76 da la ISO y su suma; se prueba de la versión más nueva a la más vieja
            # (desde 24.04 la de Intel/AMD se llama "generic"; antes "intel")
            local var
            for ver in 26.04 24.04 22.04; do
                for var in ${a//,/ }; do
                    json=$(usb_get "https://api.pop-os.org/builds/$ver/$var") || continue
                    url=$(grep -oE '"url" *: *"[^"]+\.iso"' <<< "$json" | sed -E 's/.*"([^"]+)"$/\1/' | head -1)
                    h=$(grep -oE '"sha_sum" *: *"[0-9a-fA-F]+"' <<< "$json" | sed -E 's/.*"([^"]+)"$/\1/' | usb_first_hash)
                    if [ -n "$url" ] && [ -n "$h" ]; then
                        picked="$h ${url##*/}"
                        break 2
                    fi
                    url=""
                done
            done ;;
        fedora)
            # releases.json (el que usa Fedora Media Writer): la ISO x86_64 de la versión estable más nueva
            json=$(usb_get -m 60 https://fedoraproject.org/releases.json)
            picked=$(tr -d '\n' <<< "$json" | sed 's/}[[:space:]]*,[[:space:]]*{/}\n{/g' \
                | grep -E '"arch" *: *"x86_64"' | grep -E "\"subvariant\" *: *\"$a\"" \
                | while IFS= read -r i; do
                    ver=$(grep -oE '"version" *: *"[^"]+"' <<< "$i" | sed -E 's/.*"([^"]+)"$/\1/')
                    url=$(grep -oE '"link" *: *"[^"]+\.iso"' <<< "$i" | sed -E 's/.*"([^"]+)"$/\1/')
                    h=$(grep -oE '"sha256" *: *"[0-9a-fA-F]{64}"' <<< "$i" | sed -E 's/.*"([^"]+)"$/\1/')
                    # Solo versiones estables (las Beta dicen "43 Beta")
                    [[ "$ver" =~ ^[0-9]+$ ]] && [ -n "$url" ] && [ -n "$h" ] && printf '%s %s %s\n' "$ver" "$h" "$url"
                done | sort -k1,1n | tail -1)
            if [ -n "$picked" ]; then
                url=${picked##* }
                picked="$(cut -d' ' -f2 <<< "$picked") ${url##*/}"
            fi ;;
        zorin)
            # La página oficial de ayuda de Zorin lista "Zorin OS 18.1 Core 64-bit" y su SHA-256.
            # El nombre exacto del archivo (a veces con "-r2") sale de la carpeta del espejo
            local page major m names
            page=$(usb_get https://help.zorin.com/docs/getting-started/check-the-integrity-of-your-copy-of-zorin-os/ \
                | sed 's/<[^>]*>/ /g; s/&nbsp;/ /g' | tr -s ' \n\t' ' ')
            ver=$(grep -oE "Zorin OS [0-9]+(\.[0-9]+)? $a 64-bit" <<< "$page" | awk '{print $3}' | sort -V | tail -1)
            if [ -n "$ver" ]; then
                h=$(grep -oE "Zorin OS ${ver//./\\.} $a 64-bit[^0-9a-fA-F]{0,200}[0-9a-fA-F]{64}" <<< "$page" | head -1 | grep -oE '[0-9a-fA-F]{64}$')
                major=${ver%%.*}
                for m in https://mirrors.edge.kernel.org/zorinos-isos https://ftp.nluug.nl/os/Linux/distr/zorin; do
                    names=$(usb_index_names "$m/$major")
                    iso=$(usb_sorted "Zorin-OS-${ver//./\\.}-$a-64-bit(-r[0-9]+)?\\.iso" <<< "$names" | tail -1)
                    if [ -n "$iso" ] && [ -n "$h" ]; then
                        url="$m/$major/$iso"
                        picked="$h $iso"
                        break
                    fi
                done
            fi ;;
        goldendog)
            # El sitio oficial publica la última versión en release.json (enlace, archivo y SHA-256) y el
            # CDN deja un .sha256 al lado de la ISO. Si las dos sumas no coinciden, no se descarga
            local h_web="" h_cdn="" sumurl=""
            json=$(usb_get "$a")
            url=$(grep -oE '"isoUrl" *: *"[^"]+\.iso"' <<< "$json" | sed -E 's/.*"([^"]+)"$/\1/' | head -1)
            sumurl=$(grep -oE '"sha256Url" *: *"[^"]+"' <<< "$json" | sed -E 's/.*"([^"]+)"$/\1/' | head -1)
            h_web=$(grep -oE '"sha256" *: *"[0-9a-fA-F]{64}"' <<< "$json" | sed -E 's/.*"([^"]+)"$/\1/' | head -1)
            if [ -z "$url" ]; then
                # Sin el sitio: la ISO más nueva de la carpeta "latest" del CDN
                iso=$(usb_index_names https://cdn.goldendoglinux.org/latest | usb_sorted "$b" | tail -1)
                [ -n "$iso" ] && url="https://cdn.goldendoglinux.org/latest/$iso"
            fi
            if [ -n "$url" ]; then
                iso=${url##*/}
                h_cdn=$(usb_get "${sumurl:-$url.sha256}" | usb_first_hash)
                if [ -n "$h_web" ] && [ -n "$h_cdn" ] && [ "${h_web,,}" != "${h_cdn,,}" ]; then
                    log_error "$(t 'GoldenDog publica dos sumas distintas para %s (el sitio y el CDN): no se descarga hasta que lo corrijan' "$iso")"
                    return 1
                fi
                h=${h_web:-$h_cdn}
                [ -n "$h" ] && picked="$h $iso"
            fi
            [ -n "$picked" ] || url="" ;;
        neon)
            # KDE neon: primero la carpeta nueva (desktop/<edición>/current), después la carpeta con la
            # fecha más nueva y por último la vieja (<edición>/current). Las ISO con fecha se prefieren a
            # la "current", y la suma está en el .sha256sum de al lado
            local cands=() cand names newest sumf
            newest=$(usb_index_names "https://files.kde.org/neon/images/desktop/$a" | usb_sorted '[0-9]{8}-[0-9]{4}' | tail -1)
            cands=("https://files.kde.org/neon/images/desktop/$a/current")
            [ -n "$newest" ] && cands+=("https://files.kde.org/neon/images/desktop/$a/$newest")
            cands+=("https://files.kde.org/neon/images/$a/current")
            for cand in "${cands[@]}"; do
                names=$(usb_index_names "$cand")
                [ -n "$names" ] || continue
                iso=$(usb_sorted "neon-$a(-desk(top)?)?-[0-9]{8}-[0-9]{4}\\.iso" <<< "$names" | tail -1)
                [ -n "$iso" ] || iso=$(usb_sorted "neon-$a(-desk(top)?)?-current\\.iso" <<< "$names" | tail -1)
                [ -n "$iso" ] || continue
                h=$(usb_get "$cand/$iso.sha256sum" | usb_first_hash)
                if [ -z "$h" ]; then
                    # La "current" a veces solo tiene la suma con el nombre fechado: un único .sha256sum
                    for sumf in $(grep -E '\.sha256sum$' <<< "$names"); do
                        sums=$(usb_get "$cand/$sumf") || continue
                        h=$(usb_sum_lookup "$sums" "$iso") || h=""
                        [ -z "$h" ] && [ "$(grep -cE '\.sha256sum$' <<< "$names")" -eq 1 ] && h=$(usb_first_hash <<< "$sums")
                        [ -n "$h" ] && break
                    done
                fi
                if [ -n "$h" ]; then
                    base=$cand
                    picked="$h $iso"
                    break
                fi
            done ;;
        gentoo)
            # latest-iso.txt: "20261124T170000Z/livegui-amd64-20261124T170000Z.iso tamaño"
            rel=$(usb_get "$a/latest-iso.txt" | grep -v '^#' | awk '{print $1}' | usb_sorted "$b" | tail -1)
            if [ -n "$rel" ]; then
                base="$a/${rel%/*}"
                iso=${rel##*/}
                h=$(usb_get "$base/$iso.sha256" | usb_first_hash)
                # Si no hay .sha256, la SHA-512 del archivo DIGESTS (que también trae BLAKE2)
                [ -n "$h" ] || h=$(usb_get "$base/$iso.DIGESTS" \
                    | awk '/^# SHA512 HASH/ {getline; print $1; exit}' | usb_first_hash)
                [ -n "$h" ] && picked="$h $iso"
            fi ;;
        slackware)
            # La versión estable más nueva; Slackware publica MD5 y firma GPG (se comprueban las dos)
            ver=$(usb_index_names "$a/slackware-iso" | usb_sorted 'slackware64-[0-9.]+-iso' | tail -1)
            ver=${ver#slackware64-}
            ver=${ver%-iso}
            if [ -n "$ver" ]; then
                base="$a/slackware-iso/slackware64-$ver-iso"
                iso="slackware64-$ver-install-dvd.iso"
                h=$(usb_get "$base/$iso.md5" | grep -oiE '^[0-9a-f]{32}' | head -1)
                if [ -n "$h" ]; then
                    picked="$h $iso"
                    USB_ISO_SIG="$base/$iso.asc"
                    USB_ISO_KEY="$a/slackware64-$ver/GPG-KEY"
                    # Huella de la llave de Slackware Linux Project <security@slackware.com>
                    USB_ISO_KEYID=EC5649DA401E22ABFA6736EF6A4463C040102233
                fi
            fi ;;
        nixos)
            # La estable más nueva ya publicada: salen a fin de mayo (AA.05) y de noviembre (AA.11)
            local y m cand
            y=$(date +%y); m=$(date +%m)
            for cand in "$y.11" "$y.05" "$((10#$y - 1)).11" "$((10#$y - 1)).05"; do
                [ "$(( ${cand%.*} * 100 + 10#${cand#*.} ))" -lt "$(( 10#$y * 100 + 10#$m ))" ] || continue
                url="https://channels.nixos.org/nixos-$cand/latest-nixos-$a-x86_64-linux.iso"
                sums=$(usb_get "$url.sha256") || { url=""; continue; }
                h=$(usb_first_hash <<< "$sums")
                iso=$(awk '{print $2; exit}' <<< "$sums")
                if [ -n "$h" ] && [ -n "$iso" ]; then
                    picked="$h $iso"
                    # El enlace "latest" lleva a la versión exacta: se baja esa
                    dist=$(curl -sSI -m 30 "$url" 2>/dev/null | awk 'tolower($1) == "location:" {l = $2} END {print l}' | tr -d '\r')
                    [ -n "$dist" ] && url=$dist
                    break
                fi
                url=""
            done ;;
        windows)
            # Como la página de Microsoft (y Fido, de Rufus): una sesión, la lista de idiomas y el enlace del
            # idioma elegido. Microsoft a veces rechaza los pedidos automáticos (sobre todo con VPN)
            local page_url="https://www.microsoft.com/en-us/software-download/$b" api sid skus sku_id links ms_err
            api="https://www.microsoft.com/software-download-connector/api"
            h=$(usb_windows_sum "$b" "$c")
            if [ -n "$h" ]; then
                sid=$(cat /proc/sys/kernel/random/uuid 2>/dev/null)
                curl -sS -m 30 -A "$USB_WIN_UA" -o /dev/null \
                    "https://vlscppe.microsoft.com/tags?org_id=y6jn8c31&session_id=$sid" 2>/dev/null
                skus=$(usb_get -A "$USB_WIN_UA" -H "Referer: $page_url" \
                    "$api/getskuinformationbyproductedition?profile=606624d44113&ProductEditionId=$a&SKU=undefined&friendlyFileName=undefined&Locale=en-US&sessionID=$sid" 2>/dev/null)
                sku_id=$(sed 's/},{/}\n{/g' <<< "$skus" | grep -F "\"Language\":\"$c\"" \
                    | grep -oE '"Id":"[0-9]+"' | head -1 | grep -oE '[0-9]+')
                if [ -n "$sku_id" ]; then
                    links=$(usb_get -A "$USB_WIN_UA" -H "Referer: $page_url" \
                        "$api/GetProductDownloadLinksBySku?profile=606624d44113&ProductEditionId=undefined&SKU=$sku_id&friendlyFileName=undefined&Locale=en-US&sessionID=$sid" 2>/dev/null \
                        | sed 's/\\u0026/\&/g; s#\\/#/#g')
                    url=$(grep -oE '"Uri":"[^"]+"' <<< "$links" | cut -d'"' -f4 | grep -i 'x64' | head -1)
                    iso=$(basename "${url%%\?*}")
                    [ -n "$url" ] && [[ "$iso" == *.iso ]] && picked="$h $iso"
                fi
                ms_err=$(grep -oE '"Value":"[^"]+"' <<< "$skus$links" | head -1 | cut -d'"' -f4)
            fi
            if [ -z "$picked" ]; then
                [ -n "$ms_err" ] && echo "[$(date '+%H:%M:%S')] Microsoft ($b): $ms_err" >> "$LOG_FILE"
                log_error "$(t 'Microsoft no entregó el enlace de descarga%s' "${ms_err:+ (respondió: $ms_err)}")"
                echo -e "  $(t 'A veces rechaza las descargas automáticas (sobre todo con VPN): prueba más tarde, o bájala')"
                echo -e "  $(t 'desde') ${BOLD}https://www.microsoft.com/es-mx/software-download/$b${NC} ($(t 'idioma') ${BOLD}$(t 'Español (México)')${NC}, $(t '64 bits).')"
                [ -n "$h" ] && echo -e "  $(t 'Suma oficial SHA-256:') ${CYAN}${h,,}${NC}"
                if [ -t 1 ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open &> /dev/null \
                    && confirm "${CYAN}$(t '¿Abro la página en el navegador?')${NC}"; then
                    xdg-open "https://www.microsoft.com/es-mx/software-download/$b" &> /dev/null &
                fi
                return 1
            fi ;;
        tails)
            # La API oficial que usa Tails: cada imagen ({"sha256", "size", "url"}) con su suma; la
            # firma (.sig) está al lado y se comprueba con la llave de Tails y su huella fijada
            json=$(usb_get "${ORIGEN[tails.url]}" | tr -d ' \n\t' | grep -oE '\{[^{}]*\}' \
                | grep -E "\"url\":\"https://[^\"]+\\.$a\"" | head -1)
            h=$(grep -oE '"sha256":"[0-9a-fA-F]{64}"' <<< "$json" | cut -d'"' -f4)
            url=$(grep -oE '"url":"[^"]+"' <<< "$json" | cut -d'"' -f4)
            iso=${url##*/}
            if [ -n "$h" ] && [[ "$url" == https://* ]] && [[ "$iso" =~ ^$b$ ]]; then
                picked="$h $iso"
                USB_ISO_SIG="$url.sig"
                USB_ISO_KEY="${ORIGEN[tails.clave]}"
                USB_ISO_KEYID="${ORIGEN[tails.huella]}"
            else
                url=""
            fi ;;
        enlace)
            echo -e "\n${YELLOW}ℹ $(t '%s se baja con una cuenta gratuita de su sitio' "${name%% (*}")${NC} ($(t 'hay que iniciar sesión, por eso')"
            echo -e "  $(t 'no la puedo descargar sola). Pasos:')"
            echo -e "  $(t '1. Entra a') ${BOLD}$a${NC} $(t 'y crea la cuenta o inicia sesión.')"
            echo -e "  $(t '2. Baja la ISO y copia la suma SHA-256 que muestra la página.')"
            echo -e "  $(t '3. Vuelve aquí:') ${BOLD}$(t '%s → 3) Grabar en un USB una ISO que ya tengo' "$(menu_n descargar)")${NC}, $(t 'y pega esa suma.')"
            if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open &> /dev/null \
                && confirm "${CYAN}$(t '¿Abro la página en el navegador?')${NC}"; then
                xdg-open "$a" &> /dev/null &
            fi
            return 1 ;;
    esac
    if [ -z "$picked" ]; then
        log_error "$(t 'No se encontró la ISO de %s con su suma oficial: no se descarga sin poder comprobarla' "$name")"
        return 1
    fi
    USB_ISO_SHA=${picked%% *}
    USB_ISO_FILE=${picked#* }
    USB_ISO_URL=${url:-$base/$USB_ISO_FILE}
}

# Elige un sistema en dos pasos (familia y sistema); deja la línea de USB_DISTROS en USB_CHOSEN
usb_choose_distro() {
    local groups=() entry group="" i choice shown=() names
    # Ya elegido antes (Windows en la opción 1 pasa a solo descargar sin volver a preguntar)
    if [ -n "${USB_PRESET:-}" ]; then
        USB_CHOSEN=$USB_PRESET
        return 0
    fi
    # Con USB_HIDE_TAILS (Ventoy) no se ofrece Tails, ni su familia si queda vacía
    local pending=""
    for entry in "${USB_DISTROS[@]}"; do
        if [[ "$entry" == "#"* ]]; then
            pending=${entry#\#}
            continue
        fi
        [ "${USB_HIDE_TAILS:-false}" = true ] && [[ "$entry" == *"|tails|"* ]] && continue
        [ -n "$pending" ] && { groups+=("$pending"); pending=""; }
    done
    local g
    while true; do
        echo -e "\n${CYAN}💿 $(t '¿De qué familia es el sistema?')${NC} ($(t 'descarga oficial, se verifica sola)')\n"
        i=1
        for g in "${groups[@]}"; do
            printf "  ${CYAN}%d)${NC} ${BOLD}%s${NC}: %s\n" "$i" "${g%%|*}" "${g#*|}"
            i=$((i + 1))
        done
        echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
        read -r -p "🔢 $(t 'Familia:') " choice
        [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#groups[@]} ] || return 2
        group=${groups[$((choice - 1))]}
        shown=()
        echo -e "\n${CYAN}💿 ${group%%|*}${NC}\n"
        local on=false
        for entry in "${USB_DISTROS[@]}"; do
            if [[ "$entry" == "#"* ]]; then
                [ "${entry#\#}" = "$group" ] && on=true || on=false
                continue
            fi
            $on || continue
            [ "${USB_HIDE_TAILS:-false}" = true ] && [[ "$entry" == *"|tails|"* ]] && continue
            shown+=("$entry")
            IFS='|' read -r _ names _ <<< "$entry"
            printf "  ${CYAN}%2d)${NC} %s\n" "${#shown[@]}" "$names"
        done
        echo -e "  ${CYAN} 0)${NC} $(t 'Volver a las familias')"
        read -r -p "🔢 $(t 'Sistema:') " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#shown[@]} ]; then
            USB_CHOSEN=${shown[$((choice - 1))]}
            return 0
        fi
    done
}

# Descarga (se puede retomar si se corta) y verifica; deja la ruta en USB_ISO y el nombre del
# sistema en USB_CHOSEN_NAME. Con una carpeta (el USB con Ventoy) baja ahí y deja al lado un
# archivo con la suma oficial, para poder comprobarla después sin internet
usb_download_iso() {
    local entry dir size_mb free_mb target="${1:-}"
    local USB_HIDE_TAILS=false
    [ -n "$target" ] && USB_HIDE_TAILS=true
    usb_choose_distro || return
    entry=$USB_CHOSEN
    IFS='|' read -r _ USB_CHOSEN_NAME _ <<< "$entry"
    # Windows no arranca grabado con dd: usb_burn solo la descarga
    [[ "$entry" == *"|windows|"* ]] && [ "${USB_FOR_DD:-false}" = true ] && return 3
    # Tails no funciona dentro de Ventoy (lo advierte Tails): solo grabado en su propio USB
    if [[ "$entry" == *"|tails|"* ]] && [ -n "$target" ]; then
        tails_no_ventoy
        return 1
    fi
    command -v curl &> /dev/null || { log_error "$(t 'Falta curl para descargar')"; return 1; }
    echo -e "${BLUE}🔍 $(t 'Buscando la última versión y su suma oficial...')${NC}"
    usb_resolve_download "$entry" || return 1
    if [ -n "$target" ]; then
        dir=$target
        mkdir -p "$dir" || { log_error "$(t 'No se pudo escribir en %s' "$dir")"; return 1; }
    else
        dir=$(usb_download_dir)
    fi
    USB_ISO="$dir/$USB_ISO_FILE"
    echo -e "   ${GREEN}$USB_ISO_FILE${NC}\n   $(t 'desde %s' "$USB_ISO_URL")\n   $(t 'se guarda en %s' "$dir")"
    # Si ya está bajada y entera, no se vuelve a bajar
    if [ -f "$USB_ISO" ] && [ "$(usb_hash_of "$USB_ISO" ${#USB_ISO_SHA})" = "${USB_ISO_SHA,,}" ]; then
        log_success "$(t 'Ya la tenías descargada y está entera')"
        usb_check_signature || return 1
        [ -n "$target" ] && usb_write_sum_file "$USB_ISO" "$USB_ISO_SHA"
        return 0
    fi
    local head
    if ! head=$(curl -sSfLI -m 30 "$USB_ISO_URL" 2>&1); then
        head=${head##*: }
        log_error "$(t 'La ISO no está en el servidor%s: la distribución pudo cambiarla de lugar.' "${head:+ ($head)}")"
        echo -e "   $(t 'Avísanos en el repositorio para corregirlo; mientras, bájala de su página y usa la opción 3.')"
        return 1
    fi
    size_mb=$(( $(awk 'tolower($1) == "content-length:" {n = $2} END {print n + 0}' <<< "$head") / 1048576 ))
    free_mb=$(df -Pm "$dir" | awk 'NR == 2 {print $4}')
    if [ "$size_mb" -gt 0 ] && [ "$free_mb" -lt $((size_mb + 200)) ]; then
        log_error "$(t 'No hay espacio en %s: la ISO ocupa ~%s MB y hay %s MB libres' "$dir" "${size_mb}" "${free_mb}")"
        return 1
    fi
    confirm "${CYAN}¿Descargar ($([ "$size_mb" -gt 0 ] && echo "~${size_mb} MB" || echo "tamaño desconocido"))?${NC}" || return 2
    echo -e "${BLUE}⬇ $(t 'Descargando (si se corta, vuelve a elegirla y sigue donde quedó)...')${NC}"
    if ! curl -fL -C - --progress-bar -o "$USB_ISO" "$USB_ISO_URL"; then
        log_error "$(t 'La descarga se cortó: vuelve a elegirla para continuar')"
        return 1
    fi
    echo -e "${BLUE}🔐 $(t 'Comprobando que llegó entera (%s)...' "$(usb_hash_name ${#USB_ISO_SHA})")${NC}"
    if [ "$(usb_hash_of "$USB_ISO" ${#USB_ISO_SHA})" != "${USB_ISO_SHA,,}" ]; then
        log_error "$(t 'La ISO no coincide con la suma oficial: está dañada, no se usa (se borra)')"
        rm -f -- "$USB_ISO"
        return 1
    fi
    if ! usb_check_signature; then
        rm -f -- "$USB_ISO"
        return 1
    fi
    [ -n "$target" ] && usb_write_sum_file "$USB_ISO" "$USB_ISO_SHA"
    log_success "$(t 'ISO descargada y verificada')"
}

# Deja "suma  nombre" al lado de la ISO (.sha256, .sha512 o .md5 según el largo de la suma)
usb_write_sum_file() {
    local iso="$1" sum="${2,,}" ext
    [ -n "$sum" ] || return 0
    case ${#sum} in 128) ext=sha512 ;; 32) ext=md5 ;; *) ext=sha256 ;; esac
    printf '%s  %s\n' "$sum" "$(basename "$iso")" > "$iso.$ext" 2>/dev/null || true
}

# Prueba que cada sistema de la lista se pueda bajar: encuentra la ISO y su suma oficial y comprueba
# que el archivo esté en el servidor. No descarga ninguna ISO. Sirve para avisar si una distribución
# cambió de lugar sus descargas
usb_test_all() {
    local entry name ok=0 bad=0 head size group
    command -v curl &> /dev/null || { log_error "$(t 'Falta curl')"; return 1; }
    echo -e "\n${CYAN}🧪 $(t 'Probando las descargas de todos los sistemas (no se baja ninguna ISO; tarda unos minutos)...')${NC}"
    for entry in "${USB_DISTROS[@]}"; do
        if [[ "$entry" == "#"* ]]; then
            group=${entry#\#}
            echo -e "\n${YELLOW}${BOLD}${group%%|*}${NC}"
            continue
        fi
        IFS='|' read -r _ name _ <<< "$entry"
        name=${name%% (*}
        name=${name%%, última LTS}
        # Relleno a mano: printf cuenta bytes y los acentos ocupan dos
        name="$name$(printf '%*s' $((34 - ${#name})) '')"
        if [[ "$entry" == *"|enlace|"* ]]; then
            printf "  ${CYAN}–${NC} %s se baja a mano (pide cuenta)\n" "$name"
            continue
        fi
        if ! usb_resolve_download "$entry" > /dev/null 2>&1; then
            printf "  ${RED}✗${NC} %s no se encontró la ISO o su suma oficial\n" "$name"
            bad=$((bad + 1))
            continue
        fi
        if ! head=$(curl -sSfLI -m 30 "$USB_ISO_URL" 2>&1); then
            printf "  ${RED}✗${NC} %s %s: la ISO no está (%s)\n" "$name" "$USB_ISO_FILE" "${head##*: }"
            bad=$((bad + 1))
            continue
        fi
        size=$(awk 'tolower($1) == "content-length:" {n = $2} END {print n + 0}' <<< "$head")
        printf "  ${GREEN}✓${NC} %s %s (%s, suma %s)\n" "$name" "$USB_ISO_FILE" \
            "$([ "$size" -gt 0 ] && numfmt --to=iec "$size" || echo "$(t 'tamaño ?')")" "$(usb_hash_name ${#USB_ISO_SHA})"
        ok=$((ok + 1))
    done
    echo -e "\n   $(t 'Funcionan:') ${GREEN}$ok${NC} · $(t 'con problemas:') ${RED}$bad${NC}"
    [ "$bad" -eq 0 ] && return 0
    echo -e "${YELLOW}   $(t 'Si alguna falla, avísanos en el repositorio (o manda una foto de esta pantalla).')${NC}"
    return 1
}

# Busca ISOs en las carpetas habituales y deja la elegida en USB_ISO
usb_pick_local_iso() {
    local isos=() i choice f path
    mapfile -t isos < <(find "$(usb_download_dir)" "$HOME" "$HOME/Escritorio" "$HOME/Desktop" /media /run/media \
        -maxdepth 3 -type f \( -iname '*.iso' -o -iname 'tails-*.img' \) -size +50M 2>/dev/null | sort -u \
        | { if [ "${USB_HIDE_TAILS:-false}" = true ]; then grep -iv '/tails-[^/]*$'; else cat; fi; })
    echo ""
    if [ ${#isos[@]} -gt 0 ]; then
        echo -e "${CYAN}💿 $(t 'ISOs encontradas:')${NC}"
        i=1
        for f in "${isos[@]}"; do
            printf "  ${CYAN}%d)${NC} %s  ${YELLOW}(%s, %s)${NC}\n" "$i" "$(basename "$f")" \
                "$(du -h "$f" | cut -f1)" "$(date -r "$f" '+%d/%m/%Y')"
            i=$((i + 1))
        done
    else
        echo -e "${YELLOW}ℹ $(t 'No encontré ISOs en Descargas, tu carpeta personal ni en discos conectados')${NC}"
    fi
    echo -e "  ${CYAN}$(t 'r)')${NC} $(t 'Escribir la ruta a mano')"
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
    if [ "$choice" = r ]; then
        read -r -e -p "📁 $(t 'Ruta de la ISO (Enter = volver):') " path
        [ -n "$path" ] && [ "$path" != 0 ] || return 2
        path=${path/#\~/$HOME}
        [ -f "$path" ] || { log_error "$(t 'No existe: %s' "$path")"; return 1; }
        USB_ISO="$path"
    elif [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#isos[@]} ]; then
        USB_ISO=${isos[$((choice - 1))]}
    elif [ -z "$choice" ] || [ "$choice" = 0 ]; then
        return 2
    else
        log_error "$(t 'Opción inválida: %s' "$choice")"
        return 1
    fi
    USB_ISO_SHA=""
}

# Patrón del nombre de las ISO de una distribución de la lista
usb_entry_pattern() {
    local key dname type a b c d
    IFS='|' read -r key dname type a b c d <<< "$1"
    case $type in
        lista|carpeta) echo "$c" ;;
        sf) echo "$c" ;;
        # fijo: neon-user-current.iso también reconoce las fechadas (neon-user-20261101-0700.iso)
        fijo) sed -e 's/[.]/\\./g' -e 's/[Cc]urrent/.*/' <<< "$b" ;;
        windows) echo "$d" ;;
        *) echo "$b" ;;
    esac
}

# Suma oficial de una ISO que ya tienes, si es de una distribución de la lista (vacío si no se encuentra)
usb_official_sum_for() {
    local entry="$1" name="$2" key dname type a b c d ver major sums base url
    IFS='|' read -r key dname type a b c d <<< "$entry"
    case $type in
        ubuntu)
            # ubuntu-24.04.3-desktop-amd64.iso → carpeta de esa versión (o de la serie, o de old-releases)
            ver=$(sed -E 's/^[a-z-]+-([0-9]+\.[0-9]+(\.[0-9]+)*)-.*/\1/' <<< "$name")
            major=$(cut -d. -f1,2 <<< "$ver")
            for base in "$ver" "$major"; do
                if [ "$a" = releases ]; then
                    for url in "https://releases.ubuntu.com/$base" "https://old-releases.ubuntu.com/releases/$base"; do
                        sums=$(usb_get "$url/SHA256SUMS") && usb_sum_lookup "$sums" "$name" && return 0
                    done
                else
                    url="https://cdimage.ubuntu.com/$a/releases/$base/release"
                    sums=$(usb_get "$url/SHA256SUMS") && usb_sum_lookup "$sums" "$name" && return 0
                fi
            done ;;
        lista)
            sums=$(usb_get "$a/$b") && usb_sum_lookup "$sums" "$name" && return 0 ;;
        fijo)
            sums=$(usb_get "$a/$c") || return 1
            usb_sum_lookup "$sums" "$name" && return 0
            # Bajada con el nombre "current": su suma está en el archivo con el nombre fechado
            [ "$name" = "$b" ] && usb_first_hash <<< "$sums" | grep . && return 0 ;;
        sf)
            # Cualquier versión que siga publicada: su archivo de suma está al lado
            url=$(usb_get "https://sourceforge.net/projects/$a/rss?path=/$b&limit=100" \
                | grep -oE "https://sourceforge\\.net/projects/$a/files/[^<\"]+/$name/download" | head -1)
            if [ -n "$url" ]; then
                url=${url#https://sourceforge.net/projects/$a/files/}
                usb_get "https://downloads.sourceforge.net/project/$a/${url%/download}.$d" \
                    | usb_first_hash | grep . && return 0
            fi ;;
        windows)
            # Microsoft publica solo la suma de la versión actual
            usb_windows_sum "$b" "$c" | tr 'A-F' 'a-f' | grep . && return 0 ;;
        *)
            # El resto: solo si es la versión que se descargaría hoy
            ( usb_resolve_download "$entry" > /dev/null 2>&1 && [ "$USB_ISO_FILE" = "$name" ] && echo "$USB_ISO_SHA" ) \
                && return 0 ;;
    esac
    return 1
}

# Busca "nombre" en una lista de sumas ("hash  nombre" o "hash *nombre"); imprime el hash
usb_sum_lookup() {
    local sums="$1" name="$2" h
    h=$(usb_norm_sums <<< "$sums" | awk -v n="$name" '{f = $2; sub(/^\*/, "", f)} f == n {print $1; exit}')
    [ -n "$h" ] && { echo "$h"; return 0; }
    return 1
}

# Suma oficial conocida de una ISO, sin preguntar nada: un archivo de sumas al lado (también el
# que deja Ventoy → Agregar sistemas) o la lista oficial de su distribución. Deja USB_KNOWN_SUM y USB_SUM_SRC
usb_known_sum() {
    local iso="$1" dir name f entry pattern key dname
    dir=$(dirname "$iso")
    name=$(basename "$iso")
    USB_KNOWN_SUM="" USB_SUM_SRC=""
    for f in "$dir/$name.sha256" "$dir/$name.sha256sum" "$dir/$name.sha512" "$dir/$name.sha512sum" "$dir/$name.md5" \
             "$dir/$name.SHA256SUM" "$dir/SHA256SUMS" "$dir/sha256sums.txt" "$dir/SHA256SUMS.txt" \
             "$dir/sha256sum.txt" "$dir/CHECKSUM"; do
        [ -f "$f" ] || continue
        USB_KNOWN_SUM=$(usb_sum_lookup "$(cat "$f")" "$name")
        # Los archivos de un solo archivo a veces traen solo el hash
        [ -z "$USB_KNOWN_SUM" ] && [[ "$f" == *"$name".* ]] && USB_KNOWN_SUM=$(usb_norm_sums < "$f" \
            | grep -oiE '^[0-9a-f]+' | awk 'length($0) == 32 || length($0) == 64 || length($0) == 128 {print; exit}')
        [ -n "$USB_KNOWN_SUM" ] && { USB_SUM_SRC="$(basename "$f"), junto a la ISO"; return 0; }
    done
    for entry in "${USB_DISTROS[@]}"; do
        [[ "$entry" == "#"* ]] && continue
        pattern=$(usb_entry_pattern "$entry")
        if [[ "$name" =~ ^${pattern}$ ]]; then
            IFS='|' read -r key dname _ <<< "$entry"
            dname=${dname%%, última LTS}
            dname=${dname%% (*}
            echo -e "   $(t 'Es una ISO de') ${BOLD}$dname${NC}: $(t 'busco su suma oficial...')"
            USB_KNOWN_SUM=$(usb_official_sum_for "$entry" "$name") && { USB_SUM_SRC="lista oficial de $dname"; return 0; }
            USB_KNOWN_SUM=""
            break
        fi
    done
    return 1
}

# ¿Coincide la ISO que ya tienes con su suma oficial? Busca la suma junto a la ISO, en la lista
# oficial de su distribución o te deja pegarla; si no coincide, no se graba.
# Si coincide, deja la suma en USB_VERIFIED_SUM (vacía si se eligió seguir sin comprobar)
usb_verify_local_iso() {
    local iso="$1" got expected="" src="" answer
    USB_VERIFIED_SUM=""
    echo ""
    usb_known_sum "$iso" && { expected=$USB_KNOWN_SUM; src=$USB_SUM_SRC; }
    echo -e "\n${BLUE}🔐 $(t 'Comprobando que la ISO esté entera (calculando su suma, puede tardar un minuto)...')${NC}"
    got=$(usb_hash_of "$iso" ${#expected})
    # 3. La suma que publica el sitio de la distribución, pegada a mano
    if [ -z "$expected" ]; then
        echo -e "${YELLOW}ℹ $(t 'No encontré la suma oficial de esta ISO. Su SHA-256 es:')${NC}"
        echo -e "   ${BOLD}$got${NC}"
        echo -e "   $(t 'Compárala con la que publica la página de descarga de tu distribución.')"
        read -r -p "📋 $(t 'Pega aquí la suma oficial (Enter = grabar sin comprobar, 0 = volver):') " answer
        [ "$answer" = 0 ] && return 2
        if [ -z "$answer" ]; then
            log_warning "$(t 'Se graba sin comprobar la suma')"
            return 0
        fi
        expected=$(grep -oiE '[0-9a-f]+' <<< "$answer" | awk 'length($0) == 64 || length($0) == 128 {print; exit}')
        [ -n "$expected" ] || { log_error "$(t 'Eso no es una suma SHA-256 ni SHA-512 (64 o 128 caracteres hexadecimales)')"; return 1; }
        [ ${#expected} -eq 128 ] && got=$(usb_hash_of "$iso" 128)
        src="la que pegaste"
    fi
    if [ "${got,,}" = "${expected,,}" ]; then
        log_success "$(t 'La ISO está entera: coincide con la suma oficial (%s)' "$src")"
        USB_VERIFIED_SUM=${expected,,}
        return 0
    fi
    log_error "$(t 'La ISO NO coincide con la suma oficial (%s): está dañada o es otra versión. Vuelve a descargarla.' "$src")"
    return 1
}

# ¿Se puede grabar con dd? Las ISO de Linux son "híbridas" (arrancan desde un USB);
# las de Windows no (necesitan otra herramienta, por ejemplo WoeUSB)
usb_check_iso() {
    local iso="$1" label sig
    label=$(dd if="$iso" bs=1 skip=32808 count=32 2>/dev/null | tr -d '\0' | sed 's/ *$//')
    sig=$(dd if="$iso" bs=1 skip=510 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')
    [ -z "$label" ] && [[ "$(basename "$iso")" == tails-*.img ]] && label="Tails (imagen para USB)"
    echo -e "   Nombre del disco: ${CYAN}${label:-(sin nombre)}${NC}, tamaño ${CYAN}$(du -h "$iso" | cut -f1)${NC}"
    if [[ "$label" =~ ^(CCCOMA|CPBA|CCSA|CENA|ESD-ISO|J_CCSA|IR[0-9]) ]] || [[ "$(basename "$iso")" =~ [Ww]in(dows)?[0-9._-] ]]; then
        log_error "$(t 'Es una ISO de Windows: grabada con dd no arranca, por eso no se graba')"
        return 1
    fi
    if [ "$sig" != 55aa ]; then
        log_warning "$(t 'Esta ISO no es '\''híbrida'\'': grabada con dd puede no arrancar desde USB')"
        confirm "${YELLOW}$(t '¿Grabarla igualmente?')${NC}" || return 1
    fi
}

# Discos USB (y tarjetas SD) que se pueden borrar: "dispositivo|tamaño en bytes|descripción"
usb_candidates() {
    local name tran rm size model vendor busy p mp
    while read -r name rm size tran; do
        [ "$tran" = usb ] || { [[ "$name" == /dev/mmcblk* ]] && [ "$rm" = 1 ]; } || continue
        # El USB de Tails que se va a actualizar no se ofrece para grabar el intermedio
        [ "$name" = "${USB_EXCLUDE_DEV:-}" ] && continue
        # Nunca un disco con algo del sistema montado (raíz, /boot, /home, swap, el Live USB...)
        busy=""
        while read -r p mp; do
            case "$mp" in
                /|/boot|/boot/*|/efi|/home|/home/*|/usr|/var|/cdrom|/run/live/*|/run/archiso/*|/run/initramfs/*|\[SWAP\]) busy="$mp" ;;
            esac
        done < <(lsblk -lnpo NAME,MOUNTPOINT "$name" 2>/dev/null)
        [ -n "$busy" ] && continue
        model=$(lsblk -dno MODEL "$name" 2>/dev/null | sed 's/ *$//')
        vendor=$(lsblk -dno VENDOR "$name" 2>/dev/null | sed 's/ *$//')
        echo "$name|$size|$(lsblk -dno SIZE "$name" | tr -d ' ') ${vendor:+$vendor }${model:-USB}"
    done < <(lsblk -dnbpo NAME,RM,SIZE,TRAN 2>/dev/null)
}

# Elige el USB; si no hay, espera a que lo conectes. Deja USB_DEV, USB_DEV_SIZE, USB_DEV_DESC
usb_pick_device() {
    local min_bytes="$1" list_fn="${2:-usb_candidates}" devs=() i d choice waited=0
    mapfile -t devs < <("$list_fn")
    if [ ${#devs[@]} -eq 0 ]; then
        echo -e "\n${YELLOW}🔌 $(t 'Conecta el USB ahora... (lo detecto solo; Ctrl+C para cancelar)')${NC}"
        while [ ${#devs[@]} -eq 0 ] && [ $waited -lt 120 ]; do
            sleep 2
            waited=$((waited + 2))
            mapfile -t devs < <("$list_fn")
        done
        [ ${#devs[@]} -gt 0 ] || { log_error "$(t 'No se detectó ningún USB en 2 minutos')"; return 1; }
        sleep 2   # que el sistema termine de reconocerlo
        mapfile -t devs < <("$list_fn")
    fi
    echo -e "\n${CYAN}🔌 $(t 'USB conectados:')${NC}"
    i=1
    for d in "${devs[@]}"; do
        printf "  ${CYAN}%d)${NC} %s  ${YELLOW}%s${NC}\n" "$i" "${d%%|*}" "${d##*|}"
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    if [ ${#devs[@]} -eq 1 ]; then
        read -r -p "🔢 $(t 'Opción [1]:') " choice
        choice=${choice:-1}
    else
        read -r -p "🔢 $(t 'Opción:') " choice
    fi
    [ -z "$choice" ] || [ "$choice" = 0 ] && return 2
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#devs[@]} ]; then
        log_error "$(t 'Opción inválida: %s' "$choice")"
        return 1
    fi
    IFS='|' read -r USB_DEV USB_DEV_SIZE USB_DEV_DESC <<< "${devs[$((choice - 1))]}"
    if [ "$USB_DEV_SIZE" -lt "$min_bytes" ]; then
        log_error "$(t 'El USB es chico: tiene %s y la ISO necesita %s' "$(numfmt --to=iec "$USB_DEV_SIZE")" "$(numfmt --to=iec "$min_bytes")")"
        return 1
    fi
}

# Desmonta las particiones de un disco (el escritorio las monta solas al conectarlo)
usb_unmount_dev() {
    local part
    sync
    for part in $(lsblk -lnpo NAME "$1" | tail -n +2); do
        if findmnt -rn -S "$part" > /dev/null; then
            sudo umount "$part" 2>/dev/null || udisksctl unmount -b "$part" &> /dev/null \
                || { log_error "$(t 'No se pudo desmontar %s: cierra lo que lo esté usando' "$part")"; return 1; }
        fi
    done
}

# Opción 20: el menú se repite hasta elegir 0; si cancelas un paso (0 o una pregunta s/n), vuelves aquí
create_usb_menu() {
    local option
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "💿 $(t 'SISTEMAS Y USB: ISOs, INSTALACIÓN, VENTOY Y TAILS')")"
        echo -e "${NC}"
        echo -e "$(t 'Descarga la imagen (ISO) oficial de más de 40 sistemas, verificada, y grábala en un USB')"
        echo -e "$(t 'para instalarla o probarla en cualquier PC. También sirve para solo descargarla.')"
        echo -e "${YELLOW}⚠ $(t 'Al grabar, se borra todo lo que tenga el USB.')${NC} $(t 'El disco de tu sistema nunca aparece.')\n"
        echo -e "  ${BLUE}1)${NC} 💿 $(t 'Descargar un sistema y grabarlo en un USB')"
        echo -e "  ${BLUE}2)${NC} ⬇  $(t 'Solo descargar la imagen ISO (para grabarla después o usarla en una máquina virtual)')"
        echo -e "  ${BLUE}3)${NC} 🔥 $(t 'Grabar en un USB una ISO que ya tengo (la busco sola)')"
        echo -e "  ${BLUE}4)${NC} 🧰 $(t 'VENTOY: varios sistemas en un solo USB (live, con persistencia)')"
        echo -e "  ${BLUE}5)${NC} 🧪 $(t 'Probar que todas las descargas funcionen (no baja nada)')"
        echo -e "  ${BLUE}6)${NC} 🧅 $(t 'TAILS: instalarlo en su propio USB y mantenerlo al día')"
        echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-6):') " option
        case $option in
            1|3) submenu_run usb_burn "$option" ;;
            2) submenu_run usb_download_only ;;
            4) ventoy_menu; continue ;;
            5) submenu_run usb_test_all ;;
            6) tails_menu; continue ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}

# 20 → 2: solo descargar la ISO
usb_download_only() {
    USB_ISO="" USB_ISO_SHA=""
    usb_download_iso || return
    echo -e "\n${GREEN}✓ $(t 'Lista:') ${BOLD}$USB_ISO${NC}"
    if [[ "$USB_CHOSEN" == *"|windows|"* ]]; then
        echo -e "${CYAN}💡 $(t 'Para activar Windows hace falta una licencia (la descarga es gratis).')${NC}"
    else
        echo -e "${CYAN}💡 $(t 'Para grabarla en un USB más tarde: opción %s → 3.' "$(menu_n descargar)")${NC}"
    fi
}

# 20 → 1 (descargar y grabar) o 20 → 3 (grabar una ISO que ya tienes)
usb_burn() {
    local option="$1" USB_FOR_DD=true
    USB_ISO="" USB_ISO_SHA=""
    local rc
    if [ "$option" = 1 ]; then
        usb_download_iso
        rc=$?
        if [ $rc -eq 3 ]; then
            # Windows no se graba con dd: en su lista dice "solo descargar", así que solo se descarga
            echo -e "\n${CYAN}ℹ $(t 'Windows no se graba directo en un USB: solo se descarga.')${NC}"
            USB_FOR_DD=false USB_PRESET=$USB_CHOSEN usb_download_only
            return
        fi
        [ $rc -eq 0 ] || return $rc
    else
        usb_pick_local_iso || return
    fi

    echo -e "\n${CYAN}💿 $(t 'ISO:')${NC} $USB_ISO"
    usb_check_iso "$USB_ISO" || return 1
    # Las descargadas ya se comprobaron; las que ya tenías, ahora
    if [ "$option" = 3 ]; then
        usb_verify_local_iso "$USB_ISO" || return
    fi
    local iso_bytes
    iso_bytes=$(stat -c %s "$USB_ISO")
    usb_pick_device "$iso_bytes" || return

    # Qué se va a borrar, para que no haya dudas
    echo -e "\n${RED}${BOLD}⚠ $(t 'SE VA A BORRAR TODO ESTE USB:')${NC}"
    echo -e "   ${BOLD}$USB_DEV${NC} — $USB_DEV_DESC"
    lsblk -no NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT "$USB_DEV" 2>/dev/null | sed 's/^/     /'
    [ "$USB_DEV_SIZE" -gt $((256 * 1024 * 1024 * 1024)) ] \
        && echo -e "${YELLOW}   ⚠ $(t 'Es muy grande para ser un USB: ¿no será un disco externo con tus archivos?')${NC}"
    if tails_has_persistent "$USB_DEV"; then
        echo -e "${RED}${BOLD}   ⚠ $(t 'Tiene Tails con Almacenamiento Persistente: tus archivos cifrados de Tails se pierden.')${NC}"
        echo -e "${YELLOW}     $(t 'Para actualizar Tails sin perderlos: opción %s → 6 → 2.' "$(menu_n descargar)")${NC}"
    fi
    if [[ "$(basename "$USB_ISO")" == tails-*.img ]] && [ "$USB_DEV_SIZE" -lt 7000000000 ]; then
        echo -e "${YELLOW}   ⚠ $(t 'Tails pide un USB de 8 GB o más: en este arranca, pero no entra el Almacenamiento Persistente')${NC}"
    fi
    echo -e "\n   $(t 'Se grabará:') ${GREEN}$(basename "$USB_ISO")${NC}"
    if $AUTO_MODE; then
        log_error "$(t 'Grabar un USB siempre se confirma a mano')"
        return 1
    fi
    local answer
    read -r -p "✍ $(t 'Para confirmar escribe %s (cualquier otra cosa cancela):' "$(t 'BORRAR')") " answer
    [ "$answer" = "$(t 'BORRAR')" ] || { echo -e "${YELLOW}ℹ $(t 'Cancelado: no se tocó nada')${NC}"; return 0; }

    # Se comprueba otra vez que sea el mismo USB (por si se desconectó o cambió de nombre)
    if ! usb_candidates | grep -q "^$USB_DEV|$USB_DEV_SIZE|"; then
        log_error "$(t 'El USB cambió o se desconectó: no se grabó nada')"
        return 1
    fi
    usb_unmount_dev "$USB_DEV" || return 1

    echo -e "\n${BLUE}🔥 $(t 'Grabando (no desconectes el USB)...')${NC}"
    if ! sudo dd if="$USB_ISO" of="$USB_DEV" bs=4M status=progress oflag=direct conv=fsync; then
        log_error "$(t 'Falló la grabación: prueba con otro puerto o con otro USB')"
        return 1
    fi
    sync
    echo -e "\n${BLUE}🔍 $(t 'Comprobando que se grabó bien...')${NC}"
    if sudo cmp -n "$iso_bytes" "$USB_ISO" "$USB_DEV" > /dev/null 2>&1; then
        log_success "$(t 'USB listo y verificado')"
    else
        log_error "$(t 'La copia no coincide con la ISO: el USB puede estar dañado, prueba con otro')"
        return 1
    fi
    if command -v udisksctl &> /dev/null && udisksctl power-off -b "$USB_DEV" &> /dev/null; then
        echo -e "${GREEN}✓ $(t 'Expulsado: ya puedes sacarlo')${NC}"
    else
        echo -e "${GREEN}✓ $(t 'Ya puedes sacarlo')${NC}"
    fi
    echo -e "\n${CYAN}💡 $(t 'Para arrancar desde el USB: enchúfalo, enciende la PC y pulsa la tecla del menú de')"
    echo -e "   $(t 'arranque (suele ser F12, F11, F10, F8 o Esc según la marca) y elige el USB.')${NC}"
    [ "$(boot_menu_key)" != "$(t 'F8, F11 o F12')" ] && echo -e "${CYAN}   $(t 'En esta PC: %s.' "$(boot_menu_key --texto)")${NC}"
    echo -e "${CYAN}   $(t 'Si no aparece, desactiva "Secure Boot" o activa el arranque USB en la BIOS.')${NC}"
    [[ "$(basename "$USB_ISO")" == tails-*.img ]] && [ "${TAILS_INTERMEDIO:-false}" != true ] && tails_first_steps
    if [ -n "$USB_ISO_SHA" ] && confirm "${CYAN}$(t '¿Borrar la ISO descargada para liberar espacio?')${NC}"; then
        rm -f -- "$USB_ISO" && log_success "$(t 'ISO borrada')"
    fi
}

# ============================================================
# TAILS (https://tails.net): sistema para el anonimato que va solo en un USB
# - Tiene su propio menú (opción 6): se graba en su propio USB con la imagen .img verificada con
#   su suma y la firma de Tails. Ventoy no: Tails no lo admite (no arranca bien, sin Almacenamiento
#   Persistente ni actualizaciones), así que ni aparece en su lista
# - Se actualiza solo (al conectarse a Tor). Cuando pide hacerlo a mano, Tails no se puede
#   actualizar desde Linux directamente: hay que grabar un Tails «intermedio» en otro USB,
#   arrancar desde ese y actualizar el de siempre con Tails Cloner, que conserva el
#   Almacenamiento Persistente (https://tails.net/doc/upgrade/index.es.html)
# - Un USB de Tails tiene la partición «Tails» (el sistema) y, si lo creaste, «TailsData»
#   (el Almacenamiento Persistente, cifrado)
# ============================================================

tails_no_ventoy() {
    log_error "$(t 'Tails no se puede usar con Ventoy')"
    echo -e "   $(t 'Tails no lo admite: puede no arrancar, o arrancar sin Almacenamiento Persistente ni actualizaciones')"
    echo -e "   (https://tails.net/support/faq/index.es.html#unetbootin). Necesita su propio USB:"
    echo -e "   $(t 'opción') ${BOLD}$(t '%s → 6 → 1) Instalar Tails en un USB' "$(menu_n descargar)")${NC}."
}

# Particiones de un disco con su nombre GPT: "partición|nombre". El nombre sale de udev (lsblk) y,
# si no lo tiene (sistemas sin udev o recién conectado), se lee del propio disco con blkid
tails_part_labels() {
    local part label
    lsblk -lnpo NAME,TYPE "$1" 2>/dev/null | awk '$2 == "part" {print $1}' | while read -r part; do
        label=$(lsblk -dno PARTLABEL "$part" 2>/dev/null)
        [ -n "$label" ] || label=$(sudo blkid -p -o value -s PART_ENTRY_NAME "$part" 2>/dev/null)
        echo "$part|$label"
    done
}

# La partición del sistema Tails de un disco (vacío si no tiene Tails)
tails_part() {
    tails_part_labels "$1" | awk -F'|' '$2 == "Tails" {print $1; exit}'
}

# ¿El disco tiene el Almacenamiento Persistente de Tails?
tails_has_persistent() {
    tails_part_labels "$1" | grep -q '|TailsData$'
}

# USB conectados que tienen Tails (mismo formato que usb_candidates)
tails_candidates() {
    local dev size desc
    usb_candidates | while IFS='|' read -r dev size desc; do
        [ -n "$(tails_part "$dev")" ] && echo "$dev|$size|$desc"
    done
}

# Versión de Tails de un USB, según su menú de arranque (lo monta solo para leer si hace falta)
tails_usb_version() {
    local part mp tmp="" v
    part=$(tails_part "$1")
    [ -n "$part" ] || return 1
    mp=$(findmnt -rno TARGET -S "$part" 2>/dev/null | head -1)
    if [ -z "$mp" ]; then
        tmp=$(mktemp -d)
        if ! sudo mount -o ro "$part" "$tmp" 2>/dev/null; then
            rmdir "$tmp"
            # Sin poder montar (FAT no disponible): mtools lee el menú de arranque sin montar
            command -v mtype > /dev/null || return 1
            v=$(sudo mtype -i "$part" ::/EFI/debian/grub/grub.cfg 2>/dev/null \
                | grep -oE "menuentry 'Tails [0-9][0-9.~a-z]*" | grep -oE '[0-9][0-9.~a-z]*$' | sort -V | tail -1)
            [ -n "$v" ] && echo "$v"
            return 0
        fi
        mp=$tmp
    fi
    v=$( { grep -ohE "menuentry 'Tails [0-9][0-9.~a-z]*" "$mp/EFI/debian/grub/grub.cfg" 2>/dev/null
           grep -ohE "menu label Tails [0-9][0-9.~a-z]*" "$mp"/syslinux/live*.cfg 2>/dev/null; } \
        | grep -oE '[0-9][0-9.~a-z]*$' | sort -V | tail -1)
    if [ -n "$tmp" ]; then
        sudo umount "$tmp" 2>/dev/null
        rmdir "$tmp" 2>/dev/null
    fi
    [ -n "$v" ] && echo "$v"
}

# Última versión publicada de Tails (de su API oficial)
tails_latest_version() {
    usb_get "${ORIGEN[tails.url]}" | tr -d ' \n\t' | grep -oE '"version":"[0-9][^"]*"' | cut -d'"' -f4 | sort -V | tail -1
}

# La línea de USB_DISTROS de una clave
usb_entry_by_key() {
    local e
    for e in "${USB_DISTROS[@]}"; do
        [ "${e%%|*}" = "$1" ] && { echo "$e"; return 0; }
    done
    return 1
}

tails_first_steps() {
    echo -e "\n${CYAN}🧅 $(t 'Primeros pasos con Tails:')${NC}"
    echo -e "   • $(t 'Al arrancar, en la pantalla de bienvenida eliges idioma y teclado, y pulsas «Iniciar Tails».')"
    echo -e "   • $(t 'Sin Almacenamiento Persistente, al apagar se borra todo. Para guardar archivos y ajustes (cifrados),')"
    echo -e "     $(t 'activa «Crear Almacenamiento Persistente» en esa misma pantalla, o después en')"
    echo -e "     $(t 'Aplicaciones ▸ Tails ▸ Almacenamiento Persistente.')"
    echo -e "   • $(t 'Se actualiza solo: al conectarse a Tor avisa si hay una versión nueva.')"
    echo -e "   • $(t 'Guía oficial en castellano:') ${BOLD}https://tails.net/doc/index.$([ "$UT_LANG" = es ] && echo es || echo en).html${NC}"
}

# Pasos oficiales para actualizar el Tails de siempre desde el intermedio (con Tails Cloner)
tails_clone_steps() {
    echo -e "\n${CYAN}${BOLD}📋 $(t 'Ahora actualiza tu Tails sin perder tus datos')${NC} ($(t 'pasos oficiales de Tails):')"
    echo -e "   $(t '1. Apaga la PC y arranca desde el USB') ${BOLD}$(t 'nuevo')${NC} ($(t 'el intermedio).')"
    echo -e "   $(t '2. En la pantalla de bienvenida pulsa «Iniciar Tails» (no hace falta conectarse a internet).')"
    echo -e "   $(t '3. Conecta también tu USB de Tails de siempre%s.' "${1:+ ($1)}")"
    echo -e "   $(t '4. Abre') ${BOLD}$(t 'Aplicaciones ▸ Tails ▸ Tails Cloner')${NC}."
    echo -e "   $(t '5. En el USB de destino (Target USB stick) elige tu Tails de siempre y pulsa') ${BOLD}$(t 'Actualizar')${NC}"
    echo -e "      $([ "$UT_LANG" = es ] && echo '(Upgrade). ')${YELLOW}$(t 'No marques «Clonar el Almacenamiento Persistente actual»: con eso solo se')"
    echo -e "      $(t 'puede reinstalar, y se borran tus datos.')${NC}"
    echo -e "   $(t '6. Cuando termine, arranca desde tu Tails de siempre: ya está al día, con tus datos.')"
    echo -e "   $(t 'El intermedio después lo puedes borrar o guardar para la próxima vez.')"
    echo -e "   $(t 'Guía oficial:') ${BOLD}https://tails.net/doc/upgrade/clone/index.$([ "$UT_LANG" = es ] && echo es || echo en).html${NC}"
}

# 20 → 6: el menú de Tails, con su propio proceso de instalación
tails_menu() {
    local option entry
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "🧅 $(t 'TAILS: INSTALARLO EN UN USB Y MANTENERLO AL DÍA')")"
        echo -e "${NC}"
        echo -e "$(t 'Tails es un sistema para el anonimato: todo lo que sale a internet pasa por Tor y, al apagar,')"
        echo -e "$(t 'no queda nada en la PC.') ${BOLD}$(t 'No se instala en el disco')${NC}: $(t 'va en su propio USB y se arranca desde ahí.')"
        echo -e "${YELLOW}⚠ $(t 'Necesita un USB solo para Tails, de 8 GB o más (se borra). No funciona con Ventoy.')${NC}\n"
        echo -e "  ${BLUE}1)${NC} 💿 $(t 'Instalar Tails en un USB (descarga oficial, verificada con la firma de Tails)')"
        echo -e "  ${BLUE}2)${NC} 🔄 $(t 'Ver si tu USB con Tails está al día y actualizarlo')"
        echo -e "  ${BLUE}3)${NC} ⬇  $(t 'Descargar la ISO de Tails (para una máquina virtual o un DVD)')"
        echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-3):') " option
        case $option in
            1) entry=$(usb_entry_by_key tails) && USB_PRESET=$entry submenu_run usb_burn 1 ;;
            2) submenu_run tails_update ;;
            3) entry=$(usb_entry_by_key tails-iso) && USB_PRESET=$entry submenu_run usb_download_only ;;
            *) return 0 ;;
        esac
        menu_pause
    done
}

# 20 → 6 → 2: qué versión tiene un USB con Tails y cómo actualizarlo
tails_update() {
    local latest inst entry choice primary primary_desc rc
    echo -e "\n${BLUE}${BOLD}🧅 $(t 'Actualizar un USB con Tails')${NC}\n"
    echo -e "$(t 'Tails se actualiza automáticamente al conectarse a Tor, sin tocar el Almacenamiento Persistente.')"
    echo -e "$(t 'Esta opción comprueba la versión de tu USB y, si hace falta una actualización manual, prepara')"
    echo -e "$(t 'lo necesario.')\n"
    echo -e "${BLUE}🔍 $(t 'Buscando la última versión de Tails...')${NC}"
    latest=$(tails_latest_version)
    if [ -z "$latest" ]; then
        log_error "$(t 'No se pudo saber cuál es la última versión de Tails (¿sin internet?)')"
        return 1
    fi
    echo -e "   $(t 'Última versión:') ${GREEN}$(t 'Tails %s' "$latest")${NC}"
    echo -e "\n${CYAN}$(t 'Conecta tu USB con Tails.')${NC}"
    usb_pick_device 0 tails_candidates || return
    primary=$USB_DEV
    primary_desc="$USB_DEV, $USB_DEV_DESC"
    # Para los pasos dentro de Tails: el nombre /dev/... puede cambiar allá, la marca y el tamaño no
    local USB_DEV_DESC_TAILS=$USB_DEV_DESC
    inst=$(tails_usb_version "$primary")
    echo -e "\n   $(t 'USB:') ${BOLD}$primary_desc${NC}"
    echo -e "   $(t 'Tiene:')    ${BOLD}$(t 'Tails %s' "${inst:-(no pude leer la versión)}")${NC}"
    if tails_has_persistent "$primary"; then
        echo -e "   $(t 'Con Almacenamiento Persistente (cifrado):') ${GREEN}$(t 'se conserva al actualizar con Tails Cloner')${NC}"
    else
        echo -e "   $(t 'Sin Almacenamiento Persistente')"
    fi
    if [ -n "$inst" ] && [ "$(printf '%s\n%s\n' "$inst" "$latest" | sort -V | tail -1)" = "$inst" ]; then
        log_success "$(t 'Está al día')"
        return 0
    fi
    [ -n "$inst" ] && log_warning "$(t 'Hay una versión nueva: Tails %s → %s' "$inst" "$latest")"
    echo -e "\n$(t 'Para actualizarlo automáticamente, arráncalo y conéctate a Tor.')"
    echo -e "$(t 'Si Tails indica que la actualización debe ser manual, o la automática falló, hace falta un')"
    echo -e "${BOLD}$(t 'segundo USB')${NC} ($(t '8 GB o más; se borra) para grabar un Tails «intermedio» y actualizar el tuyo desde ahí.')\n"
    echo -e "  ${CYAN}1)${NC} $(t 'Grabar el Tails intermedio en otro USB (recomendado: tus datos de Tails se conservan)')"
    echo -e "  ${CYAN}2)${NC} $(t 'Reinstalar este USB desde cero') ${RED}($(t 'BORRA el Almacenamiento Persistente)')${NC}"
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
    entry=$(usb_entry_by_key tails) || return 1
    case $choice in
        1)
            echo -e "\n${CYAN}ℹ $(t 'Deja conectado tu Tails y conecta el otro USB: el tuyo no aparece en la lista, así no se borra.')${NC}"
            USB_EXCLUDE_DEV=$primary USB_PRESET=$entry TAILS_INTERMEDIO=true usb_burn 1
            rc=$?
            [ $rc -eq 0 ] || return $rc
            tails_clone_steps "$USB_DEV_DESC_TAILS" ;;
        2)
            USB_PRESET=$entry usb_burn 1 ;;
        *) return 2 ;;
    esac
}

# ============================================================
# VENTOY: varios sistemas en un solo USB (opción 20 → 4)
# Ventoy (https://www.ventoy.net, GPL-3.0, de longpanda) se baja de su proyecto oficial en
# SourceForge y se comprueba con su sha256.txt. El USB lo elige este script con las
# mismas protecciones que la grabación con dd; después se usan las herramientas de Ventoy
# (Ventoy2Disk.sh y CreatePersistentImg.sh). Lo que suma el script:
# - Bajar las ISO de la misma lista de sistemas directo al USB, verificadas, con su
#   suma al lado para comprobarlas después sin internet
# - Nombres claros en el menú de arranque y persistencia (ventoy/ventoy.json)
# - Ver, comprobar y quitar las ISO del USB
# ============================================================
VENTOY_DIR=/var/cache/linux-ultimate-tools

# Deja en VENTOY_TOOL la carpeta del paquete oficial de Ventoy (lo baja y lo comprueba si hace falta)
ventoy_get_tool() {
    local rel ver base sums h tmp
    echo -e "${BLUE}🔍 $(t 'Buscando la última versión de Ventoy...')${NC}"
    rel=$(usb_get "${ORIGEN[ventoy.rss]}" \
        | grep -oE 'https://sourceforge\.net/projects/ventoy/files/v[0-9.]+/ventoy-[0-9.]+-linux\.tar\.gz/download' \
        | sed -E 's#^https://sourceforge\.net/projects/ventoy/files/##; s#/download$##' \
        | usb_sorted 'ventoy-[0-9.]+-linux\.tar\.gz' | tail -1)
    if [ -z "$rel" ]; then
        # Sin conexión: la última que ya se haya bajado antes
        VENTOY_TOOL=$(ls -d "$VENTOY_DIR"/ventoy-*/ 2>/dev/null | sort -V | tail -1)
        VENTOY_TOOL=${VENTOY_TOOL%/}
        if [ -n "$VENTOY_TOOL" ] && [ -f "$VENTOY_TOOL/Ventoy2Disk.sh" ]; then
            log_warning "$(t 'Sin conexión: se usa Ventoy %s, que ya estaba bajado' "$(cat "$VENTOY_TOOL/ventoy/version" 2>/dev/null)")"
            return 0
        fi
        log_error "$(t 'No se pudo consultar Ventoy en SourceForge (¿hay internet?)')"
        return 1
    fi
    ver=${rel%%/*}
    ver=${ver#v}
    VENTOY_TOOL="$VENTOY_DIR/ventoy-$ver"
    if [ -f "$VENTOY_TOOL/Ventoy2Disk.sh" ]; then
        echo -e "   $(t 'Ventoy') ${GREEN}$ver${NC} ($(t 'ya bajado)')"
        return 0
    fi
    base=$(origen ventoy.descarga ver="$ver") || return 1
    tmp=$(mktemp -d)
    echo -e "${BLUE}⬇ $(t 'Descargando Ventoy %s (oficial)...' "$ver")${NC}"
    if ! curl -fL --progress-bar -o "$tmp/ventoy.tar.gz" "$base/ventoy-$ver-linux.tar.gz" \
        || ! sums=$(usb_get "$base/sha256.txt"); then
        rm -rf -- "$tmp"
        log_error "$(t 'No se pudo descargar Ventoy')"
        return 1
    fi
    h=$(usb_sum_lookup "$sums" "ventoy-$ver-linux.tar.gz")
    if [ -z "$h" ] || [ "$(sha256sum "$tmp/ventoy.tar.gz" | awk '{print $1}')" != "${h,,}" ]; then
        rm -rf -- "$tmp"
        log_error "$(t 'Ventoy no coincide con su suma oficial: no se usa')"
        return 1
    fi
    if ! sudo mkdir -p "$VENTOY_DIR" || ! sudo tar -xzf "$tmp/ventoy.tar.gz" -C "$VENTOY_DIR" \
        || ! [ -f "$VENTOY_TOOL/Ventoy2Disk.sh" ]; then
        rm -rf -- "$tmp"
        log_error "$(t 'No se pudo descomprimir Ventoy en %s' "$VENTOY_DIR")"
        return 1
    fi
    rm -rf -- "$tmp"
    log_success "$(t 'Ventoy %s descargado y verificado (SHA-256 oficial)' "$ver")"
}

# ¿Está este programa del sistema? (en Debian, /usr/sbin no está en el PATH de los usuarios)
ventoy_has() {
    local d
    for d in /usr/sbin /sbin /usr/bin /bin; do
        [ -x "$d/$1" ] && return 0
    done
    return 1
}

# Ventoy necesita fdisk (o parted) para las particiones y mkfs.vfat (dosfstools) para la de arranque
ventoy_need_partitioner() {
    local pkgs=() names=()
    { ventoy_has fdisk || ventoy_has parted; } || { names+=(fdisk); pkgs+=(fdisk); }
    ventoy_has mkfs.vfat || { names+=(mkfs.vfat); pkgs+=(dosfstools); }
    [ ${#pkgs[@]} -eq 0 ] && return 0
    log_warning "$(t 'Ventoy necesita %s para preparar el USB y no está instalado' "${names[*]}")"
    confirm "${CYAN}$(t '¿Instalar %s?' "${pkgs[*]}")${NC}" || return 1
    if command -v apt-get &> /dev/null; then
        run "No se pudo instalar ${pkgs[*]}" sudo apt-get install -y "${pkgs[@]}"
    elif command -v pacman &> /dev/null; then
        # En Arch fdisk viene en util-linux
        run "No se pudo instalar ${pkgs[*]}" sudo pacman -S --needed --noconfirm "${pkgs[@]/#fdisk/util-linux}"
    elif command -v dnf &> /dev/null; then
        run "No se pudo instalar ${pkgs[*]}" sudo dnf install -y "${pkgs[@]/#fdisk/util-linux}"
    elif command -v zypper &> /dev/null; then
        run "No se pudo instalar ${pkgs[*]}" sudo zypper --non-interactive install "${pkgs[@]}"
    else
        log_error "$(t 'Instala %s con el gestor de paquetes de tu sistema' "${pkgs[*]}")"
        return 1
    fi
}

# Etiqueta de una partición (lsblk; si udev no la conoce, blkid)
ventoy_part_label() {
    local l
    l=$(lsblk -dno LABEL "$1" 2>/dev/null | sed 's/ *$//')
    [ -n "$l" ] || l=$(blkid -o value -s LABEL "$1" 2>/dev/null)
    echo "$l"
}

# Partición del disco con esa etiqueta
ventoy_find_part() {
    local p
    for p in $(lsblk -lnpo NAME "$1" 2>/dev/null | tail -n +2); do
        [ "$(ventoy_part_label "$p")" = "$2" ] && { echo "$p"; return 0; }
    done
    return 1
}

# Corre una herramienta de Ventoy desde su carpeta (así lo pide Ventoy)
ventoy_run() {
    local tool="$1"
    shift
    ( cd "$VENTOY_TOOL" && sudo bash "./$tool" "$@" )
}

# USB que ya tienen Ventoy (mismo formato que usb_candidates)
ventoy_candidates() {
    local d
    while IFS= read -r d; do
        ventoy_find_part "${d%%|*}" Ventoy > /dev/null && ventoy_find_part "${d%%|*}" VTOYEFI > /dev/null && echo "$d"
    done < <(usb_candidates)
}

# Elige un USB con Ventoy y monta su partición de datos; deja USB_DEV y VENTOY_MNT
ventoy_pick_and_mount() {
    local part
    if [ -z "$(ventoy_candidates)" ] && [ -n "$(usb_candidates)" ]; then
        log_error "$(t 'Ningún USB conectado tiene Ventoy: instálalo primero (opción 1 de este menú)')"
        return 1
    fi
    echo -e "\n${CYAN}$(t 'USB con Ventoy:')${NC}"
    usb_pick_device 0 ventoy_candidates || return
    part=$(ventoy_find_part "$USB_DEV" Ventoy)
    VENTOY_MNT=$(findmnt -rno TARGET -S "$part" 2>/dev/null | head -1)
    if [ -z "$VENTOY_MNT" ]; then
        udisksctl mount -b "$part" --no-user-interaction &> /dev/null
        VENTOY_MNT=$(findmnt -rno TARGET -S "$part" 2>/dev/null | head -1)
    fi
    if [ -z "$VENTOY_MNT" ]; then
        # Sin escritorio que lo monte: a mano (si el kernel no trae exFAT, con exfat-fuse)
        sudo mkdir -p /mnt/ventoy-ultimate-tools
        if sudo mount -o "uid=$(id -u),gid=$(id -g)" "$part" /mnt/ventoy-ultimate-tools 2>/dev/null \
            || { ventoy_has mount.exfat-fuse && sudo mount.exfat-fuse -o "uid=$(id -u),gid=$(id -g)" "$part" /mnt/ventoy-ultimate-tools; }; then
            VENTOY_MNT=/mnt/ventoy-ultimate-tools
        fi
    fi
    [ -n "$VENTOY_MNT" ] || { log_error "$(t 'No se pudo abrir la partición de Ventoy (%s)' "$part")"; return 1; }
    [ -w "$VENTOY_MNT" ] || { log_error "$(t 'No se puede escribir en el USB (%s): ¿está protegido contra escritura?' "$VENTOY_MNT")"; return 1; }
    echo -e "   Abierto en ${CYAN}$VENTOY_MNT${NC} · libre: ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC}"
}

# Imágenes que Ventoy puede arrancar, con la ruta relativa al USB
ventoy_list_images() {
    ( cd "$VENTOY_MNT" && find . -path ./ventoy -prune -o -path ./persistence -prune -o -type f \
        \( -iname '*.iso' -o -iname '*.img' -o -iname '*.wim' -o -iname '*.vhd' -o -iname '*.vhdx' -o -iname '*.efi' \) \
        -print 2>/dev/null | sed 's#^\.##' | sort )
}

# ventoy/ventoy.json con nombres claros (menu_alias) y persistencia, a partir de la lista propia del
# script (ventoy/linux-ultimate-tools.conf). Si tienes un ventoy.json hecho a mano, no se toca
ventoy_write_json() {
    local conf="$VENTOY_MNT/ventoy/linux-ultimate-tools.conf" json="$VENTOY_MNT/ventoy/ventoy.json"
    local mine="$VENTOY_MNT/ventoy/.ventoy.json.linux-ultimate-tools" kind img val sep aliases="" pers="" out
    mkdir -p "$VENTOY_MNT/ventoy"
    if [ -f "$json" ] && ! cmp -s "$json" "$mine"; then
        log_warning "$(t 'El USB tiene un ventoy.json propio: no lo cambio (los nombres y la persistencia quedan sin configurar)')"
        return 1
    fi
    [ -f "$conf" ] || touch "$conf"
    while IFS='|' read -r kind img val; do
        [ -f "$VENTOY_MNT$img" ] || continue
        [ "$kind" = persist ] && ! [ -f "$VENTOY_MNT$val" ] && continue
        img=${img//\\/\\\\}; img=${img//\"/\\\"}
        val=${val//\\/\\\\}; val=${val//\"/\\\"}
        case $kind in
            alias) aliases+="${aliases:+,}"$'\n'"        { \"image\": \"$img\", \"alias\": \"$val\" }" ;;
            persist) pers+="${pers:+,}"$'\n'"        { \"image\": \"$img\", \"backend\": \"$val\" }" ;;
        esac
    done < "$conf"
    out="{"
    sep=""
    [ -n "$aliases" ] && { out+=$'\n'"    \"menu_alias\": [$aliases"$'\n'"    ]"; sep=","; }
    [ -n "$pers" ] && out+="$sep"$'\n'"    \"persistence\": [$pers"$'\n'"    ]"
    out+=$'\n'"}"
    if [ -z "$aliases$pers" ]; then
        rm -f -- "$json" "$mine"
        return 0
    fi
    printf '%s\n' "$out" > "$json" && cp "$json" "$mine"
}

# Agrega o cambia una línea "tipo|imagen|valor" de la lista propia
ventoy_conf_set() {
    local conf="$VENTOY_MNT/ventoy/linux-ultimate-tools.conf" kind="$1" img="$2" val="$3"
    mkdir -p "$VENTOY_MNT/ventoy"
    touch "$conf"
    grep -vF -- "$kind|$img|" "$conf" > "$conf.tmp" 2>/dev/null
    [ -n "$val" ] && printf '%s|%s|%s\n' "$kind" "$img" "$val" >> "$conf.tmp"
    mv -f -- "$conf.tmp" "$conf"
}

# Nombre claro para el menú de Ventoy: el del sistema y su versión ("Ubuntu 26.04.1")
ventoy_alias_for() {
    local name="$1" file="$2" ver
    name=${name%%, última LTS}
    name=${name%% (*}
    ver=$(grep -oE '[0-9]+(\.[0-9]+)+|[0-9]{6,}' <<< "$file" | head -1)
    echo "$name${ver:+ $ver}"
}

# 1. Instalar Ventoy en un USB (lo borra)
ventoy_install() {
    local style answer opts=() info
    if $AUTO_MODE; then
        log_error "$(t 'Instalar Ventoy borra un USB: siempre se confirma a mano')"
        return 1
    fi
    ventoy_need_partitioner || return 1
    ventoy_get_tool || return 1
    usb_pick_device $((1024 * 1024 * 1024)) || return
    if ventoy_candidates | grep -q "^$USB_DEV|"; then
        echo -e "${YELLOW}ℹ $(t 'Este USB ya tiene Ventoy. Para actualizarlo sin borrar las ISO usa la opción 5.')${NC}"
    fi
    echo -e "\n${CYAN}$(t 'Tipo de partición:')${NC}"
    echo -e "  ${CYAN}1)${NC} $(t 'MBR (recomendado: arranca en PCs viejas y nuevas)')"
    echo -e "  ${CYAN}2)${NC} $(t 'GPT (solo PCs nuevas con UEFI)')"
    read -r -p "🔢 $(t 'Opción [1]:') " style
    case ${style:-1} in
        1) ;;
        2) opts+=(-g) ;;
        *) return 1 ;;
    esac
    if confirm "${CYAN}$(t '¿Activar la compatibilidad con Secure Boot? (recomendado)')${NC}"; then
        opts+=(-s)
    else
        opts+=(-S)
    fi
    echo -e "\n${RED}${BOLD}⚠ $(t 'SE VA A BORRAR TODO ESTE USB:')${NC}"
    echo -e "   ${BOLD}$USB_DEV${NC} — $USB_DEV_DESC"
    lsblk -no NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT "$USB_DEV" 2>/dev/null | sed 's/^/     /'
    [ "$USB_DEV_SIZE" -gt $((256 * 1024 * 1024 * 1024)) ] \
        && echo -e "${YELLOW}   ⚠ $(t 'Es muy grande para ser un USB: ¿no será un disco externo con tus archivos?')${NC}"
    read -r -p "✍ $(t 'Para confirmar escribe %s (cualquier otra cosa cancela):' "$(t 'BORRAR')") " answer
    [ "$answer" = "$(t 'BORRAR')" ] || { echo -e "${YELLOW}ℹ $(t 'Cancelado: no se tocó nada')${NC}"; return 0; }
    if ! usb_candidates | grep -q "^$USB_DEV|$USB_DEV_SIZE|"; then
        log_error "$(t 'El USB cambió o se desconectó: no se tocó nada')"
        return 1
    fi
    usb_unmount_dev "$USB_DEV" || return 1
    echo -e "\n${BLUE}🧰 $(t 'Instalando Ventoy (no desconectes el USB)...')${NC}"
    # Ventoy pregunta dos veces "Continue? (y/n)": ya se confirmó arriba con BORRAR
    printf 'y\ny\n' | ventoy_run Ventoy2Disk.sh -I "${opts[@]}" "$USB_DEV" | grep -v '^$' | sed 's/^/   /'
    sleep 3
    info=$(ventoy_run Ventoy2Disk.sh -l "$USB_DEV" 2>/dev/null)
    if ! grep -q 'Ventoy Version in Disk' <<< "$info"; then
        log_error "$(t 'Ventoy no quedó instalado (detalles en %s/log.txt)' "$VENTOY_TOOL")"
        return 1
    fi
    log_success "Ventoy instalado: $(grep 'Ventoy Version in Disk' <<< "$info" | cut -d: -f2 | tr -d ' ')"
    if [[ " ${opts[*]} " == *" -s "* ]]; then
        echo -e "${CYAN}💡 $(t 'Con Secure Boot, la primera vez que arranques aparece una pantalla azul (MokManager):')"
        echo -e "   $(t 'elige "Enroll key from disk" → VTOYEFI → ENROLL_THIS_KEY_IN_MOKMANAGER.cer → Continue → Yes,')"
        echo -e "   $(t 'y reinicia. Se hace una sola vez por PC.')${NC}"
    fi
    sleep 2
    confirm "${CYAN}$(t '¿Agregar sistemas al USB ahora?')${NC}" && ventoy_add
    return 0
}

# Ventoy → Agregar → 1: baja un sistema de la lista directo al USB, con su nombre en el menú
ventoy_add_download() {
    local img
    usb_download_iso "$VENTOY_MNT/iso" || return
    img=${USB_ISO#"$VENTOY_MNT"}
    ventoy_conf_set alias "$img" "$(ventoy_alias_for "$USB_CHOSEN_NAME" "$USB_ISO_FILE")"
    ventoy_write_json
    sync
    log_success "$(t 'Agregado: %s' "$(basename "$USB_ISO")")"
}

# Ventoy → Agregar → 2: copia una ISO que ya tienes, comprobada antes y después de copiar
ventoy_add_copy() {
    local src dest need free
    USB_ISO=""
    USB_HIDE_TAILS=true usb_pick_local_iso || return
    src=$USB_ISO
    [[ "$(basename "$src")" == [Tt]ails-* ]] && { tails_no_ventoy; return 1; }
    case $(realpath "$src") in
        "$(realpath "$VENTOY_MNT")"/*) log_warning "$(t 'Esa ISO ya está en el USB')"; return 1 ;;
    esac
    usb_verify_local_iso "$src" || return
    dest="$VENTOY_MNT/iso/$(basename "$src")"
    need=$(stat -c %s "$src")
    free=$(df -PB1 "$VENTOY_MNT" | awk 'NR == 2 {print $4}')
    if [ "$need" -gt "$free" ]; then
        log_error "$(t 'No entra: la ISO ocupa %s y quedan %s' "$(numfmt --to=iec "$need")" "$(numfmt --to=iec "$free")")"
        return 1
    fi
    echo -e "${BLUE}📁 $(t 'Copiando al USB...')${NC}"
    if ! dd if="$src" of="$dest" bs=4M status=progress conv=fsync \
        || ! { echo -e "${BLUE}🔍 $(t 'Comprobando la copia...')${NC}"; cmp -s "$src" "$dest"; }; then
        rm -f -- "$dest"
        log_error "$(t 'La copia no salió bien (¿USB lleno o dañado?): se borró')"
        return 1
    fi
    usb_write_sum_file "$dest" "$USB_VERIFIED_SUM"
    ventoy_conf_set alias "${dest#"$VENTOY_MNT"}" "$(ventoy_alias_for "$(ventoy_guess_name "$dest")" "$(basename "$dest")")"
    ventoy_write_json
    sync
    log_success "$(t 'Copiada y comprobada: %s' "$(basename "$dest")")"
}

# 2. Agregar sistemas: descargarlos directo al USB o copiar ISOs que ya tienes
ventoy_add() {
    local option
    ventoy_pick_and_mount || return
    mkdir -p "$VENTOY_MNT/iso"
    while true; do
        echo -e "\n${CYAN}➕ Agregar al USB con Ventoy${NC} (libre: ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC})"
        echo -e "  ${CYAN}1)${NC} ⬇ $(t 'Descargar un sistema directo al USB (la misma lista de la opción %s, verificada)' "$(menu_n descargar)")"
        echo -e "  ${CYAN}2)${NC} 📁 $(t 'Copiar una ISO que ya tengo (se comprueba antes y después de copiar)')"
        echo -e "  ${CYAN}0)${NC} $(t 'Terminar')"
        read -r -p "🔢 $(t 'Opción:') " option
        case $option in
            1) submenu_run ventoy_add_download ;;
            2) submenu_run ventoy_add_copy ;;
            0|"") break ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}" ;;
        esac
    done
    sync
    echo -e "${CYAN}💡 $(t 'Al arrancar desde el USB, Ventoy muestra un menú con todos los sistemas.')${NC}"
}

# Nombre del sistema de una ISO, si es de la lista (si no, el nombre del archivo)
ventoy_guess_name() {
    local name entry pattern dname
    name=$(basename "$1")
    for entry in "${USB_DISTROS[@]}"; do
        [[ "$entry" == "#"* ]] && continue
        pattern=$(usb_entry_pattern "$entry")
        if [[ "$name" =~ ^${pattern}$ ]]; then
            IFS='|' read -r _ dname _ <<< "$entry"
            echo "$dname"
            return
        fi
    done
    echo "${name%.*}"
}

# Quita una imagen del USB con Ventoy, con su suma, su nombre en el menú y (si quieres) su persistencia
ventoy_remove_image() {
    local img="$1" f
    confirm "${YELLOW}$(t '¿Quitar %s del USB?' "$img")${NC}" || return 2
    rm -f -- "$VENTOY_MNT$img"
    for f in "$VENTOY_MNT$img".sha256 "$VENTOY_MNT$img".sha512 "$VENTOY_MNT$img".md5; do
        rm -f -- "$f"
    done
    f=$(grep "^persist|$img|" "$VENTOY_MNT/ventoy/linux-ultimate-tools.conf" 2>/dev/null | cut -d'|' -f3)
    if [ -n "$f" ] && [ -f "$VENTOY_MNT$f" ] && confirm "${YELLOW}$(t '¿Borrar también sus cambios guardados (persistencia, %s)?' "$(du -h "$VENTOY_MNT$f" | cut -f1)")${NC}"; then
        rm -f -- "$VENTOY_MNT$f"
    fi
    ventoy_conf_set alias "$img" ""
    ventoy_conf_set persist "$img" ""
    ventoy_write_json
    sync
    log_success "$(t 'Quitada: %s' "$img")"
}

# 3. Ver, comprobar y quitar las imágenes del USB
ventoy_manage() {
    local imgs=() i img choice expected got ok bad unknown f
    ventoy_pick_and_mount || return
    while true; do
        mapfile -t imgs < <(ventoy_list_images)
        echo -e "\n${CYAN}💿 $(t 'Sistemas en el USB:')${NC}"
        if [ ${#imgs[@]} -eq 0 ]; then
            echo -e "   ${YELLOW}($(t 'ninguno todavía: agrégalos con la opción 2)')${NC}"
        fi
        i=1
        for img in "${imgs[@]}"; do
            printf "  ${CYAN}%2d)${NC} %s  ${YELLOW}(%s)${NC}%s\n" "$i" "$img" "$(du -h "$VENTOY_MNT$img" | cut -f1)" \
                "$(grep -q "^persist|$img|" "$VENTOY_MNT/ventoy/linux-ultimate-tools.conf" 2>/dev/null && echo "  💾 $(t 'con persistencia')")"
            i=$((i + 1))
        done
        echo -e "   Libre: ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC}"
        echo -e "\n  ${CYAN}$(t 'c)')${NC} $(t 'Comprobar que todas estén enteras (con su suma oficial)')"
        echo -e "  ${CYAN}$(t 'q)')${NC} $(t 'Quitar una')"
        echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
        read -r -p "🔢 $(t 'Opción:') " choice
        case $choice in
            c|C)
                ok=0 bad=0 unknown=0
                for img in "${imgs[@]}"; do
                    echo -e "\n   ${BOLD}$img${NC}"
                    if ! usb_known_sum "$VENTOY_MNT$img"; then
                        echo -e "   ${YELLOW}? $(t 'Sin suma conocida: no se puede comprobar')${NC}"
                        unknown=$((unknown + 1))
                        continue
                    fi
                    expected=$USB_KNOWN_SUM
                    got=$(usb_hash_of "$VENTOY_MNT$img" ${#expected})
                    if [ "${got,,}" = "${expected,,}" ]; then
                        echo -e "   ${GREEN}✓ $(t 'Entera')${NC} ($USB_SUM_SRC)"
                        ok=$((ok + 1))
                    else
                        echo -e "   ${RED}✗ $(t 'DAÑADA: no coincide con la suma oficial (%s). Quítala y vuelve a agregarla' "$USB_SUM_SRC")${NC}"
                        bad=$((bad + 1))
                    fi
                done
                echo -e "\n   $(t 'Enteras:') ${GREEN}$ok${NC} · $(t 'dañadas:') ${RED}$bad${NC} · $(t 'sin suma:') ${YELLOW}$unknown${NC}" ;;
            q|Q)
                read -r -p "🔢 $(t '¿Cuál quitar? (número, 0 = volver):') " i
                [[ "$i" =~ ^[0-9]+$ ]] && [ "$i" -ge 1 ] && [ "$i" -le ${#imgs[@]} ] || continue
                submenu_run ventoy_remove_image "${imgs[$((i - 1))]}" ;;
            *) return 0 ;;
        esac
    done
}

# Tipo de persistencia que entiende un sistema live (vacío si no se conoce)
#   casper (Ubuntu y derivadas): etiqueta casper-rw; live-boot (Debian y derivadas): persistence
ventoy_persistence_kind() {
    case $(basename "$1") in
        ubuntu-*|kubuntu-*|xubuntu-*|lubuntu-*|ubuntu-mate-*|ubuntu-budgie-*|linuxmint-*|Zorin-OS-*|pop-os_*|neon-*) echo casper ;;
        debian-live-*|lmde-*|kali-linux-*-live-*) echo live-boot ;;
    esac
}

# 4. Persistencia: que el live guarde los cambios (programas, archivos, ajustes) entre reinicios
ventoy_persistence() {
    local imgs=() cands=() img i choice kind size free dat label opts
    ventoy_get_tool || return 1
    ventoy_pick_and_mount || return
    mapfile -t imgs < <(ventoy_list_images)
    for img in "${imgs[@]}"; do
        [ -n "$(ventoy_persistence_kind "$img")" ] && cands+=("$img")
    done
    if [ ${#cands[@]} -eq 0 ]; then
        log_warning "$(t 'Ninguna ISO del USB admite persistencia con Ventoy de forma sencilla')"
        echo -e "   $(t 'Funciona con Ubuntu y sus sabores, Linux Mint, Zorin, Pop!_OS, KDE neon, Debian live, LMDE y Kali live.')"
        return 1
    fi
    echo -e "\n${CYAN}💾 $(t '¿A cuál le guardo los cambios?')${NC}"
    i=1
    for img in "${cands[@]}"; do
        printf "  ${CYAN}%d)${NC} %s\n" "$i" "$img"
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#cands[@]} ] || return 1
    img=${cands[$((choice - 1))]}
    kind=$(ventoy_persistence_kind "$img")
    dat="/persistence/$(basename "${img%.*}").dat"
    if [ -f "$VENTOY_MNT$dat" ]; then
        log_warning "$(t 'Ya tiene persistencia (%s): para cambiar el tamaño, quítala con la opción 3 y vuelve a crearla' "$(du -h "$VENTOY_MNT$dat" | cut -f1)")"
        return 1
    fi
    free=$(( $(df -PB1 "$VENTOY_MNT" | awk 'NR == 2 {print $4}') / 1048576 ))
    echo -e "\n${CYAN}$(t 'Tamaño para los cambios')${NC} ($(t 'libre: %s MB):' "${free}")"
    echo -e "  ${CYAN}1)${NC} $(t '2 GB')   ${CYAN}2)${NC} $(t '4 GB')   ${CYAN}3)${NC} $(t '8 GB')   ${CYAN}4)${NC} $(t '16 GB')"
    read -r -p "🔢 $(t 'Opción [2]:') " choice
    case ${choice:-2} in
        1) size=2048 ;; 2) size=4096 ;; 3) size=8192 ;; 4) size=16384 ;; *) return 1 ;;
    esac
    if [ "$size" -gt $((free - 100)) ]; then
        log_error "$(t 'No entra: necesita %s MB y quedan %s MB' "${size}" "${free}")"
        return 1
    fi
    if [ "$kind" = casper ]; then
        label=casper-rw opts=()
    else
        label=persistence opts=(-c persistence.conf)
    fi
    mkdir -p "$VENTOY_MNT/persistence"
    echo -e "${BLUE}💾 $(t 'Creando el archivo de persistencia (%s MB, puede tardar unos minutos)...' "${size}")${NC}"
    if ! ventoy_run CreatePersistentImg.sh -s "$size" -t ext4 -l "$label" "${opts[@]}" -o "$VENTOY_MNT$dat" > /dev/null \
        || ! [ -f "$VENTOY_MNT$dat" ]; then
        rm -f -- "$VENTOY_MNT$dat"
        log_error "$(t 'No se pudo crear la persistencia')"
        return 1
    fi
    sync
    ventoy_conf_set persist "$img" "$dat"
    if ventoy_write_json; then
        log_success "$(t 'Listo: %s guardará los cambios en %s' "$img" "$dat")"
        echo -e "${CYAN}💡 $(t 'Al arrancar, Ventoy pregunta si usar la persistencia: elige %s.' "$(basename "$dat")")${NC}"
    else
        echo -e "${CYAN}   $(t 'Agrega a tu ventoy.json: "persistence": [{ "image": "%s", "backend": "%s" }]' "$img" "$dat")${NC}"
    fi
}

# 5. Actualizar Ventoy en el USB (no borra las ISO)
ventoy_update() {
    local info old new
    ventoy_get_tool || return 1
    echo -e "\n${CYAN}$(t 'USB con Ventoy:')${NC}"
    if [ -z "$(ventoy_candidates)" ] && [ -n "$(usb_candidates)" ]; then
        log_error "$(t 'Ningún USB conectado tiene Ventoy')"
        return 1
    fi
    usb_pick_device 0 ventoy_candidates || return
    info=$(ventoy_run Ventoy2Disk.sh -l "$USB_DEV" 2>/dev/null)
    old=$(grep 'Ventoy Version in Disk' <<< "$info" | cut -d: -f2 | tr -d ' ')
    new=$(cat "$VENTOY_TOOL/ventoy/version" 2>/dev/null)
    echo -e "   $(t 'En el USB:') ${YELLOW}${old:-?}${NC} · $(t 'última:') ${GREEN}$new${NC}"
    if [ -n "$old" ] && [ "$old" = "$new" ]; then
        log_success "$(t 'Ya tiene la última versión de Ventoy')"
        return 0
    fi
    confirm "${CYAN}$(t '¿Actualizar Ventoy? Las ISO y tus archivos del USB no se tocan')${NC}" || return 0
    usb_unmount_dev "$USB_DEV" || return 1
    printf 'y\n' | ventoy_run Ventoy2Disk.sh -u "$USB_DEV" | grep -v '^$' | sed 's/^/   /'
    sleep 2
    info=$(ventoy_run Ventoy2Disk.sh -l "$USB_DEV" 2>/dev/null)
    if grep -q "Ventoy Version in Disk: *$new" <<< "$info"; then
        log_success "$(t 'Ventoy actualizado a %s' "$new")"
    else
        log_error "$(t 'No se pudo actualizar (detalles en %s/log.txt)' "$VENTOY_TOOL")"
        return 1
    fi
}

ventoy_menu() {
    local option
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "🧰 $(t 'VENTOY: VARIOS SISTEMAS EN UN SOLO USB')")"
        echo -e "${NC}"
        echo -e "$(t 'Ventoy se instala una vez en el USB. Después los sistemas se copian como archivos y,')"
        echo -e "$(t 'al arrancar, eliges cuál probar o instalar. Puede guardar los cambios del live (persistencia).')"
        echo -e "${YELLOW}$(t 'Ventoy es de longpanda (ventoy.net, GPL-3.0): se baja de su sitio oficial y se verifica.')${NC}\n"
        echo -e "  ${BLUE}1)${NC} 🧰 $(t 'Instalar Ventoy en un USB (lo borra)')"
        echo -e "  ${BLUE}2)${NC} ➕ $(t 'Agregar sistemas (descargarlos directo al USB o copiar ISOs)')"
        echo -e "  ${BLUE}3)${NC} 💿 $(t 'Ver, comprobar y quitar los sistemas del USB')"
        echo -e "  ${BLUE}4)${NC} 💾 $(t 'Guardar los cambios del live (persistencia)')"
        echo -e "  ${BLUE}5)${NC} 🔄 $(t 'Actualizar Ventoy en el USB (no borra los sistemas)')"
        echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-5):') " option
        case $option in
            1) submenu_run ventoy_install ;;
            2) submenu_run ventoy_add ;;
            3) submenu_run ventoy_manage ;;
            4) submenu_run ventoy_persistence ;;
            5) submenu_run ventoy_update ;;
            *) return 0 ;;
        esac
        menu_pause
    done
}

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
                printf "  \033[2m%2d) %s  %s\033[0m\n" $((i + 1)) "$(main_menu_item "$key")" "$(t '(no aplica en %s)' "$(origins_distro_name)")"
            else
                echo -e "  ${CYAN}$(printf '%2d' $((i + 1))))${NC} $(main_menu_item "$key")"
            fi
            [[ "$MAIN_MENU_BREAKS" == *" $key "* ]] && echo ""
        done
        echo -e "\n  ${CYAN} L)${NC} 🌐 Idioma / Language"
        echo -e "  ${CYAN} 0)${NC} $(t '❌ Salir')"
        echo ""
        ut_signature
        read -r -p "🔢 $(t 'Opción (0-%s): ' $total)" option

        if [[ "$option" =~ ^[0-9]+$ ]] && [ "$option" -ge 1 ] && [ "$option" -le "$total" ]; then
            ( MENU_SUBSHELL=1; main_menu_run "${MAIN_MENU_KEYS[$((option - 1))]}" )
        elif [ "$option" = l ] || [ "$option" = L ]; then
            language_menu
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

# Aviso del primer uso: qué licencia tiene, que no tiene garantía y que modifica el sistema.
# No es una condición de la licencia (la AGPL permite ejecutar el programa sin aceptarla):
# solo confirma que la persona entiende lo que hace el script. Se muestra una vez por versión del aviso.
NOTICE_VERSION=1
NOTICE_FILE="$STATE_DIR/aviso-primer-uso.txt"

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

notice_save() {
    mkdir -p "$STATE_DIR"
    printf 'version=%s\nfecha=%s\n' "$NOTICE_VERSION" "$(date '+%Y-%m-%d %H:%M')" > "$NOTICE_FILE"
}

SCRIPT_FAMILY=ubuntu
# ¿Cuál de los tres scripts corresponde a este sistema? (ubuntu, debian o arch; vacío si ninguno)
# Linux Mint y Pop!_OS cuentan como Ubuntu; LMDE y Kali como Debian; Manjaro y EndeavourOS como Arch.
right_script_family() {
    local ids=" $(os_release_value ID) $(os_release_value ID_LIKE) "
    if [[ "$ids" == *" ubuntu "* ]]; then
        echo ubuntu
    elif [[ "$ids" == *" debian "* ]]; then
        echo debian
    elif [[ "$ids" == *" arch "* || "$ids" == *" archlinux "* || "$ids" == *" manjaro "* ]]; then
        echo arch
    fi
}
# Repositorio oficial: de acá se buscan las versiones nuevas al iniciar
UT_REPO="george0884/linux-ultimate-tools"
UT_RAW_URL="https://raw.githubusercontent.com/$UT_REPO/main"

# ¿La versión $1 es más nueva que $2? (1.10.0 > 1.9.0)
update_version_newer() {
    [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]
}

# Instalado como programa (UT_EMPAQUETADO): el script no se reemplaza solo, pero avisa si hay una
# versión publicada más nueva y cómo actualizar según cómo se instaló: repositorio apt de GitHub,
# PPA de Launchpad (que puede estar atrasado) o make install. Solo avisa: no cambia nada.
# La versión publicada es la del último Release de GitHub (la misma que tiene el repositorio apt).
update_notice_packaged() {
    local latest how
    command -v curl &> /dev/null || return 0
    latest=$(curl -fsSL --connect-timeout 4 -m 10 "https://api.github.com/repos/$UT_REPO/releases/latest" 2>/dev/null \
        | sed -n 's/^ *"tag_name": *"v\{0,1\}\([0-9][0-9.]*\)".*/\1/p' | head -n1)
    [ -n "$latest" ] && update_version_newer "$latest" "$UT_VERSION" || return 0
    how=make
    if command -v dpkg-query &> /dev/null \
        && dpkg-query -W -f='${Status}' linux-ultimate-tools 2>/dev/null | grep -q 'ok installed'; then
        how=apt
        if grep -rqs 'george0884.github.io/linux-ultimate-tools' /etc/apt/sources.list /etc/apt/sources.list.d/; then
            how=github
        elif grep -rqs 'theonex/linux-ultimate-tools' /etc/apt/sources.list /etc/apt/sources.list.d/; then
            how=ppa
            # Si el PPA ya la tiene (según el último apt update), alcanza con actualizar
            local cand
            cand=$(LC_ALL=C apt-cache policy linux-ultimate-tools 2>/dev/null | awk '/Candidate:/ {print $2}')
            cand=${cand%%~*}
            [ -n "$cand" ] && ! update_version_newer "$latest" "$cand" && how=apt
        fi
    elif command -v pacman &> /dev/null && pacman -Qq linux-ultimate-tools &> /dev/null; then
        how=pacman
    fi
    echo -e "${GREEN}${BOLD}⬆ $(t 'Hay una versión nueva: %s' "${latest}")${NC} ${GREEN}($(t 'tienes %s)' "${UT_VERSION}")${NC}"
    case $how in
        github|apt)
            echo -e "  $(t 'Para actualizar:') ${CYAN}sudo apt update && sudo apt install --only-upgrade linux-ultimate-tools${NC}"
            echo -e "  ($(t 'o con Discover / el Centro de software)')" ;;
        ppa)
            echo -e "${YELLOW}  $(t 'Lo instalaste con el PPA de Launchpad, que está atrasado: todavía no publicó la %s.' "${latest}")${NC}"
            echo -e "  $(t 'El repositorio apt de GitHub tiene siempre la última. Para pasarte (quita el PPA y agrega el de GitHub):')"
            echo -e "  ${CYAN}sudo add-apt-repository -y --remove ppa:theonex/linux-ultimate-tools${NC}"
            echo -e "  ${CYAN}sudo install -d -m 0755 /etc/apt/keyrings${NC}"
            echo -e "  ${CYAN}curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.gpg | sudo tee /etc/apt/keyrings/linux-ultimate-tools.gpg > /dev/null${NC}"
            echo -e "  ${CYAN}curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.sources | sudo tee /etc/apt/sources.list.d/linux-ultimate-tools.sources > /dev/null${NC}"
            echo -e "  ${CYAN}sudo apt update && sudo apt install linux-ultimate-tools${NC}" ;;
        pacman)
            local pkg="linux-ultimate-tools-${latest}-1-any.pkg.tar.zst"
            echo -e "  $(t 'Lo instalaste como paquete de Arch: baja el nuevo e instálalo con pacman')"
            echo -e "  ${CYAN}curl -LO https://github.com/$UT_REPO/releases/download/v${latest}/${pkg}${NC}"
            echo -e "  ${CYAN}sudo pacman -U ${pkg}${NC}"
            echo -e "  ($(t 'o con el PKGBUILD:') ${CYAN}curl -LO https://github.com/$UT_REPO/releases/latest/download/PKGBUILD && makepkg -si${NC})" ;;
        make)
            echo -e "  $(t 'Lo instalaste con') ${BOLD}$(t 'make install')${NC}: $(t 'en la carpeta donde hiciste git clone, corre')"
            echo -e "  ${CYAN}git pull && sudo make install${NC}" ;;
    esac
    echo ""
}

# Al iniciar: busca en el repositorio si hay una versión nueva del script y ofrece actualizarlo.
# Sin internet o si GitHub no responde, sigue sin decir nada. Se salta con UT_SIN_ACTUALIZAR=1.
# Instalado como paquete o con make install (UT_EMPAQUETADO, lo pone el comando linux-ultimate-tools),
# no se reemplaza: solo avisa cómo actualizar (update_notice_packaged).
# Lo bajado se comprueba con las sumas SHA-256 publicadas (SHA256SUMS) y con bash -n antes de reemplazar.
update_check() {
    local name self here tmp remote answer want sum line
    [ "${UT_SIN_ACTUALIZAR:-0}" = 1 ] && return 0
    # Instalado como paquete (apt) o con make install: se actualiza por ahí, no solo; solo se avisa
    if [ -n "${UT_EMPAQUETADO:-}" ]; then
        update_notice_packaged
        return 0
    fi
    command -v curl &> /dev/null || return 0
    name="$SCRIPT_FAMILY-ultimate-tools.sh"
    self=$(readlink -f "$0")
    here=$(dirname "$self")
    tmp=$(mktemp -d) || return 0
    echo -ne "${CYAN}🔎 $(t 'Buscando actualizaciones...')${NC}\r"
    # Copia de git: se pregunta al mismo remoto que usa git pull (no depende de la API de GitHub,
    # que puede no responder o limitar las consultas). Si eso falla, se sigue como una copia suelta.
    local up_sha
    if [ -d "$here/.git" ] && command -v git &> /dev/null; then
        up_sha=$(update_git_upstream "$here")
        if [[ "$up_sha" =~ ^[0-9a-f]{40}$ ]]; then
            echo -ne "\033[2K"
            rmdir "$tmp"
            update_git_behind "$here" "$up_sha" && update_with_git "$here" "$self" "" "$up_sha"
            return 0
        fi
    fi
    # Lo publicado en "main" queda en caché hasta 5 minutos: se pregunta a GitHub cuál es el último
    # commit y se baja de ese commit exacto (script, sumas y registro de cambios del mismo momento)
    local sha base="$UT_RAW_URL"
    sha=$(curl -fsSL --connect-timeout 4 -m 10 -H 'Accept: application/vnd.github.sha' \
        "https://api.github.com/repos/$UT_REPO/commits/main" 2>/dev/null)
    [[ "$sha" =~ ^[0-9a-f]{40}$ ]] && base="https://raw.githubusercontent.com/$UT_REPO/$sha"
    if ! curl -fsSL --connect-timeout 4 -m 20 -o "$tmp/$name" "$base/$name" 2>/dev/null; then
        echo -ne "\033[2K"
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    echo -ne "\033[2K"
    remote=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' "$tmp/$name" | head -n1)
    # En un Live USB (sistema que no arranca) se usa siempre lo último de main, aunque la versión sea la misma:
    # ahí no hay git y los arreglos del arranque se necesitan apenas están
    local live_new=false
    if [ -n "$remote" ] && ! update_version_newer "$remote" "$UT_VERSION" && declare -F is_live_session > /dev/null \
        && is_live_session && ! cmp -s "$tmp/$name" "$self"; then
        live_new=true
    fi
    if ! $live_new && { [ -z "$remote" ] || ! update_version_newer "$remote" "$UT_VERSION"; }; then
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    if $live_new; then
        echo -e "${GREEN}${BOLD}⬆ $(t 'Live USB: hay cambios nuevos del script en el repositorio')${NC} ${GREEN}($(t 'se usa siempre lo último)')${NC}"
    else
        echo -e "${GREEN}${BOLD}⬆ $(t 'Hay una versión nueva: %s' "${remote}")${NC} ${GREEN}($(t 'tienes %s)' "${UT_VERSION}")${NC}"
    fi
    # Qué cambió: los títulos y cambios de las versiones nuevas, del registro de cambios
    curl -fsSL --connect-timeout 4 -m 15 "$base/CHANGELOG.md" 2>/dev/null | awk -v old="$UT_VERSION" '
        /^## \[/ { v = $2; gsub(/[][]/, "", v); if (v == old) exit; f = 1; print "  " $0; next }
        f && /^- / && n < 12 { print "    " $0; n++ }' | sed 's/^  ## /  /'
    # Con un perfil automático o sin terminal no se pregunta: solo se avisa
    if [ -n "${PROFILE:-}" ] || ! [ -t 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'Para actualizar, abre el script sin opciones')${NC}\n"
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    # Copia hecha con git clone: se actualiza toda la copia con git pull (no solo este archivo)
    if [ -d "$here/.git" ] && command -v git &> /dev/null; then
        rm -f "$tmp/$name"; rmdir "$tmp"
        update_with_git "$here" "$self" "$remote"
        return 0
    fi
    read -r -p "$(t '¿Actualizar ahora? (s/n):') " answer
    if ! [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
        echo -e "${YELLOW}ℹ $(t 'Sigues con la %s; se vuelve a ofrecer la próxima vez' "${UT_VERSION}")${NC}\n"
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    # Suma publicada del script nuevo (si no coincide, puede ser que GitHub aún no actualizó todo: unos minutos)
    want=$(curl -fsSL --connect-timeout 4 -m 15 "$base/SHA256SUMS" 2>/dev/null | awk -v n="$name" '$2 == n || $2 == "*" n { print $1 }')
    sum=$(sha256sum "$tmp/$name" | cut -d' ' -f1)
    if [ -z "$want" ] || [ "$want" != "$sum" ]; then
        echo -e "${RED}❌ $(t 'No se pudo comprobar la descarga (la suma SHA-256 no coincide): no se cambió nada.')${NC}"
        echo -e "${YELLOW}   $(t 'Prueba de nuevo en unos minutos.')${NC}\n"
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    if ! bash -n "$tmp/$name" 2>/dev/null; then
        echo -e "${RED}❌ $(t 'La descarga está dañada: no se cambió nada')${NC}\n"
        rm -f "$tmp/$name"; rmdir "$tmp"
        return 0
    fi
    # Respaldo de la versión actual, por si hace falta volver
    mkdir -p "$STATE_DIR/respaldos"
    cp -f "$self" "$STATE_DIR/respaldos/$(basename "$self")-$UT_VERSION" 2>/dev/null
    # Se reemplaza con mv (archivo nuevo): bash sigue leyendo el viejo sin romperse hasta el exec
    chmod 755 "$tmp/$name"
    if [ -w "$here" ]; then
        line=$(mktemp -p "$here" ".actualizacion.XXXXXX") && cp -f "$tmp/$name" "$line" && chmod 755 "$line" && mv -f "$line" "$self"
    else
        echo -e "${YELLOW}🔑 $(t 'El script está en %s: se necesita sudo para reemplazarlo' "$here")${NC}"
        sudo install -m 755 "$tmp/$name" "$self.nuevo" && sudo mv -f "$self.nuevo" "$self"
    fi
    local rc=$?
    rm -f "$tmp/$name"; rmdir "$tmp"
    if [ $rc -ne 0 ]; then
        rm -f "$line" 2>/dev/null
        echo -e "${RED}❌ $(t 'No se pudo reemplazar %s: sigues con la %s' "$self" "${UT_VERSION}")${NC}\n"
        return 0
    fi
    echo -e "${GREEN}✅ $(t 'Actualizado a %s (la anterior quedó en %s/respaldos)' "${remote}" "$STATE_DIR")${NC}\n"
    sleep 1
    UT_SIN_ACTUALIZAR=1 exec bash "$self" "${UT_ARGS[@]}"
}

# Último commit de la rama que sigue la copia de git $1 (la de git pull), preguntado a su remoto
update_git_upstream() {
    local up
    up=$(git -C "$1" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || return 1
    [[ "$up" == */* ]] || return 1
    GIT_TERMINAL_PROMPT=0 timeout 10 git -C "$1" ls-remote -q "${up%%/*}" "refs/heads/${up#*/}" 2>/dev/null | cut -f1
}

# ¿La copia de git $1 está atrás del commit $2 de main? (sin terminal o con perfil, no se pregunta)
# Si ese commit ya está en la copia y es parte de su historia, está al día (o adelante, con cambios propios).
update_git_behind() {
    local here="$1" sha="$2"
    [ -d "$here/.git" ] && command -v git &> /dev/null || return 1
    [ -z "${PROFILE:-}" ] && [ -t 0 ] || return 1
    [ "$(git -C "$here" rev-parse HEAD 2>/dev/null)" = "$sha" ] && return 1
    git -C "$here" cat-file -e "$sha^{commit}" 2>/dev/null && git -C "$here" merge-base --is-ancestor "$sha" HEAD 2>/dev/null && return 1
    echo -e "${GREEN}${BOLD}⬆ Hay cambios nuevos en el repositorio${NC} ${GREEN}(sin versión nueva todavía: sigue la ${UT_VERSION})${NC}"
    # Qué trae: lo que está en "Sin publicar" del registro de cambios de ese commit (los títulos)
    if command -v curl &> /dev/null; then
        { curl -fsSL --connect-timeout 4 -m 10 "https://raw.githubusercontent.com/$UT_REPO/$sha/CHANGELOG.md" 2>/dev/null \
            || curl -fsSL --connect-timeout 4 -m 10 "$UT_RAW_URL/CHANGELOG.md" 2>/dev/null; } | update_unreleased_titles
    fi
    return 0
}

# Títulos de las novedades de "## Sin publicar" del CHANGELOG que llega por la entrada (hasta 12)
update_unreleased_titles() {
    awk '/^## Sin publicar/ { f = 1; next }
        f && /^## / { exit }
        f && /^- / && n < 12 {
            t = $0; sub(/^- /, "", t)
            if (match(t, /^\*\*[^*]+\*\*/)) t = substr(t, 3, RLENGTH - 4)
            else if (length(t) > 90) t = substr(t, 1, 87) "..."
            print "    - " t; n++
        }'
}

# El script está en una copia de git (git clone): ofrece "git pull" y se vuelve a abrir.
# Solo si no hay cambios tuyos en los archivos del repositorio y se puede avanzar sin mezclar (--ff-only).
# $3: versión nueva, o vacío si son cambios sin versión nueva ($4: el commit de main que se espera)
update_with_git() {
    local here="$1" self="$2" remote="$3" want_sha="${4:-}" answer now before
    echo -e "${CYAN}ℹ $(t 'Este script está en una copia de git (%s): se actualiza con git pull' "$here")${NC}"
    if ! command -v git &> /dev/null; then
        echo -e "${YELLOW}  git no está instalado: instálalo o baja el script de nuevo${NC}\n"
        return 0
    fi
    if [ -n "$(git -C "$here" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
        echo -e "${YELLOW}  $(t 'Tienes cambios propios en la copia: guárdalos y corre  git -C "%s" pull' "$here")${NC}\n"
        return 0
    fi
    read -r -p "$(t '¿Actualizar ahora con git pull? (s/n):') " answer
    if ! [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
        echo -e "${YELLOW}ℹ $(t 'Sigues con la %s; se vuelve a ofrecer la próxima vez' "${UT_VERSION}")${NC}\n"
        return 0
    fi
    before=$(git -C "$here" rev-parse HEAD 2>/dev/null)
    git -C "$here" pull --ff-only 2>&1 | tail -n 3
    now=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' "$self" | head -n1)
    if [ -n "$want_sha" ]; then
        # Sin versión nueva: alcanza con que la copia haya avanzado
        if [ "$(git -C "$here" rev-parse HEAD 2>/dev/null)" = "$before" ] || ! bash -n "$self" 2>/dev/null; then
            echo -e "${RED}❌ git pull no trajo los cambios (¿la copia está en otra rama?).${NC}"
            echo -e "${YELLOW}   $(t 'Revisa con  git -C "%s" status  y sigue con lo que tienes' "$here")${NC}\n"
            return 0
        fi
        echo -e "${GREEN}✅ $(t 'Copia al día con git pull (%s)' "${now:-$UT_VERSION}")${NC}"
        # Los cambios que trajo (los títulos de los commits nuevos)
        echo -e "${CYAN}  $(t 'Cambios que trajo:')${NC}"
        git -C "$here" log --no-merges --format='    - %s' "$before..HEAD" 2>/dev/null | head -n 15
        echo
        sleep 1
        UT_SIN_ACTUALIZAR=1 exec bash "$self" "${UT_ARGS[@]}"
    fi
    if [ "$now" = "$UT_VERSION" ] || ! bash -n "$self" 2>/dev/null; then
        echo -e "${RED}❌ git pull no trajo la versión nueva (¿la copia apunta a otra rama o hay cambios sin subir?).${NC}"
        echo -e "${YELLOW}   $(t 'Revisa con  git -C "%s" status  y sigue con la %s' "$here" "${UT_VERSION}")${NC}\n"
        return 0
    fi
    echo -e "${GREEN}✅ $(t 'Actualizado a %s con git pull' "${now:-$remote}")${NC}\n"
    sleep 1
    UT_SIN_ACTUALIZAR=1 exec bash "$self" "${UT_ARGS[@]}"
}

# Si se abrió el script de otra distribución, lo dice y ofrece abrir (o descargar) el correcto
offer_right_script() {
    local want name here path url answer
    want=$(right_script_family)
    [ -n "$want" ] && [ "$want" != "$SCRIPT_FAMILY" ] || return 0
    name="$want-ultimate-tools.sh"
    here=$(dirname "$(readlink -f "$0")")
    path="$here/$name"
    url="https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/$name"
    echo -e "${YELLOW}🐧 Detecté ${BOLD}$(os_release_value PRETTY_NAME)${NC}${YELLOW}: el script para este sistema es ${BOLD}$name${NC}"
    echo -e "${YELLOW}   Con este ($(basename "$0")) solo están el menú de arranque y descargar sistemas y crear un USB de instalación.${NC}\n"
    if [ -f "$path" ]; then
        read -r -p "¿Abrir $name ahora? (s/n): " answer
    else
        echo -e "${CYAN}   No está en esta carpeta. Se puede bajar del repositorio oficial del proyecto:${NC}"
        echo -e "${CYAN}   $url${NC}"
        [ -w "$here" ] || path="$HOME/$name"
        read -r -p "¿Descargarlo en $(dirname "$path") y abrirlo? (s/n): " answer
        if [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
            if ! curl -fsSL -o "$path" "$url"; then
                echo -e "${RED}❌ No se pudo descargar: sigue con este script${NC}\n"
                return 0
            fi
            chmod +x "$path"
        fi
    fi
    if [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
        # El aviso del primer uso ya se leyó en este script
        exec bash "$path" --entiendo
    fi
    echo -e "${YELLOW}ℹ Sigues con $(basename "$0")${NC}\n"
}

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
    cat << EOF
Uso: ${UT_COMANDO:-$0} [opciones]

  (sin opciones)          Menú interactivo
  -p, --perfil NOMBRE     Aplica un perfil automáticamente
  -y, --si                No pedir confirmación antes de aplicar el perfil
  -l, --perfiles          Lista los perfiles disponibles
  -h, --ayuda             Muestra esta ayuda
  -v, --version           Muestra la versión
      --entiendo          No mostrar el aviso del primer uso (si ya lo leíste)
      --idioma CÓDIGO     Idioma: es, en... (--lang en también sirve)
      --probar-descargas  Prueba que se encuentren las ISOs de todos los sistemas (sin bajarlas)

Ejemplos:
  ${UT_COMANDO:-$0} --perfil gaming
  ${UT_COMANDO:-$0} --perfil productividad --si
EOF
}

UT_ARGS=("$@")   # para volver a abrirse igual después de actualizarse
# El idioma va primero, para que hasta la ayuda y los errores salgan en el elegido
for ((i = 1; i < $#; i++)); do [[ "${!i}" == --idioma || "${!i}" == --lang ]] && { j=$((i + 1)); UT_LANG_ARG=${!j}; }; done
ut_language_init
PROFILE=""
NOTICE_OK=false
while [ $# -gt 0 ]; do
    case $1 in
        -p|--perfil)
            PROFILE="$2"
            if [ -z "$PROFILE" ]; then
                echo -e "${RED}❌ Falta el nombre del perfil${NC}"
                list_profiles
                exit 1
            fi
            shift ;;
        -y|--si) ASSUME_YES=true ;;
        -l|--perfiles) list_profiles; exit 0 ;;
        -h|--ayuda) usage; exit 0 ;;
        -v|--version) echo "Linux Ultimate Tools ${UT_VERSION} (${UT_VERSION_DATE}) · $(basename "$0")"
        echo "Hecho en Argentina 🇦🇷 por Oldtheone · https://github.com/george0884/linux-ultimate-tools"
        echo "Web: https://george0884.github.io/linux-ultimate-tools"
        echo "© 2026 Oldtheone. $(t 'Software libre con licencia GNU AGPL v3 o posterior, sin ninguna garantía.')"; exit 0 ;;
        --entiendo) NOTICE_OK=true ;;
        --idioma|--lang) shift ;;   # ya se leyó antes, en ut_language_init
        --probar-descargas) usb_test_all; exit $? ;;
        *) echo -e "${RED}❌ Opción desconocida: $1${NC}\n"; usage; exit 1 ;;
    esac
    shift
done

if [ -n "$PROFILE" ] && [ -z "$(profile_steps "$PROFILE")" ]; then
    echo -e "${RED}❌ Perfil desconocido: $PROFILE${NC}\n"
    list_profiles
    exit 1
fi

# Como root solo desde un Live USB (el de Arch y el de Manjaro entran como root) o dentro del sistema montado
if [ "$EUID" -eq 0 ] && [ "${UT_EN_CHROOT:-}" != 1 ] && ! is_live_session; then
    echo -e "${RED}❌ No ejecutes este script como root (no uses sudo)${NC}"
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
    echo -e "${CYAN}   💿 Estás en un Live USB: no hay contraseña. Si te la pide, presiona Enter (vacía)${NC}"
fi
if ! sudo -v; then
    echo -e "${RED}❌ No se pudo obtener sudo${NC}"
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
        echo -e "${RED}❌ Los perfiles son solo para Ubuntu y sus sabores (este sistema es $BOOT_DISTRO)${NC}"
        exit 1
    fi
fi

if [ -n "$PROFILE" ]; then
    run_profile "$PROFILE"
    exit $?
fi

main_menu
