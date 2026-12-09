# Paquetes de Linux Ultimate Tools

Cómo se publica Linux Ultimate Tools como paquete: en un **PPA de Launchpad** (Ubuntu y derivadas), en un
**repositorio apt en GitHub Pages** (Debian y derivadas) y en el **AUR** (Arch y derivadas). Quien solo usa el programa no necesita nada de esto.

| Archivo | Para qué |
|---|---|
| `linux-ultimate-tools` | El comando: abre el script de cada sistema desde `/usr/share/linux-ultimate-tools` |
| `linux-ultimate-tools.desktop` y `.svg` | El acceso en el menú de aplicaciones y su ícono |
| `linux-ultimate-tools.1` | La ayuda de `man linux-ultimate-tools` |
| `../Makefile` | `make install` copia todo a su lugar (lo usan los dos paquetes) |
| `../debian/` | El paquete .deb |
| `arch/PKGBUILD` | El paquete del AUR |
| `subir-ppa.sh` | Arma, firma y sube al PPA |
| `armar-repo-debian.sh` | Arma el repositorio apt de Debian (lo usa GitHub para publicarlo en Pages) |
| `subir-aur.sh` | Publica en el AUR desde tu PC (lo normal es *Publicar versión*, en GitHub) |
| `../.github/workflows/paquete-arch.yml` | Prueba el PKGBUILD en un Arch limpio (makepkg, namcap, instalar y quitar) |
| `../.github/workflows/publicar-version.yml` | Al cerrar una versión: etiqueta, Release, Debian y AUR |

## Ubuntu: PPA en Launchpad (una sola vez)

1. **Entrar a Launchpad** con tu cuenta de Ubuntu (Ubuntu One): <https://launchpad.net/+login>. Tu usuario es lo que
   aparece después de `launchpad.net/~`.
2. **Crear tu clave GPG** (si no tienes una). Usa el **mismo correo** de tu cuenta de Launchpad:

   ```bash
   sudo apt install devscripts debhelper dput gnupg
   gpg --full-generate-key          # RSA 4096, que no venza o 2 años, tu nombre y ese correo
   gpg --fingerprint                # copia la huella (los 40 caracteres)
   gpg --keyserver keyserver.ubuntu.com --send-keys TU_HUELLA
   ```

3. **Registrar la clave en Launchpad**: tu perfil → *OpenPGP keys* → pega la huella. Te manda un correo **cifrado**:
   guárdalo en un archivo y descífralo con `gpg --decrypt correo.txt`. Adentro está el enlace para confirmar.
4. Si Launchpad lo pide, **firmar el Código de Conducta de Ubuntu** (en tu perfil).
5. **Crear el PPA**: tu perfil → *Create a new PPA* → nombre `linux-ultimate-tools`, nombre visible
   `Linux Ultimate Tools`.

## Ubuntu: subir una versión

Desde la carpeta del repositorio, en tu PC (con tu clave):

```bash
bash empaquetado/subir-ppa.sh --probar    # opcional: arma el .deb para probarlo antes
bash empaquetado/subir-ppa.sh             # sube para Ubuntu 22.04, 24.04 y 26.04
```

Sube a `ppa:theonex/linux-ultimate-tools` (otro PPA: `PPA=ppa:usuario/nombre`) y firma con tu clave GPG. Launchpad arma los paquetes
en unos minutos y avisa por correo. Si una subida falla y hay que repetir la misma versión: `REV=2`.

Quien lo instala:

```bash
sudo add-apt-repository ppa:theonex/linux-ultimate-tools
sudo apt install linux-ultimate-tools
```

Sirve también en KDE neon, Linux Mint, Pop!_OS y demás derivadas de Ubuntu. En **Debian** los PPA no se recomiendan
(los paquetes se arman para Ubuntu): para Debian está el repositorio apt de abajo.

## Debian: repositorio apt en GitHub Pages (una sola vez)

GitHub arma el .deb, el repositorio firmado y lo publica solo
([`repo-debian.yml`](../.github/workflows/repo-debian.yml) con
[`armar-repo-debian.sh`](armar-repo-debian.sh)). Antes hay que darle una clave para firmar y activar Pages:

1. **Crear la clave del repositorio** (en tu PC o servidor; es solo para firmar el repositorio, distinta de la del PPA):

   ```bash
   gpg --batch --passphrase '' --quick-gen-key "Linux Ultimate Tools (repositorio apt) <george0884@users.noreply.github.com>" ed25519 sign never
   gpg --list-keys --with-colons "repositorio apt" | awk -F: '$1 == "fpr" {print $10; exit}'   # su huella
   gpg --armor --export-secret-keys "repositorio apt" | base64 -w0 > clave-repo.txt; echo
   ```

   Guarda una copia de la clave en un lugar seguro: si se pierde, hay que hacer otra y cada usuario tiene que
   bajar la clave pública nueva.
2. **Darle la clave a GitHub**: en el repositorio, *Settings → Secrets and variables → Actions → New repository
   secret*, nombre `APT_GPG_KEY`, y como valor todo el contenido de `clave-repo.txt` (una sola línea). Después borra
   ese archivo: `shred -u clave-repo.txt`.
3. **Activar Pages**: *Settings → Pages → Build and deployment → Source: GitHub Actions*.
4. **Publicar**: *Actions → Repositorio apt para Debian → Run workflow*. Se hace a mano al cerrar cada versión,
   junto con la subida al PPA (ver «Cerrar una versión» abajo).

Arma, prueba (lo instala en Debian 12, Debian 13 y Ubuntu 24.04 limpios, abre el comando y lo quita) y recién
después publica. Para armarlo en tu PC: `bash empaquetado/armar-repo-debian.sh` (sin firmar, para probar).

Quien lo instala (sin `sudo`: ver el README):

```bash
sudo apt update && sudo apt install -y curl
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.gpg | sudo tee /etc/apt/keyrings/linux-ultimate-tools.gpg > /dev/null
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.sources | sudo tee /etc/apt/sources.list.d/linux-ultimate-tools.sources > /dev/null
sudo apt update && sudo apt install linux-ultimate-tools
```

## Cerrar una versión

Los cambios se juntan en `main` sin cambiar la versión, en la sección **«Sin publicar»** de
[CHANGELOG.md](../CHANGELOG.md); mientras tanto se prueban con `git pull`. Cuando está todo para compilar:

1. Un PR que pone la versión nueva en `partes/comun.sh` (`UT_VERSION` y su fecha), cambia «Sin publicar» por
   `## [versión] — fecha` y corre `bash armar.sh`.
2. Después del merge, **un botón**: *Actions → Publicar versión → Run workflow*
   ([`publicar-version.yml`](../.github/workflows/publicar-version.yml)). Hace solo:
   - la **etiqueta** `vX.Y.Z` y el **Release** de GitHub, con las notas del CHANGELOG y los tres scripts;
   - el **repositorio de Debian** (corre «Repositorio apt para Debian»);
   - el **AUR**: arma el paquete en un Arch limpio y, si compila, lo sube (necesita el secreto `AUR_SSH_KEY`;
     sin él, avisa y se sube desde tu PC con `bash empaquetado/subir-aur.sh`).
3. **Ubuntu** desde tu PC (firma con tu clave de Launchpad): `git pull && bash empaquetado/subir-ppa.sh`.

Los scripts bajados sueltos se actualizan solos al cambiar la versión, así que también les llega en ese momento.

## Arch: AUR (una sola vez)

1. **Crear la cuenta** en <https://aur.archlinux.org/register>.
2. **Clave SSH solo para el AUR** (así GitHub puede subir sin tocar tus otras claves):

   ```bash
   ssh-keygen -t ed25519 -N "" -C "linux-ultimate-tools AUR" -f ~/.ssh/aur_linux_ultimate_tools
   cat ~/.ssh/aur_linux_ultimate_tools.pub
   ```

   Pega la línea que muestra (`ssh-ed25519 ...`) en *My Account → SSH Public Key* del AUR.
3. **Dársela a GitHub** para que suba solo al publicar una versión (con `gh`, o por la web en *Settings → Secrets
   and variables → Actions*, nombre `AUR_SSH_KEY`, valor: todo el archivo, con sus líneas BEGIN y END):

   ```bash
   gh secret set AUR_SSH_KEY -R george0884/linux-ultimate-tools < ~/.ssh/aur_linux_ultimate_tools
   ```

   Para subir desde tu PC con `subir-aur.sh`, agrega en `~/.ssh/config`:

   ```
   Host aur.archlinux.org
       User aur
       IdentityFile ~/.ssh/aur_linux_ultimate_tools
   ```

## Arch: subir una versión

Lo hace *Publicar versión* (arriba). A mano, desde tu PC:

1. La versión tiene que tener su **Release** en GitHub (lo crea *Publicar versión*): el AUR baja el código de ahí.
2. En tu PC (sirve cualquier distribución):

   ```bash
   bash empaquetado/subir-aur.sh
   ```

   Pone la versión y la suma SHA-256 de la descarga en el PKGBUILD, arma el `.SRCINFO` y, después de preguntar, lo
   sube. La primera vez crea el paquete en el AUR.

Quien lo instala: `yay -S linux-ultimate-tools` (o `paru -S`).

## Repositorios oficiales de Ubuntu y Debian

Para que venga en `universe` sin agregar nada, el camino es entrar primero a **Debian** (pedirlo con un reporte
*ITP* y conseguir un desarrollador de Debian que lo patrocine); de ahí pasa solo a Ubuntu. Tarda meses y revisan
mucho lo que toca el sistema (quitar Snap, GRUB, repositorios). La carpeta `debian/` ya sirve de base para eso.
