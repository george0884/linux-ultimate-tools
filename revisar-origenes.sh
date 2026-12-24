#!/bin/bash
# ============================================================
# Revisa que los orígenes externos de origenes.conf sigan funcionando
#
#   - cada dirección responde
#   - cada clave se baja, es una clave válida y su huella es la fijada (si hay una fijada)
#   - cada clave no está vencida ni vence en los próximos 90 días: aviso aparte,
#     para el issue «claves por vencer», así hay tiempo de cambiarla antes de que apt falle
#   - cada repositorio apt está firmado por esa clave y tiene la suite, los componentes y
#     las arquitecturas que usan los scripts
#   - las páginas y APIs todavía tienen lo que los scripts buscan en ellas
#   - las versiones fijadas: avisa si salió una más nueva
#
# Uso: bash revisar-origenes.sh [opciones]     (o "bash armar.sh --origenes [opciones]")
#   --distro NOMBRE    solo los orígenes de ubuntu, debian o arch
#   --apt              además agrega de verdad cada repositorio apt y corre "apt-get update"
#                      (necesita root: es para un contenedor de prueba, como hace GitHub)
#   --enlaces          además revisa los enlaces que los scripts solo muestran en pantalla
#   --isos             además prueba que se encuentren todas las ISOs de la opción de crear USB
#   --sin-origenes     no revisa origenes.conf (para correr solo --enlaces o --isos)
#   --resumen ARCHIVO  deja el resultado en Markdown (para el resumen o el issue de GitHub)
#
# Termina con error si algo está roto. Los avisos (versión nueva, huella sin fijar, enlace
# informativo caído) se muestran pero no cuentan como error.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")" || exit 2

DISTRO="" APT_REAL=false ENLACES=false ISOS=false ORIGENES=true RESUMEN=""
while [ $# -gt 0 ]; do
    case $1 in
        --distro) DISTRO="${2:-}"; shift ;;
        --apt) APT_REAL=true ;;
        --enlaces) ENLACES=true ;;
        --isos) ISOS=true ;;
        --sin-origenes) ORIGENES=false ;;
        --resumen) RESUMEN="${2:-}"; shift ;;
        -h|--ayuda) sed -n '2,/^# =====/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
        *) echo "Opción desconocida: $1 (mira --ayuda)" >&2; exit 2 ;;
    esac
    shift
done
case $DISTRO in ""|ubuntu|debian|arch) ;; *) echo "--distro: ubuntu, debian o arch" >&2; exit 2 ;; esac

if [ -t 1 ]; then
    R='\033[0;31m' G='\033[0;32m' Y='\033[1;33m' C='\033[0;36m' B='\033[1m' N='\033[0m'
else
    R='' G='' Y='' C='' B='' N=''
fi
for cmd in curl gpg gpgv awk; do
    command -v "$cmd" > /dev/null || { echo "Falta $cmd" >&2; exit 2; }
done

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
export GNUPGHOME="$TMP/gnupg"
mkdir -m 700 "$GNUPGHOME"

ERRORES=() AVISOS=() VENCEN=() BIEN=0
DIAS_VENCE=90
bien()  { printf "  ${G}✓${N} %s\n" "$1"; BIEN=$((BIEN + 1)); }
aviso() { printf "  ${Y}⚠${N} %s\n" "$1"; AVISOS+=("**$ID** — $1"); }
error() { printf "  ${R}✗${N} %s\n" "$1"; ERRORES+=("**$ID** — $1"); }
nota()  { printf "  ${C}·${N} %s\n" "$1"; }

# ------------------------------------------------------------
# Lee origenes.conf (con las mismas reglas que armar.sh)
# ------------------------------------------------------------
declare -A V
IDS=()
while IFS=$'\t' read -r id k v; do
    if [ "$k" = "" ]; then IDS+=("$id"); continue; fi
    V[$id.$k]=$v
done < <(awk '
    function trim(t) { sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t); return t }
    /^[ \t]*(#|$)/ { next }
    /^\[[a-z0-9_]+\][ \t]*$/ { id = $0; sub(/^\[/, "", id); sub(/\].*/, "", id); print id; next }
    { i = index($0, "="); if (!i || id == "") { print "origenes.conf:" FNR ": no entiendo esta línea" > "/dev/stderr"; exit 2 }
      print id "\t" trim(substr($0, 1, i - 1)) "\t" trim(substr($0, i + 1)) }
' origenes.conf) || exit 2
[ ${#IDS[@]} -gt 0 ] || { echo "origenes.conf está vacío o no se pudo leer" >&2; exit 2; }

# Completa los "{nombre}": primero con los que se pasen (nombre=valor), después con los de "prueba"
completar() {
    local v="$1" kv
    shift
    for kv in "$@" ${V[$ID.prueba]-}; do
        v=${v//"{${kv%%=*}}"/${kv#*=}}
    done
    printf '%s' "$v"
}

UA="Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0"
# Baja una dirección a un archivo (o a la salida)
bajar() {
    local auth=()
    [[ "$1" == https://api.github.com/* ]] && [ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
    curl -fsSL --retry 2 --retry-delay 3 --connect-timeout 20 -m 90 -A "$UA" "${auth[@]}" -o "$2" \
        -w '%{http_code}' "$1" > "$TMP/codigo" 2> "$TMP/curl.err"
}
# ¿Responde? Primero sin bajar nada (HEAD); si el servidor no lo acepta, los primeros bytes
responde() {
    local code
    curl -fsSIL --retry 2 --retry-delay 3 --connect-timeout 20 -m 60 -A "$UA" -o /dev/null "$1" 2> /dev/null && return 0
    code=$(curl -sSL --retry 2 --connect-timeout 20 -m 60 -A "$UA" -r 0-1023 -o /dev/null -w '%{http_code}' "$1" 2> "$TMP/curl.err")
    echo "$code" > "$TMP/codigo"
    [[ "$code" == 2?? ]] && return 0
    echo "HTTP ${code:-sin respuesta}$(sed -n '1s/^curl: ([0-9]*) / · /p' "$TMP/curl.err")" > "$TMP/curl.err"
    return 1
}
# Una falla de red: si parece pasajera (el sitio no respondió, se cayó o bloquea a los servidores
# como los de GitHub: sin respuesta, 403, 429 o 5xx) es un aviso; si no (404, 410...), un error
falla_red() {
    local code
    code=$(cat "$TMP/codigo" 2>/dev/null)
    if [[ "${code:-000}" =~ ^(000|403|429|5..)$ ]]; then
        aviso "$1 — puede ser pasajero o que el sitio bloquee servidores (HTTP ${code:-000}); si se repite, revisarlo"
    else
        error "$1"
    fi
}
motivo() { sed -n '1{s/^curl: ([0-9]*) //;p}' "$TMP/curl.err" 2>/dev/null; }

# Vencimiento de cada clave principal de un archivo: "huella fecha" (fecha en segundos; vacía si no
# vence). Cuenta lo que vence primero entre la clave principal y la última subclave que firma.
vencimientos() {
    gpg --batch --show-keys --with-colons "$1" 2>/dev/null | awk -F: '
        function fin() { if (fpr != "") { e = pe; if (se != "inf" && (e == "" || se < e)) e = se; print fpr, e } }
        $1 == "pub" { fin(); fpr = ""; pe = $7; se = ($12 ~ /s/) ? ($7 == "" ? "inf" : $7) : ""; quiero = 1; next }
        $1 == "fpr" && quiero { fpr = $10; quiero = 0; next }
        $1 == "sub" && $2 != "r" && $12 ~ /s/ { if ($7 == "" || se == "inf") se = "inf"; else if (se == "" || $7 > se) se = $7 }
        END { fin() }'
}
# Avisa si alguna clave del archivo venció o vence pronto
revisar_vencimiento() {
    local fp e dias fecha
    while read -r fp e; do
        [ -n "$e" ] || continue
        dias=$(( (e - $(date +%s)) / 86400 ))
        fecha=$(date -u -d "@$e" +%Y-%m-%d)
        if [ "$dias" -lt 0 ]; then
            error "la clave $fp venció el $fecha: apt rechaza el repositorio hasta que se cambie"
            VENCEN+=("**$ID** — la clave \`$fp\` **venció** el $fecha")
        elif [ "$dias" -le "$DIAS_VENCE" ]; then
            aviso "la clave $fp vence el $fecha (en $dias días): ver si ya hay una nueva y fijarla en origenes.conf"
            VENCEN+=("**$ID** — la clave \`$fp\` vence el **$fecha** (en $dias días)")
        else
            bien "la clave $fp vence el $fecha"
        fi
    done < <(vencimientos "$2")
}
# Huellas de las claves principales de un archivo de claves
huellas() { gpg --batch --show-keys --with-colons "$1" 2>/dev/null | awk -F: '$1 == "pub" {p = 1; next} $1 == "fpr" && p {print $10; p = 0}'; }

# ¿Este origen va en el script de la distribución pedida?
de_la_distro() {
    local d="$1"
    [ -z "$d" ] && return 0
    [ -z "${V[$ID.distros]-}" ] && return 0
    [[ " ${V[$ID.distros]} " == *" $d "* ]]
}

# ------------------------------------------------------------
# Repositorios apt
# ------------------------------------------------------------
SISTEMA="" CODENAME="" ARQ_SISTEMA=""
if $APT_REAL; then
    [ "$(id -u)" -eq 0 ] || { echo "--apt necesita root (es para un contenedor de prueba)" >&2; exit 2; }
    command -v apt-get > /dev/null || { echo "--apt necesita un sistema con apt" >&2; exit 2; }
    # shellcheck disable=SC1091
    SISTEMA=$(. /etc/os-release && echo "$ID")
    # shellcheck disable=SC1091
    CODENAME=$(. /etc/os-release && echo "${VERSION_CODENAME:-}")
    ARQ_SISTEMA=$(dpkg --print-architecture)
    [ -n "$DISTRO" ] || DISTRO=$SISTEMA
fi

# La clave del origen (campo clave): que se baje, sea una clave, tenga la huella fijada y no
# venza pronto. La deja en "$1/clave"; falla si no se puede usar
revisar_clave() {
    local dir="$1" clave got want fp
    mkdir -p "$dir"
    clave=${V[$ID.clave]}
    if ! bajar "$clave" "$dir/clave"; then
        falla_red "no se pudo bajar la clave $clave ($(motivo))"
        return 1
    fi
    got=$(huellas "$dir/clave")
    if [ -z "$got" ]; then
        error "lo que se bajó de $clave no es una clave"
        return 1
    fi
    want=${V[$ID.huella]-}
    if [ -z "$want" ]; then
        aviso "clave sin huella fijada; la actual es: ${got//$'\n'/ }. Comprobarla en la página oficial y fijarla en origenes.conf"
    else
        for fp in $got; do
            if [[ " $want " != *" $fp "* ]]; then
                error "la clave cambió: tiene la huella $fp, que no está en origenes.conf (los scripts no la aceptan)"
                return 1
            fi
        done
        bien "clave con la huella fijada (${got//$'\n'/ })"
    fi
    revisar_vencimiento "$clave" "$dir/clave"
}

revisar_apt() {
    local url suite comp arq clave dir rel firmado c a lista salida
    url=${V[$ID.url]%/}
    suite=$(completar "${V[$ID.suite]}")
    $APT_REAL && [ -n "$CODENAME" ] && suite=$(completar "${V[$ID.suite]}" codename="$CODENAME")
    comp=${V[$ID.comp]-main}
    arq=${V[$ID.arq]-}
    dir="$TMP/$ID"
    mkdir -p "$dir"

    # La clave
    revisar_clave "$dir" || return
    clave=${V[$ID.clave]}
    if grep -q 'BEGIN PGP' "$dir/clave"; then
        gpg --batch --yes --dearmor -o "$dir/clave.gpg" "$dir/clave" 2>/dev/null
    else
        cp "$dir/clave" "$dir/clave.gpg"
    fi

    # El índice del repositorio, firmado con esa clave
    if bajar "$url/dists/$suite/InRelease" "$dir/InRelease"; then
        rel="$dir/InRelease"
        gpgv --keyring "$dir/clave.gpg" "$rel" > "$dir/gpgv" 2>&1 && firmado=true || firmado=false
    elif bajar "$url/dists/$suite/Release" "$dir/Release" && bajar "$url/dists/$suite/Release.gpg" "$dir/Release.gpg"; then
        rel="$dir/Release"
        gpgv --keyring "$dir/clave.gpg" "$dir/Release.gpg" "$rel" > "$dir/gpgv" 2>&1 && firmado=true || firmado=false
    else
        if [[ "${V[$ID.suite]}" == *"{codename}"* ]]; then
            aviso "no tiene la suite \"$suite\" (el script avisa y no lo agrega en esa versión)"
        else
            falla_red "no se encontró $url/dists/$suite/InRelease ni Release ($(motivo))"
        fi
        return
    fi
    if ! $firmado; then
        local firma
        firma=$(grep -oE '(key|clave) (ID )?[0-9A-F]{16,40}' "$dir/gpgv" | grep -oE '[0-9A-F]{16,40}' | sort -u | tr '\n' ' ')
        error "el repositorio ($suite) no está firmado con la clave de origenes.conf: apt lo va a rechazar${firma:+ (lo firma la clave ${firma% })}"
        return
    fi
    for c in $comp; do
        grep -qE "^Components:.*( |/)$c( |\$)" "$rel" || { error "la suite $suite ya no tiene el componente \"$c\""; return; }
    done
    for a in $arq; do
        grep -qE "^Architectures:.* $a( |\$)" "$rel" || { error "la suite $suite ya no tiene paquetes para $a"; return; }
    done
    bien "repositorio $url ($suite $comp${arq:+, $arq}) firmado con esa clave"

    # De verdad: agregarlo y "apt-get update"
    $APT_REAL || return
    if [ -n "$arq" ] && [[ " $arq " != *" $ARQ_SISTEMA "* ]]; then
        nota "no se prueba con apt: no tiene paquetes para $ARQ_SISTEMA"
        return
    fi
    install -d -m 0755 /etc/apt/keyrings
    install -m 0644 "$dir/clave.gpg" "/etc/apt/keyrings/ut-prueba-$ID.gpg"
    lista="/etc/apt/sources.list.d/ut-prueba-$ID.list"
    echo "deb [signed-by=/etc/apt/keyrings/ut-prueba-$ID.gpg] $url $suite $comp" > "$lista"
    salida=$(apt-get update -o Dir::Etc::sourcelist="$lista" -o Dir::Etc::sourceparts=- \
        -o APT::Get::List-Cleanup=0 2>&1)
    local rc=$?
    rm -f "$lista" "/etc/apt/keyrings/ut-prueba-$ID.gpg"
    if [ $rc -ne 0 ] || grep -qE '^(W|E|Err):' <<< "$salida"; then
        error "apt-get update falla en $SISTEMA $CODENAME: $(grep -E '^(W|E|Err):' <<< "$salida" | head -3 | tr '\n' ' ')"
    else
        bien "apt-get update funciona en $SISTEMA $CODENAME"
    fi
}

# ------------------------------------------------------------
# Versión fijada (version + indice + patron) y versiones conocidas (versiones + variable)
# ------------------------------------------------------------
ultima_en_indice() {   # carpeta -> la versión más nueva según el patrón
    bajar "$1" "$TMP/indice" || return 1
    grep -oE "${V[$ID.patron]}" "$TMP/indice" | sed -nE "s/^${V[$ID.patron]}\$/\\1/p" | sort -uV | tail -1
}
revisar_versiones() {
    local var=${V[$ID.variable]-} vals=${V[$ID.versiones]-} v ultimo sig indice ultima
    if [ -n "$var" ] && [ -n "$vals" ]; then
        for v in $vals; do
            if ! bajar "$(completar "${V[$ID.indice]}" "$var=$v")" "$TMP/indice"; then
                falla_red "no responde la carpeta para $var $v ($(motivo))"
            elif grep -qE "${V[$ID.patron]}" "$TMP/indice"; then
                bien "existe para $var $v"
            else
                error "ya no existe para $var $v ($(completar "${V[$ID.indice]}" "$var=$v"))"
            fi
        done
        ultimo=$(tr ' ' '\n' <<< "$vals" | sort -V | tail -1)
        if [[ "$ultimo" =~ ^[0-9]+$ ]]; then
            sig=$((ultimo + 1))
            if bajar "$(completar "${V[$ID.indice]}" "$var=$sig")" "$TMP/indice" && grep -qE "${V[$ID.patron]}" "$TMP/indice"; then
                aviso "ya existe para $var $sig: agregarlo en origenes.conf (versiones) y en el script"
            fi
        fi
    fi
    if [ -n "${V[$ID.version]-}" ] && [ -n "${V[$ID.indice]-}" ]; then
        indice=$(completar "${V[$ID.indice]}")
        if ! ultima=$(ultima_en_indice "$indice"); then
            falla_red "no responde $indice ($(motivo))"
        elif [ -z "$ultima" ]; then
            error "no se encontró ninguna versión en $indice (patrón: ${V[$ID.patron]})"
        elif [ "$ultima" = "${V[$ID.version]}" ]; then
            bien "versión fijada ${V[$ID.version]} es la última"
        elif [ "$(printf '%s\n%s\n' "$ultima" "${V[$ID.version]}" | sort -V | tail -1)" = "$ultima" ]; then
            aviso "versión fijada ${V[$ID.version]}, ya salió la $ultima: probarla y cambiarla en origenes.conf"
        else
            bien "versión fijada ${V[$ID.version]} (la última publicada es $ultima)"
        fi
    fi
}

# ------------------------------------------------------------
# Páginas y APIs: tienen que seguir teniendo lo que buscan los scripts
# ------------------------------------------------------------
revisar_patron() {
    local campo url
    for campo in pagina lista api rss url; do
        url=${V[$ID.$campo]-}
        [ -n "$url" ] && break
    done
    [ -n "$url" ] || return
    url=$(completar "$url")
    if ! bajar "$url" "$TMP/pagina"; then
        falla_red "no responde $url ($(motivo))"
    elif grep -qE -- "${V[$ID.patron]}" "$TMP/pagina"; then
        bien "$url tiene lo que busca el script"
    else
        error "$url ya no tiene lo que busca el script (patrón: ${V[$ID.patron]}): la página o la API cambió"
    fi
    YA_PROBADA=$url
}

# ------------------------------------------------------------
# Cada origen
# ------------------------------------------------------------
$ORIGENES && echo -e "${B}Orígenes externos de origenes.conf${N}${DISTRO:+ (los de $DISTRO)}"
$ORIGENES || IDS=()
for ID in "${IDS[@]}"; do
    de_la_distro "$DISTRO" || continue
    tipo=${V[$ID.tipo]-}
    # Con --apt (en los contenedores) solo los repositorios: lo demás ya se revisa aparte
    $APT_REAL && [ "$tipo" != apt ] && continue
    echo -e "\n${B}${V[$ID.nombre]:-$ID}${N} ${C}[$ID]${N}"
    YA_PROBADA=""
    if [ "$tipo" = apt ]; then
        revisar_apt
    else
        # Las descargas firmadas (por ejemplo Tails): su clave, como la de los repositorios
        [ -n "${V[$ID.clave]-}" ] && revisar_clave "$TMP/$ID"
        [ -n "${V[$ID.patron]-}" ] && [ -z "${V[$ID.indice]-}" ] && revisar_patron
    fi
    revisar_versiones
    # Las demás direcciones: que respondan
    for k in $(printf '%s\n' "${!V[@]}" | sed -n "s/^$ID\.//p" | sort); do
        case $k in clave|indice|patron|info|prueba|huella) continue ;; esac
        [ "$tipo" = apt ] && [ "$k" = url ] && continue
        url=${V[$ID.$k]}
        [[ "$url" == http* ]] || continue
        url=$(completar "$url" version="${V[$ID.version]-}")
        [ "$url" = "$YA_PROBADA" ] && continue
        if [[ "$url" == *"{"* ]]; then
            nota "$k: se completa al usarlo ($url), no se prueba sola"
        elif responde "$url"; then
            bien "$k responde: $url"
        else
            falla_red "$k no responde: $url ($(cat "$TMP/curl.err"))"
        fi
    done
done

# ------------------------------------------------------------
# Enlaces que los scripts solo muestran (documentación, créditos): solo avisos
# ------------------------------------------------------------
if $ENLACES; then
    ID=enlaces
    echo -e "\n${B}Enlaces informativos de los scripts${N}"
    # Los de partes/ (los de origenes.conf ya no están ahí). Sin los que se completan al usarlos
    # ($variable), las expresiones regulares, el ejemplo y las APIs que solo responden con datos
    mapfile -t enlaces < <(grep -ohE 'https?://[^ "'"'"'|)<>]+' partes/*.sh \
        | sed 's/[.,;:]*$//; s/\${NC}$//' \
        | grep -vE '[$\\{}*[(]|//(mirror\.ejemplo|www\.w3\.org)|/api$' | sort -u)
    declare -A conocida
    for k in "${!V[@]}"; do conocida[${V[$k]%/}]=1; done
    for url in "${enlaces[@]}"; do
        [ -n "${conocida[${url%/}]-}" ] && continue
        if responde "$url"; then
            bien "$url"
        else
            aviso "enlace caído: $url ($(cat "$TMP/curl.err"))"
        fi
    done
fi

# ------------------------------------------------------------
# ISOs de la opción de crear USB (el propio script las busca, sin bajarlas)
# ------------------------------------------------------------
if $ISOS; then
    ID=isos
    echo -e "\n${B}ISOs de la opción de crear USB${N}"
    antes=$((${#ERRORES[@]} + ${#AVISOS[@]}))
    if bash ./ubuntu-ultimate-tools.sh --probar-descargas > "$TMP/isos" 2>&1; then
        bien "se encuentran todas las ISOs y sus sumas ($(sed 's/\x1b\[[0-9;]*m//g' "$TMP/isos" | grep -c '✓') sistemas)"
    else
        while IFS= read -r l; do
            # Microsoft no da los enlaces de Windows a las IP de servidores (como las de GitHub)
            if [[ "$l" == Windows* ]] && [ -n "${GITHUB_ACTIONS:-}" ]; then
                aviso "$l (Microsoft no se los da a los servidores de GitHub: probarlo en una PC)"
            else
                error "$l"
            fi
        done < <(sed 's/\x1b\[[0-9;]*m//g' "$TMP/isos" | grep '✗' | sed 's/^ *✗ *//; s/  */ /g')
        [ $((${#ERRORES[@]} + ${#AVISOS[@]})) -gt "$antes" ] || error "falló la prueba de descargas: $(tail -n 3 "$TMP/isos" | tr '\n' ' ')"
    fi
fi

# ------------------------------------------------------------
# Resultado
# ------------------------------------------------------------
echo -e "\n${B}Resultado:${N} ${G}$BIEN bien${N} · ${Y}${#AVISOS[@]} avisos${N} · ${R}${#ERRORES[@]} errores${N}"
if [ -n "$RESUMEN" ]; then
    {
        titulo="Orígenes externos"
        $ORIGENES || titulo=""
        $ENLACES && titulo="${titulo:+$titulo, }enlaces informativos"
        $ISOS && titulo="${titulo:+$titulo, }ISOs"
        echo "### ${titulo^}${DISTRO:+ · $DISTRO${CODENAME:+ $CODENAME}}"
        echo
        echo "✓ $BIEN bien · ⚠ ${#AVISOS[@]} avisos · ✗ ${#ERRORES[@]} errores"
        if [ ${#ERRORES[@]} -gt 0 ]; then
            echo; echo "#### ✗ Errores"; printf -- '- %s\n' "${ERRORES[@]}"
        fi
        if [ ${#AVISOS[@]} -gt 0 ]; then
            echo; echo "#### ⚠ Avisos"; printf -- '- %s\n' "${AVISOS[@]}"
        fi
        # El workflow junta estas líneas (empiezan con "- 🔑") en el issue «claves por vencer»
        if [ ${#VENCEN[@]} -gt 0 ]; then
            echo; echo "#### 🔑 Claves por vencer"; printf -- '- 🔑 %s\n' "${VENCEN[@]}"
        fi
        echo
    } >> "$RESUMEN"
fi
[ ${#ERRORES[@]} -eq 0 ]
