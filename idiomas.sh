#!/bin/bash
# Pone al día las traducciones cuando cambian los textos del script. Necesita el paquete gettext.
#   bash idiomas.sh        actualiza la plantilla y todos los idiomas
#   bash idiomas.sh pt     además empieza uno nuevo (código del idioma)
# Después, "bash armar.sh" mete las traducciones adentro de los tres scripts.
set -euo pipefail
export LC_ALL=C.UTF-8
cd "$(dirname "$(realpath "$0")")"
carpeta=idiomas
# Las listas marcadas con "#@textos N" ("nombre|descripción|...") se arman en español y se traducen al
# mostrarlas (t_item): el campo N de cada elemento se le pasa a xgettext como si fuera una llamada a t
listas="$carpeta/listas.sh"
awk -v q="'" '
    /^#@textos/ { campo = $2; next }
    campo && (/^[[:space:]]*\)/ || /^}/) { campo = 0 }
    # En un heredoc ("descripción|función"): la línea entera
    campo && !/"/ && /\|/ { split($0, f, "|"); d = f[campo]; if (d ~ /[[:alpha:]][[:alpha:]]/) { gsub(q, q "\\" q q, d); print "t " q d q }; next }
    campo {
        resto = $0
        while (match(resto, /"[^"]*"/)) {
            n = split(substr(resto, RSTART + 1, RLENGTH - 2), f, "|")
            resto = substr(resto, RSTART + RLENGTH)
            # "#título|ejemplos": un grupo de la lista, también se traduce el título
            if (f[1] ~ /^#/) { d = substr(f[1], 2); gsub(q, q "\\" q q, d); print "t " q d q }
            if (n >= campo && f[campo] ~ /[[:alpha:]][[:alpha:]]/) { d = f[campo]; gsub(q, q "\\" q q, d); print "t " q d q }
        }
    }' partes/*.sh > "$listas"
trap 'rm -f "$listas"' EXIT
xgettext --language=Shell --keyword=t --from-code=UTF-8 --sort-by-file --no-wrap \
    --package-name="Linux Ultimate Tools" --copyright-holder=Oldtheone \
    --msgid-bugs-address=https://github.com/george0884/linux-ultimate-tools/issues \
    -o "$carpeta/linux-ultimate-tools.pot" partes/*.sh "$listas" 2> >(grep -v "is deprecated" >&2)
# Solo textos de verdad: xgettext también agarra pedazos sueltos donde aparece la palabra t (awk -v t=..., local t)
msggrep --no-wrap -K -E -e '[[:alpha:]]{2}' -e '^F[0-9]+, F[0-9]+' -o "$carpeta/linux-ultimate-tools.pot" "$carpeta/linux-ultimate-tools.pot"
# y a veces se confunde con "$$" y junta código de varias líneas: los textos del script no tienen saltos de línea
awk 'BEGIN { RS = ""; ORS = "\n\n" } NR == 1 || $0 !~ /\nmsgid ""\n"/' "$carpeta/linux-ultimate-tools.pot" > "$carpeta/.pot" &&
    mv "$carpeta/.pot" "$carpeta/linux-ultimate-tools.pot"
# Sin fecha ni números de línea: la plantilla solo cambia si cambian los textos
sed -i -e '/^"POT-Creation-Date:/d' -e '/^#: /s/:[0-9]\+//g' -e 's/charset=CHARSET/charset=UTF-8/' \
    "$carpeta/linux-ultimate-tools.pot"
if [ -n "${1:-}" ] && [ ! -e "$carpeta/$1.po" ]; then
    msginit --no-translator --no-wrap -l "$1" -i "$carpeta/linux-ultimate-tools.pot" -o "$carpeta/$1.po"
    sed -i 's/charset=ASCII/charset=UTF-8/' "$carpeta/$1.po"
fi
for po in "$carpeta"/*.po; do
    [ -e "$po" ] || continue
    msgmerge --quiet --update --backup=none --no-wrap --no-fuzzy-matching "$po" "$carpeta/linux-ultimate-tools.pot"
    msgattrib --no-wrap --no-obsolete -o "$po" "$po"   # sin los textos que ya no están en el script
    printf '%s: ' "$(basename "$po")"
    msgfmt --check --statistics -o /dev/null "$po" 2>&1
done
