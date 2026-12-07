#!/bin/bash
# ============================================================
# Sube Linux Ultimate Tools a tu PPA de Launchpad: un paquete por cada versión de Ubuntu.
# Se corre en tu PC (firma con tu clave GPG, que es la que Launchpad tiene registrada).
#
#   bash empaquetado/subir-ppa.sh            arma, firma y sube a ppa:TU_USUARIO/linux-ultimate-tools
#   bash empaquetado/subir-ppa.sh --probar   solo arma el .deb, sin firmar ni subir, para probarlo con
#                                            sudo apt install ./linux-ultimate-tools_*.deb
#
# Se puede cambiar con variables:
#   PPA="ppa:usuario/nombre"   el PPA (si no, pregunta tu usuario de Launchpad)
#   SERIES="jammy noble resolute"   las versiones de Ubuntu (22.04, 24.04, 26.04)
#   REV=2                      si vuelves a subir la misma versión (Launchpad no acepta repetir número)
#   DEBFULLNAME / DEBEMAIL     nombre y correo de la clave (si no, los de git config)
#
# Necesita: sudo apt install devscripts debhelper dput gnupg
# ============================================================
set -euo pipefail
cd "$(dirname "$0")/.."

probar=false
[ "${1:-}" = --probar ] && probar=true

faltan=()
for c in dpkg-buildpackage dh git; do command -v "$c" > /dev/null || faltan+=("$c"); done
$probar || { command -v dput > /dev/null || faltan+=(dput); command -v gpg > /dev/null || faltan+=(gpg); }
if [ ${#faltan[@]} -gt 0 ]; then
    echo "❌ Faltan programas (${faltan[*]}). Instálalos con:"
    echo "   sudo apt install devscripts debhelper dput gnupg"
    exit 1
fi

bash armar.sh --comprobar
version=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' partes/comun.sh)
nombre="${DEBFULLNAME:-$(git config user.name || true)}"
correo="${DEBEMAIL:-$(git config user.email || true)}"
if [ -z "$nombre" ] || [ -z "$correo" ]; then
    echo "❌ Falta tu nombre o correo: ponlos con DEBFULLNAME=\"...\" DEBEMAIL=\"...\" (los de tu clave GPG)"
    exit 1
fi

salida=$(mktemp -d)

# Copia limpia del proyecto (lo que está en git, con tus cambios sin confirmar incluidos)
copiar() {
    mkdir -p "$1"
    git ls-files -co --exclude-standard -z | grep -zv '^screenshots/' | tar --null -T - -cf - | tar -xf - -C "$1"
    sed -i "s|^Maintainer: .*|Maintainer: $nombre <$correo>|" "$1/debian/control"
}

# Agrega al principio de debian/changelog la entrada de esta versión
entrada() {
    local dir="$1" v="$2" serie="$3" texto="$4" tmp
    tmp=$(mktemp)
    {
        echo "linux-ultimate-tools ($v) $serie; urgency=medium"
        echo ""
        echo "  * $texto"
        echo ""
        echo " -- $nombre <$correo>  $(LC_ALL=C date -R)"
        echo ""
        cat "$dir/debian/changelog"
    } > "$tmp"
    mv "$tmp" "$dir/debian/changelog"
}

if $probar; then
    copiar "$salida/src"
    entrada "$salida/src" "$version~local1" "$(lsb_release -cs 2>/dev/null || echo unstable)" "Linux Ultimate Tools $version (prueba local)."
    (cd "$salida/src" && dpkg-buildpackage -b -us -uc > "$salida/armado.log" 2>&1) || {
        echo "❌ No se pudo armar: mira $salida/armado.log"; exit 1; }
    deb=$(ls "$salida"/linux-ultimate-tools_*_all.deb)
    echo "✓ Listo: $deb"
    echo "  Para probarlo:  sudo apt install $deb"
    echo "  y después:      linux-ultimate-tools   (o búscalo en el menú de aplicaciones)"
    exit 0
fi

if ! gpg --list-secret-keys "$correo" > /dev/null 2>&1; then
    echo "❌ No hay una clave GPG para $correo en esta PC."
    echo "   Créala con  gpg --full-generate-key  y súbela a Launchpad (mira empaquetado/LEEME.md)"
    exit 1
fi
if [ -z "${PPA:-}" ]; then
    read -r -p "Tu usuario de Launchpad (lo que va después de launchpad.net/~): " usuario
    [ -n "$usuario" ] || exit 1
    PPA="ppa:$usuario/linux-ultimate-tools"
fi

read -r -a series <<< "${SERIES:-jammy noble resolute}"
echo "⬆ Se sube la $version a $PPA para: ${series[*]}"
read -r -p "¿Seguir? (s/n): " r
[[ "$r" =~ ^[sSyY] ]] || exit 0

for serie in "${series[@]}"; do
    v="$version~${serie}${REV:-1}"
    echo ""
    echo "📦 $serie: $v"
    copiar "$salida/$serie"
    entrada "$salida/$serie" "$v" "$serie" "Linux Ultimate Tools $version para Ubuntu $serie."
    # -S: solo el paquete fuente (Launchpad arma el .deb); -d: no exige tener todo instalado
    (cd "$salida/$serie" && dpkg-buildpackage -S -d -k"$correo") || { echo "❌ No se pudo armar o firmar $serie"; exit 1; }
    dput "$PPA" "$salida/linux-ultimate-tools_${v}_source.changes"
done
echo ""
echo "✓ Subido. Launchpad lo arma en unos minutos y te avisa por correo."
echo "  Míralo en https://launchpad.net/~${PPA#ppa:}" | sed 's|/linux-ultimate-tools$|/+archive/ubuntu/linux-ultimate-tools|'
