#!/bin/bash
# ============================================================
# Arma el repositorio apt de Linux Ultimate Tools para Debian (y cualquier sistema con apt):
# el .deb, los índices de apt y la firma. Lo publica GitHub Pages (.github/workflows/repo-debian.yml).
#
#   bash empaquetado/armar-repo-debian.sh [CARPETA]     arma el sitio en CARPETA (por defecto: sitio/)
#
# Firma con la clave GPG que diga REPO_CLAVE (su huella o correo). Sin REPO_CLAVE, el repositorio queda
# sin firmar: sirve solo para probarlo ("deb [trusted=yes] file:..."), apt no acepta uno así de internet.
#
# El sitio queda así (lo mismo que apt espera de cualquier repositorio):
#   linux-ultimate-tools.gpg           la clave pública, para /etc/apt/keyrings
#   linux-ultimate-tools.sources       la línea del repositorio, para /etc/apt/sources.list.d
#   pool/main/l/linux-ultimate-tools/  el .deb
#   dists/stable/InRelease, Release, Release.gpg
#   dists/stable/main/binary-<arq>/Packages(.gz)
#   index.html, en/, estilo.css, icono.svg, capturas/   la web del proyecto, en español y en inglés (de web/, con la versión puesta)
#
# Necesita: sudo apt install build-essential debhelper apt-utils gnupg
# ============================================================
set -euo pipefail
cd "$(dirname "$0")/.."
RAIZ=$PWD

SITIO=$(realpath -m "${1:-sitio}")
URL="${REPO_URL:-https://george0884.github.io/linux-ultimate-tools}"
SUITE=stable
# El paquete es "all" (son scripts): se lista para cada arquitectura que usa Debian
ARQS=(amd64 arm64 armhf i386 ppc64el riscv64 s390x)

for c in dpkg-buildpackage dh apt-ftparchive gpg; do
    command -v "$c" > /dev/null || { echo "❌ Falta $c (sudo apt install build-essential debhelper apt-utils gnupg)"; exit 1; }
done

bash armar.sh --comprobar
version=$(sed -n 's/^UT_VERSION="\(.*\)"$/\1/p' partes/comun.sh)
fecha=$(sed -n 's/^UT_VERSION_DATE="\(.*\)"$/\1/p' partes/comun.sh)

# 1. El .deb, armado de una copia limpia (lo que está en git)
trabajo=$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/ut-repo.XXXXXX" 2>/dev/null || mktemp -d)
trap 'rm -rf -- "$trabajo"' EXIT
mkdir -p "$trabajo/src"
git ls-files -co --exclude-standard -z | grep -zv '^\(screenshots\|web\)/' | tar --null -T - -cf - | tar -xf - -C "$trabajo/src"
{
    echo "linux-ultimate-tools ($version) $SUITE; urgency=medium"
    echo ""
    echo "  * Linux Ultimate Tools $version: los cambios están en"
    echo "    /usr/share/doc/linux-ultimate-tools/CHANGELOG.md.gz"
    echo ""
    echo " -- $(sed -n 's/^Maintainer: //p' debian/control)  $(LC_ALL=C date -u -R -d "$fecha 12:00")"
    echo ""
    cat debian/changelog
} > "$trabajo/src/debian/changelog"
echo "📦 Armando linux-ultimate-tools $version..."
if ! (cd "$trabajo/src" && dpkg-buildpackage -b -us -uc > "$trabajo/armado.log" 2>&1); then
    tail -n 30 "$trabajo/armado.log"
    echo "❌ No se pudo armar el paquete"
    exit 1
fi
deb="linux-ultimate-tools_${version}_all.deb"
[ -f "$trabajo/$deb" ] || { echo "❌ No apareció $deb"; exit 1; }

# 2. El sitio: el .deb y sus índices
rm -rf -- "$SITIO"
mkdir -p "$SITIO/pool/main/l/linux-ultimate-tools"
cp "$trabajo/$deb" "$SITIO/pool/main/l/linux-ultimate-tools/"
cd "$SITIO"
for a in "${ARQS[@]}"; do
    d="dists/$SUITE/main/binary-$a"
    mkdir -p "$d"
    apt-ftparchive packages pool > "$d/Packages"
    gzip -9nk "$d/Packages"
done
apt-ftparchive \
    -o APT::FTPArchive::Release::Origin="Linux Ultimate Tools" \
    -o APT::FTPArchive::Release::Label="Linux Ultimate Tools" \
    -o APT::FTPArchive::Release::Suite="$SUITE" \
    -o APT::FTPArchive::Release::Codename="$SUITE" \
    -o APT::FTPArchive::Release::Architectures="${ARQS[*]}" \
    -o APT::FTPArchive::Release::Components="main" \
    -o APT::FTPArchive::Release::Description="Linux Ultimate Tools para Debian y derivadas" \
    release "dists/$SUITE" > "$trabajo/Release"
mv "$trabajo/Release" "dists/$SUITE/Release"

# 3. La firma (InRelease y Release.gpg) y la clave pública
if [ -n "${REPO_CLAVE:-}" ]; then
    firmar=(gpg --batch --yes --local-user "$REPO_CLAVE")
    [ -n "${REPO_CLAVE_FRASE:-}" ] && firmar+=(--pinentry-mode loopback --passphrase "$REPO_CLAVE_FRASE")
    "${firmar[@]}" --clearsign -o "dists/$SUITE/InRelease" "dists/$SUITE/Release"
    "${firmar[@]}" --armor --detach-sign -o "dists/$SUITE/Release.gpg" "dists/$SUITE/Release"
    gpg --batch --export "$REPO_CLAVE" > linux-ultimate-tools.gpg
    gpg --batch --armor --export "$REPO_CLAVE" > linux-ultimate-tools.asc
    huella=$(gpg --batch --with-colons --fingerprint "$REPO_CLAVE" | awk -F: '$1 == "fpr" {print $10; exit}')
    # Comprobación: apt va a aceptar la firma con esa clave pública
    gpgv --keyring ./linux-ultimate-tools.gpg "dists/$SUITE/InRelease" > /dev/null 2>&1 \
        || { echo "❌ La firma no se comprueba con la clave pública exportada"; exit 1; }
    firmado="firmado con la clave $huella"
else
    huella=""
    firmado="SIN FIRMAR (solo para probar)"
fi

cat > linux-ultimate-tools.sources << EOF
Types: deb
URIs: $URL
Suites: $SUITE
Components: main
Signed-By: /etc/apt/keyrings/linux-ultimate-tools.gpg
EOF

# 4. La web del proyecto (web/): se le pone la versión, la fecha, la dirección y la huella, y se copian
#    las capturas que usa. Nunca pisa un archivo de apt: si un nombre choca, no se arma
if [ -f "$RAIZ/web/index.html" ]; then
    for f in "$RAIZ"/web/* icono.svg capturas; do
        n=$(basename "$f")
        case $n in linux-ultimate-tools.gpg | linux-ultimate-tools.asc | linux-ultimate-tools.sources | dists | pool)
            echo "❌ La web pisaría $n del repositorio apt"; exit 1 ;;
        esac
        [ -e "$n" ] && { echo "❌ La web pisaría $n del repositorio apt"; exit 1; }
    done
    cp -r "$RAIZ"/web/. .
    cp "$RAIZ/empaquetado/linux-ultimate-tools.svg" icono.svg
    # La página en español (index.html) y la que está en inglés (en/index.html)
    paginas=(index.html)
    [ -f en/index.html ] && paginas+=(en/index.html)
    [ -f sitemap.xml ] && paginas+=(sitemap.xml)
    sed -i -e "s|@VERSION@|$version|g" -e "s|@FECHA@|$fecha|g" -e "s|@URL@|$URL|g" "${paginas[@]}"
    if [ -n "$huella" ]; then sed -i "s|@HUELLA@|$huella|g" "${paginas[@]}"; else sed -i '/@HUELLA@/d' "${paginas[@]}"; fi
    if grep -q '@[A-Z]*@' "${paginas[@]}"; then
        echo "❌ A la web le quedó un dato sin poner: $(grep -oh '@[A-Z]*@' "${paginas[@]}" | sort -u | tr '\n' ' ')"
        exit 1
    fi
    mkdir capturas
    for c in $(grep -oh 'capturas/[A-Za-z0-9._-]*\.png' "${paginas[@]}" | sort -u); do
        cp "$RAIZ/screenshots/${c#capturas/}" "$c" || { echo "❌ Falta la captura ${c#capturas/} en screenshots/"; exit 1; }
    done
    echo "🌐 Web del proyecto: ${paginas[*]} y $(find capturas -type f | wc -l) capturas"
else
# Sin web/: una página simple para quien entre desde el navegador
cat > index.html << EOF
<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Linux Ultimate Tools · repositorio apt</title>
<style>body{font-family:system-ui,sans-serif;max-width:760px;margin:2rem auto;padding:0 16px;line-height:1.5;background:#1a1b26;color:#c0caf5}
a{color:#7aa2f7}pre{background:#24283b;padding:12px;border-radius:8px;overflow-x:auto}code{font-size:.9em}</style></head>
<body>
<h1>🐧 Linux Ultimate Tools</h1>
<p>Repositorio apt para <b>Debian 12 y 13</b> y <b>Ubuntu 22.04, 24.04 y 26.04</b>, y sus derivadas (LMDE, MX Linux, Kali,
Kubuntu, Linux Mint, Pop!_OS...). Versión <b>$version</b> ($fecha). Lo publica GitHub apenas sale cada versión.
En Ubuntu también está el PPA: <code>sudo add-apt-repository ppa:theonex/linux-ultimate-tools</code> (usa uno u otro).</p>
<pre><code>sudo apt update &amp;&amp; sudo apt install -y curl
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL $URL/linux-ultimate-tools.gpg | sudo tee /etc/apt/keyrings/linux-ultimate-tools.gpg &gt; /dev/null
curl -fsSL $URL/linux-ultimate-tools.sources | sudo tee /etc/apt/sources.list.d/linux-ultimate-tools.sources &gt; /dev/null
sudo apt update &amp;&amp; sudo apt install linux-ultimate-tools</code></pre>
<p>Después: <code>linux-ultimate-tools</code> (o búscalo en el menú de aplicaciones). Se actualiza con el sistema.</p>
<p>¿Tu usuario no tiene <code>sudo</code> (al instalar Debian pusiste contraseña de root)? Agrégalo una vez, cierra la
sesión y vuelve a entrar: <code>su - -c "apt install -y sudo &amp;&amp; usermod -aG sudo \$USER"</code></p>
${huella:+<p>Huella de la clave: <code>$huella</code></p>}
<p><a href="https://github.com/george0884/linux-ultimate-tools">Código, ayuda y cambios en GitHub</a></p>
</body></html>
EOF
fi

echo "✓ Repositorio en $SITIO: linux-ultimate-tools $version, $firmado"
