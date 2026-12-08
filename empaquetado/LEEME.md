# Paquetes de Linux Ultimate Tools

Cómo se publica Linux Ultimate Tools como paquete: en un **PPA de Launchpad** (Ubuntu y derivadas) y en el **AUR**
(Arch y derivadas). Quien solo usa el programa no necesita nada de esto.

| Archivo | Para qué |
|---|---|
| `linux-ultimate-tools` | El comando: abre el script de cada sistema desde `/usr/share/linux-ultimate-tools` |
| `linux-ultimate-tools.desktop` y `.svg` | El acceso en el menú de aplicaciones y su ícono |
| `linux-ultimate-tools.1` | La ayuda de `man linux-ultimate-tools` |
| `../Makefile` | `make install` copia todo a su lugar (lo usan los dos paquetes) |
| `../debian/` | El paquete .deb |
| `arch/PKGBUILD` | El paquete del AUR |
| `subir-ppa.sh` | Arma, firma y sube al PPA |
| `subir-aur.sh` | Publica en el AUR |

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
(los paquetes se arman para Ubuntu); ahí sigue el script suelto, o el .deb de `--probar`.

## Arch: AUR (una sola vez)

1. **Crear la cuenta** en <https://aur.archlinux.org/register>.
2. **Clave SSH**: `ssh-keygen -t ed25519` y pega el contenido de `~/.ssh/id_ed25519.pub` en *My Account → SSH Public
   Key* del AUR.

## Arch: subir una versión

1. En GitHub, crea el **Release** de la versión con su etiqueta: *Releases → Draft a new release → tag `v3.14.0`*
   (sobre `main`, ya con el merge hecho). El AUR baja el código de ahí.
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
