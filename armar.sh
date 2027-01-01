#!/bin/bash
# ============================================================
# Arma los tres scripts a partir de las piezas de partes/
#
#   partes/comun.sh, usb.sh, arranque.sh, auditoria.sh   compartidas por los tres
#   partes/apt.sh                                         compartida por Ubuntu y Debian
#   partes/ubuntu.sh, debian.sh, arch.sh                  lo propio de cada uno y el orden
#
# Uso:
#   bash armar.sh              arma ubuntu-, debian- y arch-ultimate-tools.sh
#   bash armar.sh --comprobar  solo comprueba que los scripts del repositorio estén al día
#   bash armar.sh --origenes   revisa que los orígenes externos (origenes.conf) sigan funcionando
#                              (lo mismo que "bash revisar-origenes.sh"; acepta sus opciones)
#
# idiomas/*.po son las traducciones (pieza "datos_idiomas"); "bash idiomas.sh" las pone al día. Ver TRANSLATING.md.
#
# origenes.conf es la única fuente de las direcciones externas: se mete en cada script como la
# tabla ORIGEN (pieza "datos_origenes", con solo los orígenes de esa distribución).
#
# También escribe SHA256SUMS: los scripts la usan para comprobar lo que bajan al actualizarse.
#
# Quien usa el programa no necesita esto: baja un solo script, ya armado, como siempre.
# ============================================================
set -euo pipefail
cd "$(dirname "$0")"

if [ "${1:-}" = --origenes ]; then
    shift
    exec bash revisar-origenes.sh "$@"
fi

COMPARTIDAS=(partes/comun.sh partes/usb.sh partes/arranque.sh partes/auditoria.sh partes/apt.sh)
DISTROS=(ubuntu debian arch)

# La pieza "datos_origenes" para una distribución, armada desde origenes.conf
origenes_pieza() {
    awk -v distro="$1" '
        function trim(t) { sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t); return t }
        function falla(m) { print "origenes.conf:" FNR ": " m > "/dev/stderr"; mal = 1; exit 2 }
        /^[ \t]*(#|$)/ { next }
        /^\[[a-z0-9_]+\][ \t]*$/ {
            id = $0; sub(/^\[/, "", id); sub(/\].*/, "", id)
            if (id in visto) falla("[" id "] está dos veces")
            visto[id] = 1; ids[++n] = id; campos[id] = ""
            next
        }
        {
            i = index($0, "=")
            if (!i || id == "") falla("no entiendo esta línea: " $0)
            k = trim(substr($0, 1, i - 1)); v = trim(substr($0, i + 1))
            if (k !~ /^[a-z_]+$/) falla("nombre de campo inválido: " k)
            if ((id, k) in val) falla("[" id "] tiene " k " dos veces")
            if (v == "") falla("[" id "] " k " está vacío")
            val[id, k] = v; campos[id] = campos[id] " " k
        }
        END {
            if (mal) exit 2
            print "#@@ datos_origenes"
            print ""
            print "# Orígenes externos: salen de origenes.conf (se cambian ahí y se corre \"bash armar.sh\")"
            print "declare -A ORIGEN=("
            for (j = 1; j <= n; j++) {
                id = ids[j]
                if ((id, "distros") in val && index(" " val[id, "distros"] " ", " " distro " ") == 0) continue
                c = split(substr(campos[id], 2), ks, " ")
                for (m = 1; m <= c; m++) {
                    k = ks[m]
                    if (k == "info" || k == "prueba" || k == "distros" || k == "tipo") continue
                    v = val[id, k]
                    gsub(/\047/, "\047\\\047\047", v)
                    print "    [" id "." k "]=\047" v "\047"
                }
            }
            print ")"
        }
    ' origenes.conf
}

# La pieza "datos_idiomas": los textos traducidos de idiomas/*.po, en la tabla UT_TEXTOS ("idioma|texto" -> traducción).
# Lo dudoso (fuzzy) y lo que no tiene traducción se deja afuera: se ve en inglés o en español.
idiomas_pieza() {
    local po code
    echo "#@@ datos_idiomas"
    echo ""
    echo "# Traducciones: salen de idiomas/*.po (se cambian ahí y se corre \"bash armar.sh\"; guía en TRANSLATING.md)"
    local codes=()
    for po in idiomas/*.po; do [ -e "$po" ] && codes+=("$(basename "$po" .po)"); done
    echo "UT_IDIOMAS=(${codes[*]})"
    echo "declare -A UT_TEXTOS=("
    for po in idiomas/*.po; do
        [ -e "$po" ] || continue
        code=$(basename "$po" .po)
        awk -v code="$code" '
            function unq(t) { sub(/^"/, "", t); sub(/"$/, "", t); gsub(/\\"/, "\"", t); gsub(/\\n/, "\n", t); gsub(/\\t/, "\t", t); gsub(/\\\\/, "\\", t); return t }
            function q(t) { gsub(/\047/, "\047\\\047\047", t); return "\047" t "\047" }
            function flush() { if (id != "" && str != "" && !fuzzy) print "    [" q(code "|" id) "]=" q(str); id = ""; str = ""; fuzzy = 0; cur = "" }
            /^#,.*fuzzy/ { fuzzy = 1; next }
            /^#/ { next }
            /^[ \t]*$/ { flush(); next }
            /^msgid / { cur = "id"; id = unq(substr($0, 7)); next }
            /^msgstr / { cur = "str"; str = unq(substr($0, 8)); next }
            /^"/ { if (cur == "id") id = id unq($0); else if (cur == "str") str = str unq($0); next }
            END { flush() }
        ' "$po"
    done
    echo ")"
}

# Une las piezas# Une las piezas: las líneas "#@parte pieza: nombres" se cambian por esas funciones o bloques
armar() {
    awk '
        # Primero las piezas compartidas: "#@@ nombre" empieza cada función o bloque
        FILENAME != distro {
            if ($0 ~ /^#@@ /) { cur = $2; if (cur in txt) { print "Repetido: " cur " en " FILENAME > "/dev/stderr"; exit 2 }
                                txt[cur] = ""; first[cur] = 1; next }
            if ($0 ~ /^#@/) next
            if (cur == "") next
            txt[cur] = txt[cur] (first[cur] ? "" : "\n") $0
            first[cur] = 0
            next
        }
        # Después la pieza de la distribución, en orden
        /^#@parte / {
            for (i = 3; i <= NF; i++) {
                if (!($i in txt)) { print "No existe la pieza: " $i > "/dev/stderr"; exit 2 }
                print txt[$i]
            }
            next
        }
        /^#@/ { next }
        { print }
    ' distro="partes/$1.sh" "${COMPARTIDAS[@]}" "$origenes" "$idiomas" "partes/$1.sh"
}

comprobar=false
[ "${1:-}" = --comprobar ] && comprobar=true
estado=0

# La versión (partes/comun.sh) tiene que tener su entrada en CHANGELOG.md
version=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' partes/comun.sh)
if [ -z "$version" ]; then
    echo "✗ No encontré UT_VERSION en partes/comun.sh" >&2
    exit 1
fi
if ! grep -q "^## \[$version\]" CHANGELOG.md 2>/dev/null; then
    echo "✗ La versión $version no tiene su entrada en CHANGELOG.md (\"## [$version] — fecha\")" >&2
    exit 1
fi
# Y la fecha (UT_VERSION_DATE, la que muestra --version) tiene que ser la de esa entrada
fecha=$(sed -n 's/^UT_VERSION_DATE="\(.*\)"$/\1/p' partes/comun.sh)
fecha_log=$(sed -n "s/^## \[$version\] — \([0-9-]*\).*/\1/p" CHANGELOG.md | head -n1)
if [ "$fecha" != "$fecha_log" ]; then
    echo "✗ UT_VERSION_DATE ($fecha) no es la fecha de $version en CHANGELOG.md ($fecha_log): cámbiala en partes/comun.sh" >&2
    exit 1
fi
echo "✓ Versión $version del $fecha (con su entrada en CHANGELOG.md)"
for d in "${DISTROS[@]}"; do
    destino="$d-ultimate-tools.sh"
    tmp=$(mktemp)
    origenes=$(mktemp)
    origenes_pieza "$d" > "$origenes"
    idiomas=$(mktemp)
    idiomas_pieza > "$idiomas"
    armar "$d" > "$tmp"
    rm -f "$origenes" "$idiomas"
    if ! bash -n "$tmp"; then
        echo "✗ $destino armado tiene errores de sintaxis" >&2
        rm -f "$tmp"
        exit 1
    fi
    if $comprobar; then
        if cmp -s "$tmp" "$destino"; then
            echo "✓ $destino está al día"
        else
            echo "✗ $destino no coincide con las piezas: corre \"bash armar.sh\" y sube el resultado" >&2
            estado=1
        fi
        rm -f "$tmp"
    else
        cat "$tmp" > "$destino"
        rm -f "$tmp"
        chmod +x "$destino"
        echo "✓ $destino ($(wc -l < "$destino") líneas)"
    fi
done

# Sumas SHA-256 de los tres scripts (para la actualización al iniciar)
sumas=$(sha256sum "${DISTROS[@]/%/-ultimate-tools.sh}")
if $comprobar; then
    if [ "$sumas" = "$(cat SHA256SUMS 2>/dev/null)" ]; then
        echo "✓ SHA256SUMS está al día"
    else
        echo "✗ SHA256SUMS no coincide con los scripts: corre \"bash armar.sh\" y sube el resultado" >&2
        estado=1
    fi
else
    echo "$sumas" > SHA256SUMS
    echo "✓ SHA256SUMS"
fi
exit $estado
