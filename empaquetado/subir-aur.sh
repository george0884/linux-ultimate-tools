#!/bin/bash
# ============================================================
# Publica (o actualiza) linux-ultimate-tools en el AUR de Arch Linux.
# Se corre en tu PC (sube con tu clave SSH, la que pusiste en tu cuenta del AUR). Sirve desde
# cualquier distribución: no necesita Arch.
#
# Antes: la versión tiene que estar publicada en GitHub con su etiqueta (v3.14.0, por ejemplo),
# porque el AUR baja el código de ahí.
#
#   bash empaquetado/subir-aur.sh
#   PKGREL=2 bash empaquetado/subir-aur.sh   si cambias solo el PKGBUILD, sin versión nueva
# ============================================================
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' partes/comun.sh)
url="https://github.com/george0884/linux-ultimate-tools/archive/refs/tags/v$version.tar.gz"
tmp=$(mktemp -d)

echo "⬇ Bajando $url"
if ! curl -fsSL -o "$tmp/codigo.tar.gz" "$url"; then
    echo "❌ No existe la versión v$version en GitHub. Créala primero:"
    echo "   en GitHub, Releases → Draft a new release → etiqueta v$version (sobre main)"
    exit 1
fi
suma=$(sha256sum "$tmp/codigo.tar.gz" | cut -d' ' -f1)

echo "⬇ Clonando el paquete del AUR"
git clone -q "ssh://aur@aur.archlinux.org/linux-ultimate-tools.git" "$tmp/aur"

sed -e "s/^pkgver=.*/pkgver=$version/" -e "s/^pkgrel=.*/pkgrel=${PKGREL:-1}/" \
    -e "s/^sha256sums=.*/sha256sums=('$suma')/" empaquetado/arch/PKGBUILD > "$tmp/aur/PKGBUILD"

# .SRCINFO (lo mismo que makepkg --printsrcinfo, sin necesitar Arch)
# shellcheck disable=SC1091,SC2154
(
    source "$tmp/aur/PKGBUILD"
    echo "pkgbase = $pkgname"
    printf '\tpkgdesc = %s\n\tpkgver = %s\n\tpkgrel = %s\n\turl = %s\n' "$pkgdesc" "$pkgver" "$pkgrel" "$url"
    for x in "${arch[@]}"; do printf '\tarch = %s\n' "$x"; done
    for x in "${license[@]}"; do printf '\tlicense = %s\n' "$x"; done
    for x in "${depends[@]}"; do printf '\tdepends = %s\n' "$x"; done
    for x in "${optdepends[@]}"; do printf '\toptdepends = %s\n' "$x"; done
    for x in "${source[@]}"; do printf '\tsource = %s\n' "$x"; done
    for x in "${sha256sums[@]}"; do printf '\tsha256sums = %s\n' "$x"; done
    echo ""
    echo "pkgname = $pkgname"
) > "$tmp/aur/.SRCINFO"

cd "$tmp/aur"
git add PKGBUILD .SRCINFO
if git diff --cached --quiet; then
    echo "ℹ El AUR ya tiene esta versión: no hay nada que subir"
    exit 0
fi
git -c user.name="$(git -C "$OLDPWD" config user.name)" -c user.email="$(git -C "$OLDPWD" config user.email)" \
    commit -q -m "$version-${PKGREL:-1}"
git show --stat HEAD | tail -4
read -r -p "¿Subir al AUR? (s/n): " r
[[ "$r" =~ ^[sSyY] ]] || { echo "No se subió nada"; exit 0; }
git push -q origin HEAD:master
echo "✓ Publicado: https://aur.archlinux.org/packages/linux-ultimate-tools"
echo "  Se instala con:  yay -S linux-ultimate-tools   (o paru -S)"
