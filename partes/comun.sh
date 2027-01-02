#@ partes/comun.sh — Base compartida por los tres scripts: mensajes, confirmaciones, barra de avance, menús de selección, RAM y swap, red, energía, temas, accesos directos, información del sistema y avisos.
#@ Pieza para armar los scripts: no se ejecuta sola. Después de editarla corre "bash armar.sh".
#@ Cada "#@@ nombre" empieza una función o un bloque; las líneas "#@" no pasan a los scripts.
#@@ datos_version
# Versión de Linux Ultimate Tools (la misma en los tres scripts). Al cambiarla, agrega su entrada en
# CHANGELOG.md: "bash armar.sh --comprobar" avisa si falta
UT_VERSION="3.34.0"
UT_VERSION_DATE="2027-01-02"
#@@ idioma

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
    echo -e "\n${CYAN}🌐 $(t 'Idioma / Language')${NC}\n"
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
#@@ tema

# Colores del script (opción «T» del menú principal; no cambia la terminal ni el escritorio). Un tema es fondo, letra
# y matiz: el matiz pinta títulos y menús (CYAN, BLUE, PURPLE) y el verde, el amarillo y el rojo siguen diciendo
# bien, cuidado y error. Se guarda en $STATE_DIR/tema como "fondo letra matiz", o el nombre de un tema especial.
# Son colores de 256 (todas las terminales de hoy; en la consola de texto sin escritorio se ven aproximados).
# Fondo: nombre|etiqueta|color (vacío: el de la terminal)|1 si es claro
#@textos 2
# shellcheck disable=SC2034  # se usa por su nombre (ut_theme_field, ut_theme_pick)
UT_FONDOS=(
    "terminal|El de la terminal||0"
    "negro|Negro|16|0"
    "carbon|Gris carbón|235|0"
    "marino|Azul marino|17|0"
    "ciruela|Ciruela|53|0"
    "papel|Blanco papel|255|1"
    "crema|Crema|230|1"
)
# Letra: nombre|etiqueta|color (vacío: según el fondo)|1 si es clara
#@textos 2
# shellcheck disable=SC2034  # se usa por su nombre (ut_theme_field, ut_theme_pick)
UT_LETRAS=(
    "auto|Automática (según el fondo)||"
    "blanco|Blanco|15|1"
    "grisclaro|Gris claro|250|1"
    "celeste|Celeste|153|1"
    "verde|Verde fósforo|46|1"
    "ambar|Ámbar|214|1"
    "grisoscuro|Gris oscuro|238|0"
    "negro|Negro|16|0"
)
# Matiz: nombre|etiqueta|3 colores sobre fondo oscuro|3 colores sobre fondo claro (para CYAN, BLUE y PURPLE)
#@textos 2
# shellcheck disable=SC2034  # se usa por su nombre (ut_theme_field, ut_theme_pick)
UT_MATICES=(
    "celeste|Celeste|117 75 153|31 25 67"
    "azul|Azul|75 111 69|25 19 61"
    "violeta|Violeta|141 177 183|91 97 133"
    "rosa|Rosa|211 218 175|162 125 168"
    "naranja|Naranja|215 209 223|166 130 172"
    "ambar|Ámbar|221 179 229|136 130 94"
    "verde|Verde|114 78 150|28 29 64"
)
# Temas armados: nombre|etiqueta|fondo letra matiz (o clasico, contraste, monocromo)
#@textos 2
UT_TEMAS=(
    "clasico|Clásico (el de siempre)|clasico"
    "argentina|Celeste y blanco 🇦🇷|terminal blanco celeste"
    "medianoche|Medianoche|marino grisclaro azul"
    "carbon|Carbón y violeta|carbon blanco violeta"
    "fosforo|Fósforo verde (monitor de antes)|negro verde verde"
    "ambar|Ámbar retro|negro ambar ambar"
    "rosa|Rosa sobre ciruela|ciruela blanco rosa"
    "papel|Papel (fondo claro)|papel negro azul"
    "crema|Crema y naranja|crema grisoscuro naranja"
    "contraste|Alto contraste|contraste"
    "monocromo|Sin colores (solo negrita)|monocromo"
)
UT_THEME="clasico"
UT_THEME_BG=""
# Un campo de la fila "nombre|..." de una de las listas de arriba (vacío si no está)
ut_theme_field() {
    local -n list=$1
    local row
    for row in "${list[@]}"; do
        [ "${row%%|*}" = "$2" ] && { cut -d'|' -f"$3" <<< "$row"; return 0; }
    done
    return 1
}
# Pone los colores de un tema: los nombres de UT_TEMAS o "fondo letra matiz"
ut_theme_apply() {
    local spec=$1 f l m bg light fg acc red green yellow base c1 c2 c3
    BOLD='\033[1m' DIM='\033[2m' UT_THEME_BG=""
    [ -n "$spec" ] && ut_theme_field UT_TEMAS "$spec" 3 > /dev/null && spec=$(ut_theme_field UT_TEMAS "$spec" 3)
    case $spec in
        monocromo)
            RED='\033[0;1m' GREEN='\033[0m' YELLOW='\033[0;1m' BLUE='\033[0m' PURPLE='\033[0m' CYAN='\033[0;1m'
            NC='\033[0m'
            return 0 ;;
        contraste)
            UT_THEME_BG=16
            base='\033[0;38;5;15;48;5;16'
            RED="$base;1;38;5;196m" GREEN="$base;1;38;5;46m" YELLOW="$base;1;38;5;226m"
            BLUE="$base;1;38;5;45m" PURPLE="$base;1;38;5;207m" CYAN="$base;1;38;5;51m" NC="${base}m"
            return 0 ;;
        clasico|"") ;;
        *)
            read -r f l m <<< "$spec"
            if ut_theme_field UT_FONDOS "$f" 1 > /dev/null && ut_theme_field UT_LETRAS "$l" 1 > /dev/null \
                && ut_theme_field UT_MATICES "$m" 1 > /dev/null; then
                bg=$(ut_theme_field UT_FONDOS "$f" 3)
                light=$(ut_theme_field UT_FONDOS "$f" 4)
                fg=$(ut_theme_field UT_LETRAS "$l" 3)
                [ -z "$fg" ] && [ -n "$bg" ] && { [ "$light" = 1 ] && fg=235 || fg=252; }
                if [ "$light" = 1 ]; then
                    acc=$(ut_theme_field UT_MATICES "$m" 4); red=160 green=28 yellow=136
                else
                    acc=$(ut_theme_field UT_MATICES "$m" 3); red=203 green=114 yellow=221
                fi
                read -r c1 c2 c3 <<< "$acc"
                # Cada color empieza por 0 (como los clásicos) y vuelve a poner la letra y el fondo del tema
                base='\033[0'${fg:+;38;5;$fg}${bg:+;48;5;$bg}
                UT_THEME_BG=$bg
                RED="$base;38;5;${red}m" GREEN="$base;38;5;${green}m" YELLOW="$base;1;38;5;${yellow}m"
                BLUE="$base;38;5;${c2}m" PURPLE="$base;38;5;${c3}m" CYAN="$base;38;5;${c1}m" NC="${base}m"
                return 0
            fi ;;
    esac
    RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' BLUE='\033[0;34m' PURPLE='\033[0;35m' CYAN='\033[0;36m'
    NC='\033[0m'
}
# El tema guardado; con NO_COLOR (la convención de las terminales para no usar colores), sin colores
ut_theme_init() {
    [ -f "$STATE_DIR/tema" ] && UT_THEME=$(<"$STATE_DIR/tema")
    if [ -n "${NO_COLOR:-}" ]; then ut_theme_apply monocromo; else ut_theme_apply "$UT_THEME"; fi
    [ -t 1 ] && [ -n "$UT_THEME_BG" ] && printf '%b' "$NC"
    return 0
}
# Una muestra del tema con sus propios colores (se llama en un subshell para no cambiar el actual)
ut_theme_sample() {
    ut_theme_apply "$1"
    printf '%b' "$NC ${CYAN}${BOLD}$(t 'Título')$NC ${BLUE}$(t 'menú')$NC ${PURPLE}$(t 'sección')$NC $(t 'texto') ${GREEN}✓$NC ${YELLOW}⚠$NC ${RED}✗$NC "
}
# Rellena con espacios hasta N lugares contando letras (printf cuenta bytes y los acentos ocupan dos)
ut_pad() { local LC_ALL=C.UTF-8; printf '%s%*s' "$1" $(($2 > ${#1} ? $2 - ${#1} : 0)) ''; }
# Elige una fila de una de las listas; deja el nombre en UT_PICK. $3: cómo se muestra cada fila (fondo, letra o matiz)
ut_theme_pick() {
    local -n rows=$1
    local title=$2 kind=$3 i=1 row name label sample choice
    echo -e "\n${CYAN}${BOLD}$title${NC}\n"
    for row in "${rows[@]}"; do
        IFS='|' read -r name label _ <<< "$row"
        case $kind in
            fondo) sample=$(ut_theme_sample "$name auto celeste") ;;
            letra) sample=$(ut_theme_sample "$UT_PICK_F $name celeste") ;;
            matiz) sample=$(ut_theme_sample "$UT_PICK_F $UT_PICK_L $name") ;;
        esac
        printf "  ${CYAN}%2d)${NC} %s %s%b\n" "$i" "$(ut_pad "$(t_item "$label")" 30)" "$sample" "$NC"
        i=$((i + 1))
    done
    echo -e "\n  ${CYAN} 0)${NC} $(t '↩️ Volver')\n"
    read -r -p "🔢 $(t 'Opción (0-%s): ' "${#rows[@]}")" choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#rows[@]}" ] || return 1
    UT_PICK=${rows[$((choice - 1))]%%|*}
}
ut_theme_save() {
    UT_THEME=$1
    ut_theme_apply "$UT_THEME"
    mkdir -p "$STATE_DIR" && echo "$UT_THEME" > "$STATE_DIR/tema"
    [ -n "$UT_THEME_BG" ] || printf '\033[0m'
    log_success "$(t 'Colores cambiados: se ven en todo el script y quedan guardados')"
    sleep 1
}
# Opción «T» del menú principal
theme_menu() {
    local i row name label spec option total mark light_f light_l
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "$(box_line "$(t '🎨 COLORES DEL SCRIPT')")"
        echo -e "${NC}"
        echo -e "  $(t 'Cambian solo los colores de este script, no los de la terminal ni los del escritorio.')"
        echo -e "  $(t 'Cada tema se muestra con sus propios colores:')\n"
        i=1
        for row in "${UT_TEMAS[@]}"; do
            IFS='|' read -r name label spec <<< "$row"
            mark=""; [ "$UT_THEME" = "$name" ] || [ "$UT_THEME" = "$spec" ] && mark=" ✓"
            printf "  ${CYAN}%2d)${NC} %s %s%b%s\n" "$i" "$(ut_pad "$(t_item "$label")" 34)" "$(ut_theme_sample "$name")" "$NC" "$mark"
            i=$((i + 1))
        done
        total=$((${#UT_TEMAS[@]} + 1))
        mark=""; [[ "$UT_THEME" == *" "* ]] && ! printf '%s\n' "${UT_TEMAS[@]}" | cut -d'|' -f3 | grep -qxF "$UT_THEME" && mark=" ✓"
        printf "\n  ${CYAN}%2d)${NC} %s%s\n" "$total" "$(t '🛠️ Personalizado: elige el fondo, la letra y el matiz')" "$mark"
        [ -n "${NO_COLOR:-}" ] && echo -e "\n  ${YELLOW}⚠ $(t 'Tu terminal pide no usar colores (NO_COLOR): el tema se guarda, pero se ve sin colores.')${NC}"
        echo -e "\n  ${CYAN} 0)${NC} $(t '↩️ Volver')\n"
        read -r -p "🔢 $(t 'Opción (0-%s): ' "$total")" option
        if [[ "$option" =~ ^[0-9]+$ ]] && [ "$option" -ge 1 ] && [ "$option" -lt "$total" ]; then
            ut_theme_save "$(cut -d'|' -f1 <<< "${UT_TEMAS[$((option - 1))]}")"
        elif [ "$option" = "$total" ]; then
            UT_PICK_F="" UT_PICK_L=""
            ut_theme_pick UT_FONDOS "$(t '1/3 · Fondo')" fondo || continue
            UT_PICK_F=$UT_PICK
            ut_theme_pick UT_LETRAS "$(t '2/3 · Letra')" letra || continue
            UT_PICK_L=$UT_PICK
            ut_theme_pick UT_MATICES "$(t '3/3 · Matiz (títulos y menús)')" matiz || continue
            spec="$UT_PICK_F $UT_PICK_L $UT_PICK"
            echo -e "\n  $(t 'Así queda:') $(ut_theme_sample "$spec")$(printf '%b' "$NC")\n"
            light_f=$(ut_theme_field UT_FONDOS "$UT_PICK_F" 4)
            light_l=$(ut_theme_field UT_LETRAS "$UT_PICK_L" 4)
            if [ -n "$(ut_theme_field UT_FONDOS "$UT_PICK_F" 3)" ] && [ -n "$light_l" ] && [ "$light_f" = "$light_l" ]; then
                echo -e "  ${YELLOW}⚠ $(t 'Con ese fondo y esa letra casi no se lee.')${NC}"
            fi
            confirm "$(t '¿Usar estos colores?')" && ut_theme_save "$spec"
        else
            return 0
        fi
    done
}
# RAM en uso en el sistema y la que usa el script, en la línea de la versión de la cabecera (como en Plaython).
# Si no entra al lado, va en la línea de abajo, a la derecha. Se actualiza cada vez que se vuelve al menú
ut_version_line() {
    local LC_ALL=C.UTF-8 v r total avail used pct rss vw rw cols width col pad
    v="🔖 $(t 'Linux Ultimate Tools %s (%s)' "$UT_VERSION" "$UT_VERSION_DATE")"
    read -r total avail < <(awk '/^MemTotal:/ {t = $2} /^MemAvailable:/ {a = $2} END {print t + 0, a + 0}' /proc/meminfo 2> /dev/null)
    if [ "${total:-0}" -le 0 ]; then
        echo -e "${CYAN}$v${NC}"
        return 0
    fi
    used=$((total - avail))
    pct=$((used * 100 / total))
    rss=$(awk '/^VmRSS:/ {print $2}' "/proc/$$/status" 2> /dev/null)
    r="🧠 $(t 'RAM %s/%s GB' "$(awk -v k="$used" 'BEGIN {printf "%.1f", k / 1048576}')" "$(awk -v k="$total" 'BEGIN {printf "%.1f", k / 1048576}')")"
    [ -n "$rss" ] && r+=" · $(t 'script %s MB' $(((rss + 512) / 1024)))"
    col=$GREEN
    [ "$pct" -ge 60 ] && col=$YELLOW
    [ "$pct" -ge 85 ] && col=$RED
    # Lo que se ve: cada emoji ocupa dos lugares
    vw=$((${#v} + 1)) rw=$((${#r} + 1))
    cols=$(tput cols 2> /dev/null || echo 80)
    width=68
    [ "$cols" -lt "$width" ] && width=$cols
    if [ $((vw + 2 + rw)) -le "$width" ]; then
        pad=$((width - vw - rw))
        echo -e "${CYAN}$v${NC}$(printf '%*s' "$pad" '')${col}$r${NC}"
    elif [ $((vw + 2 + rw)) -le "$cols" ]; then
        echo -e "${CYAN}$v${NC}  ${col}$r${NC}"
    else
        pad=$((width - rw)); [ "$pad" -lt 0 ] && pad=0
        echo -e "${CYAN}$v${NC}"
        echo -e "$(printf '%*s' "$pad" '')${col}$r${NC}"
    fi
}
#@@ origen

# Un origen externo de la tabla ORIGEN (sale de origenes.conf), con sus "{nombre}" completados:
#   url=$(origen nvidia.url debian=13 version=1.1-1)
origen() {
    local v="${ORIGEN[$1]-}" kv
    if [ -z "$v" ]; then
        echo "✗ $(t 'Falta el origen "%s" en el script (avísanos en el repositorio)' "$1")" >&2
        return 1
    fi
    shift
    for kv in "$@"; do
        v=${v//"{${kv%%=*}}"/${kv#*=}}
    done
    printf '%s\n' "$v"
}
#@@ log

# ============================================================
# FUNCIONES DE LOG Y PROGRESO
# ============================================================

log() {
    local msg="$1"
    echo -e "$msg"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $(echo -e "$msg" | sed 's/\x1b\[[0-9;]*m//g')" >> "$LOG_FILE"
}
#@@ log_info

log_info() { log "${BLUE}ℹ $1${NC}"; }
#@@ log_success
log_success() { log "${GREEN}✓ $(criollo_prefix)$1${NC}"; }
#@@ ut_signature

# Firma del creador: al pie del menú principal y en --version
ut_signature() { echo -e "  ${DIM}🧉 $(t 'Hecho en Argentina por Oldtheone') · github.com/george0884${NC}"; }
#@@ ut_in_argentina

# ¿La PC está en la zona horaria de Argentina? (para las fechas patrias que solo se ven ahí)
ut_in_argentina() {
    [[ "${TZ:-}" == *America/Argentina/* ]] && return 0
    [[ "$(readlink -f /etc/localtime 2>/dev/null)" == */America/Argentina/* ]] && return 0
    grep -qs '^America/Argentina/' /etc/timezone
}
#@@ ut_special_day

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
#@@ ut_goodbye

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
    echo -e "  ${DIM}$(t '¿Te sirvió? Dale una ⭐ en %s' github.com/george0884/linux-ultimate-tools)${NC}"
    # Abierto desde el menú de aplicaciones, la ventana se cierra al salir: se espera para que se lea
    if [ "${UT_DESDE_MENU:-}" = 1 ] && [ -t 0 ]; then
        echo ""
        read -r -t 8 -p "  $(t 'La ventana se cierra sola en unos segundos (Enter para cerrarla ya)')" || true
        echo ""
    fi
}
#@@ open_repo

# Opción del menú «Web del proyecto y repositorio»: abre la web en el navegador y muestra también el
# repositorio y el grupo de Telegram; sin escritorio (por SSH, en un servidor) muestra los enlaces, y si está
# qrencode, también un código QR de la web para abrirla desde el celular
open_repo() {
    local url="https://george0884.github.io/linux-ultimate-tools"
    echo -e "\n${CYAN}🌐 $(t 'Web del proyecto:')${NC} ${BOLD}$url${NC}"
    echo -e "${CYAN}📦 $(t 'Repositorio (código, novedades y errores):')${NC} https://github.com/george0884/linux-ultimate-tools"
    echo -e "${CYAN}💬 $(t 'Grupo de Telegram:')${NC} https://t.me/GNULinuxGrupo"
    if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open > /dev/null; then
        setsid xdg-open "$url" > /dev/null 2>&1 < /dev/null &
        echo -e "${GREEN}✓ $(t 'Abriendo en el navegador...')${NC}"
    else
        echo -e "${YELLOW}ℹ $(t 'No hay un escritorio en esta sesión: abrí los enlaces en tu navegador.')${NC}"
        command -v qrencode > /dev/null && qrencode -t ANSIUTF8 "$url"
    fi
    echo -e "  ${DIM}$(t 'En la web, cómo instalarlo; en el repositorio, el manual y los avisos de errores (Issues). ¡Y dale una ⭐!')${NC}"
    pause
}
#@@ criollo_on

# Tono criollo: se prende y se apaga escribiendo "mate" en el menú principal (queda guardado).
# Solo cambia los mensajes de ánimo: nunca las advertencias ni las preguntas. Apagado en modo automático.
criollo_on() { ! ${AUTO_MODE:-false} && [ -f "$STATE_DIR/tono-criollo" ]; }
#@@ criollo_prefix

# Con el tono criollo, a veces un "¡Quedó joya!" delante de un mensaje de éxito
criollo_prefix() {
    criollo_on || return 0
    [ $((RANDOM % 3)) -eq 0 ] || return 0
    local f=("¡Quedó joya! " "¡Listo el pollo! " "¡Joya, che! " "¡De diez! ")
    echo -n "${f[RANDOM % ${#f[@]}]}"
}
#@@ criollo_tip

# Con el tono criollo, una frase para las tareas largas
criollo_tip() {
    criollo_on || return 0
    local f=("🧉 Mientras tanto, cebate un mate." "🧉 Esto tarda: buen momento para unos mates."
        "🧉 Andá poniendo la pava (guarda que no se hierva el agua).")
    echo -e "  ${CYAN}${f[RANDOM % ${#f[@]}]}${NC}"
}
#@@ mate_easter_egg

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
    echo "      |      |]    $(t 'Calentando el agua...')"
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
        echo -e "\n  ${RED}💨 $(t '¡Uh, se hirvió el agua! Se te lavó el mate.')${NC}"
        echo -e "  $(t 'Tirá la yerba y empezá de nuevo 🧉')"
    else
        echo -e "\n  ${GREEN}🧉 ${frases[RANDOM % ${#frases[@]}]}${NC}"
        echo -e "  $(t 'El mate está servido.')"
    fi
    mkdir -p "$STATE_DIR"
    if [ -f "$file" ]; then
        rm -f "$file"
        echo -e "\n  $(t 'Tono criollo:') ${BOLD}$(t 'APAGADO')${NC}  $(t '(escribe "mate" de nuevo para prenderlo)')"
    else
        touch "$file"
        echo -e "\n  $(t 'Tono criollo:') ${BOLD}$(t 'ACTIVADO')${NC}  $(t '(escribe "mate" de nuevo para apagarlo)')"
    fi
    echo ""
    pause
}
#@@ tor_service_started

# Después de instalar tor: que quede corriendo y explicar para qué sirve
tor_service_started() {
    if [ -d /run/systemd/system ]; then
        run "$(t 'No se pudo iniciar el servicio tor')" sudo systemctl enable --now tor
    fi
    log_success "$(t 'Tor instalado y corriendo')"
    echo -e "${CYAN}ℹ $(t 'Los programas que lo usen se conectan por SOCKS5 a') ${BOLD}127.0.0.1:9050${NC}${CYAN} $(t '(por ejemplo: torsocks programa).')${NC}"
    echo -e "${CYAN}  $(t 'Para navegar de forma anónima usa Tor Browser, que trae su propio Tor.')${NC}"
}
#@@ log_error
log_error() { log "${RED}✗ $1${NC}"; }
#@@ log_warning
log_warning() { log "${YELLOW}⚠ $1${NC}"; }
#@@ log_title
log_title() { log "\n${PURPLE}${BOLD}► $1${NC}\n"; }
#@@ box_title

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
#@@ clear

clear() {
    $AUTO_MODE && return 0
    # Con un tema de fondo, la pantalla se limpia con ese fondo
    [ -n "${UT_THEME_BG:-}" ] && printf '%b' "$NC"
    command clear
}
#@@ pause

pause() {
    $AUTO_MODE && return 0
    echo -e "\n${YELLOW}─────────────────────────────────────────────────────────${NC}"
    echo -e "${YELLOW}📌 $(t 'Presiona Enter para continuar...')${NC}"
    read -r
}
#@@ confirm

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
    [[ "$response" =~ ^([sSyY]|[sS][iI]|[sS]í|[sS]Í|[yY][eE][sS])$ ]]
}
#@@ submenu_run

# Corre una opción de un submenú en su propio subshell: si en una pregunta s/n respondes 0, se
# vuelve a ESE submenú (no al menú principal). Devuelve 2 si se canceló con 0
submenu_run() {
    ( MENU_SUBSHELL=1; "$@" )
    MENU_RC=$?
    return $MENU_RC
}
#@@ menu_pause

# Pausa después de una opción, salvo que se haya cancelado con 0 (no hay nada que leer)
menu_pause() {
    if [ "${MENU_RC:-0}" = 2 ]; then
        MENU_RC=0
        return 0
    fi
    MENU_RC=0
    pause
}
#@@ size_human

# Bytes a texto, como los muestra el sistema: 512 B, 12,3 KiB, 4,5 MiB, 1,2 GiB
size_human() {
    awk -v b="${1:-0}" 'BEGIN {
        split("B KiB MiB GiB TiB", u, " "); i = 1
        while (b >= 1024 && i < 5) { b /= 1024; i++ }
        s = (i == 1) ? sprintf("%d %s", b, u[i]) : sprintf("%.1f %s", b, u[i])
        sub(/\./, ",", s); print s
    }'
}
#@@ freed_report

# Al final de un paso de limpieza: cuánto espacio se liberó, solo si se borró algo
freed_report() {
    [[ "${1:-0}" =~ ^[0-9]+$ ]] && [ "$1" -gt 0 ] && echo -e "  ${GREEN}✓ $(t 'Se liberaron %s' "$(size_human "$1")")${NC}"
    return 0
}
#@@ run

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
#@@ show_command_errors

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
#@@ progress_wanted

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
#@@ progress_draw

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
#@@ run_with_progress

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
#@@ set_terminal_title

# Nombre del script en la pestaña y la ventana de la terminal (Konsole muestra la carpeta si no)
set_terminal_title() {
    [ -t 1 ] || return 0
    printf '\033]0;%s\007\033]30;%s\007' "$1" "$1"
    trap 'printf "\033]30;\007\033[0m"' EXIT
}
#@@ run_visible

# Como 'run', pero mostrando la salida en pantalla (para operaciones largas)
run_visible() {
    local desc="$1"
    shift
    echo "[$(date '+%H:%M:%S')] \$ $*" >> "$LOG_FILE"
    "$@" 2>&1 | tee -a "$LOG_FILE"
    local rc=${PIPESTATUS[0]}
    if [ "$rc" -ne 0 ]; then
        log_error "$(t '%s (código %s). Detalles en: %s' "$desc" "$rc" "$LOG_FILE")"
    fi
    return "$rc"
}
#@@ flatpak_install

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
#@@ set_sysctl

# Aplica un parámetro sysctl y lo deja persistente sin duplicar líneas
set_sysctl() {
    local key="$1" value="$2"
    run "$(t 'No se pudo aplicar %s=%s' "$key" "$value")" sudo sysctl -w "$key=$value"
    # Versiones anteriores añadían líneas repetidas en /etc/sysctl.conf
    sudo sed -i "/^${key//./\\.}=/d" /etc/sysctl.conf 2>/dev/null
    sudo touch "$SYSCTL_FILE"
    if grep -q "^${key//./\\.} *=" "$SYSCTL_FILE"; then
        sudo sed -i "s|^${key//./\\.} *=.*|$key = $value|" "$SYSCTL_FILE"
    else
        echo "$key = $value" | sudo tee -a "$SYSCTL_FILE" > /dev/null
    fi
}
#@@ datos_whiptail_colors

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
#@@ checklist_tool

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
        echo -e "${CYAN}ℹ $(t 'Las listas con casillas se ven mejor con '\''dialog'\'': resalta la línea donde está el cursor')${NC}" >&2
        echo -e "${CYAN}  (~$(t '300 KB, de los repositorios oficiales; se quita en %s → 1).' "$(menu_n deshacer)")${NC}" >&2
        if confirm "${CYAN}$(t '¿Instalar dialog?')${NC}" >&2; then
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
#@@ t_item

# Traduce la descripción de un elemento de una lista ("🦊 Firefox (...)"), también con " (ya instalado)" al final
t_item() {
    local s=$1 suf=""
    [[ "$s" == *" (ya instalado)" ]] && { s=${s% (ya instalado)}; suf=" $(t '(ya instalado)')"; }
    printf '%s%s' "$(t "$s")" "$suf"
}
#@@ checklist_select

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
    # Las listas se arman en español: las descripciones se traducen al mostrarlas
    if [ "$UT_LANG" != es ]; then
        local k on sys
        for k in "${!entries[@]}"; do
            entry=${entries[$k]} on="" sys=""
            [[ "$entry" == *"|"* ]] || continue
            [[ "$entry" == *"|ON" ]] && { on="|ON"; entry=${entry%|ON}; }
            desc=${entry#*|}
            [[ "$desc" == SYS::* ]] && { sys="SYS::"; desc=${desc#SYS::}; }
            entries[k]="${entry%%|*}|$sys$(t_item "$desc")$on"
        done
    fi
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
                if [ "$tool" = dialog ]; then desc="\\Z1⚠ $(t 'SISTEMA')\\Zn $desc"; else desc="⚠ $(t 'SISTEMA'): $desc"; fi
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
            $has_sys && text="$text\n\Z1⚠ $(t 'SISTEMA')\Zn = $(t 'herramienta del sistema o de tu distribución: quítala solo si sabes que no la usas')"
            # --no-mouse: con el ratón activado, en Termux tocar la pantalla ya no abre el teclado
            out=$(DIALOGRC="${DIALOGRC:-$rc_file}" NCURSES_NO_UTF8_ACS=1 dialog --no-mouse --colors --title " $title " --ok-label "$(t 'Aceptar')" --cancel-label "$(t 'Cancelar')" \
                --separate-output ${notags:+--no-tags} \
                --checklist "$text\n\n$(t 'Espacio: marcar/desmarcar · Flechas: moverse · Enter: aceptar')" \
                0 0 0 "${args[@]}" 3>&1 1>&2 2>&3)
            local rc=$?
            rm -f "$rc_file"
            [ $rc -eq 0 ] || return 1
        else
            $has_sys && text="$text\n⚠ $(t 'SISTEMA') = $(t 'herramienta del sistema o de tu distribución: quítala solo si sabes que no la usas')"
            out=$(NEWT_COLORS="${NEWT_COLORS:-$WHIPTAIL_COLORS}" \
                whiptail --title "$title" --ok-button "$(t 'Aceptar')" --cancel-button "$(t 'Cancelar')" \
                --separate-output ${notags:+--notags} \
                --checklist "$text\n\n$(t 'Espacio: marcar/desmarcar · Flechas: moverse · Enter: aceptar')" \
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
        [[ "${entry#*|}" == SYS::* ]] && entry="${entry%%|*}|⚠ $(t 'SISTEMA'): ${entry#*|SYS::}"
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
    echo -e "\n${CYAN}([$(t 'x] = marcado ahora; escribe todos los que quieras dejar marcados; 0 o Enter = volver)')${NC}"
    read -r -p "🔢 $(t 'Números separados por espacio:') " input
    # Sin respuesta (o 0) no se cambia nada (no significa "desmarcar todo")
    [ -n "${input// /}" ] && [ "${input// /}" != 0 ] || return 1
    for num in $input; do
        if [[ "$num" =~ ^[0-9]+$ ]] && [ "$num" -ge 1 ] && [ "$num" -le ${#entries[@]} ]; then
            CHOSEN+=("${entries[$((num - 1))]%%|*}")
        fi
    done
}
#@@ has_desktop

has_desktop() { [ "$FLAVOR" != server ]; }
#@@ desktop_only

# Aviso para las opciones que dependen de un escritorio concreto
desktop_only() {
    local needed="$1" what="$2"
    [[ " $needed " == *" $DESKTOP "* ]] && return 0
    log_warning "$(t '%s no está disponible en %s (%s)' "$what" "$FLAVOR_NAME" "$DESKTOP_NAME")"
    return 1
}
#@@ print_pkgs_described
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
#@@ desktop_file_owners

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
#@@ detected_app_entries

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
        echo "$pkg|🔎 ${name:-$pkg}${desc:+ — $desc} $(t '(detectada)')"
    done < <(desktop_file_owners)
}
#@@ flatpak_app_entries

# Apps de Flatpak instaladas: "flatpak:ID|📦 Nombre (Flatpak)"
flatpak_app_entries() {
    command -v flatpak &> /dev/null || return 0
    local id name
    flatpak list --app --columns=application,name 2>/dev/null | while IFS=$'\t' read -r id name; do
        [ -n "$id" ] && echo "flatpak:$id|📦 ${name:-$id} (Flatpak)"
    done
}
#@@ remove_flatpak_apps

# Quita apps de Flatpak, del sistema o del usuario según dónde estén instaladas
remove_flatpak_apps() {
    local id where
    for id in "$@"; do
        where=$(flatpak list --app --columns=application,installation 2>/dev/null | awk -v a="$id" '$1 == a {print $2; exit}')
        if [ "$where" = user ]; then
            run "$(t 'No se pudo quitar %s' "$id")" flatpak uninstall -y --noninteractive --user "$id"
        else
            run "$(t 'No se pudo quitar %s' "$id")" sudo flatpak uninstall -y --noninteractive --system "$id"
        fi && echo -e "  ${GREEN}✓ $(t 'Eliminado: %s (Flatpak)' "$id")${NC}"
    done
    # Runtimes que ya no usa ninguna app
    sudo flatpak uninstall -y --noninteractive --unused >> "$LOG_FILE" 2>&1
}
#@@ system_app_pkgs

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
#@@ datos_nvidia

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
        blackwell) echo "$(t 'Blackwell (serie RTX 50): solo funciona el driver abierto, 570 o más nuevo')" ;;
        ada)       echo "$(t 'Ada (serie RTX 40): driver abierto (recomendado) o propietario')" ;;
        ampere)    echo "$(t 'Ampere (serie RTX 30): driver abierto (recomendado) o propietario')" ;;
        turing)    echo "$(t 'Turing (RTX 20 / GTX 16): driver abierto o propietario')" ;;
        vieja)     echo "$(t 'anterior a la GTX 16 (Pascal o más vieja): solo el driver propietario, el abierto no la soporta')" ;;
        *)         echo "$(t 'no se pudo saber la generación')" ;;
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
            if [[ "$lic" == *MIT* ]]; then lic=" $(t '(abierto)')"; else lic=" $(t '(propietario)')"; fi
            echo "$(t 'NVIDIA %s%s' "${ver}" "${lic}")"
            ;;
        nouveau) echo "$(t 'nouveau (libre, sin aceleración completa)')" ;;
        "") echo "$(t 'ninguno')" ;;
        *) echo "$drv" ;;
    esac
}

nvidia_driver_working() { command -v nvidia-smi &> /dev/null && nvidia-smi -L &> /dev/null; }

# Cabecera del menú de NVIDIA: tarjeta, generación, driver en uso y Secure Boot
nvidia_status() {
    local gen
    gen=$(nvidia_generation)
    echo -e "${PURPLE}🎮 $(t 'Tarjeta:')${NC} $(nvidia_gpu_name)"
    echo -e "${PURPLE}🧬 $(t 'Generación:')${NC} $(nvidia_generation_label "$gen")"
    echo -e "${PURPLE}🔧 $(t 'Driver en uso:')${NC} $(nvidia_driver_in_use)"
    if declare -F secure_boot_enabled > /dev/null && secure_boot_enabled; then
        echo -e "${PURPLE}🔒 $(t 'Secure Boot:')${NC} $(t 'activo (el módulo de NVIDIA tiene que estar firmado)')"
    fi
}

# Modo persistente: la tarjeta queda lista y no se reinicializa en cada uso (menos demora al abrir juegos)
nvidia_persistence() {
    if ! nvidia_driver_working; then
        log_warning "$(t 'El driver de NVIDIA no está funcionando: instálalo y reinicia antes')"
        return 1
    fi
    if systemctl list-unit-files nvidia-persistenced.service &> /dev/null \
        && systemctl list-unit-files nvidia-persistenced.service | grep -q nvidia-persistenced; then
        run "$(t 'No se pudo activar nvidia-persistenced')" sudo systemctl enable --now nvidia-persistenced \
            && log_success "$(t 'Modo persistente activado (servicio nvidia-persistenced: sigue activo al reiniciar)')"
    else
        run "$(t 'No se pudo activar el modo persistente')" sudo nvidia-smi -pm 1 \
            && log_success "$(t 'Modo persistente activado (hasta reiniciar)')"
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
        log_warning "$(t 'Secure Boot está activo: hay que registrar la clave que firma el módulo de NVIDIA')"
        echo -e "${YELLOW}  $(t 'Ahora pide una contraseña nueva (la usas una sola vez). Al reiniciar aparece una pantalla')${NC}"
        echo -e "${YELLOW}  $(t 'azul (MOK Manager): elige '\''Enroll MOK'\'' → '\''Continue'\'' → '\''Yes'\'', escribe esa contraseña y reinicia.')${NC}"
        sudo mokutil --import "$pub" || log_warning "$(t 'No se registró la clave: el driver no va a cargar con Secure Boot activo')"
        return 0
    done
}
#@@ optimize_gpu_menu

# ============================================================
# OPCIÓN 13: OPTIMIZACIÓN DE GPU (COLOR: MAGENTA)
# ============================================================

optimize_gpu_menu() {
    while true; do
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "$(box_line "🎮 $(t 'OPTIMIZACIÓN DE GPU')")"
        echo -e "${NC}"

        echo -e "\n${PURPLE}🎮 $(t 'Selecciona tu tarjeta gráfica:')${NC}\n"
        echo -e "  ${PURPLE}1)${NC} $(t 'NVIDIA - Elegir e instalar el driver')"
        echo -e "  ${PURPLE}2)${NC} $(t 'AMD   - Optimización completa')"
        echo -e "  ${PURPLE}3)${NC} $(t 'Intel - Optimización completa')"
        echo -e "  ${PURPLE}4)${NC} $(t 'Detectar automáticamente y optimizar')"
        echo -e "  ${PURPLE}5)${NC} 🔁 $(t 'Reinstalar los controladores (video, Wi-Fi y firmware) y probar')"
        echo -e "\n  ${PURPLE}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-5):') " gpu_option

        case $gpu_option in
            1) submenu_run optimize_nvidia ;;
            2) submenu_run optimize_amd ;;
            3) submenu_run optimize_intel ;;
            4) submenu_run auto_detect_gpu ;;
            5) submenu_run reinstall_system_drivers ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
        return 0
    done
}
#@@ enable_trim

enable_trim() {
    run "$(t 'No se pudo habilitar fstrim.timer')" sudo systemctl enable --now fstrim.timer \
        && log_success "$(t 'TRIM automático semanal habilitado')"
}
#@@ datos_swapfile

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
#@@ zram_swap_active

zram_swap_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -q '^/dev/zram'; }
#@@ disk_swap_active
disk_swap_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -qv '^/dev/zram'; }
#@@ swapfile_active
swapfile_active() { swapon --noheadings --show=NAME 2>/dev/null | grep -qx "$SWAPFILE"; }
#@@ swap_summary

# "8G (archivo /swapfile) + 15,6G (ZRAM)" o "ninguno"
swap_summary() {
    local out
    out=$(swapon --noheadings --show=NAME,TYPE,SIZE 2>/dev/null | awk '{
        kind = ($1 ~ /^\/dev\/zram/) ? "ZRAM" : ($2 == "file" ? "archivo " $1 : "partición " $1)
        printf "%s%s (%s)", sep, $3, kind; sep = " + " }')
    echo "${out:-$(t 'ninguno')}"
}
#@@ ram_swappiness_auto

# swappiness solo tiene efecto si hay swap: con ZRAM conviene usarla antes que el disco (100);
# con swap en disco, solo cuando hace falta (10); sin swap no se toca
ram_swappiness_auto() {
    if zram_swap_active; then
        set_sysctl vm.swappiness 100
        echo -e "  ${GREEN}✓ $(t 'swappiness=100: con ZRAM conviene usar la memoria comprimida antes que el disco')${NC}"
    elif disk_swap_active; then
        set_sysctl vm.swappiness 10
        echo -e "  ${GREEN}✓ $(t 'swappiness=10: el swap en disco se usa solo cuando la RAM se llena')${NC}"
    else
        echo -e "  ${CYAN}ℹ $(t 'No hay swap: swappiness no se cambia (sin swap no tiene efecto).')${NC}"
        echo -e "  ${CYAN}  $(t 'Puedes crear un archivo swap o activar ZRAM en Optimizar RAM (opción %s).' "$(menu_n ram)")${NC}"
    fi
}
#@@ apply_ram_tweaks

apply_ram_tweaks() {
    echo -e "${YELLOW}🔧 $(t 'Ajustando el uso de la memoria...')${NC}"
    set_sysctl vm.vfs_cache_pressure 50
    echo -e "  ${GREEN}✓ $(t 'Caché de archivos optimizada (vfs_cache_pressure=50)')${NC}"
    ram_swappiness_auto
}
#@@ suggest_swap_gb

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
#@@ create_swapfile

create_swapfile() {
    local fs gb suggested free_gb current_gb=0
    echo -e "${YELLOW}💽 $(t 'ARCHIVO SWAP')${NC}\n"
    echo -e "   $(t 'El swap es espacio del disco que se usa como RAM extra cuando la memoria se llena.')"
    echo -e "   $(t 'Sin swap, si se llena la RAM el sistema cierra programas de golpe. Para hibernar hace falta')"
    echo -e "   $(t 'al menos tanto swap como RAM.')\n"
    fs=$(findmnt -no FSTYPE / 2>/dev/null)
    case $fs in
        zfs) log_error "$(t 'ZFS no admite archivo swap: usa ZRAM (opción 4 de este menú)')"; return 1 ;;
    esac
    if [ -f "$SWAPFILE" ]; then
        current_gb=$(( $(stat -c %s "$SWAPFILE") / 1073741824 ))
        echo -e "   $(t 'Ya hay un archivo swap de') ${BOLD}$(t '%s GB' "${current_gb}")${NC} $(t 'en %s: se puede cambiar su tamaño.' "$SWAPFILE")\n"
    fi
    suggested=$(suggest_swap_gb)
    read -r -p "📏 $(t 'Tamaño en GB [Enter = %s, 0 = volver]:' "$suggested") " gb
    gb=${gb:-$suggested}
    [ "$gb" = 0 ] && return 0
    if ! [[ "$gb" =~ ^[0-9]+$ ]] || [ "$gb" -lt 1 ] || [ "$gb" -gt 512 ]; then
        log_error "$(t 'Tamaño no válido: escribe un número de GB entre 1 y 512')"
        return 1
    fi
    free_gb=$(( $(df -P --block-size=1G / | awk 'NR == 2 {print $4}') + current_gb ))
    if [ "$free_gb" -lt $((gb + 2)) ]; then
        log_error "$(t 'No hay espacio: hacen falta %s GB libres en / (hay %s GB)' "$((gb + 2))" "$free_gb")"
        return 1
    fi
    confirm "${YELLOW}$(t '¿Crear un archivo swap de %s GB en %s?' "$gb" "$SWAPFILE")${NC}" || return 0

    # Solo se apaga y se borra este archivo, nunca otras particiones swap ni la ZRAM
    if [ -f "$SWAPFILE" ]; then
        swapfile_active && { run "$(t 'No se pudo desactivar el swap actual (¿poca RAM libre?)')" sudo swapoff "$SWAPFILE" || return 1; }
        sudo rm -f -- "$SWAPFILE"
    fi
    echo -e "${BLUE}⏳ $(t 'Creando %s (%s GB)...' "$SWAPFILE" "$gb")${NC}"
    if [ "$fs" = btrfs ]; then
        # En btrfs el archivo no puede tener copia en escritura (sin esto no funciona como swap)
        if sudo btrfs filesystem mkswapfile --help &> /dev/null; then
            run "$(t 'No se pudo crear el archivo swap')" sudo btrfs filesystem mkswapfile --size "${gb}g" "$SWAPFILE" || return 1
        else
            sudo truncate -s 0 "$SWAPFILE" && sudo chattr +C "$SWAPFILE" \
                && run "$(t 'No se pudo crear el archivo swap')" sudo fallocate -l "${gb}G" "$SWAPFILE" || return 1
        fi
    elif ! sudo fallocate -l "${gb}G" "$SWAPFILE" 2>> "$LOG_FILE"; then
        # Algunos sistemas de archivos no admiten fallocate: se escribe con dd
        run_visible "$(t 'No se pudo crear el archivo swap')" sudo dd if=/dev/zero of="$SWAPFILE" bs=1M count=$((gb * 1024)) status=progress || return 1
    fi
    sudo chmod 600 "$SWAPFILE"
    run "$(t 'No se pudo preparar el swap')" sudo mkswap "$SWAPFILE" || return 1
    run "$(t 'No se pudo activar el swap')" sudo swapon "$SWAPFILE" || return 1
    # fstab: copia una sola vez y solo se agrega la línea de /swapfile si no está
    [ -f "$FSTAB_BACKUP" ] || sudo cp -p /etc/fstab "$FSTAB_BACKUP"
    if ! grep -qE "^[[:space:]]*${SWAPFILE}[[:space:]]" /etc/fstab; then
        echo "$SWAPFILE none swap sw 0 0" | sudo tee -a /etc/fstab > /dev/null
    fi
    mkdir -p "$STATE_DIR"
    echo "$(date '+%Y-%m-%d %H:%M')|${gb}G" > "$STATE_DIR/swapfile.txt"
    log_success "$(t 'Archivo swap de %s GB activo (se mantiene al reiniciar)' "$gb")"
    ram_swappiness_auto
}
#@@ remove_swapfile

remove_swapfile() {
    if [ ! -f "$SWAPFILE" ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay archivo swap en %s' "$SWAPFILE")${NC}"
        return 0
    fi
    if [ ! -f "$STATE_DIR/swapfile.txt" ]; then
        echo -e "${YELLOW}⚠ $(t '%s no lo creó este script (puede ser el de tu distribución)' "$SWAPFILE")${NC}"
    fi
    local used avail
    used=$(swapon --noheadings --bytes --show=NAME,USED 2>/dev/null | awk -v f="$SWAPFILE" '$1 == f {print $2}')
    avail=$(awk '/MemAvailable/ {print $2 * 1024}' /proc/meminfo)
    if [ -n "$used" ] && [ "$used" -gt "$avail" ]; then
        log_error "$(t 'El swap tiene más datos (%s) que la RAM libre: cierra programas antes' "$(numfmt --to=iec "$used")")"
        return 1
    fi
    confirm "${RED}$(t '¿Quitar el archivo swap %s?' "$SWAPFILE")${NC}" || return 0
    swapfile_active && { run "$(t 'No se pudo desactivar el swap')" sudo swapoff "$SWAPFILE" || return 1; }
    [ -f "$FSTAB_BACKUP" ] || sudo cp -p /etc/fstab "$FSTAB_BACKUP"
    # Solo la línea de /swapfile: las particiones swap quedan como estaban
    sudo sed -i "\\#^[[:space:]]*${SWAPFILE}[[:space:]]#d" /etc/fstab
    sudo rm -f -- "$SWAPFILE"
    rm -f "$STATE_DIR/swapfile.txt"
    log_success "$(t 'Archivo swap quitado')"
    ram_swappiness_auto
}
#@@ swappiness_manual

swappiness_manual() {
    local value
    echo -e "${YELLOW}🎚 $(t 'swappiness: cuánto prefiere el sistema usar el swap')${NC}"
    echo -e "   $(t 'Ahora:') ${BOLD}$(cat /proc/sys/vm/swappiness)${NC} · $(t 'Swap: %s' "$(swap_summary)")"
    echo -e "   $(t '10 = solo cuando la RAM se llena · 60 = lo normal · 100 o más = con ZRAM')\n"
    read -r -p "🔢 $(t 'Nuevo valor (0 a 200; Enter = volver):') " value
    [ -n "$value" ] || return 0
    if ! [[ "$value" =~ ^[0-9]+$ ]] || [ "$value" -gt 200 ]; then
        log_error "$(t 'Valor no válido')"
        return 1
    fi
    set_sysctl vm.swappiness "$value" && log_success "$(t 'swappiness=%s (se mantiene al reiniciar)' "$value")"
}
#@@ ram_status

ram_status() {
    echo -e "${YELLOW}📊 $(t 'Memoria')${NC}"
    free -h | sed 's/^/   /'
    echo -e "\n${YELLOW}💽 $(t 'Swap')${NC}"
    swapon --show 2>/dev/null | sed 's/^/   /' | grep . || echo "   $(t '(ninguno)')"
    echo -e "\n   $(t 'swappiness=%s · vfs_cache_pressure=%s' "$(cat /proc/sys/vm/swappiness)" "$(cat /proc/sys/vm/vfs_cache_pressure)")"
}
#@@ disable_zram_auto

# Opción 15 → 5: quita ZRAM y ajusta el swappiness a lo que quede
disable_zram_auto() { disable_zram && ram_swappiness_auto; }
#@@ optimize_ram_menu

optimize_ram_menu() {
    local option ram
    while true; do
        clear
        echo -e "${YELLOW}${BOLD}"
        box_title "$(box_line "💾 $(t 'MEMORIA RAM Y SWAP')")"
        echo -e "${NC}"
        ram=$(free -m | awk '/^Mem:/ {printf "%.1f", $2 / 1024}')
        echo -e "${YELLOW}📊 $(t 'RAM: %s GB · Swap: %s · swappiness=%s' "${ram}" "$(swap_summary)" "$(cat /proc/sys/vm/swappiness)")${NC}\n"
        echo -e "  ${YELLOW}1)${NC} $(t 'Optimizar automáticamente (caché, y swappiness según el swap que tengas)')"
        echo -e "  ${YELLOW}2)${NC} $(t 'Crear archivo swap o cambiar su tamaño (%s)' "$SWAPFILE")"
        echo -e "  ${YELLOW}3)${NC} $(t 'Quitar el archivo swap')"
        echo -e "  ${YELLOW}4)${NC} $(t 'Activar ZRAM (swap comprimida en la RAM: rápida, ideal con poca memoria)')"
        echo -e "  ${YELLOW}5)${NC} $(t 'Desactivar ZRAM')"
        echo -e "  ${YELLOW}6)${NC} $(t 'Ajustar swappiness a mano')"
        echo -e "  ${YELLOW}7)${NC} $(t 'Ver el estado de la RAM y el swap')"
        echo -e "\n  ${YELLOW}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-7):') " option
        case $option in
            1) submenu_run apply_ram_tweaks ;;
            2) submenu_run create_swapfile ;;
            3) submenu_run remove_swapfile ;;
            4) submenu_run enable_zram ;;
            5) submenu_run disable_zram_auto ;;
            6) submenu_run swappiness_manual ;;
            7) submenu_run ram_status ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ tokyo_color_group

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
#@@ write_tokyo_night_colors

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
#@@ write_tokyo_night_konsole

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
#@@ save_theme_value

# Anota un ajuste del tema tal como estaba antes del primer cambio (para "Revertir")
save_theme_value() {
    local key="$1" value="$2"
    mkdir -p "$STATE_DIR"
    grep -qs "^$key=" "$THEME_BACKUP" || echo "$key=$value" >> "$THEME_BACKUP"
}
#@@ theme_value

theme_value() { sed -n "s/^$1=//p" "$THEME_BACKUP" 2>/dev/null | head -n1; }
#@@ kde_color_scheme

kde_color_scheme() { sed -n '/^\[General\]/,/^\[/ s/^ColorScheme=//p' "$HOME/.config/kdeglobals" 2>/dev/null | head -n1; }
#@@ theme_session_env

# Para aplicar el tema en tu sesión abierta aunque el script corra por SSH (por ejemplo desde Termux):
# se usa el bus de tu sesión y, sin pantalla, las herramientas de Plasma corren sin ventana
theme_session_env() {
    local bus
    bus="/run/user/$(id -u)/bus"
    [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$bus"
    [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && export QT_QPA_PLATFORM=offscreen
    return 0
}
#@@ theme_install_pkgs

# Instala paquetes del tema con el gestor de la distro (quedan registrados para quitarlos en 10 → 1)
theme_install_pkgs() {
    if declare -F apt_install_recorded > /dev/null; then
        apt_install_recorded "$@"
    else
        pkg_install_recorded "$@"
    fi
}
#@@ tokyo_icons_ready

# Íconos Papirus-Dark (repositorios oficiales): combinan con Tokyo Night
tokyo_icons_ready() {
    [ -d /usr/share/icons/Papirus-Dark ] && return 0
    echo -e "${BLUE}🖼 $(t 'Instalando los íconos Papirus...')${NC}"
    theme_install_pkgs papirus-icon-theme && [ -d /usr/share/icons/Papirus-Dark ]
}
#@@ tokyo_night_wallpaper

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
#@@ tokyo_theme_active

# ¿Está aplicado el tema Tokyo Night del script?
tokyo_theme_active() {
    case $DESKTOP in
        kde) [ "$(kde_color_scheme)" = TokyoNight ] ;;
        gnome) [ "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'")" = "$TOKYO_GTK_NAME" ] ;;
        *) return 1 ;;
    esac
}
#@@ desktop_theme_menu

# Opción 22: el tema completo del escritorio (la 8 queda solo para Alacritty)
desktop_theme_menu() {
    local option
    while true; do
        clear
        echo -e "${PURPLE}${BOLD}"
        box_title "$(box_line "🎨 $(t 'TEMA DEL ESCRITORIO: TOKYO NIGHT')")"
        echo -e "${NC}"
        case $DESKTOP in
            kde) echo -e "$(t 'Para') ${BOLD}$(t 'KDE Plasma')${NC}: $(t 'colores (ventanas, panel y apps GTK), íconos Papirus-Dark,')"
                 echo -e "$(t 'fondo de pantalla y de la pantalla de bloqueo, y perfil de Konsole.')" ;;
            gnome) echo -e "$(t 'Para') ${BOLD}$(t 'GNOME')${NC}: $(t 'tema GTK (ventanas y apps de GNOME), apps Qt, íconos Papirus-Dark,')"
                   echo -e "$(t 'fondo de pantalla y perfil de GNOME Terminal.')" ;;
            *) echo -e "${YELLOW}ℹ $(t 'El tema completo es para KDE Plasma y GNOME (este escritorio: %s).' "${DESKTOP_NAME:-$(t 'ninguno')}")${NC}"
               echo -e "${YELLOW}  $(t 'La terminal Alacritty ya trae los colores Tokyo Night (opción %s).' "$(menu_n alacritty)")${NC}" ;;
        esac
        if tokyo_theme_active; then
            echo -e "\n$(t 'Estado:') ${GREEN}$(t 'Tokyo Night aplicado')${NC}"
        else
            echo -e "\n$(t 'Estado:') ${YELLOW}$(t 'tema de siempre')${NC}"
        fi
        echo -e "\n  ${PURPLE}1)${NC} 🎨 $(t 'Aplicar Tokyo Night completo')"
        echo -e "  ${PURPLE}2)${NC} ↩  $(t 'Volver al tema que tenías antes')"
        echo -e "  ${PURPLE}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-2):') " option
        case $option in
            1) submenu_run apply_tokyo_night_full ;;
            2) submenu_run restore_theme ;;
            0|"") return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ apply_tokyo_night_full

apply_tokyo_night_full() {
    case $DESKTOP in
        kde) install_tokyo_night_theme ;;
        gnome) install_tokyo_night_gnome ;;
        *) log_error "$(t 'El tema completo es para KDE Plasma y GNOME')"; return 1 ;;
    esac
}
#@@ install_tokyo_night_theme

install_tokyo_night_theme() {
    local before kwrite kread current tool wall icons prev
    echo -e "${CYAN}🎨 $(t 'Aplicando Tokyo Night a KDE Plasma...')${NC}"
    theme_session_env
    kwrite=$(command -v kwriteconfig6 || command -v kwriteconfig5)
    kread=$(command -v kreadconfig6 || command -v kreadconfig5)

    # Colores: ventanas, panel (Breeze los sigue), barras de título y apps GTK (Breeze GTK los toma)
    before=$(kde_color_scheme)
    [ "$before" != TokyoNight ] && save_theme_value kde-colores "${before:-BreezeLight}"
    write_tokyo_night_colors
    if command -v plasma-apply-colorscheme &> /dev/null \
        && run "$(t 'No se pudo aplicar el esquema de colores')" plasma-apply-colorscheme TokyoNight; then
        log_success "$(t 'Colores Tokyo Night aplicados a Plasma')"
    elif [ -n "$kwrite" ]; then
        "$kwrite" --file kdeglobals --group General --key ColorScheme TokyoNight
        log_warning "$(t 'Colores Tokyo Night elegidos: se ven del todo al volver a iniciar sesión')"
    fi

    # Íconos
    if tokyo_icons_ready; then
        icons=$([ -n "$kread" ] && "$kread" --file kdeglobals --group Icons --key Theme)
        [ "$icons" != Papirus-Dark ] && save_theme_value kde-iconos "${icons:-breeze}"
        tool=$(ls /usr/lib/*/libexec/plasma-changeicons /usr/libexec/plasma-changeicons /usr/lib/libexec/plasma-changeicons 2>/dev/null | head -1)
        if [ -n "$tool" ] && "$tool" Papirus-Dark >> "$LOG_FILE" 2>&1; then
            log_success "$(t 'Íconos Papirus-Dark aplicados')"
        elif [ -n "$kwrite" ]; then
            "$kwrite" --file kdeglobals --group Icons --key Theme Papirus-Dark
            log_success "$(t 'Íconos Papirus-Dark elegidos (se ven del todo al volver a iniciar sesión)')"
        fi
    else
        log_warning "$(t 'No se pudieron instalar los íconos Papirus: quedan los de siempre')"
    fi

    # Fondo de pantalla y de la pantalla de bloqueo
    wall=$(tokyo_night_wallpaper)
    prev=$(grep -m1 '^Image=' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | cut -d= -f2-)
    [ -n "$prev" ] && [[ "$prev" != *tokyo-night-ultimate-tools* ]] && save_theme_value kde-fondo "$prev"
    if command -v plasma-apply-wallpaperimage &> /dev/null \
        && plasma-apply-wallpaperimage "$wall" >> "$LOG_FILE" 2>&1; then
        log_success "$(t 'Fondo de pantalla Tokyo Night aplicado')"
    else
        echo -e "${CYAN}ℹ $(t 'Fondo de pantalla: clic derecho en el escritorio → Configurar escritorio → %s' "$wall")${NC}"
    fi
    if [ -n "$kwrite" ]; then
        prev=$([ -n "$kread" ] && "$kread" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image)
        [[ "$prev" != *tokyo-night-ultimate-tools* ]] && save_theme_value kde-fondo-bloqueo "${prev:--}"
        "$kwrite" --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$wall" \
            && log_success "$(t 'Fondo de la pantalla de bloqueo Tokyo Night')"
    fi

    # Konsole: perfil Tokyo Night como predeterminado (si ya usas otro, se pregunta)
    save_theme_value konsole-perfil "$(sed -n 's/^DefaultProfile=//p' "$HOME/.config/konsolerc" 2>/dev/null)"
    write_tokyo_night_konsole
    current=$(sed -n 's/^DefaultProfile=//p' "$HOME/.config/konsolerc" 2>/dev/null)
    if [ -n "$kwrite" ] && { [ -z "$current" ] || [ "$current" = "TokyoNight.profile" ] \
        || confirm "${CYAN}$(t 'Konsole usa el perfil '\''%s'\''. ¿Cambiarlo por Tokyo Night?' "$current")${NC}"; }; then
        "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile TokyoNight.profile \
            && log_success "$(t 'Konsole usará Tokyo Night en las ventanas nuevas')"
    else
        echo -e "${CYAN}ℹ $(t 'En Konsole: Configuración → Gestionar perfiles → Tokyo Night')${NC}"
    fi
    echo -e "${CYAN}ℹ $(t 'Para volver al tema anterior: opción %s → 2 (o %s, Revertir)' "$(menu_n tema)" "$(menu_n revertir)")${NC}"
}
#@@ datos_tokyo_gtk
# Tema GTK Tokyo Night de Fausto-Korpsvart (GPL-3.0): se baja de su repositorio oficial y se instala
# con su propio instalador en ~/.themes (y en ~/.config/gtk-4.0 para las apps nuevas de GNOME)
TOKYO_GTK_GIT=${ORIGEN[tokyonight_gtk.git]}
TOKYO_GTK_TGZ=${ORIGEN[tokyonight_gtk.tgz]}
TOKYO_GTK_NAME="Tokyonight-Dark"
TOKYO_TERMINAL_NAME="Tokyo Night"
# Para que las apps Qt (VLC, qBittorrent...) usen los colores del tema GTK
TOKYO_QT_ENV="$HOME/.config/environment.d/60-ultimate-tools-qt.conf"
#@@ install_tokyo_night_gnome

# Tokyo Night para GNOME: tema GTK (ventanas y apps de GNOME), modo oscuro y perfil de GNOME Terminal
install_tokyo_night_gnome() {
    local tmp f ok=false wall
    echo -e "${CYAN}🎨 $(t 'Aplicando Tokyo Night a GNOME...')${NC}"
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
        log_error "$(t 'No se pudo bajar el tema Tokyo Night (¿hay internet?)')"
        return 1
    fi
    # Si ya tenías tu propio estilo para las apps nuevas de GNOME, se guarda una copia
    for f in gtk.css gtk-dark.css assets; do
        if [ -e "$HOME/.config/gtk-4.0/$f" ] && ! [ -L "$HOME/.config/gtk-4.0/$f" ] \
            && ! [ -e "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools" ]; then
            mv "$HOME/.config/gtk-4.0/$f" "$HOME/.config/gtk-4.0/$f.antes-de-ultimate-tools"
        fi
    done
    echo -e "${BLUE}🔧 $(t 'Armando el tema (un minuto)...')${NC}"
    ( cd "$tmp/src/themes" && bash ./install.sh -c dark -l ) >> "$LOG_FILE" 2>&1 \
        && [ -d "$HOME/.themes/$TOKYO_GTK_NAME" ] && ok=true
    rm -rf -- "$tmp"
    if ! $ok; then
        log_error "$(t 'No se pudo instalar el tema Tokyo Night (detalles en %s)' "$LOG_FILE")"
        return 1
    fi
    save_theme_value gnome-estilo "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"
    save_theme_value gnome-tema "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null
    run "$(t 'No se pudo aplicar el tema')" gsettings set org.gnome.desktop.interface gtk-theme "$TOKYO_GTK_NAME" || return 1
    log_success "$(t 'Tema Tokyo Night aplicado (las apps abiertas lo toman al volver a abrirlas)')"
    if tokyo_icons_ready; then
        save_theme_value gnome-iconos "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)"
        gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark && log_success "$(t 'Íconos Papirus-Dark aplicados')"
    fi
    wall=$(tokyo_night_wallpaper)
    save_theme_value gnome-fondo "$(gsettings get org.gnome.desktop.background picture-uri 2>/dev/null)"
    save_theme_value gnome-fondo-oscuro "$(gsettings get org.gnome.desktop.background picture-uri-dark 2>/dev/null)"
    gsettings set org.gnome.desktop.background picture-uri "file://$wall" 2>/dev/null
    gsettings set org.gnome.desktop.background picture-uri-dark "file://$wall" 2>/dev/null \
        && log_success "$(t 'Fondo de pantalla Tokyo Night aplicado')"
    tokyo_night_qt
    tokyo_night_gnome_terminal
    echo -e "${CYAN}ℹ $(t 'Para volver al tema anterior: opción %s → 2 (o %s, Revertir)' "$(menu_n tema)" "$(menu_n revertir)")${NC}"
}
#@@ tokyo_night_qt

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
            echo -e "${YELLOW}ℹ $(t 'Ya elegiste un tema para las apps Qt en %s: no se cambia' "$f")${NC}"
            return 0
        }
    done
    mkdir -p "$(dirname "$TOKYO_QT_ENV")"
    printf '%s\n' "# Linux Ultimate Tools (tema Tokyo Night): las apps Qt usan los colores del tema GTK" \
        "QT_QPA_PLATFORMTHEME=gtk3" > "$TOKYO_QT_ENV"
    log_success "$(t 'Las apps Qt (VLC, qBittorrent...) usarán los colores Tokyo Night desde el próximo inicio de sesión')"
}
#@@ tokyo_night_gnome_terminal

# Perfil "Tokyo Night" en GNOME Terminal, como predeterminado (el anterior queda anotado para Revertir)
tokyo_night_gnome_terminal() {
    local list uuid base
    if ! command -v gnome-terminal &> /dev/null || ! command -v dconf &> /dev/null; then
        command -v ptyxis &> /dev/null \
            && echo -e "${CYAN}ℹ $(t 'En la terminal Ptyxis: Preferencias → Perfiles → elige una paleta oscura')${NC}"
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
        && log_success "$(t 'GNOME Terminal usará Tokyo Night en las ventanas nuevas')"
}
#@@ gnome_dark_mode

# Modo oscuro de GNOME: estilo oscuro y, con el tema Yaru de Ubuntu, su variante oscura
gnome_dark_mode() {
    local theme
    save_theme_value gnome-estilo "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"
    save_theme_value gnome-tema "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
    run "$(t 'No se pudo activar el modo oscuro')" gsettings set org.gnome.desktop.interface color-scheme prefer-dark || return 1
    theme=$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'")
    if [[ "$theme" == Yaru* && "$theme" != *-dark ]]; then
        gsettings set org.gnome.desktop.interface gtk-theme "${theme}-dark"
    fi
    log_success "$(t 'Modo oscuro de GNOME activado')"
}
#@@ android_tools_installed

android_tools_installed() { [ -x "$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" ]; }
#@@ enough_space

# Avisa si no hay espacio suficiente (en GB) en la carpeta dada
enough_space() {
    local dir="$1" need="$2" free
    free=$(df -BG --output=avail "$dir" 2>/dev/null | tail -1 | tr -dc '0-9')
    [ -z "$free" ] || [ "$free" -ge "$need" ] && return 0
    log_error "$(t 'Hace falta unos %s GB libres en %s y hay %s GB' "$need" "$dir" "$free")"
    return 1
}
#@@ check_sum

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
#@@ android_sdk_packages

# Paquetes de Google para la última versión estable de Android
android_sdk_packages() {
    local list platform build
    list=$("$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_SDK" --list 2>/dev/null)
    platform=$(grep -oE '^ *platforms;android-[0-9]+ ' <<< "$list" | tr -d ' ' | sort -t- -k2 -n | tail -n1)
    build=$(grep -oE '^ *build-tools;[0-9.]+ ' <<< "$list" | tr -d ' ' | sort -V | tail -n1)
    echo platform-tools $platform $build
}
#@@ check_kvm

# El emulador de Android necesita la virtualización del procesador (KVM)
check_kvm() {
    echo -e "${BLUE}🖥️ $(t 'Emulador de Android: comprobando la virtualización (KVM)...')${NC}"
    if ! grep -Eqw 'vmx|svm' /proc/cpuinfo; then
        log_warning "$(t 'Tu procesador no tiene virtualización: el emulador no funcionará. Prueba en tu celular por USB.')"
        return 0
    fi
    if [ ! -e /dev/kvm ]; then
        log_warning "$(t 'La virtualización está APAGADA en la BIOS: el emulador será muy lento o no abrirá')"
        echo -e "${YELLOW}  $(t 'Actívala al encender (Supr, F2 o F10): busca '\''Intel VT-x'\'', '\''Virtualization Technology'\''')${NC}"
        echo -e "${YELLOW}  $(t 'o en AMD '\''SVM Mode'\'', ponla en Enabled, guarda y reinicia.')${NC}"
        return 0
    fi
    if getent group kvm > /dev/null && ! id -nG | grep -qw kvm; then
        run "$(t 'No se pudo dar permiso para KVM')" sudo usermod -aG kvm "$USER" \
            && log_success "$(t 'Permiso para el emulador listo (cierra sesión y vuelve a entrar)')"
    else
        log_success "$(t 'La virtualización está activa: el emulador irá rápido')"
    fi
}
#@@ flatpak_latest_branch

# Última versión de un SDK de Flathub (las versiones con letras o "-" se ignoran)
flatpak_latest_branch() {
    flatpak remote-ls --system flathub --runtime --columns=application,branch 2>/dev/null \
        | awk -v app="$1" '$1 == app {print $2}' | grep -E '^[0-9]+(\.[0-9]+)?$' | sort -V | tail -n1
}
#@@ remove_flatpak_sdks

remove_flatpak_sdks() {
    local refs=()
    [ -f "$FLATPAK_SDK_LIST" ] && mapfile -t refs < "$FLATPAK_SDK_LIST"
    if [ ${#refs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay SDK de Flatpak instalados por el script')${NC}"
        return 0
    fi
    printf "  ${RED}•${NC} %s\n" "${refs[@]}"
    confirm "${RED}$(t '¿Quitar estos SDK de Flatpak?')${NC}" || return 0
    run "$(t 'No se pudieron quitar los SDK')" sudo flatpak uninstall -y --noninteractive --system "${refs[@]}"
    sudo flatpak uninstall -y --noninteractive --system --unused >> "$LOG_FILE" 2>&1
    rm -f "$FLATPAK_SDK_LIST"
    log_success "$(t 'SDK de Flatpak quitados (Flatpak y flatpak-builder se quitan en '\''Ver y quitar PROGRAMAS'\'')')"
}
#@@ make_backup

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
    echo -e "${BLUE}💾 $(t 'Guardando respaldo de: %s' "$*")${NC}"
    if sudo tar -czf "$file" -C / "${paths[@]}" 2>> "$LOG_FILE"; then
        sudo chown "$(id -u):$(id -g)" "$file"
        log_success "$(t 'Respaldo guardado: %s (%s)' "$file" "$(du -h "$file" | cut -f1)")"
        LAST_BACKUP="$file"
        return 0
    fi
    sudo rm -f "$file"
    log_error "$(t 'No se pudo guardar el respaldo de %s' "$name")"
    return 1
}
#@@ docker_installed

docker_installed() { command -v docker &> /dev/null; }
#@@ docker_usage

# Tamaño ocupado por Docker (imágenes, contenedores, volúmenes)
docker_usage() {
    sudo docker system df 2>/dev/null | sed 's/^/   /'
    sudo du -sh /var/lib/docker 2>/dev/null | awk -v fmt="$(t 'Total en disco: %s')" '{printf "   " fmt "\n", $1}'
}
#@@ remove_docker

# Quitar Docker. Normal: los programas (imágenes y volúmenes se conservan).
# Nuclear: además todos los datos, la configuración y el grupo, con respaldo antes.
remove_docker() {
    if ! docker_installed && ! sudo test -d /var/lib/docker; then
        echo -e "${YELLOW}ℹ $(t 'Docker no está instalado')${NC}"
        return 0
    fi
    echo -e "${RED}🐳 $(t 'Quitar Docker')${NC}\n"
    docker_usage
    echo ""
    echo -e "  ${RED}1)${NC} 📦 $(t 'Quitar los programas y CONSERVAR imágenes, contenedores y volúmenes')"
    echo -e "        $(t '(si lo reinstalas, todo vuelve a estar)')"
    echo -e "  ${RED}2)${NC} 💥 $(t 'ELIMINACIÓN NUCLEAR: programas + TODOS los datos + configuración + grupo')"
    echo -e "        $(t '(antes se guarda un respaldo de la configuración y, si quieres, de tus volúmenes)')"
    echo -e "  ${RED}0)${NC} 🔙 $(t 'Volver sin cambiar nada')"
    local choice
    read -r -p "📌 $(t 'Opción (0-2):') " choice
    case $choice in
        1) docker_remove_programs ;;
        2) docker_nuclear ;;
        *) echo -e "${YELLOW}ℹ $(t 'No se cambió nada')${NC}" ;;
    esac
}
#@@ update_external_programs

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
            "$SEAMONKEY_DIR") name="SeaMonkey"; how="$(t 'Ayuda → Acerca de SeaMonkey')" ;;
            *) name="Android Studio"; how="$(t 'Ayuda → Buscar actualizaciones')" ;;
        esac
        # Instalado como root: su actualizador no podía escribir. Se pasa a tu usuario (una sola vez)
        if [ "$(stat -c %U "$d")" != "$(id -un)" ] || [ -n "$(find "$d" ! -user "$(id -un)" -print -quit 2>/dev/null)" ]; then
            run "$(t 'No se pudo pasar %s a tu usuario' "$d")" sudo chown -R "$me" "$d" \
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
#@@ seamonkey_installed
seamonkey_installed() { [ -x "$SEAMONKEY_DIR/seamonkey" ]; }
#@@ install_seamonkey

install_seamonkey() {
    echo -e "${BLUE}🐒 $(t 'SeaMonkey (navegador, correo, editor HTML y chat, de la comunidad de Mozilla)')${NC}"
    if seamonkey_installed; then
        echo -e "  ${GREEN}✓ $(t 'Ya está instalado en %s' "$SEAMONKEY_DIR")${NC}"
        return 0
    fi
    [ "$(uname -m)" = x86_64 ] || { log_error "$(t 'SeaMonkey publica versiones solo para PC de 64 bits (x86_64)')"; return 1; }
    echo -e "${CYAN}ℹ $(t 'No está en los repositorios de ninguna distribución: se baja la versión oficial de')${NC}"
    echo -e "${CYAN}  $(t 'seamonkey-project.org a %s (se quita en %s → 1)' "$SEAMONKEY_DIR" "$(menu_n deshacer)")${NC}"
    local page url root rel tmp sums expected got algo
    page=$(curl -fsSL -m 30 "$SEAMONKEY_PAGE") || { log_error "$(t 'No se pudo leer %s' "$SEAMONKEY_PAGE")"; return 1; }
    # Preferir la versión en castellano; si no, la en inglés
    url=$(grep -oE 'https?://[^"'"'"' ]+linux-x86_64/es-ES/[^"'"'"' ]+\.tar\.(bz2|xz)' <<< "$page" | head -1)
    [ -n "$url" ] || url=$(grep -oE 'https?://[^"'"'"' ]+linux-x86_64/en-US/[^"'"'"' ]+\.tar\.(bz2|xz)' <<< "$page" | head -1)
    if [ -z "$url" ]; then
        log_error "$(t 'No se encontró la descarga para Linux en %s (puede haber cambiado la página)' "$SEAMONKEY_PAGE")"
        return 1
    fi
    echo -e "   ${GREEN}$(basename "$url")${NC}"
    tmp=$(mktemp -d)
    if ! curl -fL --progress-bar -o "$tmp/seamonkey.tar" "$url"; then
        log_error "$(t 'No se pudo descargar SeaMonkey')"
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
            log_error "$(t 'La descarga no coincide con la suma oficial (SHA-%s): no se instala' "$algo")"
            rm -rf -- "$tmp"
            return 1
        fi
        echo -e "   ${GREEN}✓ $(t 'Verificada con la suma oficial (SHA-%s)' "$algo")${NC}"
    else
        log_warning "$(t 'SeaMonkey no publica una suma de verificación para esta versión: se bajó por HTTPS de su sitio')"
        confirm "${YELLOW}$(t '¿Instalarla igualmente?')${NC}" || { rm -rf -- "$tmp"; return 1; }
    fi
    sudo mkdir -p "$SEAMONKEY_DIR" \
        && sudo tar -xf "$tmp/seamonkey.tar" -C "$SEAMONKEY_DIR" --strip-components=1 --no-same-owner \
        || { log_error "$(t 'No se pudo descomprimir SeaMonkey')"; rm -rf -- "$tmp"; return 1; }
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
    log_success "$(t 'SeaMonkey instalado (menú del escritorio o '\''seamonkey'\'' en la terminal)')"
    echo -e "${CYAN}ℹ $(t 'Se actualiza solo desde su menú Ayuda → Acerca de SeaMonkey')${NC}"
}
#@@ remove_seamonkey

remove_seamonkey() {
    seamonkey_installed || return 0
    [ "$SEAMONKEY_DIR" = /opt/seamonkey ] && sudo rm -rf -- /opt/seamonkey
    sudo rm -f /usr/local/bin/seamonkey /usr/local/share/applications/seamonkey.desktop
    rm -f "$STATE_DIR/seamonkey.txt"
    log_success "$(t 'SeaMonkey quitado (tu perfil en ~/.mozilla/seamonkey no se toca)')"
}
#@@ restore_theme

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
                log_success "$(t 'Íconos restaurados (%s)' "$value")"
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
                run "$(t 'No se pudieron restaurar los colores de Plasma')" plasma-apply-colorscheme "${value:-BreezeLight}" \
                    && log_success "$(t 'Colores de Plasma restaurados (%s)' "${value:-BreezeLight}")"
            else
                echo -e "  ${GREEN}✓ $(t 'Plasma no usa Tokyo Night')${NC}"
            fi
            if [ -n "$kwrite" ] && grep -qs '^DefaultProfile=TokyoNight.profile' "$HOME/.config/konsolerc"; then
                value=$(theme_value konsole-perfil)
                if [ -n "$value" ]; then
                    "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile "$value"
                else
                    "$kwrite" --file konsolerc --group "Desktop Entry" --key DefaultProfile --delete
                fi
                log_success "$(t 'Konsole vuelve a su perfil anterior')"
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
                log_success "$(t 'Tema de GNOME restaurado')"
            else
                echo -e "  ${GREEN}✓ $(t 'El script no cambió el tema de GNOME')${NC}"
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
                log_success "$(t 'Las apps Qt vuelven a su aspecto anterior (desde el próximo inicio de sesión)')"
            fi
            if compgen -G "$HOME/.themes/Tokyonight*" > /dev/null; then
                rm -rf -- "$HOME"/.themes/Tokyonight*
                log_success "$(t 'Tema Tokyo Night quitado')"
            fi
            ;;
        *) echo -e "  ${GREEN}✓ $(t 'El script no cambia el tema de %s' "${DESKTOP_NAME}")${NC}" ;;
    esac
    rm -f "$THEME_BACKUP" "$HOME/.local/share/wallpapers/tokyo-night-ultimate-tools.svg"
}
#@@ shutdown_menu

# ============================================================
# OPCIÓN 20: APAGAR O REINICIAR (COLOR: AMARILLO)
# ============================================================

shutdown_menu() {
    clear
    echo -e "${YELLOW}${BOLD}"
    box_title "$(box_line "🔌 $(t 'APAGAR / REINICIAR SISTEMA')")"
    echo -e "${NC}"

    echo -e "\n${YELLOW}📋 $(t 'Opciones:')${NC}\n"
    echo -e "  ${YELLOW}1)${NC} $(t 'Apagar sistema ahora')"
    echo -e "  ${YELLOW}2)${NC} $(t 'Reiniciar sistema ahora')"
    echo -e "\n  ${YELLOW}0)${NC} 🔙 $(t 'Volver')"
    echo ""
    read -r -p "📌 $(t 'Opción (0-2):') " power_option

    case $power_option in
        1)
            echo -e "\n${RED}🔴 $(t 'Apagando el sistema...')${NC}"
            sudo shutdown -h now
            ;;
        2)
            echo -e "\n${GREEN}🟢 $(t 'Reiniciando el sistema...')${NC}"
            sudo reboot
            ;;
        0)
            return 0
            ;;
        *)
            echo -e "${RED}❌ $(t 'Opción inválida')${NC}"
            sleep 1
            ;;
    esac
}
#@@ datos_plasma_appletsrc

# ============================================================
# OPCIÓN 6: QUITAR ACCESOS DIRECTOS (COLOR: CIAN)
# ============================================================

PLASMA_APPLETSRC="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
#@@ desktop_dir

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
#@@ stop_plasmashell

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
#@@ start_plasmashell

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
#@@ taskmanager_applets

# IDs "contenedor applet" de los gestores de tareas del panel
taskmanager_applets() {
    [ -f "$PLASMA_APPLETSRC" ] || return 0
    awk '
        /^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/ { g = $0; next }
        /^\[/ { g = "" }
        g != "" && /^plugin=org\.kde\.plasma\.(icontasks|taskmanager)$/ { gsub(/[^0-9]+/, " ", g); print g }
    ' "$PLASMA_APPLETSRC"
}
#@@ remove_desktop_shortcuts

remove_desktop_shortcuts() {
    local dir items=() item i=0 input selected=() kind
    dir=$(desktop_dir)
    if [ -z "$dir" ]; then
        log_warning "$(t 'No se encontró la carpeta del escritorio')"
        return 1
    fi

    mapfile -t items < <(find "$dir" -mindepth 1 -maxdepth 1 ! -name '.*' -printf '%f\n' | sort)
    if [ ${#items[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay accesos en %s' "$dir")${NC}"
        echo -e "${YELLOW}  $(t 'Si aún ves íconos, son widgets: clic derecho sobre ellos → Eliminar')${NC}"
        return 0
    fi

    echo -e "${CYAN}📁 $(t 'Contenido de %s:' "$dir")${NC}\n"
    for item in "${items[@]}"; do
        i=$((i + 1))
        kind="archivo"
        [[ "$item" == *.desktop ]] && kind="acceso directo"
        [ -L "$dir/$item" ] && kind="enlace"
        [ -d "$dir/$item" ] && kind="carpeta"
        printf "  ${CYAN}[%2s]${NC} %-40s ${YELLOW}(%s)${NC}\n" "$i" "$item" "$kind"
    done
    echo -e "\n${CYAN}📝 $(t 'Números separados por espacio, '\''t'\'' = todos los accesos directos (.desktop y enlaces), 0 o Enter = volver')${NC}"
    read -r -p "🔢 $(t 'Quitar:') " input
    if [ -z "${input// /}" ] || [ "${input// /}" = 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No se quitó nada')${NC}"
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
        echo -e "${YELLOW}ℹ $(t 'No seleccionaste nada')${NC}"
        return 0
    fi

    # Se mueven a una copia de seguridad en lugar de borrarlos, para poder restaurarlos
    mkdir -p "$SHORTCUTS_BACKUP/escritorio"
    for item in "${selected[@]}"; do
        if run "$(t 'No se pudo quitar %s' "$item")" mv --backup=numbered "$dir/$item" "$SHORTCUTS_BACKUP/escritorio/"; then
            echo -e "  ${GREEN}✓ $(t 'Quitado: %s' "$item")${NC}"
        fi
    done
    echo -e "${CYAN}ℹ $(t 'Guardados en %s/escritorio (se restauran con '\''Revertir'\'')' "$SHORTCUTS_BACKUP")${NC}"
}
#@@ remove_gnome_favorites

# Apps fijadas en el dock de GNOME (Ubuntu): se guardan antes de vaciarlo
remove_gnome_favorites() {
    local current
    current=$(gsettings get org.gnome.shell favorite-apps 2>/dev/null)
    if [ -z "$current" ] || [ "$current" = "@as []" ] || [ "$current" = "[]" ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay apps fijadas en el dock')${NC}"
        return 0
    fi
    echo -e "${CYAN}📌 $(t 'Apps fijadas en el dock:')${NC}"
    tr -d "[]'" <<< "$current" | tr ',' '\n' | sed 's/^ *//; s/\.desktop$//; s/^/  • /'
    echo ""
    confirm "${CYAN}$(t '¿Quitar todas las apps fijadas del dock?')${NC}" || return 0
    mkdir -p "$SHORTCUTS_BACKUP"
    [ -f "$GNOME_FAVORITES_BACKUP" ] || echo "$current" > "$GNOME_FAVORITES_BACKUP"
    run "$(t 'No se pudo cambiar el dock')" gsettings set org.gnome.shell favorite-apps "[]" \
        && log_success "$(t 'Apps fijadas quitadas del dock')"
}
#@@ restore_gnome_favorites

restore_gnome_favorites() {
    if [ ! -f "$GNOME_FAVORITES_BACKUP" ]; then
        echo -e "  ${YELLOW}ℹ $(t 'No hay copia del dock guardada')${NC}"
        return 0
    fi
    run "$(t 'No se pudo restaurar el dock')" gsettings set org.gnome.shell favorite-apps "$(cat "$GNOME_FAVORITES_BACKUP")" \
        && rm -f "$GNOME_FAVORITES_BACKUP" && log_success "$(t 'Dock restaurado')"
}
#@@ remove_panel_launchers

remove_panel_launchers() {
    case $DESKTOP in
        gnome) remove_gnome_favorites; return ;;
        kde) ;;
        *) log_warning "$(t 'Quitar las apps fijadas del panel solo está disponible en KDE Plasma y GNOME')"; return 0 ;;
    esac
    local applets launchers kwrite
    mapfile -t applets < <(taskmanager_applets)
    if [ ${#applets[@]} -eq 0 ]; then
        log_warning "$(t 'No se encontró la barra de tareas de Plasma en %s' "$PLASMA_APPLETSRC")"
        return 1
    fi
    kwrite=$(command -v kwriteconfig6 || command -v kwriteconfig5)
    if [ -z "$kwrite" ]; then
        log_error "$(t 'No se encontró kwriteconfig6/kwriteconfig5')"
        return 1
    fi

    launchers=$(grep '^launchers=' "$PLASMA_APPLETSRC" | cut -d= -f2- | tr ',' '\n' | sed '/^$/d')
    echo -e "${CYAN}📌 $(t 'Aplicaciones fijadas en el panel:')${NC}"
    if [ -n "$launchers" ]; then
        sed 's/^/  • /' <<< "$launchers"
    else
        echo -e "  • $(t '(las predeterminadas de Plasma: Discover, Dolphin, navegador...)')"
    fi
    echo ""
    confirm "${CYAN}$(t '¿Quitar todas las aplicaciones fijadas del panel?')${NC}" || return 0

    mkdir -p "$SHORTCUTS_BACKUP"
    [ -f "$SHORTCUTS_BACKUP/panel-appletsrc" ] || cp "$PLASMA_APPLETSRC" "$SHORTCUTS_BACKUP/panel-appletsrc"

    echo -e "${CYAN}🔄 $(t 'Reiniciando el escritorio (la pantalla parpadeará)...')${NC}"
    stop_plasmashell
    local entry ids
    for entry in "${applets[@]}"; do
        read -r -a ids <<< "$entry"
        # Si la clave no existe, Plasma usa sus lanzadores por defecto: se escribe vacía
        "$kwrite" --file "$PLASMA_APPLETSRC" --group Containments --group "${ids[0]}" --group Applets \
            --group "${ids[1]}" --group Configuration --group General --key launchers ""
    done
    start_plasmashell
    log_success "$(t 'Aplicaciones fijadas quitadas del panel')"
}
#@@ restore_desktop_shortcuts

restore_desktop_shortcuts() {
    local dir src="$SHORTCUTS_BACKUP/escritorio"
    dir=$(desktop_dir)
    [ -n "$dir" ] || dir="$HOME/Desktop"
    if [ -d "$src" ] && [ -n "$(ls -A "$src")" ]; then
        mkdir -p "$dir"
        run "$(t 'No se pudieron restaurar los íconos del escritorio')" mv -n "$src"/* "$dir/" \
            && log_success "$(t 'Íconos del escritorio restaurados')"
        rmdir "$src" 2>/dev/null
    else
        echo -e "  ${YELLOW}ℹ $(t 'No hay íconos del escritorio guardados')${NC}"
    fi
}
#@@ restore_panel_launchers

restore_panel_launchers() {
    [ -f "$GNOME_FAVORITES_BACKUP" ] && restore_gnome_favorites
    local backup="$SHORTCUTS_BACKUP/panel-appletsrc"
    if [ ! -f "$backup" ]; then
        echo -e "  ${YELLOW}ℹ $(t 'No hay copia del panel guardada')${NC}"
        return 0
    fi
    stop_plasmashell
    if cp "$backup" "$PLASMA_APPLETSRC"; then
        rm -f "$backup"
        log_success "$(t 'Panel restaurado')"
    fi
    start_plasmashell
}
#@@ restore_all_shortcuts

# Opción 6 → 3
restore_all_shortcuts() { restore_desktop_shortcuts; restore_panel_launchers; }
#@@ remove_shortcuts_menu

remove_shortcuts_menu() {
    if ! has_desktop; then
        log_warning "$(t 'Los accesos directos necesitan un escritorio (este sistema no tiene)')"
        pause
        return 0
    fi
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "$(box_line "🧹 $(t 'QUITAR ACCESOS DIRECTOS')")"
        echo -e "${NC}"

        echo -e "\n${CYAN}📋 $(t 'Opciones:')${NC}\n"
        echo -e "  ${CYAN}1)${NC} $(t 'Íconos del escritorio')"
        echo -e "  ${CYAN}2)${NC} $(t 'Aplicaciones fijadas en el panel o el dock')"
        echo -e "  ${CYAN}3)${NC} $(t 'Restaurar los accesos quitados')"
        echo -e "\n  ${CYAN}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-3):') " shortcut_option

        case $shortcut_option in
            1) submenu_run remove_desktop_shortcuts ;;
            2) submenu_run remove_panel_launchers ;;
            3) submenu_run restore_all_shortcuts ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ dns_provider_field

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
#@@ measure_dns

# Mide la latencia a cada proveedor (ping al primer servidor IPv4) y deja el
# nombre del más rápido en FASTEST_DNS
measure_dns() {
    local entry name ip avg best=999999
    FASTEST_DNS=""
    echo -e "${BLUE}⏱ $(t 'Midiendo latencia de cada DNS...')${NC}"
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
            printf "  %-18s %8s\n" "$name" "$(t 'sin respuesta')"
        fi
    done
    [ -n "$FASTEST_DNS" ]
}
#@@ set_fastest_dns

set_fastest_dns() {
    if ! measure_dns; then
        log_error "$(t 'Ningún DNS respondió (¿hay conexión a internet?)')"
        return 1
    fi
    echo -e "${GREEN}🏆 $(t 'Más rápido: %s' "$FASTEST_DNS")${NC}"
    set_dns "$FASTEST_DNS"
}
#@@ bbr_algorithm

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
#@@ enable_bbr

enable_bbr() {
    local kernel algo
    kernel=$(uname -r)
    # Algunos kernels (XanMod, Liquorix...) traen BBR incluido: no hay módulo que cargar
    if ! algo=$(bbr_algorithm); then
        if ! sudo modprobe tcp_bbr >> "$LOG_FILE" 2>&1 || ! algo=$(bbr_algorithm); then
            if [ ! -d "/lib/modules/$kernel/kernel" ]; then
                log_error "$(t 'Faltan los módulos del kernel en uso (%s): reinicia y vuelve a intentarlo' "$kernel")"
            else
                log_error "$(t 'El kernel %s no incluye BBR (disponibles: %s)' "$kernel" "$(cat /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null)")"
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
    log_success "$(t 'TCP BBR activado (%s)' "$algo")"
}
#@@ disable_bbr

disable_bbr() {
    sudo rm -f "$BBR_MODULES_FILE"
    sudo sed -i '/^net\.core\.default_qdisc/d; /^net\.ipv4\.tcp_congestion_control/d' "$SYSCTL_FILE" 2>/dev/null
    # Valores por defecto de Ubuntu
    run "$(t 'No se pudo restaurar TCP')" sudo sysctl -w net.ipv4.tcp_congestion_control=cubic net.core.default_qdisc=fq_codel \
        && log_success "$(t 'TCP vuelve a la configuración por defecto (cubic)')"
}
#@@ disable_wifi_powersave

# El ahorro de energía del Wi-Fi causa picos de latencia y microcortes
disable_wifi_powersave() {
    printf '[connection]\nwifi.powersave = 2\n' | sudo tee "$NM_WIFI_CONF" > /dev/null
    run "$(t 'No se pudo recargar NetworkManager')" sudo systemctl reload NetworkManager \
        && log_success "$(t 'Ahorro de energía del Wi-Fi desactivado (se aplica al reconectar)')"
}
#@@ enable_wifi_powersave

enable_wifi_powersave() {
    sudo rm -f "$NM_WIFI_CONF"
    run "$(t 'No se pudo recargar NetworkManager')" sudo systemctl reload NetworkManager \
        && log_success "$(t 'Ahorro de energía del Wi-Fi restaurado')"
}
#@@ toggle_bbr

# Opción 16 → 4: activa BBR, o lo desactiva si ya está activo
toggle_bbr() {
    if [[ "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)" == bbr* ]]; then
        confirm "${BLUE}$(t 'BBR ya está activo. ¿Desactivarlo?')${NC}" && disable_bbr
    else
        enable_bbr
    fi
}
#@@ toggle_wifi_powersave

# Opción 16 → 5: quita el ahorro de energía del Wi-Fi, o lo restaura si ya estaba quitado
toggle_wifi_powersave() {
    if [ -f "$NM_WIFI_CONF" ]; then
        confirm "${BLUE}$(t 'El ahorro del Wi-Fi ya está desactivado. ¿Restaurarlo?')${NC}" && enable_wifi_powersave
    else
        disable_wifi_powersave
    fi
}
#@@ network_menu

network_menu() {
    while true; do
        clear
        echo -e "${BLUE}${BOLD}"
        box_title "$(box_line "🌐 $(t 'RED, DNS Y DRIVERS')")"
        echo -e "${NC}"

        echo -e "${BLUE}🌐 $(t 'DNS actual:') ${BOLD}$(current_dns)${NC}"
        echo -e "${BLUE}📶 $(t 'TCP: %s' "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)")${NC}"
        echo -e "${YELLOW}ℹ $(t 'Un DNS rápido acelera el inicio de cada página; no aumenta los Mbps contratados')${NC}\n"
        echo -e "  ${BLUE}1)${NC} $(t 'Elegir DNS (Cloudflare, Google, Quad9, AdGuard)')"
        echo -e "  ${BLUE}2)${NC} $(t 'Medir qué DNS es más rápido desde tu conexión y usarlo')"
        echo -e "  ${BLUE}3)${NC} $(t 'Restaurar DNS automático (el del router)')"
        echo -e "  ${BLUE}4)${NC} $(t 'Activar/desactivar TCP BBR (mejor velocidad en Wi-Fi y conexiones inestables)')"
        echo -e "  ${BLUE}5)${NC} $(t 'Activar/desactivar ahorro de energía del Wi-Fi (menos latencia y cortes)')"
        echo -e "  ${BLUE}6)${NC} $(t 'Drivers: detectar e instalar los recomendados (GPU, Wi-Fi...)')"
        echo -e "  ${BLUE}7)${NC} $(t 'Actualizar firmware (BIOS, SSD...)')"
        echo -e "  ${BLUE}8)${NC} 🔁 $(t 'Reinstalar los controladores (video, Wi-Fi y firmware) y probar')"
        echo -e "\n  ${BLUE}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-8):') " net_option

        case $net_option in
            1)
                local i=0 entry choice
                echo ""
                for entry in "${DNS_PROVIDERS[@]}"; do
                    i=$((i + 1))
                    echo -e "  ${BLUE}${i})${NC} $(t_item "$(cut -d'|' -f3 <<< "$entry")")"
                done
                echo -e "  ${BLUE}0)${NC} 🔙 $(t 'Volver')"
                echo -e "\n${YELLOW}⚠ $(t 'Si usas una VPN de trabajo con nombres internos, puede que necesites el DNS automático')${NC}"
                read -r -p "📌 $(t 'Proveedor:') " choice
                if [ -z "$choice" ] || [ "$choice" = 0 ]; then
                    continue
                elif [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#DNS_PROVIDERS[@]} ]; then
                    entry=${DNS_PROVIDERS[$((choice - 1))]}
                    submenu_run set_dns "${entry%%|*}"
                else
                    log_error "$(t 'Opción inválida')"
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
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ is_laptop

# ============================================================
# OPCIÓN 17: ENERGÍA Y RENDIMIENTO (COLOR: AMARILLO)
# ============================================================

is_laptop() {
    ls /sys/class/power_supply/BAT* &> /dev/null
}
#@@ current_power_profile

current_power_profile() {
    if command -v tlp &> /dev/null && systemctl is-enabled --quiet tlp 2>/dev/null; then
        echo "TLP"
    elif command -v powerprofilesctl &> /dev/null; then
        powerprofilesctl get 2>/dev/null
    else
        echo "$(t 'desconocido')"
    fi
}
#@@ power_profiles_available

# Perfiles de power-profiles-daemon: performance | balanced | power-saver
power_profiles_available() {
    powerprofilesctl list 2>/dev/null | grep -oE '^[ *]*[a-z-]+:' | tr -d ' *:' | tr '\n' ' '
}
#@@ set_gaming_power

# Perfil de rendimiento para juegos. Si el equipo no lo ofrece (depende de la CPU y la
# BIOS) no es un error: GameMode ya pone la CPU al máximo mientras hay un juego abierto.
set_gaming_power() {
    if command -v powerprofilesctl &> /dev/null && powerprofilesctl list 2>/dev/null | grep -q 'performance:'; then
        set_power_profile performance
        return
    fi
    log_warning "$(t 'Tu equipo no ofrece el perfil de energía '\''rendimiento'\'' (depende de la CPU y la BIOS)')"
    echo -e "  ${YELLOW}ℹ $(t 'No hace falta: GameMode pone la CPU al máximo automáticamente mientras juegas')${NC}"
}
#@@ enable_power_saving

# Portátil: TLP. Escritorio: perfil de ahorro de power-profiles-daemon
enable_power_saving() {
    if is_laptop; then
        install_tlp
    else
        set_power_profile power-saver
    fi
}
#@@ baloo_cmd

baloo_cmd() {
    command -v balooctl6 || command -v balooctl
}
#@@ disable_baloo

# Baloo indexa todos los archivos para la búsqueda: consume CPU, disco y batería
disable_baloo() {
    local cmd
    cmd=$(baloo_cmd) || { echo -e "  ${YELLOW}ℹ $(t 'Baloo no está instalado')${NC}"; return 0; }
    run "$(t 'No se pudo desactivar Baloo')" "$cmd" disable && log_success "$(t 'Indexador de archivos Baloo desactivado')"
}
#@@ gnome_indexer_unit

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
#@@ indexer_disabled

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
#@@ disable_indexer

# El indexador recorre todos los archivos para la búsqueda: consume CPU, disco y batería
disable_indexer() {
    local unit
    if baloo_cmd > /dev/null; then
        disable_baloo
    elif unit=$(gnome_indexer_unit); then
        run "$(t 'No se pudo desactivar el indexador')" systemctl --user mask --now "$unit" \
            && log_success "$(t 'Indexador de archivos desactivado (%s)' "${unit%%-*}")"
    else
        echo -e "  ${YELLOW}ℹ $(t 'No hay indexador de archivos activo en %s' "${DESKTOP_NAME}")${NC}"
    fi
}
#@@ enable_indexer

enable_indexer() {
    local unit
    if baloo_cmd > /dev/null; then
        enable_baloo
    elif unit=$(gnome_indexer_unit); then
        run "$(t 'No se pudo activar el indexador')" systemctl --user unmask "$unit" \
            && systemctl --user start "$unit" 2>> "$LOG_FILE"
        log_success "$(t 'Indexador de archivos activado (%s)' "${unit%%-*}")"
    else
        echo -e "  ${YELLOW}ℹ $(t 'No hay indexador de archivos en %s' "${DESKTOP_NAME}")${NC}"
    fi
}
#@@ enable_baloo

enable_baloo() {
    local cmd
    cmd=$(baloo_cmd) || { log_error "$(t 'Baloo no está instalado')"; return 1; }
    run "$(t 'No se pudo activar Baloo')" "$cmd" enable && log_success "$(t 'Indexador de archivos Baloo activado')"
}
#@@ enable_steam_play

# Activa Proton para todos los juegos (Steam → Configuración → Compatibilidad).
# El ajuste vive en config.vdf, que Steam crea la primera vez que se abre.
enable_steam_play() {
    local cfg tmp
    cfg="$(steam_dir)/config/config.vdf"
    if [ ! -f "$cfg" ]; then
        log_info "$(t 'Abre Steam una vez e inicia sesión. Proton ya está activo para los juegos verificados;')"
        log_info "$(t 'para todos: Steam → Configuración → Compatibilidad → '\''Activar Steam Play para todos los demás títulos'\''')"
        log_info "$(t '(o, con Steam cerrado, usa la opción %s → 6 y se activa solo)' "$(menu_n energia)")"
        return 0
    fi
    if pgrep -x steam &> /dev/null; then
        log_warning "$(t 'Steam está abierto: ciérralo y usa la opción %s → 6 para activar Proton en todos los juegos' "$(menu_n energia)")"
        return 0
    fi
    tmp=$(mktemp)
    if steam_play_vdf < "$cfg" > "$tmp"; then
        cp "$cfg" "$cfg.bak"
        mv "$tmp" "$cfg"
        log_success "$(t 'Proton activado para todos los juegos (Proton Experimental; copia en config.vdf.bak)')"
    else
        rm -f "$tmp"
        log_info "$(t 'Steam ya tiene elegida una versión de Proton para todos los juegos: no se cambia')"
    fi
}
#@@ steam_play_vdf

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
#@@ remove_proton_ge

# Quita las versiones de Proton-GE que instaló el script
remove_proton_ge() {
    local dirs=() d
    [ -f "$PROTON_GE_LIST" ] && mapfile -t dirs < <(sort -u "$PROTON_GE_LIST")
    mapfile -t dirs < <(for d in "${dirs[@]}"; do [ -d "$d" ] && [[ "$(basename "$d")" == GE-Proton* ]] && echo "$d"; done)
    if [ ${#dirs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay versiones de Proton-GE instaladas por el script')${NC}"
        rm -f "$PROTON_GE_LIST"
        return 0
    fi
    printf "  ${RED}•${NC} %s\n" "${dirs[@]##*/}"
    confirm "${RED}$(t '¿Quitar estas versiones de Proton-GE? Los juegos que las usen vuelven al Proton oficial')${NC}" || return 0
    rm -rf "${dirs[@]}"
    rm -f "$PROTON_GE_LIST"
    log_success "$(t 'Proton-GE quitado')"
}
#@@ install_tlp_confirm

# Opción 17 → 4
install_tlp_confirm() { confirm "${YELLOW}$(t '¿Instalar TLP?')${NC}" && install_tlp; }
#@@ toggle_indexer

# Opción 17 → 5: desactiva el indexador de archivos, o lo vuelve a activar
toggle_indexer() {
    if indexer_disabled; then
        enable_indexer
    else
        disable_indexer
    fi
}
#@@ install_gaming_set

# Opción 17 → 6: GameMode y MangoHud, y si quieres Steam y Proton-GE
install_gaming_set() {
    install_gaming_tools
    if steam_installed; then
        enable_steam_play
    elif has_desktop && confirm "${YELLOW}$(t '¿Instalar Steam (incluye Proton para juegos de Windows)?')${NC}"; then
        install_steam
    fi
    if has_desktop && confirm "${YELLOW}$(t '¿Instalar Proton-GE (versión de la comunidad, más compatible)?')${NC}"; then
        install_proton_ge
    fi
}
#@@ power_menu

power_menu() {
    while true; do
        clear
        echo -e "${YELLOW}${BOLD}"
        box_title "$(box_line "🔋 $(t 'ENERGÍA Y RENDIMIENTO')")"
        echo -e "${NC}"

        echo -e "${YELLOW}⚡ $(t 'Perfil actual:') ${BOLD}$(current_power_profile)${NC}"
        is_laptop && echo -e "${YELLOW}💻 $(t 'Portátil detectado')${NC}"
        echo ""
        echo -e "  ${YELLOW}1)${NC} $(t 'Rendimiento máximo')"
        echo -e "  ${YELLOW}2)${NC} $(t 'Equilibrado')"
        echo -e "  ${YELLOW}3)${NC} $(t 'Ahorro de energía')"
        echo -e "  ${YELLOW}4)${NC} $(t 'TLP: ahorro avanzado de batería para portátiles')"
        echo -e "  ${YELLOW}5)${NC} $(t 'Activar/desactivar el indexador de archivos (Baloo / Tracker)')"
        echo -e "  ${YELLOW}6)${NC} $(t 'Herramientas de juego (GameMode, MangoHud, Steam y Proton)')"
        echo -e "\n  ${YELLOW}0)${NC} 🔙 $(t 'Volver')"
        echo ""
        read -r -p "📌 $(t 'Opción (0-6):') " power_option

        case $power_option in
            1) submenu_run set_power_profile performance ;;
            2) submenu_run set_power_profile balanced ;;
            3) submenu_run set_power_profile power-saver ;;
            4) submenu_run install_tlp_confirm ;;
            5) submenu_run toggle_indexer ;;
            6) submenu_run install_gaming_set ;;
            0) return 0 ;;
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ sysctl_default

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
#@@ restore_sysctl_defaults

restore_sysctl_defaults() {
    if [ ! -s "$SYSCTL_FILE" ]; then
        echo -e "  ${GREEN}✓ $(t 'No hay ajustes del sistema cambiados por el script')${NC}"
        return 0
    fi
    local key value def
    echo -e "${YELLOW}📋 $(t 'Ajustes que vuelven a su valor original:')${NC}"
    while read -r key _ value; do
        [ -n "$key" ] || continue
        if def=$(sysctl_default "$key"); then
            sudo sysctl -w "$key=$def" >> "$LOG_FILE" 2>&1
            echo -e "  • $key: $value → $def"
        else
            echo -e "  • $(t '%s: %s → valor de fábrica (al reiniciar)' "$key" "$value")"
        fi
    done < "$SYSCTL_FILE"
    sudo rm -f "$SYSCTL_FILE" "$BBR_MODULES_FILE"
    # Vuelve a aplicar los valores que definen Ubuntu y los demás paquetes
    run "$(t 'No se pudieron recargar los ajustes del sistema')" sudo sysctl --system \
        && log_success "$(t 'Ajustes del sistema restaurados')"
}
#@@ datos_info_quiet

# ============================================================
# OPCIÓN 3: INFORMACIÓN DEL SISTEMA Y HARDWARE (COLOR: CIAN)
# ============================================================

# Cada sección imprime texto sin colores: así sirve para la pantalla, para buscar
# y para guardar el informe. Con INFO_QUIET=true no pregunta ni descarga nada.
INFO_QUIET=false
#@@ info_title

info_title() {
    echo ""
    echo "▶ $1"
}
#@@ cpu_temperature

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
#@@ info_summary

info_summary() {
    local temp
    info_title "$(t 'RESUMEN')"
    echo "  $(t 'Sistema:    %s · %s (%s, sesión %s)' "$(os_release_value PRETTY_NAME)" "${FLAVOR_NAME}" "${DESKTOP_NAME}" "${XDG_SESSION_TYPE:-$(t 'sin escritorio')}")"
    echo "  $(t 'Kernel:     %s' "$(uname -r)")"
    local up
    up=$(LC_ALL=C uptime -p | sed -e 's/^up //')
    [ "$UT_LANG" = es ] && up=$(sed -e 's/weeks/semanas/; s/week/semana/' \
        -e 's/days/días/; s/day/día/; s/hours/horas/; s/hour/hora/; s/minutes/minutos/; s/minute/minuto/' <<< "$up")
    echo "  $(t 'Encendido:  %s' "$up")"
    echo "  $(t 'CPU:        %s (%s hilos)' "$(LC_ALL=C lscpu | sed -n 's/^Model name: *//p' | head -1)" "$(nproc)")"
    LC_ALL=C lspci 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | sed 's/^[^ ]* [^:]*: /  GPU:        /'
    free -h | awk -v fmt="$(t '%s en uso de %s')" '/^Mem:/ {printf "  RAM:        " fmt "\n", $3, $2} /^Swap:/ {printf "  Swap/ZRAM:  " fmt "\n", $3, $2}'
    df -h / | awk 'NR == 2 {print "  Disco (/):  " $3 " en uso de " $2 " (" $5 ")"}'
    temp=$(cpu_temperature) && echo "  $(t 'Temp. CPU:  %s' "$temp")"
}
#@@ info_cpu_ram

info_cpu_ram() {
    info_title "CPU"
    LC_ALL=C lscpu | grep -E '^(Model name|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket|CPU max MHz|CPU min MHz|L3 cache|Virtualization):' \
        | sed -e "s/^Model name:/$(t 'Modelo:')/" -e "s/^CPU(s):/$(t 'Hilos:')/" -e "s/^Thread(s) per core:/$(t 'Hilos por núcleo:')/" \
              -e "s/^Core(s) per socket:/$(t 'Núcleos:')/" -e "s/^CPU max MHz:/$(t 'Frecuencia máxima (MHz):')/" \
              -e "s/^CPU min MHz:/$(t 'Frecuencia mínima (MHz):')/" -e "s/^L3 cache:/$(t 'Caché L3:')/" \
              -e "s/^Virtualization:/$(t 'Virtualización:')/" \
              -e 's/  */ /g; s/^/  /'
    info_title "$(t 'MEMORIA RAM')"
    free -h | awk -v fmt="$(t 'Total %s · en uso %s · disponible %s')" '/^Mem:/ {printf "  " fmt "\n", $2, $3, $7}'
    if command -v dmidecode &> /dev/null; then
        # Un bloque "Memory Device" por ranura de la placa
        LC_ALL=C sudo dmidecode -t memory 2>/dev/null | awk -F': ' -v vacia="$(t 'Ranura %-12s vacía')" \
            -v llena="$(t 'Ranura %-12s %s %s a %s (%s)')" '
            /^Memory Device/ { if (slot != "") out(); size = type = speed = maker = slot = ""; next }
            /^\tSize:/ { size = $2 }
            /^\tType:/ { type = $2 }
            /^\tConfigured Memory Speed:/ { speed = $2 }
            /^\tSpeed:/ { if (speed == "" || speed == "Unknown") speed = $2 }
            /^\tManufacturer:/ { maker = $2 }
            /^\tLocator:/ { slot = $2 }
            function out() {
                if (size ~ /No Module|^$/) printf "  " vacia "\n", slot
                else printf "  " llena "\n", slot, size, type, speed, maker
            }
            END { if (slot != "") out() }'
    fi
}
#@@ info_gpu

info_gpu() {
    info_title "$(t 'TARJETA GRÁFICA')"
    LC_ALL=C lspci -k 2>/dev/null | awk '
        /^[^\t]/ { show = ($0 ~ /VGA|3D controller|Display controller/) }
        show && /^[^\t]/ { sub(/^[^ ]+ [^:]+: /, ""); print "  " $0 }
        show && /Kernel driver in use/ { sub(/.*: /, ""); print "    Driver en uso: " $0 }'
    if LC_ALL=C lspci -k 2>/dev/null | grep -A3 -i nvidia | grep -q 'driver in use: nouveau'; then
        echo "  ⚠ $(t 'La NVIDIA usa el driver libre '\''nouveau'\'': para juegos instala el de NVIDIA (opción %s → 6)' "$(menu_n red)")"
    fi
}
#@@ info_temps

info_temps() {
    local dir name file label value found=false
    info_title "$(t 'TEMPERATURAS Y VENTILADORES')"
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
    $found || echo "  $(t 'No hay sensores disponibles')"
}
#@@ info_network

info_network() {
    local iface speed
    info_title "$(t 'RED')"
    ip -br addr 2>/dev/null | grep -v '^lo ' | sed 's/^/  /'
    echo "  $(t 'Salida a internet por: %s' "$(ip route show default 2>/dev/null | awk '{print $5; exit}')")"
    for iface in /sys/class/net/*; do
        speed=$(cat "$iface/speed" 2>/dev/null) || continue
        [ "${speed:-0}" -gt 0 ] 2>/dev/null && echo "  $(t 'Velocidad del enlace de %s: %s Mb/s' "${iface##*/}" "$speed")"
    done
    if command -v nmcli &> /dev/null; then
        LC_ALL=C nmcli -t -f ACTIVE,SSID,SIGNAL,RATE,SECURITY dev wifi 2>/dev/null \
            | awk -F: -v red="$(t 'Wi-Fi conectado:')" -v senal="$(t 'señal')" '$1 == "yes" {
                print "  " red " " $2 " · " senal " " $3 "% · " $4 " · " $5 }'
    fi
    echo "  $(t 'DNS: %s · TCP: %s' "$(current_dns)" "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)")"
}
#@@ info_battery

info_battery() {
    local bat full design health found=false
    info_title "$(t 'BATERÍA')"
    for bat in /sys/class/power_supply/BAT*; do
        [ -d "$bat" ] || continue
        found=true
        full=$(cat "$bat/energy_full" 2>/dev/null || cat "$bat/charge_full" 2>/dev/null)
        design=$(cat "$bat/energy_full_design" 2>/dev/null || cat "$bat/charge_full_design" 2>/dev/null)
        echo "  ${bat##*/}: $(cat "$bat/manufacturer" 2>/dev/null) $(cat "$bat/model_name" 2>/dev/null)"
        echo "    $(t 'Carga: %s%% · estado: %s' "$(cat "$bat/capacity" 2>/dev/null)" "$(cat "$bat/status" 2>/dev/null)")"
        if [ -n "$full" ] && [ -n "$design" ] && [ "$design" -gt 0 ]; then
            health=$((full * 100 / design))
            echo "    $(t 'Salud: %s%% de la capacidad original' "${health}")"
        fi
        [ -f "$bat/cycle_count" ] && echo "    $(t 'Ciclos de carga: %s' "$(cat "$bat/cycle_count")")"
    done
    $found || echo "  $(t 'No hay batería (equipo de escritorio)')"
}
#@@ info_usb

info_usb() {
    info_title "$(t 'USB Y PERIFÉRICOS')"
    if command -v lsusb &> /dev/null; then
        lsusb | sed 's/^Bus [0-9]* Device [0-9]*: ID [0-9a-f:]* /  /' | grep -vi 'root hub'
    else
        echo "  $(t '(usbutils no está instalado)')"
    fi
}
#@@ info_diagnostics

info_diagnostics() {
    info_title "$(t 'SERVICIOS QUE FALLARON')"
    { LC_ALL=C systemctl --failed --no-legend --plain 2>/dev/null; LC_ALL=C systemctl --user --failed --no-legend --plain 2>/dev/null; } \
        | sed 's/^/  /' | grep . || echo "  $(t 'Ninguno')"
    info_title "$(t 'ERRORES DEL ÚLTIMO ARRANQUE (los 15 más recientes)')"
    LC_ALL=C sudo journalctl -b -p err --no-pager -q 2>/dev/null | tail -15 | cut -c1-160 | sed 's/^/  /' | grep . || echo "  $(t 'Ninguno')"
    info_title "$(t 'TIEMPO DE ARRANQUE')"
    LC_ALL=C systemd-analyze 2>/dev/null | head -1 | sed 's/^/  /'
    echo "  $(t 'Lo que más tarda:')"
    LC_ALL=C systemd-analyze blame 2>/dev/null | head -8 | sed 's/^ */    /'
    info_title "$(t 'PROCESOS QUE MÁS CONSUMEN')"
    echo "  $(t 'Por CPU:')"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -6 | sed 's/^/    /'
    echo "  $(t 'Por memoria:')"
    ps -eo pid,comm,%cpu,%mem --sort=-%mem | head -6 | sed 's/^/    /'
}
#@@ privacy_filter

# Quita datos personales antes de compartir: números de serie, MAC, IP, UUID,
# nombre de usuario, nombre del equipo y red Wi-Fi
privacy_filter() {
    local host
    host=$(hostname)
    sed -E \
        -e "s/(Serial( Number)?|serial)( *[:=] *).*/\\1\\3$(t '(oculto)')/" \
        -e 's/([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/XX:XX:XX:XX:XX:XX/g' \
        -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}(\/[0-9]+)?\b/x.x.x.x/g' \
        -e 's/\b([0-9a-fA-F]{0,4}:){3,7}[0-9a-fA-F]{1,4}(\/[0-9]+)?\b/x:x:x:x/g' \
        -e "s/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/$(t 'uuid-oculto')/g" \
        -e "s/($(t 'Wi-Fi conectado:') )[^·]*/\\1$(t '(oculta)') /" \
        -e "s/\\b${USER}\\b/$(t 'usuario')/g" \
        -e "s/\\b${host}\\b/$(t 'equipo')/g"
}
#@@ info_search

info_search() {
    local report term
    report=$(mktemp)
    echo -e "${CYAN}⏳ $(t 'Reuniendo toda la información...')${NC}"
    info_full_report > "$report" 2>/dev/null
    while true; do
        echo ""
        read -r -p "🔎 $(t 'Palabra a buscar (por ejemplo nvidia, temp, wifi, error; Enter = volver):') " term
        [ -n "$term" ] || break
        local matches
        # Solo en el contenido, no en los títulos de las secciones
        matches=$(awk -v t="$term" 'BEGIN {t = tolower(t)}
            /^▶ / {sec = substr($0, 5); next}
            index(tolower($0), t) {print "[" sec "]\t" $0}' "$report")
        if [ -z "$matches" ]; then
            echo -e "${YELLOW}  $(t 'No aparece "%s"' "$term")${NC}"
            continue
        fi
        echo -e "${GREEN}  $(t '%s resultados:' "$(wc -l <<< "$matches")")${NC}"
        local sec line
        while IFS=$'\t' read -r sec line; do
            printf "  ${CYAN}%s${NC} %s\n" "$sec" "$(GREP_COLORS='mt=01;33' grep --color=always -i -F -- "$term" <<< "${line# }")"
        done <<< "$matches"
    done
    rm -f "$report"
}
#@@ info_save_report

info_save_report() {
    local file
    file="$HOME/informe-sistema-$(date +%Y%m%d-%H%M).txt"
    echo -e "${CYAN}⏳ $(t 'Reuniendo toda la información...')${NC}"
    info_full_report 2>/dev/null | privacy_filter > "$file"
    log_success "$(t 'Informe guardado en: %s' "$file")"
    echo -e "${CYAN}ℹ $(t 'Se ocultaron números de serie, MAC, IP, UUID, usuario, nombre del equipo y red Wi-Fi.')${NC}"
    echo -e "${CYAN}  $(t 'Revísalo antes de compartirlo.')${NC}"
}
#@@ info_htop

# Procesos en vivo: htop si está (o se ofrece instalar, ~400 KB); si no, top, que viene siempre
info_htop() {
    if ! command -v htop &> /dev/null && ! $INFO_QUIET; then
        echo -e "${CYAN}ℹ $(t 'htop muestra los procesos en vivo con colores, la CPU por núcleo y la memoria (~400 KB).')${NC}"
        if confirm "${CYAN}$(t '¿Instalar htop? (se quita en %s → 1)' "$(menu_n deshacer)")${NC}"; then
            if declare -F apt_install_recorded > /dev/null; then
                apt_update
                apt_install_recorded htop
            else
                pkg_install_recorded htop
            fi
        fi
    fi
    $INFO_QUIET && return 0
    echo -e "${CYAN}ℹ $(t 'Para salir pulsa q (F9 cierra un proceso, F6 cambia el orden)')${NC}"
    sleep 2
    if command -v htop &> /dev/null; then
        htop
    else
        top
    fi
}
#@@ datos_sysmon

# SysMonitorPro: monitor de sistema en vivo del mismo autor (github.com/george0884/sysmonitorpro).
# Es un solo archivo de Python que necesita psutil (se usa el paquete de la distribución, sin venv)
SYSMON_URL=${ORIGEN[sysmonitorpro.url]}
SYSMON_DIR="/opt/sysmonitorpro"
#@@ sysmon_installed
# ¿Lo instaló este script? (el instalador propio de SysMonitorPro deja otro 'sysmonitor')
sysmon_installed() { [ -f "$SYSMON_DIR/sysmonitorpro.py" ]; }
#@@ sysmon_psutil_pkg
# Paquete de psutil de esta distribución
sysmon_psutil_pkg() { if declare -F apt_install_recorded > /dev/null; then echo python3-psutil; else echo python-psutil; fi; }
#@@ sysmon_download

# Baja sysmonitorpro.py a $1 y comprueba que sea Python válido
sysmon_download() {
    curl -fsSL --connect-timeout 5 -m 60 -o "$1" "$SYSMON_URL" 2>> "$LOG_FILE" \
        && python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$1" 2>> "$LOG_FILE"
}
#@@ sysmon_temp_psutil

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
#@@ install_sysmonitor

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
        log_error "$(t 'No se pudo descargar SysMonitorPro de GitHub')"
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
    log_success "$(t 'SysMonitorPro instalado: menú de aplicaciones o '\''sysmonitor'\'' en la terminal (se quita en %s → 1)' "$(menu_n deshacer)")"
}
#@@ remove_sysmonitor

remove_sysmonitor() {
    sysmon_installed || return 0
    [ "$SYSMON_DIR" = /opt/sysmonitorpro ] && sudo rm -rf -- /opt/sysmonitorpro
    # El comando solo si es el de este script (el instalador propio deja otro)
    grep -q 'Linux Ultimate Tools' /usr/local/bin/sysmonitor 2> /dev/null && sudo rm -f /usr/local/bin/sysmonitor
    sudo rm -f /usr/local/share/applications/sysmonitorpro.desktop
    rm -f "$STATE_DIR/sysmonitorpro.txt"
    log_success "$(t 'SysMonitorPro quitado (tu configuración en ~/.config/sysmonitorpro no se toca)')"
}
#@@ info_sysmonitor

# Monitor en vivo SysMonitorPro: el instalado, uno temporal o instalarlo
info_sysmonitor() {
    local tmp option pp=""
    $INFO_QUIET && return 0
    if command -v sysmonitor &> /dev/null; then
        # Instalado por el script: si hay una versión nueva en GitHub, se ofrece
        if sysmon_installed; then
            tmp=$(mktemp -d)
            if sysmon_download "$tmp/sysmonitorpro.py" && ! cmp -s "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py" \
                && confirm "${CYAN}$(t 'Hay una versión nueva de SysMonitorPro. ¿Actualizarla?')${NC}"; then
                sudo install -m644 "$tmp/sysmonitorpro.py" "$SYSMON_DIR/sysmonitorpro.py" && log_success "$(t 'SysMonitorPro actualizado')"
            fi
            rm -rf -- "$tmp"
        fi
        echo -e "${CYAN}ℹ $(t 'Para salir pulsa q')${NC}"
        sleep 1
        sysmonitor
        return
    fi
    command -v python3 &> /dev/null || { log_error "$(t 'SysMonitorPro necesita Python 3')"; return 1; }
    echo -e "${CYAN}ℹ $(t 'SysMonitorPro muestra en vivo CPU por núcleo, temperaturas, RAM, GPU, red, discos, procesos')${NC}"
    echo -e "${CYAN}  $(t 'y los FPS de los juegos (con MangoHud). Es del mismo autor: github.com/george0884/sysmonitorpro')${NC}\n"
    echo -e "  ${CYAN}1)${NC} $(t 'Usarlo ahora sin instalar (se baja a una carpeta temporal y se borra al salir)')"
    echo -e "  ${CYAN}2)${NC} $(t 'Instalarlo (menú de aplicaciones y comando '\''sysmonitor'\''; se quita en %s → 1)' "$(menu_n deshacer)")"
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "📌 $(t 'Opción (0-2):') " option
    case $option in
        1)
            tmp=$(mktemp -d)
            if ! sysmon_download "$tmp/sysmonitorpro.py"; then
                log_error "$(t 'No se pudo descargar SysMonitorPro de GitHub')"
                rm -rf -- "$tmp"
                return 1
            fi
            # psutil: el del sistema o el paquete oficial usado sin instalar
            if ! python3 -c 'import psutil' 2> /dev/null; then
                echo -e "${CYAN}⏳ $(t 'Bajando psutil (paquete oficial de tu distribución, sin instalarlo)...')${NC}"
                if ! pp=$(sysmon_temp_psutil "$tmp") || [ -z "$pp" ]; then
                    log_error "$(t 'No se pudo bajar psutil: instálalo con la opción 2')"
                    rm -rf -- "$tmp"
                    return 1
                fi
            fi
            echo -e "${CYAN}ℹ $(t 'Para salir pulsa q')${NC}"
            sleep 1
            if [ -n "$pp" ]; then
                PYTHONPATH="$pp${PYTHONPATH:+:$PYTHONPATH}" python3 "$tmp/sysmonitorpro.py"
            else
                python3 "$tmp/sysmonitorpro.py"
            fi
            rm -rf -- "$tmp"
            ;;
        2) install_sysmonitor && { echo -e "${CYAN}ℹ $(t 'Para salir pulsa q')${NC}"; sleep 1; sysmonitor; } ;;
        *) return 0 ;;
    esac
}
#@@ datos_notice_version

# Aviso del primer uso: qué licencia tiene, que no tiene garantía y que modifica el sistema.
# No es una condición de la licencia (la AGPL permite ejecutar el programa sin aceptarla):
# solo confirma que la persona entiende lo que hace el script. Se muestra una vez por versión del aviso.
NOTICE_VERSION=1
NOTICE_FILE="$STATE_DIR/aviso-primer-uso.txt"
#@@ notice_save

notice_save() {
    mkdir -p "$STATE_DIR"
    printf 'version=%s\nfecha=%s\n' "$NOTICE_VERSION" "$(date '+%Y-%m-%d %H:%M')" > "$NOTICE_FILE"
}
#@@ right_script_family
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
#@@ datos_update
# Repositorio oficial: de acá se buscan las versiones nuevas al iniciar
UT_REPO="george0884/linux-ultimate-tools"
UT_RAW_URL="https://raw.githubusercontent.com/$UT_REPO/main"
#@@ update_version_newer

# ¿La versión $1 es más nueva que $2? (1.10.0 > 1.9.0)
update_version_newer() {
    [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]
}
#@@ update_notice_packaged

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
#@@ update_check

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
#@@ update_with_git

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
    echo -e "${GREEN}${BOLD}⬆ $(t 'Hay cambios nuevos en el repositorio')${NC} ${GREEN}$(t '(sin versión nueva todavía: sigue la %s)' "${UT_VERSION}")${NC}"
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
        echo -e "${YELLOW}  $(t 'git no está instalado: instálalo o baja el script de nuevo')${NC}\n"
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
            echo -e "${RED}❌ $(t 'git pull no trajo los cambios (¿la copia está en otra rama?).')${NC}"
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
        echo -e "${RED}❌ $(t 'git pull no trajo la versión nueva (¿la copia apunta a otra rama o hay cambios sin subir?).')${NC}"
        echo -e "${YELLOW}   $(t 'Revisa con  git -C "%s" status  y sigue con la %s' "$here" "${UT_VERSION}")${NC}\n"
        return 0
    fi
    echo -e "${GREEN}✅ $(t 'Actualizado a %s con git pull' "${now:-$remote}")${NC}\n"
    sleep 1
    UT_SIN_ACTUALIZAR=1 exec bash "$self" "${UT_ARGS[@]}"
}
#@@ offer_right_script

# Si se abrió el script de otra distribución, lo dice y ofrece abrir (o descargar) el correcto
offer_right_script() {
    local want name here path url answer
    want=$(right_script_family)
    [ -n "$want" ] && [ "$want" != "$SCRIPT_FAMILY" ] || return 0
    name="$want-ultimate-tools.sh"
    here=$(dirname "$(readlink -f "$0")")
    path="$here/$name"
    url="https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/$name"
    echo -e "${YELLOW}🐧 $(t 'Detecté') ${BOLD}$(os_release_value PRETTY_NAME)${NC}${YELLOW}: $(t 'el script para este sistema es') ${BOLD}$name${NC}"
    echo -e "${YELLOW}   $(t 'Con este (%s) solo están el menú de arranque y descargar sistemas y crear un USB de instalación.' "$(basename "$0")")${NC}\n"
    if [ -f "$path" ]; then
        read -r -p "$(t '¿Abrir %s ahora? (s/n):' "$name") " answer
    else
        echo -e "${CYAN}   $(t 'No está en esta carpeta. Se puede bajar del repositorio oficial del proyecto:')${NC}"
        echo -e "${CYAN}   $url${NC}"
        [ -w "$here" ] || path="$HOME/$name"
        read -r -p "$(t '¿Descargarlo en %s y abrirlo? (s/n):' "$(dirname "$path")") " answer
        if [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
            if ! curl -fsSL -o "$path" "$url"; then
                echo -e "${RED}❌ $(t 'No se pudo descargar: sigue con este script')${NC}\n"
                return 0
            fi
            chmod +x "$path"
        fi
    fi
    if [[ "$answer" =~ ^([sSyY]|[sS][iIíÍ])$ ]]; then
        # El aviso del primer uso ya se leyó en este script
        exec bash "$path" --entiendo
    fi
    echo -e "${YELLOW}ℹ $(t 'Sigues con %s' "$(basename "$0")")${NC}\n"
}
#@@ periph_available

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
#@@ periph_installed

# Paquetes de la lista que ya están instalados
periph_installed() {
    if declare -F installed_pkgs > /dev/null; then
        installed_pkgs "$@"
    else
        pkg_installed "$@"
    fi
}
#@@ periph_install

# Instala los que existan y falten (avisa los que no están en tus repositorios)
periph_install() {
    local want=() have=() missing=() p
    mapfile -t want < <(periph_available "$@" | sort -u)
    for p in "$@"; do
        printf '%s\n' "${want[@]}" | grep -qx -- "$p" || missing+=("$p")
    done
    [ ${#missing[@]} -gt 0 ] && echo -e "${YELLOW}ℹ $(t 'No están en tus repositorios (se omiten): %s' "${missing[*]}")${NC}"
    # Reinstalar (opción 9): todos los que existan, estén o no instalados
    if [ "${PERIPH_REINSTALL:-false}" = true ]; then
        [ ${#want[@]} -gt 0 ] || return 0
        echo -e "${BLUE}🔁 $(t 'Reinstalando: %s' "${want[*]}")${NC}"
        pkgs_reinstall "${want[@]}"
        return
    fi
    mapfile -t have < <(periph_installed "${want[@]}")
    local new=()
    for p in "${want[@]}"; do
        printf '%s\n' "${have[@]}" | grep -qx -- "$p" || new+=("$p")
    done
    if [ ${#new[@]} -eq 0 ]; then
        echo -e "  ${GREEN}✓ $(t 'Ya está todo instalado')${NC}"
        return 0
    fi
    echo -e "${BLUE}📦 $(t 'Instalando: %s' "${new[*]}")${NC}"
    declare -F apt_update > /dev/null && apt_update
    theme_install_pkgs "${new[@]}"
}
#@@ pkgs_reinstall

# Vuelve a instalar paquetes que ya están (por si se dañaron o se borró algún archivo)
pkgs_reinstall() {
    if declare -F apt_install_recorded > /dev/null; then
        run "$(t 'No se pudieron reinstalar: %s' "$*")" sudo apt-get install -y --reinstall "$@"
    else
        run "$(t 'No se pudieron reinstalar: %s' "$*")" sudo pacman -S --noconfirm "$@"
    fi
}
#@@ periph_result

# Resultado de una prueba: ✓ o ✗ con el motivo
periph_result() {
    if [ "$1" = ok ]; then
        echo -e "  ${GREEN}🧪 ✓ $2${NC}"
    else
        echo -e "  ${RED}🧪 ✗ $2${NC}"
    fi
}
#@@ periph_is_apt

# ¿Este script es de la familia apt (Ubuntu/Debian)? Se decide por el script, no por lo instalado
periph_is_apt() { declare -F apt_install_recorded > /dev/null; }
#@@ periph_usb_list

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
#@@ periph_detect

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
        [ -e "$f" ] && [ -z "$PERIPH_PAD" ] && PERIPH_PAD="$(t 'Mando de juego (%s)' "$(basename "$f")")"$'\n'
    done
    return 0
}
#@@ periph_show

# Muestra un tipo de periférico: lo detectado o "no se detectó"
periph_show() {
    local label="$1" list="$2" line
    if [ -n "${list//[$'\n' ]/}" ]; then
        echo -e "  ${GREEN}✓${NC} ${BOLD}$label${NC}"
        while IFS= read -r line; do
            [ -n "$line" ] && echo -e "      $line"
        done <<< "$list"
    else
        echo -e "  ${YELLOW}·${NC} $(t '%s: no se detectó' "$label")"
    fi
}
#@@ periph_summary

periph_summary() {
    periph_detect
    echo -e "\n${CYAN}🔌 $(t 'Conectado ahora:')${NC}"
    periph_show "$(t 'Impresoras (USB)')" "$PERIPH_PRINTER"
    periph_show "$(t 'Escáneres')" "$PERIPH_SCANNER"
    periph_show "$(t 'Cámaras web')" "$PERIPH_CAMERA"
    periph_show "$(t 'Cámaras de fotos y celulares (PTP)')" "$PERIPH_PHOTO"
    periph_show "$(t 'Bluetooth')" "$PERIPH_BT"
    periph_show "$(t 'Mandos de juego')" "$PERIPH_PAD"
    periph_show "$(t 'Lector de huella')" "$PERIPH_FINGER"
    periph_show "$(t 'Tabletas gráficas')" "$PERIPH_TABLET"
    echo -e "\n${CYAN}ℹ $(t 'Las impresoras y escáneres de red (Wi-Fi) se buscan en las opciones 2 y 3.')${NC}"
}
#@@ periph_printers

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
        && sudo usermod -aG lpadmin "$(id -un)" && log_success "$(t 'Tu usuario puede administrar impresoras (grupo lpadmin)')"
    echo -e "\n${BLUE}🔍 $(t 'Buscando impresoras (USB y de red, unos segundos)...')${NC}"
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
        echo -e "${YELLOW}ℹ $(t 'No encontré impresoras. Enciéndela y conéctala (USB o a tu misma red Wi-Fi) y vuelve a probar.')${NC}"
        return 0
    fi
    echo -e "\n${CYAN}🖨 $(t 'Impresoras:')${NC}"
    i=1
    for entry in "${entries[@]}"; do
        IFS='|' read -r kind name uri <<< "$entry"
        if [ "$kind" = cola ]; then
            printf "  ${CYAN}%d)${NC} %s ${GREEN}%s${NC} — %s\n" "$i" "$name" "$(t '(ya configurada)')" "$(periph_queue_state "$name")"
        else
            printf "  ${CYAN}%d)${NC} %s ${YELLOW}%s${NC}\n" "$i" "$(periph_uri_name "$uri")" "$(t '(nueva)')"
        fi
        i=$((i + 1))
    done
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t '¿Cuál preparo?') " choice
    [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#entries[@]} ] || return 2
    IFS='|' read -r kind name uri <<< "${entries[$((choice - 1))]}"
    if [ "$kind" = cola ]; then
        periph_printer_fix "$name" "$uri"
    else
        periph_printer_add "$uri"
    fi
}
#@@ periph_queue_state

# "controlador · estado" de una cola de CUPS
periph_queue_state() {
    local q="$1" model state
    model=$(lpoptions -p "$q" 2>/dev/null | grep -o "printer-make-and-model='[^']*'" | cut -d"'" -f2)
    state=$(LC_ALL=C lpstat -p "$q" 2>/dev/null | head -1)
    case $state in
        *disabled*) state="${RED}$(t 'deshabilitada')${NC}" ;;
        *idle*|*printing*) state="$(t 'lista')" ;;
        *) state="$(t 'estado desconocido')" ;;
    esac
    echo -e "${model:-$(t 'sin controlador')} · $state"
}
#@@ periph_printer_driver

# El mejor controlador instalado para un modelo ("HP Ink Tank 110 series"): el de HP (hpcups) si es HP,
# si no el primero que no sea "sin controlador"
periph_printer_driver() {
    local list
    list=$(sudo lpinfo -m --make-and-model "$1" 2>/dev/null | awk '{print $1}' | grep -v '^everywhere$\|driverless')
    grep -m1 'hpcups' <<< "$list" || head -1 <<< "$list"
}
#@@ periph_printer_add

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
        log_warning "$(t 'No encontré un controlador para %s: agrégala en Configuración → Impresoras' "$model")"
        [[ "${model,,}" == hp* ]] && echo -e "${CYAN}  $(t 'Para HP también sirve: sudo hp-setup -i')${NC}"
        return 1
    fi
    log_success "$(t 'Impresora agregada: %s (%s)' "$name" "$(periph_queue_state "$name")")"
    periph_printer_ready "$name"
}
#@@ periph_printer_fix

# Una impresora ya configurada que no imprime (o que Chrome no ve): controlador del modelo, habilitada
periph_printer_fix() {
    local q="$1" uri="$2" model drv current
    current=$(lpoptions -p "$q" 2>/dev/null | grep -o "printer-make-and-model='[^']*'" | cut -d"'" -f2)
    model=$(periph_uri_name "$uri")
    model=${model% (*}
    echo -e "\n   ${BOLD}$q${NC}: ${current:-sin controlador}"
    drv=$(periph_printer_driver "$model")
    if [ -n "$drv" ] && [[ "$current" != *hpcups* ]] && [[ "$drv" == *hpcups* || -z "$current" || "${current,,}" == *raw* || "${current,,}" == *everywhere* || "${current,,}" == *driverless* ]]; then
        if confirm "${CYAN}$(t '¿Ponerle el controlador de su modelo (%s)?' "$(basename "$drv" .ppd)")${NC}"; then
            sudo lpadmin -p "$q" -m "$drv" 2>>"$LOG_FILE" \
                && log_success "$(t 'Controlador actualizado: %s' "$(periph_queue_state "$q")")" \
                || log_warning "$(t 'No se pudo cambiar el controlador (detalles en %s)' "$LOG_FILE")"
        fi
    fi
    periph_printer_ready "$q"
}
#@@ periph_printer_ready

# Deja la impresora habilitada, aceptando trabajos y (si quieres) como predeterminada; página de prueba
periph_printer_ready() {
    local q="$1"
    sudo cupsenable "$q" 2>/dev/null
    sudo cupsaccept "$q" 2>/dev/null
    if ! LC_ALL=C lpstat -d 2>/dev/null | grep -q "destination: $q\$" \
        && confirm "${CYAN}$(t '¿Usarla como impresora predeterminada?')${NC}"; then
        sudo lpadmin -d "$q" 2>/dev/null && log_success "$(t '%s es la impresora predeterminada' "$q")"
    fi
    echo -e "\n${BLUE}🧪 $(t 'Probando la impresora...')${NC}"
    if LC_ALL=C lpstat -p "$q" 2>/dev/null | grep -q disabled; then
        periph_result fail "$(t '%s está deshabilitada: %s' "$q" "$(LC_ALL=C lpstat -p "$q" 2>/dev/null | tail -1 | sed 's/^[[:space:]]*//')")"
    elif ! LC_ALL=C lpstat -a "$q" 2>/dev/null | grep -q accepting; then
        periph_result fail "$(t '%s no acepta trabajos' "$q")"
    else
        periph_result ok "$(t '%s está habilitada y acepta trabajos (%s)' "$q" "$(periph_queue_state "$q")")"
    fi
    if confirm "${CYAN}$(t '¿Imprimir una página de prueba?')${NC}"; then
        local job i
        job=$(lp -d "$q" /usr/share/cups/data/testprint 2>/dev/null | grep -o "$q-[0-9]*")
        if [ -z "$job" ]; then
            periph_result fail "$(t 'No se pudo enviar la página de prueba')"
        else
            echo -e "  $(t 'Esperando a que la impresora la tome (hasta 60 s)...')"
            for i in $(seq 30); do
                LC_ALL=C lpstat -W not-completed -o "$q" 2>/dev/null | grep -q "^$job " || break
                sleep 2
            done
            if LC_ALL=C lpstat -W not-completed -o "$q" 2>/dev/null | grep -q "^$job "; then
                periph_result fail "$(t 'La página quedó en la cola: revisa que esté encendida, con papel y conectada (%s)' "$(LC_ALL=C lpstat -p "$q" | tail -1 | sed 's/^[[:space:]]*//')")"
            else
                periph_result ok "$(t 'La impresora recibió la página de prueba')"
            fi
        fi
    fi
    echo -e "${CYAN}💡 $(t 'Chrome y otros programas la ven al volver a abrirlos: cierra Chrome del todo (también el ícono')${NC}"
    echo -e "${CYAN}   $(t 'de la bandeja) y ábrelo; en Imprimir → Destino → Ver más.')${NC}"
}
#@@ periph_uri_name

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
#@@ periph_scanners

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
    echo -e "\n${BLUE}🔍 $(t 'Buscando escáneres (USB y de red, unos segundos)...')${NC}"
    list=$(timeout 40 scanimage -L 2>/dev/null | grep -i 'device')
    if [ -n "$list" ]; then
        echo -e "${GREEN}✓ $(t 'Escáneres listos:')${NC}"
        sed "s/^device \`\([^']*\)' is a /   • /" <<< "$list"
        local dev out
        dev=$(sed -n "1s/^device \`\([^']*\)'.*/\1/p" <<< "$list")
        if [ -n "$dev" ] && confirm "${CYAN}$(t '¿Probar con un escaneo rápido (baja calidad, deja la tapa cerrada)?')${NC}"; then
            out="$HOME/escaneo-de-prueba.png"
            if timeout 120 scanimage -d "$dev" --resolution 75 --format=png -o "$out" 2>>"$LOG_FILE" && [ -s "$out" ]; then
                periph_result ok "$(t 'El escáner funciona: %s' "$out")"
            else
                periph_result fail "$(t 'El escaneo no salió (detalles en %s): revisa que esté encendido y libre' "$LOG_FILE")"
            fi
        fi
        has_desktop && echo -e "${CYAN}💡 $(t 'Para escanear: %s' "$([ "$DESKTOP" = kde ] && echo Skanpage || echo "Escáner de documentos")")${NC}"
    else
        echo -e "${YELLOW}ℹ $(t 'No encontré escáneres. Enciéndelo y conéctalo (USB o a tu misma red) y vuelve a probar.')${NC}"
    fi
}
#@@ periph_cameras

# Cámaras: herramientas para la web (v4l) y para cámaras de fotos (gphoto2), y una app para probarla
periph_cameras() {
    local pkgs=(v4l-utils gphoto2)
    periph_detect
    if has_desktop; then
        case $DESKTOP in kde) pkgs+=(kamoso) ;; *) pkgs+=(guvcview) ;; esac
    fi
    periph_install "${pkgs[@]}" || return 1
    if [ -n "$PERIPH_CAMERA" ]; then
        echo -e "\n${GREEN}✓ $(t 'Cámaras web:')${NC}"
        v4l2-ctl --list-devices 2>/dev/null | sed 's/^/   /' | head -20
    else
        echo -e "\n${YELLOW}ℹ $(t 'No hay cámara web conectada')${NC}"
    fi
    if command -v gphoto2 &> /dev/null && gphoto2 --auto-detect 2>/dev/null | tail -n +3 | grep -q .; then
        echo -e "${GREEN}✓ $(t 'Cámaras de fotos:')${NC}"
        gphoto2 --auto-detect 2>/dev/null | tail -n +3 | sed 's/^/   /'
    fi
    has_desktop && echo -e "${CYAN}💡 $(t 'Para probar la cámara: %s' "$([ "$DESKTOP" = kde ] && echo Kamoso || echo guvcview)")${NC}"
    # Prueba: tomar una imagen de la primera cámara
    local dev
    for dev in /dev/video*; do
        [ -e "$dev" ] || continue
        if command -v v4l2-ctl &> /dev/null \
            && timeout 15 v4l2-ctl -d "$dev" --stream-mmap --stream-count=1 --stream-to=/dev/null &> /dev/null; then
            periph_result ok "$(t 'La cámara %s entrega imagen' "$dev")"
            return 0
        fi
    done
    [ -n "$PERIPH_CAMERA" ] && periph_result fail "$(t 'La cámara no entrega imagen (¿la usa otra app o tiene una tapa o tecla para apagarla?)')"
    return 0
}
#@@ periph_bluetooth

# Bluetooth: BlueZ, el servicio activo y el adaptador encendido
periph_bluetooth() {
    local pkgs=(bluez)
    periph_is_apt || pkgs+=(bluez-utils)
    case $DESKTOP in kde|gnome|none|"") ;; *) pkgs+=(blueman) ;; esac
    periph_install "${pkgs[@]}" || return 1
    command -v rfkill &> /dev/null && sudo rfkill unblock bluetooth 2>/dev/null
    run "$(t 'No se pudo activar el servicio de Bluetooth')" sudo systemctl enable --now bluetooth.service || return 1
    if ! compgen -G "/sys/class/bluetooth/hci*" > /dev/null; then
        log_warning "$(t 'Bluetooth activado, pero no se detecta un adaptador (¿está apagado en la BIOS o es un USB sin conectar?)')"
        return 0
    fi
    bluetoothctl power on &> /dev/null
    log_success "$(t 'Bluetooth listo y encendido: vincula tus dispositivos desde la configuración del escritorio')"
    # Prueba: encendido y ve dispositivos cerca
    if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        local n
        n=$(timeout 12 bluetoothctl --timeout 8 scan on 2>/dev/null | grep -c 'NEW.*Device')
        periph_result ok "$(t 'Bluetooth encendido; encontró %s dispositivo(s) cerca' "$n")"
    else
        periph_result fail "$(t 'El adaptador no se encendió (rfkill list muestra si está bloqueado)')"
    fi
}
#@@ periph_gamepads

# Mandos de juego: reglas para que Steam y los juegos los usen sin ser administrador
periph_gamepads() {
    if periph_is_apt; then
        periph_install steam-devices || return 1
        sudo udevadm control --reload 2>/dev/null
        sudo udevadm trigger 2>/dev/null
        log_success "$(t 'Mandos listos (Xbox, PlayStation, Nintendo, 8BitDo, Steam Controller): desconéctalo y conéctalo')"
    else
        echo -e "${CYAN}ℹ $(t 'En Arch los mandos funcionan con el kernel y las reglas vienen con Steam (opción %s o %s → 6).' "$(menu_n software)" "$(menu_n energia)")${NC}"
    fi
    # Prueba: el sistema lo ve como mando
    if grep -qE 'js[0-9]' /proc/bus/input/devices 2>/dev/null; then
        periph_result ok "$(t 'El sistema reconoce el mando: %s' "$(grep -B5 -E 'js[0-9]' /proc/bus/input/devices | sed -n 's/^N: Name="\(.*\)"/\1/p' | head -1)")"
    else
        periph_result fail "$(t 'No hay un mando conectado ahora (conéctalo por cable o vincúlalo por Bluetooth y vuelve a probar)')"
    fi
}
#@@ periph_fingerprint

# Lector de huella: fprintd, registrar la huella y usarla para iniciar sesión y sudo
periph_fingerprint() {
    local pkgs=(fprintd)
    periph_is_apt && pkgs+=(libpam-fprintd)
    periph_install "${pkgs[@]}" || return 1
    periph_detect
    [ -z "$PERIPH_FINGER" ] \
        && echo -e "${YELLOW}ℹ $(t 'No detecté un lector conocido. Si el tuyo no es compatible, fprintd no lo encontrará: https://fprint.freedesktop.org/supported-devices.html')${NC}"
    if confirm "${CYAN}$(t '¿Registrar tu huella ahora? (apoya el dedo varias veces cuando lo pida)')${NC}"; then
        fprintd-enroll "$USER" || log_warning "$(t 'No se pudo registrar: prueba desde la configuración de usuarios del escritorio')"
    fi
    if command -v pam-auth-update &> /dev/null && confirm "${CYAN}$(t '¿Usar la huella para iniciar sesión y para sudo?')${NC}"; then
        run "$(t 'No se pudo activar la huella')" sudo pam-auth-update --enable fprintd && log_success "$(t 'Huella activada para iniciar sesión y sudo')"
    fi
    # Prueba: huellas registradas
    if fprintd-list "$(id -un)" 2>/dev/null | grep -q ' - #'; then
        periph_result ok "$(t 'Huella registrada: %s dedo(s)' "$(fprintd-list "$(id -un)" 2>/dev/null | grep -c ' - #')")"
        confirm "${CYAN}$(t '¿Probarla ahora (apoya el dedo)?')${NC}" && { fprintd-verify "$(id -un)" 2>/dev/null | tail -1; }
    elif fprintd-list "$(id -un)" 2>&1 | grep -qi 'no devices'; then
        periph_result fail "$(t 'fprintd no encuentra el lector: puede que no sea compatible')"
    else
        periph_result fail "$(t 'Todavía no hay huellas registradas')"
    fi
}
#@@ periph_tablets

# Tabletas gráficas (Wacom, Huion, XP-Pen)
periph_tablets() {
    if periph_is_apt; then
        periph_install libwacom-common xserver-xorg-input-wacom || return 1
    else
        periph_install libwacom xf86-input-wacom || return 1
    fi
    log_success "$(t 'Soporte de tabletas listo; la presión y los botones se ajustan en la configuración del escritorio (Tableta gráfica)')"
    # Prueba: el sistema la ve como tableta
    if grep -qiE 'wacom|huion|xp-pen|ugtablet|tablet' /proc/bus/input/devices 2>/dev/null; then
        periph_result ok "$(t 'El sistema reconoce la tableta: %s' "$(grep -iE '^N: Name=.*(wacom|huion|xp-pen|ugtablet|tablet)' /proc/bus/input/devices | head -1 | sed 's/^N: Name=//; s/"//g')")"
    else
        periph_result fail "$(t 'No hay una tableta conectada ahora')"
    fi
}
#@@ periph_install_detected

# Instala el soporte de todo lo detectado (sin preguntas de más: una confirmación al principio)
periph_install_detected() {
    local todo=() t
    periph_detect
    [ -n "$PERIPH_PRINTER" ] && todo+=("$(t 'Impresoras')|periph_printers")
    [ -n "$PERIPH_SCANNER" ] && todo+=("$(t 'Escáneres')|periph_scanners")
    { [ -n "$PERIPH_CAMERA" ] || [ -n "$PERIPH_PHOTO" ]; } && todo+=("$(t 'Cámaras')|periph_cameras")
    [ -n "$PERIPH_BT" ] && todo+=("Bluetooth|periph_bluetooth")
    [ -n "$PERIPH_PAD" ] && todo+=("$(t 'Mandos de juego')|periph_gamepads")
    [ -n "$PERIPH_FINGER" ] && todo+=("$(t 'Lector de huella')|periph_fingerprint")
    [ -n "$PERIPH_TABLET" ] && todo+=("$(t 'Tabletas gráficas')|periph_tablets")
    if [ ${#todo[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No detecté periféricos que necesiten algo. Conéctalos (y enciéndelos) y vuelve a probar.')${NC}"
        return 0
    fi
    echo -e "${CYAN}$(t 'Se va a preparar:')${NC} $(printf '%s, ' "${todo[@]%%|*}" | sed 's/, $//')"
    confirm "${CYAN}$(t '¿Continuar?')${NC}" || return 2
    for t in "${todo[@]}"; do
        log_title "${t%%|*}"
        "${t#*|}"
    done
}
#@@ periph_reinstall

# Opción 9: reinstala los paquetes de un periférico, reinicia su servicio y lo vuelve a probar
periph_reinstall() {
    local choice
    echo -e "\n${CYAN}🔁 $(t '¿Qué reinstalo?')${NC}"
    echo -e "  ${CYAN}1)${NC} $(t 'Impresoras')   ${CYAN}2)${NC} $(t 'Escáneres')   ${CYAN}3)${NC} $(t 'Cámaras')   ${CYAN}4)${NC} $(t 'Bluetooth')"
    echo -e "  ${CYAN}5)${NC} $(t 'Mandos')       ${CYAN}6)${NC} $(t 'Huella')      ${CYAN}7)${NC} $(t 'Tabletas')  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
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
#@@ datos_periph_pkgs
# Paquetes que puede instalar la opción 23 (nombres de Ubuntu/Debian y de Arch), por tipo
PERIPH_PKGS_PRINTERS="cups cups-filters ipp-usb hplip printer-driver-brlaser printer-driver-splix printer-driver-escpr printer-driver-gutenprint gutenprint print-manager system-config-printer"
PERIPH_PKGS_SCANNERS="sane-utils sane sane-airscan skanpage simple-scan"
PERIPH_PKGS_CAMERAS="v4l-utils gphoto2 kamoso guvcview"
PERIPH_PKGS_BT="bluez bluez-utils blueman"
PERIPH_PKGS_PADS="steam-devices"
PERIPH_PKGS_FINGER="fprintd libpam-fprintd"
PERIPH_PKGS_TABLETS="libwacom-common xserver-xorg-input-wacom libwacom xf86-input-wacom"
#@@ periph_remove

# Opción 10: quitar impresoras, dispositivos Bluetooth vinculados, huellas o el soporte instalado
periph_remove() {
    local choice
    echo -e "\n${CYAN}🗑 $(t '¿Qué quitas?')${NC}"
    echo -e "  ${CYAN}1)${NC} $(t 'Impresoras configuradas')"
    echo -e "  ${CYAN}2)${NC} $(t 'Dispositivos Bluetooth vinculados')"
    echo -e "  ${CYAN}3)${NC} $(t 'Las huellas registradas (y dejar de usarlas para iniciar sesión)')"
    echo -e "  ${CYAN}4)${NC} $(t 'El soporte que instaló el script (controladores y programas de periféricos)')"
    echo -e "  ${CYAN}0)${NC} $(t 'Volver')"
    read -r -p "🔢 $(t 'Opción:') " choice
    case $choice in
        1) periph_remove_printers ;;
        2) periph_remove_bluetooth ;;
        3) periph_remove_fingerprints ;;
        4) periph_remove_support ;;
        *) return 2 ;;
    esac
}
#@@ periph_remove_printers

periph_remove_printers() {
    local entries=() q
    while IFS= read -r q; do
        entries+=("${q%%|*}|$(periph_queue_state "${q%%|*}" | sed 's/\x1b\[[0-9;]*m//g')")
    done < <(LC_ALL=C lpstat -v 2>/dev/null | sed -n 's/^device for \([^:]*\): \(.*\)$/\1|\2/p')
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay impresoras configuradas')${NC}"
        return 0
    fi
    checklist_select "$(t 'Quitar impresoras')" "$(t 'Marca las impresoras que quieres QUITAR (la impresora no se toca, solo su configuración)')" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    confirm "${YELLOW}$(t '¿Quitar %s?' "${CHOSEN[*]}")${NC}" || return 2
    for q in "${CHOSEN[@]}"; do
        if sudo lpadmin -x "$q" 2>>"$LOG_FILE"; then
            LC_ALL=C lpstat -v 2>/dev/null | grep -q "device for $q:" \
                && periph_result fail "$(t '%s sigue configurada' "$q")" || periph_result ok "$(t '%s quitada' "$q")"
        else
            periph_result fail "$(t 'No se pudo quitar %s' "$q")"
        fi
    done
}
#@@ periph_remove_bluetooth

periph_remove_bluetooth() {
    local entries=() line mac
    command -v bluetoothctl &> /dev/null || { echo -e "${YELLOW}ℹ $(t 'Bluetooth no está instalado')${NC}"; return 0; }
    # bluetoothctl nuevo: "devices Paired"; el anterior: "paired-devices"
    while read -r _ mac line; do
        [ -n "$mac" ] && entries+=("$mac|$line")
    done < <({ bluetoothctl devices Paired 2>/dev/null || bluetoothctl paired-devices 2>/dev/null; } | grep '^Device ')
    if [ ${#entries[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'No hay dispositivos Bluetooth vinculados')${NC}"
        return 0
    fi
    checklist_select "$(t 'Quitar dispositivos Bluetooth')" "$(t 'Marca los que quieres DESVINCULAR (para usarlos de nuevo hay que volver a vincularlos)')" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    for mac in "${CHOSEN[@]}"; do
        if bluetoothctl remove "$mac" 2>/dev/null | grep -qi 'removed'; then
            periph_result ok "$(t 'Desvinculado: %s' "$mac")"
        else
            periph_result fail "$(t 'No se pudo desvincular %s' "$mac")"
        fi
    done
}
#@@ periph_remove_fingerprints

periph_remove_fingerprints() {
    command -v fprintd-delete &> /dev/null || { echo -e "${YELLOW}ℹ $(t 'El lector de huella no está instalado')${NC}"; return 0; }
    confirm "${YELLOW}$(t '¿Borrar todas tus huellas registradas?')${NC}" || return 2
    # Primero se deja de pedir la huella al iniciar sesión y en sudo
    command -v pam-auth-update &> /dev/null && sudo pam-auth-update --disable fprintd 2>/dev/null
    fprintd-delete "$(id -un)" &> /dev/null
    if fprintd-list "$(id -un)" 2>/dev/null | grep -q ' - #'; then
        periph_result fail "$(t 'Quedaron huellas registradas')"
    else
        periph_result ok "$(t 'Huellas borradas; ya no se piden para iniciar sesión ni para sudo')"
    fi
}
#@@ periph_remove_support

# Los paquetes de periféricos que instaló el script (nunca los que traía el sistema)
periph_remove_support() {
    local owned_pkgs=() entries=() p label extra=()
    [ -s "$INSTALLED_LIST" ] || { echo -e "${YELLOW}ℹ $(t 'El script no instaló soporte de periféricos')${NC}"; return 0; }
    for p in $PERIPH_PKGS_PRINTERS $PERIPH_PKGS_SCANNERS $PERIPH_PKGS_CAMERAS $PERIPH_PKGS_BT $PERIPH_PKGS_PADS $PERIPH_PKGS_FINGER $PERIPH_PKGS_TABLETS; do
        grep -qx -- "$p" "$INSTALLED_LIST" && [ -n "$(periph_installed "$p")" ] && owned_pkgs+=("$p")
    done
    if [ ${#owned_pkgs[@]} -eq 0 ]; then
        echo -e "${YELLOW}ℹ $(t 'El script no instaló soporte de periféricos (o ya se quitó)')${NC}"
        return 0
    fi
    for p in "${owned_pkgs[@]}"; do
        case " $PERIPH_PKGS_PRINTERS " in *" $p "*) label="$(t 'Impresoras')" ;; *)
        case " $PERIPH_PKGS_SCANNERS " in *" $p "*) label="$(t 'Escáneres')" ;; *)
        case " $PERIPH_PKGS_CAMERAS " in *" $p "*) label="$(t 'Cámaras')" ;; *)
        case " $PERIPH_PKGS_BT " in *" $p "*) label="Bluetooth" ;; *)
        case " $PERIPH_PKGS_FINGER " in *" $p "*) label="$(t 'Huella')" ;; *)
        case " $PERIPH_PKGS_TABLETS " in *" $p "*) label="$(t 'Tabletas')" ;; *) label="$(t 'Mandos')" ;; esac ;; esac ;; esac ;; esac ;; esac ;; esac
        entries+=("$p|$label: $(pkg_summary "$p" 2>/dev/null)")
    done
    checklist_select "$(t 'Quitar soporte de periféricos')" "$(t 'Marca lo que quieres DESINSTALAR (solo aparece lo que instaló el script)')" "${entries[@]}" || return 2
    [ ${#CHOSEN[@]} -gt 0 ] || return 2
    if declare -F apt_purge > /dev/null; then
        mapfile -t extra < <(LC_ALL=C apt-get -s purge "${CHOSEN[@]}" 2>/dev/null | awk '/^(Purg|Remv) / {print $2}' | grep -vxF -f <(printf '%s\n' "${CHOSEN[@]}"))
        [ ${#extra[@]} -gt 0 ] && echo -e "${YELLOW}⚠ $(t 'También se quitan porque dependen de ellos: %s' "${extra[*]}")${NC}"
    fi
    confirm "${YELLOW}$(t '¿Desinstalar %s?' "${CHOSEN[*]}")${NC}" || return 2
    printf '%s\n' "${CHOSEN[@]}" | grep -qx 'fprintd\|libpam-fprintd' && command -v pam-auth-update &> /dev/null \
        && sudo pam-auth-update --disable fprintd 2>/dev/null
    if declare -F apt_purge > /dev/null; then
        apt_purge "${CHOSEN[@]}" || return 1
    else
        pkg_remove "${CHOSEN[@]}" || return 1
    fi
    forget_installed "${CHOSEN[@]}"
    for p in "${CHOSEN[@]}"; do
        if [ -z "$(periph_installed "$p")" ]; then periph_result ok "$(t 'Desinstalado: %s' "$p")"; else periph_result fail "$(t 'Sigue instalado: %s' "$p")"; fi
    done
}
#@@ peripherals_menu

peripherals_menu() {
    local option
    while true; do
        clear
        echo -e "${CYAN}${BOLD}"
        box_title "$(box_line "🔌 $(t 'PERIFÉRICOS: DETECTAR E INSTALAR')")"
        echo -e "${NC}"
        periph_summary
        echo -e "\n  ${CYAN}1)${NC} ✨ $(t 'Preparar todo lo detectado')"
        echo -e "  ${CYAN}2)${NC} 📠 $(t 'Impresoras (USB y de red): instalar y agregar')"
        echo -e "  ${CYAN}3)${NC} 📑 $(t 'Escáneres (USB y de red)')"
        echo -e "  ${CYAN}4)${NC} 📷 $(t 'Cámaras web y de fotos')"
        echo -e "  ${CYAN}5)${NC} 🔵 $(t 'Bluetooth')"
        echo -e "  ${CYAN}6)${NC} 🎮 $(t 'Mandos de juego')"
        echo -e "  ${CYAN}7)${NC} 👆 $(t 'Lector de huella')"
        echo -e "  ${CYAN}8)${NC} 📝 $(t 'Tabletas gráficas')"
        echo -e "  ${CYAN}9)${NC} 🔁 $(t 'Reinstalar controladores (si algo dejó de andar) y probar')"
        echo -e "  ${CYAN}10)${NC} 🗑 $(t 'Quitar: impresoras, dispositivos Bluetooth, huellas o el soporte instalado')"
        echo -e "  ${CYAN}0)${NC} 🔙 $(t 'Volver')\n"
        read -r -p "📌 $(t 'Opción (0-10):') " option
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
            *) echo -e "${RED}❌ $(t 'Opción inválida')${NC}"; sleep 1; continue ;;
        esac
        menu_pause
    done
}
#@@ drivers_test

# Prueba de los controladores: qué usa cada placa de video y de red, y si el Wi-Fi está
drivers_test() {
    local line dev drv ok=true
    echo -e "\n${BLUE}🧪 $(t 'Probando los controladores...')${NC}"
    if command -v lspci &> /dev/null; then
        while IFS= read -r line; do
            dev=$(sed 's/^[0-9a-f:.]* //' <<< "$line")
            drv=$(lspci -k -s "${line%% *}" 2>/dev/null | sed -n 's/.*Kernel driver in use: //p')
            if [ -n "$drv" ]; then
                periph_result ok "$(t '%s → controlador %s' "${dev:0:60}" "$drv")"
            else
                periph_result fail "$(t '%s → sin controlador en uso' "${dev:0:60}")"
                ok=false
            fi
        done < <(lspci 2>/dev/null | grep -Ei 'vga|3d controller|display|network|wireless|ethernet')
    fi
    if lspci 2>/dev/null | grep -qi nvidia && command -v nvidia-smi &> /dev/null; then
        if nvidia-smi -L &> /dev/null; then
            periph_result ok "$(t 'NVIDIA responde: %s' "$(nvidia-smi -L 2>/dev/null | head -1)")"
        else
            periph_result fail "$(t 'El driver de NVIDIA está instalado pero no responde: reinicia (y si sigue, revisa Secure Boot)')"
            ok=false
        fi
    fi
    if compgen -G "/sys/class/net/*/wireless" > /dev/null; then
        periph_result ok "$(t 'Wi-Fi presente: %s' "$(basename "$(dirname "$(compgen -G "/sys/class/net/*/wireless" | head -1)")")")"
    elif lspci 2>/dev/null | grep -qiE 'network controller|wireless'; then
        periph_result fail "$(t 'Hay una placa Wi-Fi pero no aparece la interfaz: falta su firmware o hay que reiniciar')"
        ok=false
    fi
    $ok && echo -e "  ${CYAN}ℹ $(t 'Si acabas de instalar o reinstalar, los cambios se ven del todo al reiniciar')${NC}"
    return 0
}
#@@ install_drivers_tested

# 16 → 6: instalar los recomendados y probarlos
install_drivers_tested() {
    install_recommended_drivers
    drivers_test
}
#@@ reinstall_system_drivers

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
        log_warning "$(t 'No encontré controladores instalados para reinstalar: usa %s → 6 para instalar los recomendados' "$(menu_n red)")"
        return 1
    fi
    echo -e "${CYAN}$(t 'Se van a reinstalar:')${NC} ${pkgs[*]}"
    confirm "${CYAN}$(t '¿Continuar? (no se quita nada; después conviene reiniciar)')${NC}" || return 2
    declare -F apt_update > /dev/null && apt_update
    pkgs_reinstall "${pkgs[@]}" || return 1
    if command -v dkms &> /dev/null; then
        run "$(t 'No se pudieron recompilar los módulos (DKMS)')" sudo dkms autoinstall
    fi
    if command -v update-initramfs &> /dev/null; then
        run "$(t 'No se pudo rehacer el arranque (initramfs)')" sudo update-initramfs -u
    elif command -v mkinitcpio &> /dev/null; then
        run "$(t 'No se pudo rehacer el arranque (mkinitcpio)')" sudo mkinitcpio -P
    fi
    log_success "$(t 'Controladores reinstalados')"
    drivers_test
}
#@@ system_update_menu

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
#@@ release_upgrade_header

release_upgrade_header() {
    clear
    echo -e "${GREEN}${BOLD}"
    box_title "$(box_line "⬆️  $(t 'SUBIR DE VERSIÓN')")"
    echo -e "${NC}"
    echo -e "${GREEN}🐧 $(t 'Versión actual:') ${BOLD}$(os_release_value PRETTY_NAME)${NC}\n"
}
#@@ release_upgrade_warnings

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
#@@ menu_n

# Número de una opción del menú principal en ESTE script (cada script tiene su lista en MAIN_MENU_KEYS).
# Los textos que dicen "opción N" usan esto, así no se desordenan si el menú cambia
menu_n() {
    local i
    for i in "${!MAIN_MENU_KEYS[@]}"; do
        [ "${MAIN_MENU_KEYS[$i]}" = "$1" ] && { echo $((i + 1)); return 0; }
    done
    echo "?"
}
#@@ boot_menu_key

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
