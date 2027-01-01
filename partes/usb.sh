#@ partes/usb.sh — Opción 20: descargar sistemas (lista de distros y verificación), crear USB con dd y Ventoy.
#@ Pieza para armar los scripts: no se ejecuta sola. Después de editarla corre "bash armar.sh".
#@ Cada "#@@ nombre" empieza una función o un bloque; las líneas "#@" no pasan a los scripts.
#@@ datos_usb_distros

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
#@textos 2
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
#@@ usb_download_dir

usb_download_dir() {
    local d
    d=$(xdg-user-dir DOWNLOAD 2>/dev/null)
    [ -n "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Descargas"
    [ -d "$d" ] || d="$HOME/Downloads"
    [ -d "$d" ] || { d="$HOME/Descargas"; mkdir -p "$d"; }
    echo "$d"
}
#@@ usb_norm_sums

# Las listas en formato BSD ("SHA256 (archivo) = hash", Fedora, Rocky, Void...) pasan a "hash  archivo"
usb_norm_sums() {
    sed -E 's/^(SHA|MD)[0-9]* \(([^)]+)\) = ([0-9a-fA-F]+)[[:space:]]*$/\3  \2/'
}
#@@ usb_pick_from_sums

# "hash archivo" de la versión más nueva que coincide con el patrón, dentro de una lista de sumas
usb_pick_from_sums() {
    local sums
    sums=$(usb_norm_sums <<< "$1")
    local pattern="$2"
    awk -v re="^${pattern}\$" '{f = $2; sub(/^\*/, "", f); if (f ~ re) print $1, f}' <<< "$sums" \
        | sort -k2,2V | tail -1
}
#@@ usb_first_hash

# Primera suma SHA-256 o SHA-512 de un archivo de suma (lo lee por la entrada)
usb_first_hash() {
    usb_norm_sums | grep -oiE '^[0-9a-f]+' | awk 'length($0) == 64 || length($0) == 128 {print; exit}'
}
#@@ usb_hash_of

# Suma de un archivo según el largo de la oficial: 128 = SHA-512, 32 = MD5 (Slackware), si no SHA-256
usb_hash_of() {
    case ${2:-64} in
        128) sha512sum "$1" ;;
        32) md5sum "$1" ;;
        *) sha256sum "$1" ;;
    esac | awk '{print $1}'
}
#@@ usb_hash_name

usb_hash_name() {
    case $1 in 128) echo SHA-512 ;; 32) echo MD5 ;; *) echo SHA-256 ;; esac
}
#@@ usb_check_signature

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
#@@ usb_get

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
#@@ usb_index_names

# Nombres de los enlaces de una página índice de un servidor (las carpetas sin la "/" final)
usb_index_names() {
    usb_get "$1/" | grep -oiE 'href="[^"?#]+"' \
        | sed -E 's/^href="//I; s/"$//; s#/$##; s#.*/##'
}
#@@ usb_sorted

# De los nombres o rutas que llegan por la entrada, los que coinciden con el patrón (en su
# último tramo), ordenados de la versión más vieja a la más nueva según los números del nombre
usb_sorted() {
    local re="^$1\$" n base
    sort -u | while IFS= read -r n; do
        base=${n##*/}
        [[ "$base" =~ $re ]] && printf '%s\t%s\n' "$(sed 's/[^0-9.]//g' <<< "$base")" "$n"
    done | sort -t$'\t' -k1,1V | cut -f2
}
#@@ usb_windows_sum

# Suma SHA-256 de la ISO de 64 bits de un idioma, de la tabla que publica la página de Microsoft
usb_windows_sum() {
    local page="$1" lang re
    re=$(sed 's/[][().*+?^$|]/\\&/g' <<< "$2")
    usb_get -A "$USB_WIN_UA" "https://www.microsoft.com/en-us/software-download/$page" \
        | sed 's/<[^>]*>/ /g; s/&nbsp;/ /g' | tr -s ' \n\t' ' ' \
        | grep -oE "$re 64-bit[^0-9A-Fa-f]{0,40}[0-9A-Fa-f]{64}" | head -1 | grep -oE '[0-9A-Fa-f]{64}$'
}
#@@ usb_resolve_download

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
#@@ usb_choose_distro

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
            printf "  ${CYAN}%d)${NC} ${BOLD}%s${NC}: %s\n" "$i" "$(t_item "${g%%|*}")" "$(t_item "${g#*|}")"
            i=$((i + 1))
        done
        echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
        read -r -p "🔢 $(t 'Familia:') " choice
        [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#groups[@]} ] || return 2
        group=${groups[$((choice - 1))]}
        shown=()
        echo -e "\n${CYAN}💿 $(t_item "${group%%|*}")${NC}\n"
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
            printf "  ${CYAN}%2d)${NC} %s\n" "${#shown[@]}" "$(t_item "$names")"
        done
        echo -e "  ${CYAN} 0)${NC} $(t 'Volver a las familias')"
        read -r -p "🔢 $(t 'Sistema:') " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#shown[@]} ]; then
            USB_CHOSEN=${shown[$((choice - 1))]}
            return 0
        fi
    done
}
#@@ usb_download_iso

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
    confirm "${CYAN}$(t '¿Descargar (%s)?' "$([ "$size_mb" -gt 0 ] && echo "~${size_mb} MB" || t 'tamaño desconocido')")${NC}" || return 2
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
#@@ usb_write_sum_file

# Deja "suma  nombre" al lado de la ISO (.sha256, .sha512 o .md5 según el largo de la suma)
usb_write_sum_file() {
    local iso="$1" sum="${2,,}" ext
    [ -n "$sum" ] || return 0
    case ${#sum} in 128) ext=sha512 ;; 32) ext=md5 ;; *) ext=sha256 ;; esac
    printf '%s  %s\n' "$sum" "$(basename "$iso")" > "$iso.$ext" 2>/dev/null || true
}
#@@ usb_pick_local_iso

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
            echo -e "\n${YELLOW}${BOLD}$(t_item "${group%%|*}")${NC}"
            continue
        fi
        IFS='|' read -r _ name _ <<< "$entry"
        name=${name%% (*}
        name=${name%%, última LTS}
        # Relleno a mano: printf cuenta bytes y los acentos ocupan dos
        name="$name$(printf '%*s' $((34 - ${#name})) '')"
        if [[ "$entry" == *"|enlace|"* ]]; then
            echo -e "  ${CYAN}–${NC} $(t '%s se baja a mano (pide cuenta)' "$name")"
            continue
        fi
        if ! usb_resolve_download "$entry" > /dev/null 2>&1; then
            echo -e "  ${RED}✗${NC} $(t '%s no se encontró la ISO o su suma oficial' "$name")"
            bad=$((bad + 1))
            continue
        fi
        if ! head=$(curl -sSfLI -m 30 "$USB_ISO_URL" 2>&1); then
            echo -e "  ${RED}✗${NC} $(t '%s %s: la ISO no está (%s)' "$name" "$USB_ISO_FILE" "${head##*: }")"
            bad=$((bad + 1))
            continue
        fi
        size=$(awk 'tolower($1) == "content-length:" {n = $2} END {print n + 0}' <<< "$head")
        printf "  ${GREEN}✓${NC} %s %s (%s, %s %s)\n" "$name" "$USB_ISO_FILE" \
            "$([ "$size" -gt 0 ] && numfmt --to=iec "$size" || echo "$(t 'tamaño ?')")" "$(t 'suma')" "$(usb_hash_name ${#USB_ISO_SHA})"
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
#@@ usb_entry_pattern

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
#@@ usb_official_sum_for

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
#@@ usb_sum_lookup

# Busca "nombre" en una lista de sumas ("hash  nombre" o "hash *nombre"); imprime el hash
usb_sum_lookup() {
    local sums="$1" name="$2" h
    h=$(usb_norm_sums <<< "$sums" | awk -v n="$name" '{f = $2; sub(/^\*/, "", f)} f == n {print $1; exit}')
    [ -n "$h" ] && { echo "$h"; return 0; }
    return 1
}
#@@ usb_known_sum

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
        [ -n "$USB_KNOWN_SUM" ] && { USB_SUM_SRC="$(t '%s, junto a la ISO' "$(basename "$f")")"; return 0; }
    done
    for entry in "${USB_DISTROS[@]}"; do
        [[ "$entry" == "#"* ]] && continue
        pattern=$(usb_entry_pattern "$entry")
        if [[ "$name" =~ ^${pattern}$ ]]; then
            IFS='|' read -r key dname _ <<< "$entry"
            dname=${dname%%, última LTS}
            dname=${dname%% (*}
            echo -e "   $(t 'Es una ISO de') ${BOLD}$dname${NC}: $(t 'busco su suma oficial...')"
            USB_KNOWN_SUM=$(usb_official_sum_for "$entry" "$name") && { USB_SUM_SRC="$(t 'lista oficial de %s' "$dname")"; return 0; }
            USB_KNOWN_SUM=""
            break
        fi
    done
    return 1
}
#@@ usb_verify_local_iso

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
        src="$(t 'la que pegaste')"
    fi
    if [ "${got,,}" = "${expected,,}" ]; then
        log_success "$(t 'La ISO está entera: coincide con la suma oficial (%s)' "$src")"
        USB_VERIFIED_SUM=${expected,,}
        return 0
    fi
    log_error "$(t 'La ISO NO coincide con la suma oficial (%s): está dañada o es otra versión. Vuelve a descargarla.' "$src")"
    return 1
}
#@@ usb_check_iso

# ¿Se puede grabar con dd? Las ISO de Linux son "híbridas" (arrancan desde un USB);
# las de Windows no (necesitan otra herramienta, por ejemplo WoeUSB)
usb_check_iso() {
    local iso="$1" label sig
    label=$(dd if="$iso" bs=1 skip=32808 count=32 2>/dev/null | tr -d '\0' | sed 's/ *$//')
    sig=$(dd if="$iso" bs=1 skip=510 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')
    [ -z "$label" ] && [[ "$(basename "$iso")" == tails-*.img ]] && label="$(t 'Tails (imagen para USB)')"
    echo -e "   $(t 'Nombre del disco:') ${CYAN}${label:-$(t '(sin nombre)')}${NC}, $(t 'tamaño') ${CYAN}$(du -h "$iso" | cut -f1)${NC}"
    if [[ "$label" =~ ^(CCCOMA|CPBA|CCSA|CENA|ESD-ISO|J_CCSA|IR[0-9]) ]] || [[ "$(basename "$iso")" =~ [Ww]in(dows)?[0-9._-] ]]; then
        log_error "$(t 'Es una ISO de Windows: grabada con dd no arranca, por eso no se graba')"
        return 1
    fi
    if [ "$sig" != 55aa ]; then
        log_warning "$(t 'Esta ISO no es '\''híbrida'\'': grabada con dd puede no arrancar desde USB')"
        confirm "${YELLOW}$(t '¿Grabarla igualmente?')${NC}" || return 1
    fi
}
#@@ usb_candidates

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
#@@ usb_pick_device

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
#@@ usb_unmount_dev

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
#@@ create_usb_menu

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
#@@ tails_update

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
    echo -e "   (https://tails.net/support/faq/index.$([ "$UT_LANG" = es ] && echo es || echo en).html#unetbootin). $(t 'Necesita su propio USB:')"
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
#@@ datos_ventoy_dir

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
#@@ ventoy_get_tool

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
#@@ ventoy_has

# ¿Está este programa del sistema? (en Debian, /usr/sbin no está en el PATH de los usuarios)
ventoy_has() {
    local d
    for d in /usr/sbin /sbin /usr/bin /bin; do
        [ -x "$d/$1" ] && return 0
    done
    return 1
}
#@@ ventoy_need_partitioner

# Ventoy necesita fdisk (o parted) para las particiones y mkfs.vfat (dosfstools) para la de arranque
ventoy_need_partitioner() {
    local pkgs=() names=()
    { ventoy_has fdisk || ventoy_has parted; } || { names+=(fdisk); pkgs+=(fdisk); }
    ventoy_has mkfs.vfat || { names+=(mkfs.vfat); pkgs+=(dosfstools); }
    [ ${#pkgs[@]} -eq 0 ] && return 0
    log_warning "$(t 'Ventoy necesita %s para preparar el USB y no está instalado' "${names[*]}")"
    confirm "${CYAN}$(t '¿Instalar %s?' "${pkgs[*]}")${NC}" || return 1
    if command -v apt-get &> /dev/null; then
        run "$(t 'No se pudo instalar %s' "${pkgs[*]}")" sudo apt-get install -y "${pkgs[@]}"
    elif command -v pacman &> /dev/null; then
        # En Arch fdisk viene en util-linux
        run "$(t 'No se pudo instalar %s' "${pkgs[*]}")" sudo pacman -S --needed --noconfirm "${pkgs[@]/#fdisk/util-linux}"
    elif command -v dnf &> /dev/null; then
        run "$(t 'No se pudo instalar %s' "${pkgs[*]}")" sudo dnf install -y "${pkgs[@]/#fdisk/util-linux}"
    elif command -v zypper &> /dev/null; then
        run "$(t 'No se pudo instalar %s' "${pkgs[*]}")" sudo zypper --non-interactive install "${pkgs[@]}"
    else
        log_error "$(t 'Instala %s con el gestor de paquetes de tu sistema' "${pkgs[*]}")"
        return 1
    fi
}
#@@ ventoy_part_label

# Etiqueta de una partición (lsblk; si udev no la conoce, blkid)
ventoy_part_label() {
    local l
    l=$(lsblk -dno LABEL "$1" 2>/dev/null | sed 's/ *$//')
    [ -n "$l" ] || l=$(blkid -o value -s LABEL "$1" 2>/dev/null)
    echo "$l"
}
#@@ ventoy_find_part

# Partición del disco con esa etiqueta
ventoy_find_part() {
    local p
    for p in $(lsblk -lnpo NAME "$1" 2>/dev/null | tail -n +2); do
        [ "$(ventoy_part_label "$p")" = "$2" ] && { echo "$p"; return 0; }
    done
    return 1
}
#@@ ventoy_run

# Corre una herramienta de Ventoy desde su carpeta (así lo pide Ventoy)
ventoy_run() {
    local tool="$1"
    shift
    ( cd "$VENTOY_TOOL" && sudo bash "./$tool" "$@" )
}
#@@ ventoy_candidates

# USB que ya tienen Ventoy (mismo formato que usb_candidates)
ventoy_candidates() {
    local d
    while IFS= read -r d; do
        ventoy_find_part "${d%%|*}" Ventoy > /dev/null && ventoy_find_part "${d%%|*}" VTOYEFI > /dev/null && echo "$d"
    done < <(usb_candidates)
}
#@@ ventoy_pick_and_mount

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
    echo -e "   $(t 'Abierto en') ${CYAN}$VENTOY_MNT${NC} · $(t 'libre:') ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC}"
}
#@@ ventoy_list_images

# Imágenes que Ventoy puede arrancar, con la ruta relativa al USB
ventoy_list_images() {
    ( cd "$VENTOY_MNT" && find . -path ./ventoy -prune -o -path ./persistence -prune -o -type f \
        \( -iname '*.iso' -o -iname '*.img' -o -iname '*.wim' -o -iname '*.vhd' -o -iname '*.vhdx' -o -iname '*.efi' \) \
        -print 2>/dev/null | sed 's#^\.##' | sort )
}
#@@ ventoy_write_json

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
#@@ ventoy_conf_set

# Agrega o cambia una línea "tipo|imagen|valor" de la lista propia
ventoy_conf_set() {
    local conf="$VENTOY_MNT/ventoy/linux-ultimate-tools.conf" kind="$1" img="$2" val="$3"
    mkdir -p "$VENTOY_MNT/ventoy"
    touch "$conf"
    grep -vF -- "$kind|$img|" "$conf" > "$conf.tmp" 2>/dev/null
    [ -n "$val" ] && printf '%s|%s|%s\n' "$kind" "$img" "$val" >> "$conf.tmp"
    mv -f -- "$conf.tmp" "$conf"
}
#@@ ventoy_alias_for

# Nombre claro para el menú de Ventoy: el del sistema y su versión ("Ubuntu 26.04.1")
ventoy_alias_for() {
    local name="$1" file="$2" ver
    name=${name%%, última LTS}
    name=${name%% (*}
    ver=$(grep -oE '[0-9]+(\.[0-9]+)+|[0-9]{6,}' <<< "$file" | head -1)
    echo "$name${ver:+ $ver}"
}
#@@ ventoy_install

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
    log_success "$(t 'Ventoy instalado: %s' "$(grep 'Ventoy Version in Disk' <<< "$info" | cut -d: -f2 | tr -d ' ')")"
    if [[ " ${opts[*]} " == *" -s "* ]]; then
        echo -e "${CYAN}💡 $(t 'Con Secure Boot, la primera vez que arranques aparece una pantalla azul (MokManager):')"
        echo -e "   $(t 'elige "Enroll key from disk" → VTOYEFI → ENROLL_THIS_KEY_IN_MOKMANAGER.cer → Continue → Yes,')"
        echo -e "   $(t 'y reinicia. Se hace una sola vez por PC.')${NC}"
    fi
    sleep 2
    confirm "${CYAN}$(t '¿Agregar sistemas al USB ahora?')${NC}" && ventoy_add
    return 0
}
#@@ ventoy_add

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
        echo -e "\n${CYAN}➕ $(t 'Agregar al USB con Ventoy')${NC} ($(t 'libre:') ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC})"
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
#@@ ventoy_guess_name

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
#@@ ventoy_manage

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
        echo -e "   $(t 'Libre:') ${GREEN}$(df -h --output=avail "$VENTOY_MNT" | tail -1 | tr -d ' ')${NC}"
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
#@@ ventoy_persistence_kind

# Tipo de persistencia que entiende un sistema live (vacío si no se conoce)
#   casper (Ubuntu y derivadas): etiqueta casper-rw; live-boot (Debian y derivadas): persistence
ventoy_persistence_kind() {
    case $(basename "$1") in
        ubuntu-*|kubuntu-*|xubuntu-*|lubuntu-*|ubuntu-mate-*|ubuntu-budgie-*|linuxmint-*|Zorin-OS-*|pop-os_*|neon-*) echo casper ;;
        debian-live-*|lmde-*|kali-linux-*-live-*) echo live-boot ;;
    esac
}
#@@ ventoy_persistence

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
#@@ ventoy_update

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
#@@ ventoy_menu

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
