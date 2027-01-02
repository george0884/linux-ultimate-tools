<div align="center">
  
# 🐧 Linux Ultimate Tools

### Limpia, optimiza y repara Ubuntu, Debian y Arch (y sus derivadas) desde un solo menú

[![Versión](https://img.shields.io/badge/Versión-3.34.0-7aa2f7.svg)](CHANGELOG.md)
[![Web](https://img.shields.io/badge/Web-george0884.github.io-bb9af7.svg)](https://george0884.github.io/linux-ultimate-tools)
[![Licencia](https://img.shields.io/badge/Licencia-AGPL%20v3-blue.svg)](LICENSE)
[![Bash](https://img.shields.io/badge/Shell-Bash-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-22.04%2B-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![Debian](https://img.shields.io/badge/Debian-12%2B%20(beta)-A81D33?logo=debian&logoColor=white)](https://www.debian.org/)
[![Arch](https://img.shields.io/badge/Arch-beta-1793D1?logo=archlinux&logoColor=white)](https://archlinux.org/)

[Web con demostración](https://george0884.github.io/linux-ultimate-tools/#demo) ·
[English web](https://george0884.github.io/linux-ultimate-tools/en/) ·
[Instalar](#-instalación) ·
[Descargas](https://github.com/george0884/linux-ultimate-tools/releases/latest) ·
[Cambios](CHANGELOG.md) ·
[Traducir](TRANSLATING.md)

</div>

---

Linux Ultimate Tools es un programa de terminal, con menús, para **limpiar, optimizar, personalizar y reparar**
Linux. Quita las aplicaciones que no usas, cambia el kernel, repara el arranque, mejora el rendimiento de la GPU,
la RAM y la red, instala software y temas, y crea USB de instalación. **Todo cambio se puede deshacer.**

Al abrirse detecta la distribución, el sabor y el escritorio, y muestra solo las opciones que aplican.

🌐 **Web del proyecto:** [george0884.github.io/linux-ultimate-tools](https://george0884.github.io/linux-ultimate-tools)

---

## 📥 Instalación

Elige tu distribución y copia los comandos. No hace falta abrirlo como root: pide la contraseña de `sudo` cuando la
necesita. La primera vez muestra un [aviso](#aviso-del-primer-uso) con la licencia y lo que hace.

| Distribución | Instalación recomendada | Estado |
|---|---|---|
| [Ubuntu y derivadas](#ubuntu-y-derivadas) | Repositorio apt de GitHub (o PPA) | Estable |
| [Debian y derivadas](#debian-y-derivadas) | Repositorio apt | Beta |
| [Arch y derivadas](#arch-y-derivadas) | Script | Beta |
| [Fedora, openSUSE y otras](#fedora-opensuse-y-otras) | Script | Solo arranque y USB |

🗑️ ¿Quieres quitarlo? Mira [Desinstalar](#desinstalar).

### Ubuntu y derivadas

Ubuntu 22.04, 24.04 y 26.04 y todo lo basado en ellas: Kubuntu, Xubuntu, Lubuntu, Ubuntu Server, KDE neon,
Linux Mint, Pop!_OS, Zorin OS...

**1️⃣ Con el repositorio apt de GitHub — recomendado, siempre la última versión:**

```bash
sudo apt update && sudo apt install -y curl
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.gpg | sudo tee /etc/apt/keyrings/linux-ultimate-tools.gpg > /dev/null
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.sources | sudo tee /etc/apt/sources.list.d/linux-ultimate-tools.sources > /dev/null
sudo apt update && sudo apt install linux-ultimate-tools
linux-ultimate-tools
```

Es el mismo repositorio de Debian. Cada versión llega **apenas sale**: GitHub la arma, la firma y la prueba en
Ubuntu 22.04, 24.04 y 26.04 limpios antes de publicarla. Queda en el **menú de aplicaciones**, se actualiza con
`sudo apt upgrade` y tiene ayuda con `man linux-ultimate-tools`
([web del proyecto](https://george0884.github.io/linux-ultimate-tools)).

**2️⃣ O con el PPA de Launchpad — puede estar atrasado algunas versiones:**

```bash
sudo add-apt-repository ppa:theonex/linux-ultimate-tools
sudo apt install linux-ultimate-tools
linux-ultimate-tools
```

Funciona igual, pero cada versión depende de que Launchpad la compile y la publique, y a veces tarda horas o días.
[Página del PPA en Launchpad](https://launchpad.net/~theonex/+archive/ubuntu/linux-ultimate-tools).

> Usa **uno u otro**, no los dos. Para pasar del PPA al repositorio de GitHub: quita el PPA (ver
> [Desinstalar](#desinstalar)) y sigue los pasos de 1️⃣.

**Sin instalar:**

```bash
wget https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/ubuntu-ultimate-tools.sh
bash ubuntu-ultimate-tools.sh
```

### Debian y derivadas

Debian 12 y 13 y sus derivadas: LMDE, MX Linux, Kali, GoldenDog...

**Con el repositorio apt (recomendado):**

```bash
sudo apt update && sudo apt install -y curl
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.gpg | sudo tee /etc/apt/keyrings/linux-ultimate-tools.gpg > /dev/null
curl -fsSL https://george0884.github.io/linux-ultimate-tools/linux-ultimate-tools.sources | sudo tee /etc/apt/sources.list.d/linux-ultimate-tools.sources > /dev/null
sudo apt update && sudo apt install linux-ultimate-tools
linux-ultimate-tools
```

> **¿Dice `usuario is not in the sudoers file` o `sudo: orden no encontrada`?** Pasa cuando al instalar Debian se
> puso contraseña de root: tu usuario no tiene `sudo`. Agrégalo una vez (pide la contraseña de **root**), cierra la
> sesión, vuelve a entrar y repite los comandos de arriba:
>
> ```bash
> su - -c "apt install -y sudo && usermod -aG sudo $USER"
> ```

Igual que en Ubuntu: queda en el **menú de aplicaciones**, se actualiza con `sudo apt upgrade` y tiene ayuda con
`man linux-ultimate-tools`. El repositorio está firmado y lo arma y prueba GitHub en Debian 12 y 13 limpios en cada
versión ([web del proyecto](https://george0884.github.io/linux-ultimate-tools)).

**Sin instalar:**

```bash
wget https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/debian-ultimate-tools.sh
bash debian-ultimate-tools.sh
```

Sin `sudo`, el script lo detecta y explica cómo agregarlo (lo mismo de arriba).

### Arch y derivadas

Arch, Manjaro, EndeavourOS, CachyOS, Garuda...

**Como paquete de pacman (recomendado):** cada versión trae el paquete ya armado. Se instala con:

```bash
v=$(curl -fsSL https://api.github.com/repos/george0884/linux-ultimate-tools/releases/latest | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
curl -LO "https://github.com/george0884/linux-ultimate-tools/releases/download/v$v/linux-ultimate-tools-$v-1-any.pkg.tar.zst"
sudo pacman -U "linux-ultimate-tools-$v-1-any.pkg.tar.zst"
linux-ultimate-tools
```

**O armarlo tú con el PKGBUILD**, como con el AUR (hace falta `base-devel`):

```bash
curl -LO https://github.com/george0884/linux-ultimate-tools/releases/latest/download/PKGBUILD
makepkg -si
```

Las dos formas lo dejan en el **menú de aplicaciones**, con ayuda en `man linux-ultimate-tools`, y se ven en
`pacman -Q linux-ultimate-tools`. No vienen de un repositorio, así que `pacman -Syu` no lo actualiza: al abrirse
**avisa si hay una versión nueva** y muestra los comandos para instalarla. El paquete lo arma GitHub en un Arch
limpio en cada versión y lo prueba antes de publicarlo. No está en el AUR, que no acepta cuentas nuevas.

**Sin instalar:**

```bash
curl -LO https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/arch-ultimate-tools.sh
bash arch-ultimate-tools.sh
```

### Fedora, openSUSE y otras

Funcionan el **menú de arranque** (reparar y personalizar GRUB y EFI) y **descargar sistemas y crear un USB de
instalación**. Se usa el script de Ubuntu, que en otras distribuciones muestra solo esas opciones:

```bash
curl -LO https://raw.githubusercontent.com/george0884/linux-ultimate-tools/main/ubuntu-ultimate-tools.sh
bash ubuntu-ultimate-tools.sh
```

### Con Git (todas las distribuciones)

Para tener los tres scripts y actualizarlos con `git pull`:

```bash
git clone https://github.com/george0884/linux-ultimate-tools.git
cd linux-ultimate-tools
bash ubuntu-ultimate-tools.sh     # Ubuntu y derivadas
bash debian-ultimate-tools.sh     # Debian y derivadas
bash arch-ultimate-tools.sh       # Arch y derivadas
```

Para tenerlo como programa (comando `linux-ultimate-tools` y acceso en el menú) en una distribución sin paquete:
`sudo make install` desde esa carpeta; se quita con `sudo make uninstall`. También se puede bajar como ZIP desde
GitHub (**Code → Download ZIP**).

### Desinstalar

Quita el programa y el repositorio que agregaste. Los ajustes que hiciste con el script **no se tocan**: para
deshacerlos, usa antes la opción de deshacer del propio script.

**Si lo instalaste con el repositorio apt de GitHub (Ubuntu o Debian):**

```bash
sudo apt purge linux-ultimate-tools
sudo rm -f /etc/apt/sources.list.d/linux-ultimate-tools.sources /etc/apt/keyrings/linux-ultimate-tools.gpg
sudo apt update
```

**Si lo instalaste con el PPA (Ubuntu):**

```bash
sudo apt purge linux-ultimate-tools
sudo add-apt-repository --remove ppa:theonex/linux-ultimate-tools
sudo apt update
```

**Si lo instalaste como paquete de Arch (`pacman -U` o `makepkg -si`):**

```bash
sudo pacman -R linux-ultimate-tools
```

**Si lo instalaste con `sudo make install` (Arch u otras), desde la carpeta del proyecto:**

```bash
sudo make uninstall
```

**Si lo usabas sin instalar:** borra el archivo `.sh` (o la carpeta de `git clone`).

**La renovación de claves** (si el script agregó Spotify, Brave, Edge, Firefox de Mozilla, Tor, XanMod o Liquorix) se quita
sola cuando ya no queda ninguno de esos repositorios. Para quitarla antes:

```bash
sudo linux-ultimate-tools-claves --quitar
```

### Por qué los scripts se llaman ubuntu-, debian- y arch-ultimate-tools

El programa es **Linux Ultimate Tools**, y es el nombre que se ve en el menú y en el paquete. Los archivos conservan el
nombre de su distribución porque cada uno trae las órdenes de esa familia (`apt`, `pacman`...) y porque con ese nombre
guarda lo que hiciste (`~/.local/share/<script>/`): cambiarlo rompería las actualizaciones y el **deshacer** de quien
ya lo usa. Si abres el que no corresponde a tu sistema, te dice cuál usar y ofrece abrirlo. Con el paquete no hace
falta elegir: `linux-ultimate-tools` abre solo el de tu sistema.

💡 El repositorio antes se llamaba `ubuntu-ultimate-tools`: los enlaces viejos y `git pull` en copias anteriores
siguen funcionando (GitHub redirige al nombre nuevo).

### Requisitos

- **Ubuntu 22.04 o superior**, **Debian 12 o superior** o **Arch**, y sus derivadas
- Conexión a internet
- Un usuario con `sudo`

### Formas de abrirlo y actualizaciones

Todas abren el mismo programa y **comparten lo hecho**: un cambio hecho con una se deshace desde otra. En la tabla,
`<distro>` es `ubuntu`, `debian` o `arch`.

| Cómo se abre | Necesita | Se actualiza | Conviene para |
|---|---|---|---|
| `linux-ultimate-tools` o el menú de aplicaciones (repositorio apt de GitHub o PPA) | `apt install` | Con `apt upgrade` (avisa al abrirse si hay una nueva) | Uso habitual |
| `bash <distro>-ultimate-tools.sh` | Nada | Solo, desde GitHub (pregunta al abrirse) | Probarlo, usarlo una vez, llevarlo en un USB |
| `./<distro>-ultimate-tools.sh` | `chmod +x *-ultimate-tools.sh` una vez | Solo, desde GitHub | Lo mismo, más corto de escribir |
| `sh <distro>-ultimate-tools.sh` | Nada | Solo, desde GitHub | Funciona igual: se vuelve a abrir con `bash` |
| `linux-ultimate-tools` o el menú de aplicaciones (paquete de Arch) | `pacman -U` o `makepkg -si` | Bajando el paquete nuevo (avisa al abrirse si hay una nueva) | Uso habitual en Arch |
| `linux-ultimate-tools` tras `sudo make install` | El repositorio | `git pull && sudo make install` (avisa al abrirse si hay una nueva) | Distribuciones sin paquete |

Las opciones de terminal son las mismas en todas: `--version`, `--help`, `--perfiles`, `--perfil gaming`...

- **Script suelto:** al abrirse **busca si hay una versión nueva** en este repositorio. Si la hay, muestra qué
  cambió y pregunta si lo actualizas: baja el script nuevo, lo **comprueba con su suma SHA-256** publicada en
  [`SHA256SUMS`](SHA256SUMS), guarda el anterior en `~/.local/share/<script>/respaldos` y se vuelve a abrir ya
  actualizado. Sin internet no dice nada y sigue normal. En una copia hecha con `git clone` ofrece `git pull` (solo
  si no tienes cambios propios en ella). Para no buscar: `UT_SIN_ACTUALIZAR=1 bash <distro>-ultimate-tools.sh`.
- **Instalado como programa (repositorio apt de GitHub, PPA, paquete de Arch o `make install`):** no se reemplaza solo, para no pisar
  los archivos del sistema: lo actualiza `apt`, `pacman -U` o `git pull && sudo make install`. Pero **al abrirse avisa si hay una
  versión publicada más nueva** y dice cómo actualizar según cómo lo instalaste:
  - **Repositorio apt de GitHub:** `sudo apt update && sudo apt install --only-upgrade linux-ultimate-tools` (o
    Discover / el Centro de software).
  - **PPA:** si el PPA ya la tiene, lo mismo. Si está atrasado (Launchpad todavía no la publicó), lo dice y muestra
    los comandos para pasarte al repositorio de GitHub, que tiene siempre la última.
  - **Paquete de Arch:** los comandos para bajar el `.pkg.tar.zst` nuevo e instalarlo con `sudo pacman -U` (o el
    PKGBUILD nuevo con `makepkg -si`).
  - **`make install`:** `git pull && sudo make install` en la carpeta de `git clone`.

  Solo avisa, no cambia nada; sin internet no dice nada. La versión abierta se ve arriba en el menú y con
  `--version`. Cómo se arman y publican los paquetes: [`empaquetado/LEEME.md`](empaquetado/LEEME.md).

---

## ✨ Qué hace

- 🗑️ **Eliminar** las apps preinstaladas: las conocidas de tu sabor y **todas las demás que detecta en el menú** y en
  Flatpak (con un seguro que nunca quita piezas del escritorio)
- 🗂️ **Orígenes del software** (Ubuntu y sus sabores oficiales): activar main, universe, restricted, multiverse y el código
  fuente, las actualizaciones (updates, **backports**, proposed) e instalar desde backports, y elegir el servidor de
  descarga, comprobando que cada repositorio exista y con vuelta atrás
- 🛡️ **Auditar la seguridad** con Lynis y linaudit (puntaje y consejos) y llevar un registro de auditoría
- ⚡ **Cambiar de kernel** (Liquorix, XanMod, oficial LTS/HWE, backports...) y **reparar o personalizar GRUB**
- 🎮 **Optimizar** GPU, RAM, red, DNS y energía, o aplicar un **perfil automático** (gaming, productividad...)
- 📦 **Instalar** software popular, la terminal Alacritty y el tema **Tokyo Night** para KDE Plasma y GNOME, o **un escritorio completo**
- 💿 **Descargar sistemas y crear un USB de instalación**: descarga la imagen ISO oficial de más de 40 sistemas (Ubuntu, Mint, Zorin, Pop!_OS, Debian, MX, Kali, Arch, Manjaro, CachyOS, Fedora, AlmaLinux, Rocky, openSUSE, Slackware, Gentoo, NixOS, **Tails**... y también **Windows 11 y 10**), la verifica y la graba en un USB sin riesgo de borrar otro disco, o solo la descarga. Con **Ventoy**, varios sistemas en un mismo USB, con persistencia. Para **Tails**, además, ve si tu USB está al día y te guía para actualizarlo sin perder tus datos
- ↩️ **Deshacer** cualquier cambio o **revertir** a la distribución original
- 🖥️ **Ver** toda la información del sistema y del hardware, con fastfetch e inxi sin instalar

<div align="center">

![Menú principal](screenshots/01-menu-principal.png)

</div>

---

## 🐧 Distribuciones compatibles

Hay un script por familia de distribuciones, con el **mismo menú**. Debian y Arch no tienen algunas opciones de
Ubuntu (Orígenes del software, Snap y los perfiles automáticos), así que sus números van corridos: en este documento
los números son los de Ubuntu, y la [tabla de Debian y Arch](#debian-y-arch-beta) da los equivalentes.

### Ubuntu y sus sabores

| Sabor | Escritorio | Notas |
|-------|------------|-------|
| **Ubuntu** (completo o mínimo) | GNOME | Tema Tokyo Night (GTK, apps de GNOME, **apps Qt** y GNOME Terminal) o solo modo oscuro, dock e indexador de GNOME |
| **Kubuntu** | KDE Plasma | Tema Tokyo Night, panel de Plasma, Baloo y KDE Rolling Release (backports, solo Kubuntu) |
| **Xubuntu** | Xfce | |
| **Lubuntu** | LXQt | |
| **Ubuntu MATE** | MATE | |
| **Ubuntu Budgie** | Budgie | |
| **Ubuntu Cinnamon** | Cinnamon | |
| **Ubuntu Unity** | Unity | |
| **Ubuntu Studio** | KDE Plasma | Igual que Kubuntu, salvo Rolling Release |
| **Edubuntu** | GNOME | Igual que Ubuntu |
| **Ubuntu Kylin** | UKUI | Sin lista propia de apps: solo las comunes |
| **Ubuntu Server** | sin escritorio | Kernel, GRUB, red, RAM, Snap y actualizaciones. **Opción 8: instalar un escritorio** |
| **KDE neon** | KDE Plasma | Se reconoce como KDE neon (no como Kubuntu): se actualiza (opción 1) como indica su documentación: `apt update` y `apt full-upgrade` (nunca `apt upgrade`), mostrando antes qué se quita o vuelve a la versión que neon fija, y no se le ofrece el PPA de Kubuntu |

El sabor se detecta por su meta-paquete (`kubuntu-desktop`, `xubuntu-desktop`...). Si lo quitaste con la
opción 14, se reconoce por su escritorio. Las opciones que no aplican a tu escritorio lo explican y no hacen nada.

### Debian y Arch (beta)

Los scripts de Debian y Arch están en **versión beta**: el de Debian ya se probó en un equipo real (GoldenDog
Linux, base Debian 13) y el de Arch, por ahora, solo con sistemas simulados. Úsalos con cuidado y reporta lo que
falle. Tienen el mismo menú que el de Ubuntu, sin las opciones que no aplican, y **numerado seguido**. En este
documento los números son los de Ubuntu; en Debian y Arch son estos:

| Opción | Ubuntu | Debian y Arch |
|---|---:|---:|
| Actualizar | 1 | 1 |
| Orígenes del software (solo Ubuntu y sus sabores) | 2 | — |
| Auditoría, Información, Eliminar apps | 3–5 | 2–4 |
| Eliminación nuclear de Snap | 6 | — |
| Quitar accesos directos | 7 | 5 |
| Software opcional | 8 | 6 |
| Alacritty | 9 | 7 |
| Tema del escritorio | 10 | 8 |
| Reinstalar Snap | 11 | — |
| Deshacer optimizaciones | 12 | 9 |
| Revertir | 13 | 10 |
| Configurar sistema | 14 | 11 |
| GPU | 15 | 12 |
| Kernel | 16 | 13 |
| RAM | 17 | 14 |
| Red | 18 | 15 |
| Periféricos | 19 | 16 |
| Energía | 20 | 17 |
| Perfiles automáticos | 21 | — |
| Arranque | 22 | 18 |
| Sistemas y USB: ISOs, USB de instalación, Ventoy y Tails | 23 | 19 |
| Web del proyecto y repositorio (abre la web en el navegador) | 24 | 20 |
| Apagar / Reiniciar | 25 | 21 |

Los mensajes del script siempre dicen el número que corresponde al script que estás usando.

**Qué traen las betas:** actualizar, auditoría de seguridad, información del sistema, eliminar apps y accesos
directos, software opcional, Alacritty, tema del escritorio Tokyo Night, deshacer, revertir, configuración, GPU y drivers, kernel,
RAM/ZRAM, red y DNS, energía (incluidos Steam, Proton y herramientas de juego), el menú de arranque completo y
crear un USB de instalación.
**Todavía no:** los perfiles automáticos. Snap no aplica en Debian ni en Arch.

#### Debian

- **Repositorios (11):** activa `contrib`, `non-free` y `non-free-firmware` (drivers de NVIDIA, firmware de Wi-Fi,
  Steam) en el formato clásico y en el nuevo (`*.sources`). Desactiva el DVD/USB de instalación como fuente.
  Activa **backports**. Antes guarda una copia y, si `apt update` falla, vuelve atrás solo.
- **GPU (12):** NVIDIA con menú de drivers: el de Debian (propietario o abierto), el de backports o, para la
  serie RTX 50, el del repositorio oficial de NVIDIA (ver [GPU](#-gpu-opción-15)); AMD e
  Intel con su firmware y los drivers de vídeo.
- **Kernel (13):** oficial, **backports** (más nuevo y firmado), Liquorix y XanMod.
- **Eliminar apps (4):** en Debian los metapaquetes del escritorio dependen de las apps; antes de quitar una, se
  protege lo que quedaría huérfano para que `apt autoremove` no se lleve medio escritorio.
- **Si falta `sudo`** (instalaste con contraseña de root) explica cómo agregarlo.

#### Arch

- **Paquetes:** nunca hace actualizaciones parciales. Si la base de paquetes está vieja (error 404) ofrece
  actualizar todo y reintentar; si fallan las firmas, actualiza el llavero; si `pacman` quedó bloqueado por un
  corte (y no hay nada instalándose), ofrece desbloquearlo.
- **Software opcional (6):** solo **repositorios oficiales** y **Flathub** (preguntando antes). Chrome, Brave, Spotify y
  el VS Code de Microsoft salen de Flathub; Firefox, Chromium y la versión libre de VS Code, de los oficiales.
- **Sin AUR:** el script no lo usa (cualquiera puede subir paquetes y ya hubo casos con malware). Tampoco
  actualiza paquetes del AUR que tengas instalados por tu cuenta.
- **Configurar (11):** multilib (con vuelta atrás si falla), descargas en paralelo, servidores más rápidos
  (`reflector`; en Manjaro, `pacman-mirrors`) y limpieza automática de la caché.
- **GPU (12):** NVIDIA con menú de drivers: `nvidia-open` ya compilado o `nvidia-open-dkms` para cualquier kernel;
  en Manjaro, las configuraciones de `mhwd` (ver [GPU](#-gpu-opción-15)).
  Las anteriores a la serie 16/RTX necesitan un driver que solo está en el AUR: el script lo explica y deja el
  driver libre (nouveau). AMD e Intel con lib32 si hay
  multilib. Regenera la imagen de arranque con `mkinitcpio` o `dracut` (EndeavourOS).
- **Kernel (13):** `linux`, `linux-lts` y `linux-zen` (con sus headers); en Manjaro, `mhwd-kernel`. Nunca quita
  el kernel en uso. Microcódigo del procesador.
- **ZRAM** con `zram-generator`; **TLP** quita antes `power-profiles-daemon` (en Arch chocan); **Steam** desde
  multilib (o Flathub si no lo quieres activar).

**Las dos:** si no está `systemd-resolved` (lo normal en Debian y Arch), el DNS se cambia con NetworkManager.
Si faltan `wget` o `lspci`, se instalan solos cuando hacen falta.

---

## 🚀 Perfiles automáticos

Aplican varias optimizaciones de una vez, sin preguntas intermedias. Se eligen desde el menú (opción 21)
o desde la terminal. Por ahora solo en el script de Ubuntu:

```bash
./ubuntu-ultimate-tools.sh --perfiles                  # lista los perfiles
./ubuntu-ultimate-tools.sh --perfil gaming             # muestra el plan y pide una confirmación
./ubuntu-ultimate-tools.sh --perfil productividad --si # sin confirmación
```

| Perfil | Qué hace |
|--------|----------|
| `productividad` | Actualiza, quita juegos, instala git/htop/timeshift..., RAM + ZRAM, TRIM, DNS más rápido, TCP BBR |
| `gaming` | **Steam + Proton** (activado para todos los juegos) y Proton-GE, drivers recomendados, kernel Liquorix, GameMode + MangoHud, energía al máximo, sin Baloo, Wi-Fi sin ahorro, BBR, DNS |
| `gaming-extremo` | **Al estilo CachyOS (parecido, no idéntico)**: todo lo de `gaming` con **kernel XanMod compilado para tu procesador** (x86-64-v2/v3/v4) en vez de Liquorix, y además: **prioridad para los juegos** (ananicy-cpp con las reglas de CachyOS si tu Ubuntu lo trae; si no, GameMode con prioridad alta), **Wine + winetricks**, ajustes de memoria y kernel de SteamOS/CachyOS (`vm.max_map_count`, sin penalización de *split lock*…), **planificador de disco según el tipo** (NVMe, SSD o disco rígido), **ntsync** para Wine/Proton (kernel 6.14+) y el planificador de CPU para juegos **scx_lavd** (sched-ext) si tu kernel y tus repositorios oficiales lo traen |
| `ahorro` | TLP en portátiles (perfil de ahorro en PC), sin Baloo, ZRAM, RAM, TRIM |
| `desarrollo` | git, build-essential, Python, VSCode, **SDK de Android para compilar APK**, más vigilancia de archivos para IDEs, RAM, ZRAM, BBR, DNS |
| `minimalista` | Mínimo: sin el meta-paquete del sabor ni apps extra, sin Snap, Firefox .deb de Mozilla (en KDE, Plasma de backports) |

- Si un paso falla, el perfil sigue con los demás y al final muestra un resumen ✓/✗.
- Las preguntas internas (por ejemplo, instalar CUDA) se responden "no" automáticamente.
- El perfil `gaming` omite Liquorix si Secure Boot está activado (y `gaming-extremo`, XanMod).
- **`gaming-extremo` no es CachyOS**: CachyOS además recompila *todo* el sistema para tu procesador, y eso no se
  puede copiar en Ubuntu. Lo que no está en tus repositorios oficiales (ananicy-cpp, sched-ext) se omite con un aviso:
  no se usan PPAs experimentales. Todos sus ajustes se deshacen en **12 → 14** (o en 12 → 5, con el resto); los
  programas, en 12 → 1. Para algo más "pelado", aplica antes el perfil `minimalista`.
- El perfil `minimalista` copia antes los perfiles de Firefox/Thunderbird del snap para no perder marcadores.

---

## 🔄 Actualizar sistema (opción 1)

| Opción | Qué hace |
|---|---|
| **1** Actualizar paquetes | Lo de todos los días: arreglos de seguridad y programas nuevos (`apt full-upgrade`, `apt full-upgrade` también en KDE neon, `pacman -Syu` en Arch), limpieza, Flatpak y lo instalado por fuera de los repositorios (Proton-GE, SysMonitorPro, SeaMonkey, Android Studio, tema GTK; aviso de kernels de kernel.org). En Ubuntu y Debian, antes renueva las claves de los repositorios externos ([ver](#-orígenes-externos)) |
| **2** Subir de versión | Pasa a la versión nueva del sistema con su **herramienta oficial**: `do-release-upgrade` en Ubuntu y KDE neon, `mintupgrade` en Linux Mint, `pop-upgrade` en Pop!_OS. En Debian sigue sus notas de publicación: pone el sistema al día, cambia las fuentes **oficiales** a la versión siguiente (respaldo de las anteriores; las de terceros no se tocan), muestra qué se quita y hace `upgrade --without-new-pkgs` y `full-upgrade`. Arch y Manjaro no tienen versiones (rolling): basta con la 1 |

Antes de subir avisa qué conviene hacer (copia de tus archivos, PC enchufada, no cerrar la ventana) y no sigue si hay
un reinicio pendiente. Ubuntu LTS se ofrece cuando sale la .1 de la siguiente LTS; si quieres, se pueden activar
también las versiones intermedias.

## 🗂️ Orígenes del software (opción 2)

Lo mismo que la ventana **"Orígenes del software"** de Ubuntu, desde la terminal: qué repositorios oficiales de
Ubuntu usa tu sistema y de qué servidor se descargan. **Solo en Ubuntu y sus sabores oficiales** de Canonical
(Kubuntu, Xubuntu, Lubuntu, Ubuntu MATE, Ubuntu Budgie, Ubuntu Studio...). En **KDE neon, Linux Mint, Pop!_OS** y las
demás derivadas aparece en gris con "(no aplica en …)": manejan sus repositorios a su manera y tocarlos puede
romperlas; si la eliges igual, no cambia nada y te dice qué herramienta usar (en neon, Discover → Configuración;
en Mint, "Fuentes de software"; en Pop!_OS, Pop!_Shop → Repositorios).

| Opción | Qué hace |
|---|---|
| **1** main | Software libre y abierto mantenido por Canonical. Siempre activo: ahí está el sistema base |
| **2** universe | Software libre y abierto mantenido por la comunidad |
| **3** restricted | Controladores privativos para dispositivos |
| **4** multiverse | Software restringido por copyright o cuestiones legales |
| **5** Código fuente | Agrega o quita los repositorios `deb-src` |
| — Seguridad | `<versión>-security`: se muestra si está activa. Siempre queda, no se puede quitar desde aquí |
| **6** Actualizaciones recomendadas | `<versión>-updates`: los arreglos de errores de los programas. Para quitarla pide confirmar |
| **7** Versiones más nuevas (backports) | `<versión>-backports`: versiones más nuevas de algunos programas, preparadas por Ubuntu para tu versión. Ubuntu la trae activa. Tener backports no cambia nada solo: sus paquetes se instalan cuando los pides (con la opción 11 o `sudo apt install -t <versión>-backports programa`) y desde ahí siguen actualizándose |
| **8** Actualizaciones en pruebas (proposed) | `<versión>-proposed`: lo que Ubuntu todavía está probando. Puede romper el sistema; para activarla pide confirmar |
| **9** Descargar desde | **Servidor principal** (`archive.ubuntu.com`), el **de tu país** (según tu idioma, por ejemplo `ar.archive.ubuntu.com`) u **otro espejo** que escribas. Antes de aceptarlo comprueba que responda y tenga tu versión |
| **10** Guardar los cambios | Comprueba en el servidor que **exista cada repositorio** (cada versión, componente y código fuente), muestra qué cambia en cada archivo, guarda una **copia** y actualiza la lista de paquetes. Si los repositorios de Ubuntu no responden con el cambio, **vuelve solo a como estaba** |
| **11** Instalar desde backports | Aparece con backports activo. Actualiza la lista, muestra **lo que tienes instalado que tiene una versión más nueva en backports** (de qué versión a cuál) y, si aceptas, lo instala |
| **12** Volver atrás | Deja las fuentes como estaban antes del último cambio (aparece cuando hay una copia) |

- Solo toca las entradas **oficiales de Ubuntu**: los PPAs y los repositorios de terceros (Docker, Chrome...) quedan
  como están. El servidor de seguridad (`security.ubuntu.com`) no cambia al elegir otro servidor, igual que en la
  ventana de Ubuntu.
- Al quitar o agregar actualizaciones cambia solo la línea `Suites` (o las líneas de esa versión, en el formato
  viejo); lo agregado va junto al repositorio principal.
- Lee y escribe los dos formatos: el de una línea por repositorio (`sources.list`, Ubuntu 22.04 y anteriores) y el
  de Ubuntu 24.04 en adelante (`ubuntu.sources`).
- Las copias quedan en `~/.local/share/ubuntu-ultimate-tools/origenes-copias/`.

## 🎮 GPU (opción 15)

| Opción | Qué hace |
|---|---|
| **1** NVIDIA | **Menú de drivers**: muestra tu tarjeta, su generación, el driver que usa ahora y si Secure Boot está activo, y deja **elegir qué driver instalar**, con el recomendado marcado |
| **2** AMD | Mesa, Vulkan y firmware; overclocking y control de ventiladores con CoreCtrl |
| **3** Intel | Driver de vídeo (códecs H.264/H.265) y GuC/HuC |
| **4** Detectar | Detecta la tarjeta y abre lo que corresponde (con NVIDIA, el menú de drivers) |
| **5** Reinstalar | Reinstala los controladores que ya tienes y los prueba |

**Menú de drivers de NVIDIA.** Solo muestra los drivers que funcionan con tu tarjeta (por ejemplo, la serie
**RTX 50** solo funciona con el driver **abierto 570 o más nuevo**, y las anteriores a la GTX 16 solo con el
propietario) y dice cuántos ocultó. Además de los drivers, ofrece **volver al driver libre** (nouveau: quita el de
NVIDIA), **CUDA** y el **modo persistente** (con el servicio `nvidia-persistenced`, que sigue activo al reiniciar).

| Distribución | Drivers que ofrece |
|---|---|
| **Ubuntu** | Los que ofrece Ubuntu para tu tarjeta (`ubuntu-drivers`): cada versión abierta o propietaria, con el recomendado por Ubuntu marcado. Usa el módulo ya compilado y **firmado por Ubuntu** cuando existe: funciona con Secure Boot sin pasos extra. Cambiar de versión reemplaza la anterior |
| **Debian** | El driver de Debian **propietario** (el que indica `nvidia-detect`) o **abierto**; el de **backports** si es más nuevo; y el del **repositorio oficial de NVIDIA** para Debian 12 y 13 (el único que funciona con la serie RTX 50, porque Debian trae el 550). Al usar el de NVIDIA, antes quita los paquetes de NVIDIA de Debian para no mezclarlos; volver al driver libre ofrece quitar también ese repositorio |
| **Arch** | `nvidia-open` (y `nvidia-open-lts`) ya compilado, si tus kernels lo tienen, o `nvidia-open-dkms`, que se compila para cada kernel (`linux-zen`, los que instales después...). Las tarjetas anteriores a la GTX 16 solo tienen driver en el AUR, que el script no usa |
| **Manjaro** | El que elige `mhwd` o cualquiera de sus configuraciones `video-nvidia*` |

Con **Secure Boot** activo y un driver que se compila en tu PC (DKMS), el script pide registrar la clave que firma
el módulo (`mokutil`): al reiniciar aparece una pantalla azul, se elige **Enroll MOK** y se escribe la contraseña.
Lo que instala queda en **Deshacer → Quitar programas** (12 → 1).

---

## 🌐 Red, DNS y drivers (opción 18)

- **DNS**: Cloudflare, Cloudflare con bloqueo de malware, Google, Quad9 o AdGuard (bloquea anuncios), con DNS
  cifrado cuando el servidor lo permite. También puede **medir cuál responde más rápido** desde tu conexión.
  Si con el DNS elegido no se resuelven nombres, vuelve solo al automático.
- **TCP BBR**: mejora velocidad y latencia, sobre todo en Wi-Fi y conexiones inestables.
- **Wi-Fi sin ahorro de energía**: evita picos de latencia y microcortes.
- **Drivers**: instala los recomendados por Ubuntu para tu hardware (NVIDIA, Wi-Fi Broadcom, etc.).
- **Firmware**: actualiza BIOS/UEFI, SSD y otros dispositivos con `fwupd`.

> Un DNS rápido acelera el inicio de cada página, pero no aumenta los Mbps contratados.

---

## 💾 Memoria RAM y swap (opción 17)

![Memoria RAM y swap](screenshots/30-ram-y-swap.png)

| Opción | Qué hace |
|---|---|
| **1** Optimizar automáticamente | Caché de archivos (`vfs_cache_pressure=50`) y `swappiness` **según el swap que tengas**: con ZRAM, 100 (conviene usarla antes que el disco); con swap en disco, 10 (solo cuando la RAM se llena); **sin swap no se toca**, porque no tiene efecto |
| **2** Crear archivo swap | `/swapfile` del tamaño que elijas (sugiere uno según tu RAM). Comprueba el espacio libre, funciona en **btrfs** y lo deja en `fstab` para que siga al reiniciar. También cambia el tamaño de uno existente |
| **3** Quitar el archivo swap | Solo `/swapfile` y su línea de `fstab`: las particiones swap y la ZRAM quedan como estaban. Antes comprueba que la RAM libre alcance |
| **4–5** ZRAM | Swap comprimida en la RAM (rápida, ideal con poca memoria); al activarla o desactivarla, `swappiness` se reajusta sola |
| **6** swappiness a mano | Valor de 0 a 200 |
| **7** Estado | RAM, swap y los valores actuales |

El archivo swap está basado en [create-swap](https://github.com/george0884/create-swap), del mismo autor, con más
seguridad: nunca borra otras líneas de swap de `fstab` ni apaga la ZRAM, y guarda una copia de `fstab` antes del
primer cambio (`/etc/fstab.antes-de-ultimate-tools`).

---

## 🔋 Energía y rendimiento (opción 20)

Perfiles rendimiento / equilibrado / ahorro, TLP para portátiles, activar o desactivar el indexador
de archivos Baloo, y herramientas de juego: GameMode, MangoHud, Steam y Proton-GE.

MangoHud queda configurado: muestra los FPS en el juego y los graba en ~/mangohud-logs (SysMonitorPro los lee).
Opcionalmente (y siempre en el perfil `gaming`) se activa en todos los juegos Vulkan/Proton sin tocar Steam.
Shift derecho + F12 oculta el panel · Shift izquierdo + F2 pausa/reanuda la grabación.

### 🎮 Steam y Proton

- **Steam**: se instala el `.deb` oficial de Valve y se activan las librerías de 32 bits (`i386`) que necesitan
  Steam y los juegos, incluida la parte de 32 bits del driver de NVIDIA si lo usas.
- **Proton** viene dentro de Steam. El script lo activa para **todos los juegos** (Proton Experimental):
  si Steam todavía no se abrió nunca, ábrelo una vez, inicia sesión, ciérralo y usa la opción 20 → 6;
  o actívalo a mano en *Steam → Configuración → Compatibilidad*. Si ya elegiste una versión, no se cambia.
- **Proton-GE**: la última versión se descarga de la página oficial del proyecto, se comprueba que llegó
  entera (suma SHA-512) y se instala en `compatibilitytools.d`. Se elige por juego en
  *Propiedades → Compatibilidad*. Funciona también con Steam de Flatpak.
- Se quitan desde la opción 12: Steam en "Quitar programas" y Proton-GE en "Quitar Proton-GE".

---

## 🔧 Arranque: reparar y personalizar GRUB/EFI (opción 22)

Todo lo hace el propio script, sin instalar programas externos.

**Funciona en cualquier Linux con GRUB**, no solo en Ubuntu:

| Distribución | Cómo regenera el menú | Paquetes | Partición EFI |
|---|---|---|---|
| Ubuntu y sabores, Debian, Mint | `update-grub` | apt (con shim firmado) | `/boot/efi` |
| Arch, Manjaro, EndeavourOS | `grub-mkconfig` (Manjaro: `update-grub`) | pacman | `/boot/efi`, `/efi` o `/boot` |
| Fedora | `grub2-mkconfig` (entradas BLS con `grubby`) | dnf (con shim firmado) | `/boot/efi` |
| openSUSE | `grub2-mkconfig` y `shim-install` | zypper | `/boot/efi` |

- **El menú muestra solo lo que sirve en tu equipo** (los números no cambian, así la tarjeta de rescate y las
  guías siguen valiendo):
  - **UEFI:** partición EFI, orden de arranque UEFI y arranque de respaldo; se oculta "Instalar en otro disco".
  - **BIOS (Legacy):** "Instalar en otro disco"; se ocultan las opciones de EFI y UEFI.
  - **Desde un Live USB:** la reparación del sistema del disco (12), las guías, el diagnóstico, el orden UEFI y,
    entrando al sistema del disco, también la configuración del menú, el arranque detallado y el video (18).
  - **Sin GRUB (systemd-boot):** diagnóstico, partición EFI, orden UEFI y guías.
  - Si escribes el número de una opción oculta, el script explica por qué no aplica.
- El script detecta la distribución, la carpeta de GRUB (`/boot/grub` o `/boot/grub2`), dónde está montada la
  partición EFI y cómo se llama su carpeta (`ubuntu`, `debian`, `GRUB`, `manjaro`, `fedora`...).
- **En Ubuntu y sus derivadas** (Kubuntu, Mint, Pop!_OS...) está todo el script. **En las demás distribuciones**
  el menú principal muestra solo **1) Arranque**, **2) Sistemas y USB** y **3) Apagar** (también acepta los números del menú completo), así la tarjeta de
  rescate y las guías sirven igual.
- Desde el USB de cualquiera de estas distribuciones, la **reparación desde Live USB (22 → 12)** detecta qué
  sistema hay en el disco y usa sus comandos (también con btrfs, `/boot` aparte y discos cifrados).
- Si el sistema usa **systemd-boot** en lugar de GRUB (algunos Arch y EndeavourOS), el script lo detecta y lo
  avisa: siguen sirviendo el diagnóstico, la partición EFI, el orden UEFI y las guías.
- En **Fedora** los kernels van en formato BLS: el sistema por defecto se elige con `grubby` y los kernels no se
  pueden ocultar uno por uno (Windows, memtest y la configuración UEFI sí).
- En **Arch y Manjaro** GRUB no viene firmado: con Secure Boot activo el script avisa que hay que desactivarlo o
  firmarlo.

| | Opción | Qué hace |
|---|---|---|
| 🔍 | **1** Diagnóstico | Estado del arranque: modo UEFI/BIOS, Secure Boot, discos, kernels, configuración de GRUB, menú, entradas UEFI y partición EFI. Lo guarda en `~/diagnostico-arranque.txt` para compartirlo |
| 🔧 | **2** Reparación rápida | Reinstala GRUB y regenera el menú |
| | **3** Reparación completa | Verifica la partición EFI, reinstala los paquetes de GRUB (y shim), reinstala GRUB, regenera el menú, pone tu sistema primero en UEFI y comprueba el resultado |
| | **4** Instalar GRUB en otro disco | Solo en modo BIOS |
| | **5** Partición EFI | Espacio libre, sistemas registrados y verificación/reparación con `fsck.vfat` |
| 🎨 | **6** Sistema por defecto | Qué entrada arranca sola y cuántos segundos espera el menú |
| | **7** Otros sistemas | Detectar Windows y otras distros (`os-prober`, que Ubuntu, Debian y Arch traen desactivado) |
| | **8** Orden de arranque UEFI | Poner una entrada primera, o arrancarla solo la próxima vez |
| | **9** Personalizar menú | **Ocultar cualquier entrada** marcándola con la barra espaciadora (cada kernel, Windows, cada memtest, UEFI...), mostrar otros sistemas antes que Kubuntu, recordar el último elegido, colores, imagen de fondo, resolución, parámetros del kernel, **restaurar el menú original** y **deshacer los cambios de Grub Customizer** |
| | **10** Arranque detallado (verbose) | **Quita la pantalla de carga (splash, la dibuja Plymouth) y el arranque silencioso (quiet)**, que tapan los errores: ves cada paso del sistema al encender y en qué se traba. Reconoce `quiet splash` (Ubuntu, Debian), `rhgb quiet` (Fedora, también en cada kernel con `grubby`), `splash=silent` (openSUSE) y `loglevel=3` (Arch). Recuerda cómo estaba y la misma opción **restaura la pantalla de carga**. En Ubuntu y Debian usa un archivo propio en `/etc/default/grub.d/` (no toca `/etc/default/grub` y respeta los ajustes de las imágenes de la nube) |
| | **11** Limpiar el menú de arranque de la BIOS (F8, F11, F12... muestra la de tu placa) | Quita las **entradas UEFI** de sistemas que ya no están (cada sistema que instalas agrega la suya al menú F8 de la placa y al borrarlo queda). Marca las **viejas** (su partición o su archivo ya no existen) y las **repetidas**; eliges con casillas. Nunca toca la del sistema en uso, la de Windows ni las que agrega la placa (discos, USB). Guarda antes la lista completa y, si ninguna entrada la usa, ofrece borrar la carpeta vieja de la partición EFI (p. ej. `EFI/debian`) dejando una copia |
| 🚑 | **12** Reparar desde Live USB | Reparación automática con chroot cuando el sistema no arranca |
| | **13–15** Guías | Prompt `grub>`, `grub rescue>` y reparación manual desde Live USB. Las de `grub>` y `grub rescue>` muestran primero **los comandos exactos de tu PC** y luego cómo hacer que GRUB busque solo dónde está Ubuntu |
| 🛟 | **16** Tarjeta de rescate | Los comandos exactos de **tu** PC para `grub>` y `grub rescue>`, para fotografiar y copiar al USB junto con el script |
| | **17** Arranque de respaldo UEFI | Que la PC arranque aunque la BIOS pierda la entrada de tu sistema (en Fedora y openSUSE ya viene: solo se comprueba) |
| 🖥 | **18** Video: pantalla negra o trabada | Para cuando el arranque se queda en negro por el **driver de video** (lo típico: NVIDIA después de actualizar el kernel). **1) Modo seguro de video (`nomodeset`)**: arranca con video básico para poder entrar; se quita con la misma opción (en Ubuntu y Debian, con un archivo propio en `/etc/default/grub.d/`; en Fedora y openSUSE también en cada kernel con `grubby`). **2) Recompilar el driver de NVIDIA** para cada kernel instalado (`akmods` en Fedora, DKMS en las demás; avisa si faltan los headers o si el driver viene ya armado). **3) Quitar el driver de NVIDIA** y volver al libre (nouveau): quita sus paquetes, apaga los bloqueos de nouveau que quedaron en `/etc/modprobe.d` (los renombra, no los borra), saca sus parámetros del kernel y rearma el initramfs. **Desde un Live USB** entra al sistema del disco y lo hace ahí, sin que tenga que arrancar |

Antes del primer cambio, el script guarda una copia de `/etc/default/grub`
(`/etc/default/grub.ubuntu-ultimate-tools.orig`; en Debian y Arch, `debian-…` o `arch-…`) para poder volver al
menú original.

Para ocultar entradas sueltas, el script desactiva el script de GRUB que las genera y en su lugar
ejecuta `<script>_ubuntu_ultimate_tools`, que lo llama y quita las entradas de la lista
`/etc/ubuntu-ultimate-tools/grub-ocultas`. Si una actualización reactiva el original, el filtro se aparta
(sin entradas duplicadas) hasta que se vuelva a usar la opción. No se pueden ocultar todas las
entradas de tu sistema.

Si usaste **Grub Customizer**, la opción 22 → 9 → 7 deja `/etc/grub.d` como lo instala Ubuntu: devuelve
cada script a su nombre, quita sus `*_proxy` (que duplican entradas) y guarda antes una copia
completa en `/etc/grub.d.antes-de-deshacer-grub-customizer-<fecha>`.

La reparación automática desde Live USB:

- Detecta UEFI o BIOS, lista las particiones de Linux y desbloquea discos cifrados (LUKS/LVM).
- Monta la raíz (también btrfs con subvolumen `@`), `/boot` y la partición EFI según el `fstab` del sistema.
- Prepara el chroot (`/dev`, `/dev/pts`, `/proc`, `/sys`, `/run`, `efivars`), ejecuta `grub-install` y `update-grub`.
- Si `grub-install` falla, ofrece reinstalar los paquetes de GRUB y reintentar.
- Al final desmonta todo, también si algo falla a mitad de camino.

#### Prepárate antes de necesitarlo

Con el sistema funcionando, usa la opción 22 → 16 y la 22 → 17. Son tres pasos:

1. **Tarjeta de rescate (22 → 16).** Calcula los comandos exactos para tu PC: el nombre que GRUB le da a
   tu partición (por ejemplo `(hd0,gpt2)`), su UUID y las rutas del kernel. Funciona con ext4, btrfs y
   `/boot` en partición aparte.
   - **Sácale una foto con el celular**: cuando aparece `grub>` no puedes abrir archivos de tu disco.
   - Se guarda en `~/tarjeta-rescate-arranque.txt` y en la partición EFI, que se puede leer desde un
     Live USB o desde Windows.
   - Se actualiza sola cada vez que el script cambia GRUB.
2. **USB.** En esa misma opción, el script copia **la tarjeta y el propio script** al USB que
   elijas. Así lo tienes a mano aunque el Live USB no tenga internet.
3. **Arranque de respaldo UEFI (22 → 17).** El firmware guarda una lista de sistemas para arrancar, y
   a veces la pierde: al actualizar la BIOS, por un reseteo o al cambiar el disco de PC. Entonces la PC
   no arranca o va directo a Windows, aunque Ubuntu esté bien.
   - El script copia el arranque de Ubuntu a la ruta de emergencia `EFI/BOOT/BOOTX64.EFI`, la que el
     firmware prueba cuando no encuentra nada.
   - Ubuntu arranca igual por esa ruta y **vuelve a crear su entrada solo**.
   - Funciona con Secure Boot y se mantiene al día con cada actualización (un hook de apt).
   - Si esa ruta la usa Windows, no se toca. Si la usaba otro sistema, se guarda una copia y al
     quitarlo vuelve como estaba.
   - La reparación completa (22 → 3) también lo ofrece.

Ten a mano también un **USB de instalación de tu distribución** (el Live USB): lo puedes descargar y crear con la opción 23.

#### Cuando el sistema no arranca

1. Arranca desde el USB y elige **"Probar Ubuntu"** (o "Probar Kubuntu", "Live system" en Debian...).
   Debe arrancar en el mismo modo que el sistema instalado (UEFI o BIOS/Legacy).
2. Conecta el USB con el script. Aparece en el gestor de archivos (Dolphin, Nautilus...);
   haz clic en él para montarlo.
3. Abre una terminal y ejecuta (cambia `MI-USB` por el nombre de tu USB;
   la tecla TAB lo autocompleta):

```bash
cd /media/$USER/MI-USB
bash ubuntu-ultimate-tools.sh      # opción 22 → 12 (o el script de tu distribución)
```

- Se usa `bash …` y no `./…` porque los USB FAT32/exFAT no guardan el permiso de ejecución.
- `ls /media/$USER/` muestra el nombre exacto del USB.
- Si el Live USB tiene internet, no hace falta otro USB: descárgalo con `wget` (ver *Instalación*) y ejecútalo
  con `bash`.

---

## ☑️ Selección con barra espaciadora

En "Eliminar aplicaciones" (opción 5) y "Software opcional" (opción 8) las listas usan casillas:
**Espacio** marca o desmarca, **flechas** para moverse, **Enter** para aceptar. La lista de eliminación
solo muestra las apps instaladas, y la de software marca las que ya tienes.

- Con **`dialog`** la **línea donde está el cursor se resalta** al moverte con las flechas. La primera vez que se
  usa una lista, si no está instalado, el script ofrece instalarlo (~300 KB, repositorios oficiales; se quita en
  12 → 1). Si no lo quieres, se usa `whiptail`, que viene en todas las distros pero solo marca la casilla del cursor.
- El recuadro se ajusta al ancho de la terminal y las descripciones largas se recortan con "…": nada se sale del
  borde.
- Si no hay ninguno de los dos, o no es una terminal interactiva, se elige escribiendo números (0 o Enter = volver).
- **En el celular** (por ejemplo, conectado por SSH desde **Termux**) también son casillas: `dialog` va **sin
  ratón**, así tocar la pantalla sigue abriendo el teclado. Las flechas están en la fila de teclas extra de Termux
  y la barra espaciadora marca. Si prefieres elegir escribiendo números: `LISTAS=numeros ./ubuntu-ultimate-tools.sh`.

---

## ↩️ Deshacer optimizaciones (opción 12)

- **Quitar programas instalados por el script**, con casillas. El script anota en
  `~/.local/share/<script>/paquetes-instalados.txt` (por ejemplo `ubuntu-ultimate-tools`) solo los programas que
  **no tenías antes**;
  los instalados con versiones anteriores del script aparecen marcados "sin registro".
  Antes de desinstalar avisa si se quitará algo más por dependencias.
- **Restaurar ajustes del sistema** (RAM, inotify, BBR...) a sus valores de fábrica.
- **Desactivar ZRAM** y **quitar TLP** (vuelve el selector de energía del escritorio).
- **Quitar Proton-GE** (las versiones que instaló el script).
- **Quitar Android Studio y/o el SDK de Android**, y **los SDK de Flatpak**.
- **Quitar Docker**: solo los programas o la eliminación nuclear (con respaldo).
- ☢️ **Eliminación nuclear de desarrollo**: Android Studio, SDK, SDK de Flatpak, Docker, JDK y
  flatpak-builder de una vez, con doble confirmación y respaldos antes. Tus proyectos, tus claves de firma y
  tus apps Flatpak no se tocan.
- **Quitar el escritorio instalado por el script** (11, solo Ubuntu): solo sus paquetes; el arranque y la red
  vuelven a como estaban.
- **Quitar otros escritorios** (12, solo Ubuntu): los que no instaló el script (por ejemplo uno puesto a mano).
  Nunca ofrece el original del sabor ni el que está abierto, deja la pantalla de inicio de sesión en uso y solo
  quita lo que ese escritorio dejó de usar. Si se llevara algo de otro escritorio, la red o el sonido, no quita nada.
- **Quitar el registro de auditoría** (Ubuntu 13; Debian y Arch 11): borra las reglas de auditd del script y, si
  lo instaló, auditd.
- **Restaurar todos los ajustes** de una vez, sin desinstalar programas. "Revertir a
  distribución original" (opción 13) también lo hace.

---

En todos los menús y submenús, **0** vuelve al menú anterior (en el principal, sale del script). En las preguntas
**s/n** también: **0** vuelve **al menú donde elegiste esa opción** (por ejemplo, de una descarga en 23 → Ventoy →
Agregar, vuelve a "Agregar"), sin seguir con las demás preguntas; lo que ya se hizo queda hecho. Después de volver
con 0 no se pide "Presiona Enter".

---

## 🖥️ Información del sistema y hardware (opción 4)

| | Opción | Qué muestra |
|---|---|---|
| 👀 | **1** Resumen rápido | Sabor, kernel, CPU, GPU, RAM, disco, tiempo encendido y temperatura. Sin internet ni instalar nada |
| | **2** Fastfetch | El instalado o, si no lo tienes, uno **temporal** (descarga oficial que se borra al terminar) |
| | **3** inxi | Igual: el instalado o el paquete oficial de tu distribución usado **sin instalar**. Nivel normal o muy detallado |
| | **4** htop (procesos en vivo) | **htop**: qué consume CPU y memoria, con colores y por núcleo. Si no lo tienes, ofrece instalarlo (~400 KB); si no, usa `top` |
| | **5** SysMonitorPro | Monitor en vivo del mismo autor ([sysmonitorpro](https://github.com/george0884/sysmonitorpro)): CPU por núcleo, **temperaturas**, RAM, GPU, red, discos, procesos y **FPS** de los juegos (con MangoHud). **Temporal** (se baja y se borra al salir; si falta `psutil` usa el paquete oficial sin instalarlo) o **instalado** (menú de aplicaciones y comando `sysmonitor`; ofrece actualizarlo cuando hay versión nueva; se quita en Deshacer → 1). Si ya lo tienes, lo abre |
| 🔩 | **6** CPU y RAM | Modelo, núcleos, frecuencias y **cada módulo de RAM** (tamaño, tipo, velocidad, ranuras libres) |
| | **7** Gráfica | Modelo y **driver en uso**; avisa si una NVIDIA usa el driver libre |
| | **8** Discos | Particiones, espacio y **salud SMART** (horas de uso, desgaste, errores; instala `smartmontools` si hace falta) |
| | **9** Temperaturas | CPU, GPU, discos y ventiladores, leídos del kernel |
| | **10** Red | IP, Wi-Fi (señal y velocidad), velocidad del enlace, DNS y TCP |
| | **11** Batería | Carga, **salud** (capacidad frente a la original) y ciclos |
| | **12** USB | Dispositivos conectados |
| 🩺 | **13** Diagnóstico | Servicios que fallaron, errores del último arranque, qué hace lento el arranque y procesos que más consumen |
| | **14** Cambios del script | Kernel, GRUB, apps quitadas e instaladas y todos los ajustes aplicados |
| 🧰 | **15** Buscar | Escribe una palabra (nvidia, temp, wifi, error...) y la busca en **toda** la información |
| | **16** Guardar informe | Todo en `~/informe-sistema-<fecha>.txt`, **sin datos personales** (números de serie, MAC, IP, UUID, usuario, equipo y Wi-Fi) |
| | **17** Rendimiento | Velocidad de lectura y escritura del disco, latencia y velocidad de descarga |

---

## 🛡️ Auditoría de seguridad (opción 3)

![Menú de auditoría de seguridad](screenshots/26-registro-auditoria.png)

| Opción | Qué hace |
|---|---|
| **1** Revisar con Lynis | Revisa la seguridad (usuarios, SSH, cortafuegos, servicios, permisos, kernel...) y da un **puntaje** con advertencias y consejos. **Sin instalar** (Ubuntu y Debian) o instalado |
| **2** Revisar con linaudit | [linaudit](https://lexiworks.dev/linaudit) de **Alexia Michelle**: más de 100 controles **en castellano**, puntaje de 1 a 10 y cómo arreglar cada cosa. Como todavía no publica programas listos, se **compila en una carpeta temporal** (con Rust temporal si hace falta) y se borra todo; al final puedes dejarlo instalado |
| **3** Activar registro | **auditd** con reglas propias: quién y cuándo cambió usuarios, contraseñas, sudo, SSH, hora, red, tareas, servicios, repositorios y módulos del kernel |
| **4** Ver qué se registró | Resumen por categoría y últimos cambios en usuarios, sudo y SSH |
| **5** Quitar registro | Borra las reglas y, si lo instaló el script, auditd y sus registros |
| **6** Quitar linaudit | Si lo dejaste instalado: borra el programa y su manual |

- **Lynis** ([CISOfy](https://cisofy.com/lynis/), GPL-3.0) solo **revisa**: no cambia nada. El resumen sale en castellano
  (puntaje, advertencias y sugerencias) y el informe completo queda en `~/auditoria-seguridad/<fecha>/`
  (solo lo puede leer tu usuario: contiene datos del sistema, no lo compartas en público). Usado sin instalar,
  se borra al terminar y no deja nada; instalado (en Arch siempre, desde sus repositorios oficiales), se quita en 12 → 1.
- **linaudit** ([Alexia Michelle](https://github.com/alexiarstein/linaudit), AGPL-3.0) también **solo revisa**. Usa el
  programa si ya lo tienes, el paquete de la distro cuando llegue a los repositorios, o lo compila:
  - baja el código oficial (`git clone`, o el `.tar.gz` si no hay git) a `/var/tmp/linaudit.*`;
  - usa tu Rust si es 1.85 o más nuevo; si no, baja **rustup oficial** (verificado con su SHA-256) dentro de esa
    misma carpeta, sin tocar tu sistema ni tu `~/.cargo`;
  - si no tienes compilador de C, ofrece instalar `gcc` (queda registrado, se quita en 12 → 1);
  - necesita ~3 GB libres y tarda de 5 a 15 minutos; al terminar **borra la carpeta entera**;
  - si eliges dejarlo instalado: `/usr/local/bin/linaudit` y su manual en castellano (`man linaudit`), con la
    versión (commit) anotada; se quita en 3 → 6.
- **auditd** usa reglas **propias del script** en `/etc/audit/rules.d/60-ultimate-tools.rules`:
  - solo vigila archivos que existen y llamadas que existen en tu procesador;
  - **sin `-e 2`**: las reglas nunca quedan bloqueadas hasta reiniciar, y nunca provoca un *kernel panic*;
  - si el sistema no las acepta (por ejemplo en un contenedor o WSL), se quitan solas y todo queda como estaba.
  - **Ver qué se registró**: resumen por categoría y los últimos cambios en usuarios, sudo y SSH.
  - **Quitar**: 3 → 5 (o Deshacer: Ubuntu 12 → 13, Debian y Arch 9 → 11) borra las reglas; si auditd lo instaló el script, ofrece desinstalarlo y
    borrar sus registros.
**Lynis (opción 1)**: puntaje, advertencias y sugerencias:

![Auditoría de seguridad con Lynis](screenshots/25-auditoria-lynis.png)

**linaudit (opción 2)**: primero pregunta qué tipo de equipo es y después muestra el puntaje de 1 a 10, cada
categoría y lo más urgente; con Enter se abre el detalle de cada hallazgo y cómo arreglarlo:

![linaudit: tipo de equipo](screenshots/33-linaudit-inicio.png)

![linaudit: resultado](screenshots/34-linaudit-resultado.png)

*(Capturas de linaudit 0.3.1 de verdad, en un equipo de prueba: los hallazgos dependen de cada sistema.)*

- Idea inspirada en [Linux-Security-Policy](https://github.com/Starke427/Linux-Security-Policy) de Jeff Starke
  (Starke427). No se usa su código porque su repositorio no tiene licencia (ver [CREDITOS.md](CREDITOS.md)).

---

## 💿 Sistemas y USB: descargar ISOs, crear USB de instalación, Ventoy y Tails (opción 23)

![Descargar sistemas y crear USB de instalación](screenshots/27-crear-usb.png)

Descarga la imagen (ISO) oficial de un sistema y la graba en un USB con `dd`, pensado para que lo use cualquiera y
sin riesgo de borrar el disco equivocado. Funciona en todas las distribuciones (también en el modo arranque de Arch,
Fedora, openSUSE...). Tiene seis opciones:

- **1) Descargar un sistema y grabarlo en un USB.**
- **2) Solo descargar la imagen ISO**, para grabarla después o usarla en una máquina virtual.
- **3) Grabar en un USB una ISO que ya tengo.**
- **4) Ventoy**: varios sistemas en un solo USB, con persistencia (ver más abajo).
- **5) Probar que todas las descargas funcionen**: revisa los más de 40 sistemas (encuentra cada ISO y su suma oficial y comprueba que el archivo esté en el servidor) sin bajar nada. Si una distribución cambió de lugar sus descargas, aparece con ✗: avísanos en Issues.
- **6) Tails**: su propio menú para **instalarlo en un USB**, ver si está al día y actualizarlo, o bajar la ISO (ver más abajo).

1. **Elige la ISO:**
   - **Descargarla**: más de 40 sistemas. Primero eliges la familia y después el sistema. Siempre se baja **la
     versión más nueva** de su sitio oficial (o de un espejo oficial) y **nunca sin su suma oficial**: si la
     distribución no publica la suma, no se descarga.

     | Base | Sistemas |
     |---|---|
     | **Ubuntu** | Ubuntu, Kubuntu, Xubuntu, Lubuntu, Ubuntu MATE, Ubuntu Budgie y Ubuntu Server (la **última LTS se detecta sola**; si un sabor todavía no sacó la nueva, se usa la anterior), **KDE neon** (User, Testing o Unstable; sigue a KDE aunque cambie la carpeta de sus descargas), **Linux Mint** (Cinnamon, Xfce o MATE), **Zorin OS** Core y **Pop!_OS** (normal o NVIDIA) |
     | **Debian** | Debian **estable** (KDE o GNOME live, o netinst), Debian **testing** (KDE live o netinst, se arma cada semana), **LMDE**, **MX Linux** (Xfce o KDE), **GoldenDog Linux** y **Kali Linux** |
     | **Arch** | Arch Linux, **Manjaro** (KDE, GNOME o Xfce), **CachyOS** y **EndeavourOS** |
     | **Fedora y Red Hat** | **Fedora** (Workstation o KDE), **CentOS Stream**, **AlmaLinux** y **Rocky Linux** (compatibles con Red Hat, gratis). **Red Hat Enterprise Linux** pide iniciar sesión con una cuenta gratuita: el script explica cómo bajarla, abre la página y después la comprueba con la opción 4 |
     | **openSUSE** | **Tumbleweed** (siempre al día) y **Leap** (estable) |
     | **Independientes e históricas** | **Slackware** (la más antigua que sigue viva: se comprueba con MD5 y además con la **firma GPG oficial**), **Gentoo** (LiveGUI o mínima), **Void Linux** y **NixOS** |
     | **Privacidad y anonimato** | **Tails** (todo pasa por Tor y al apagar no queda nada): la imagen para **USB** (`.img`) o la **ISO** para una máquina virtual o un DVD. Se baja de la API oficial de Tails y se comprueba con su SHA-256 y además con la **firma GPG de Tails** (huella fijada en `origenes.conf`) |
     | **Windows** | **Windows 11** y **Windows 10** en español latinoamericano, de la página oficial de Microsoft (enlace temporal que da la misma página) y verificadas con la **SHA-256 que publica Microsoft**. **Solo se descargan** (también si las eliges en **1)**): grabadas con `dd` no arrancan. Si Microsoft rechaza la descarga automática (pasa a veces, sobre todo con VPN), muestra la página y la suma para bajarla desde el navegador. Para activar Windows hace falta una licencia |

     ![Sistemas para descargar](screenshots/31-usb-distros.png)

     Se baja a tu carpeta de Descargas, se puede **retomar si se corta** y se **verifica con su SHA-256 o SHA-512
     oficial** (MD5 y firma GPG en Slackware; firma GPG también en Tails). Si está dañada, se borra y no se usa. Si ya la tenías descargada y entera, no se baja de nuevo.
   - **Una que ya tengas**: la busca sola en Descargas, tu carpeta personal, el Escritorio y discos conectados, o
     escribes la ruta. **También se comprueba su suma**: con un archivo de sumas que esté al lado (`SHA256SUMS`,
     `.sha256`, `.sha512sum`, `CHECKSUM`...), con la **lista oficial** si es de una distribución de la lista (también versiones anteriores de
     Ubuntu), o pegando la suma que publica el sitio de tu distribución. Si no coincide, no se graba; si no hay
     suma, puedes grabarla igual (avisa) o volver.
   - Revisa que sirva para `dd`: las ISO de **Windows** no arrancan así (no se graban) y las que no
     son "híbridas" piden confirmación.
2. **Elige el USB:** solo aparecen **discos USB y tarjetas SD**. **Nunca** el disco del sistema, ni uno con algo
   del sistema montado (raíz, `/boot`, `/home`, swap, el propio Live USB). Si no hay ninguno conectado, **espera a que
   lo enchufes y lo detecta solo**. Si es más chico que la ISO, no deja seguir; si es muy grande (más de 256 GB),
   avisa que puede ser un disco externo con tus archivos.
3. **Confirma:** muestra el modelo, el tamaño y las particiones con su nombre, y hay que **escribir `BORRAR`**.
   Justo antes de grabar comprueba que sigue siendo el mismo USB.
4. **Graba y comprueba:** desmonta sus particiones, graba con `dd` mostrando el progreso, **compara la copia con la
   ISO** byte a byte y lo **expulsa**. Al final explica cómo arrancar desde el USB (F12, F11, F10, F8 o Esc según la
   marca, y Secure Boot) y ofrece borrar la ISO descargada.

### 🧅 Tails: instalarlo en su propio USB y mantenerlo al día (23 → 6)

[Tails](https://tails.net/index.es.html) es un sistema para el anonimato: todo lo que sale a internet pasa por Tor
y, al apagar, no queda nada en la PC. **No se instala en el disco** (tampoco en Windows ni en Mac): siempre va en
un USB y se arranca desde ahí.

Tiene su propio menú, con tres opciones:

- **1) Instalar Tails en un USB**: baja la última versión, la comprueba con la suma y la
  **firma oficial de Tails**, y la graba como cualquier otro sistema. Pide un USB de **8 GB o más** (en uno
  más chico arranca, pero no entra el Almacenamiento Persistente). Si el USB ya tiene Tails con
  **Almacenamiento Persistente** (tus archivos cifrados), avisa en rojo antes de borrarlo. Al terminar explica los
  primeros pasos.
- **2) Ver si está al día y actualizarlo**: Tails se actualiza automáticamente al conectarse a Tor. Esta opción detecta tu
  USB con Tails, muestra **qué versión tiene** y si hay una nueva. Si Tails pide actualizar a mano (o la
  automática falló), sigue el **camino oficial de Tails**, porque desde Linux no se puede actualizar directamente:
  1. Graba un Tails «**intermedio**» con la última versión en **otro** USB. Tu USB de Tails no aparece
     en la lista, así no se puede borrar por error.
  2. Explica los pasos: arrancar desde el intermedio, abrir **Tails Cloner** y elegir **Actualizar** sobre tu
     Tails de siempre. Así **se conserva el Almacenamiento Persistente**.

  También ofrece reinstalarlo desde cero, avisando que eso borra el Almacenamiento Persistente.
- **3) Descargar la ISO**: para una máquina virtual o un DVD, verificada igual.

**Con Ventoy no.** Tails [no lo admite](https://tails.net/support/faq/index.es.html#unetbootin): puede no arrancar,
o arrancar sin Almacenamiento Persistente ni actualizaciones. Por eso Tails no aparece en la lista de Ventoy, y si
intentas copiar su imagen ahí, el script te manda a 23 → 6 → 1. También sigue en 23 → 1 → Privacidad y anonimato.

### 🧰 Ventoy: varios sistemas en un solo USB (23 → 4)

![Ventoy](screenshots/32-ventoy.png)

[Ventoy](https://www.ventoy.net) se instala una vez en el USB. Después los sistemas se copian como archivos comunes y,
al arrancar, aparece un menú para elegir cuál probar o instalar. El script baja **Ventoy oficial** (de su proyecto en
SourceForge, verificado con su `sha256.txt`) y lo usa con las mismas protecciones de siempre: solo USB extraíbles, nunca el
disco del sistema, y hay que escribir `BORRAR`.

| Opción | Qué hace |
|---|---|
| **1** Instalar Ventoy | En un USB (lo borra): MBR (recomendado) o GPT, y compatibilidad con **Secure Boot** (explica cómo registrar la llave la primera vez). Si faltan `fdisk` o `mkfs.vfat`, ofrece instalarlos |
| **2** Agregar sistemas | **Descarga cualquiera de los más de 40 sistemas directo al USB**, verificado con su suma oficial, o **copia una ISO que ya tienes** (comprobada antes y después de copiar). Deja la suma al lado de cada ISO y les pone un **nombre claro** en el menú de Ventoy ("Ubuntu 26.04.1") |
| **3** Ver, comprobar y quitar | Lista los sistemas del USB con su tamaño y el espacio libre; **comprueba que estén enteros** (también sin internet, con la suma que quedó al lado) y quita los que no quieras, con su persistencia |
| **4** Persistencia | Que el live **guarde los cambios** (programas, archivos, ajustes) entre reinicios: 2, 4, 8 o 16 GB. Ubuntu y sus sabores, Mint, Zorin, Pop!_OS y KDE neon (`casper-rw`); Debian live, LMDE y Kali live (`persistence`) |
| **5** Actualizar Ventoy | A la última versión, **sin borrar los sistemas** |

Los nombres y la persistencia se guardan en `ventoy/ventoy.json`. Si ya tenías un `ventoy.json` hecho a mano, el
script no lo toca y te avisa.

---

## ⏱️ Velocidad

- Las apps se instalan y eliminan **en una sola operación** de apt, no una por una.
- Mientras apt o pacman instalan, quitan o actualizan, se ve una **barra de avance** con el porcentaje, el tiempo
  y el paquete que se está procesando (`[########------]  45%  01:23  Quitando libreoffice-core`), así se sabe que no
  se colgó. El detalle completo queda en el log.
- Los `.deb` externos (VSCode, Chrome, Discord) se descargan en paralelo.
- `apt update` se ejecuta una vez por sesión (o se omite si el sistema lo hizo hace menos de 30 minutos).
- Cambiar de kernel no regenera GRUB: se usa `GRUB_DEFAULT=saved` + `grub-set-default`.
- La opción 14 permite desactivar la indexación de manuales (`man-db`), lo más lento de cada instalación.

---

## ⚡ Cambio de kernel (opción 16)

| Opción | Kernel | Notas |
|--------|--------|-------|
| 1 | Liquorix (basado en Zen) | PPA `damentz/liquorix`, solo amd64 |
| 2 | XanMod | Repositorio oficial de XanMod; elige x64v2/x64v3 según tu CPU |
| 3 | Oficial de Ubuntu | Elige **LTS (GA)**, **HWE** o una **versión específica**; elimina Liquorix/XanMod |
| 4 | Oficial + Livepatch | LTS o HWE + Ubuntu Pro (solo versiones LTS, requiere Snap) |
| 6 | De kernel.org | Los **3 estables más nuevos** y el **de prueba (rc)**, como en la portada de kernel.org; se instalan las compilaciones para Ubuntu de `kernel.ubuntu.com/mainline`, solo amd64 |

**Antes de instalar cualquier kernel, el script muestra qué va a hacer y pregunta**: qué kernel entra, si está
firmado (funciona con Secure Boot) o no, qué kernels se quitan y qué queda de respaldo. Con **0** o **n** se vuelve
sin cambiar nada. Igual en Debian (oficial, backports, Liquorix, XanMod) y en Arch y Manjaro.

Dentro de la opción 6:

- La lista sale de kernel.org (`releases.json`); si no responde, se calcula con las compilaciones de Ubuntu.
- Si Ubuntu todavía no compiló la versión más nueva, avisa e instala la más nueva compilada de esa serie.
- Cada paquete se **comprueba con su suma SHA-256** publicada antes de instalar nada.
- Las compilaciones nuevas se arman para la Ubuntu más reciente y sus scripts usan un `run-parts` más nuevo
  (con dos carpetas). En versiones anteriores (24.04 y derivadas como KDE neon) el script adapta esos scripts del
  paquete antes de instalarlo (el kernel y los módulos quedan idénticos, comprobado archivo por archivo).
- Antes de instalar **simula** con apt. Si los headers piden bibliotecas de un Ubuntu más nuevo (p. ej. `libssl4`),
  instala el kernel sin ellos. Si además tienes controladores **DKMS** (NVIDIA, VirtualBox...), avisa que con ese
  kernel no van a funcionar y, si aceptas, instala salteando DKMS solo para él (si no, la instalación fallaría).
- Si la instalación falla, **quita lo que quedó a medio instalar**: nunca deja apt trabado. Si un intento anterior
  lo dejó así, el script lo arregla solo al abrirse.
- GRUB queda arrancando el kernel nuevo; el oficial sigue de respaldo. **Quitar** (última opción de la lista)
  borra un kernel de kernel.org que no esté en uso.
- No se actualizan solos: para pasar a una versión más nueva, vuelve a 16 → 6.

Dentro de la opción 3:

- **LTS / GA** (`linux-generic`): el kernel con el que salió la versión de Ubuntu. Máxima estabilidad.
- **HWE** (`linux-generic-hwe-XX.04`): kernel más reciente para hardware nuevo (solo en versiones LTS).
- **Versión específica**: lista las 15 versiones oficiales más recientes y GRUB arranca siempre la elegida.
- Al final se puede dejar **solo esa versión**, borrando el resto de kernels oficiales.
- El kernel en uso nunca se borra en caliente: se elimina al reiniciar y volver a abrir el script.
- **Si la instalación de un kernel falla, el script la resuelve y sigue**: busca la causa en el error y la arregla
  (DKMS que no compila → termina sin compilar ese controlador; apt ocupado → espera; descarga cortada → reintenta;
  falta espacio en /boot → quita kernels viejos sin usar; dependencias rotas → las repara), hasta 3 reintentos.
  Si el kernel nuevo quedó sin un controlador (p. ej. NVIDIA), pregunta si arrancarlo por defecto o seguir con el de siempre.
- **Solo si no hay forma de resolverlo** (Liquorix, XanMod, oficial, HWE o kernel.org), el script vuelve
  solo a como estaba: quita lo que entró en ese intento y GRUB arranca el kernel que tenías por defecto. Si un
  paquete nuevo no se puede quitar (lo necesita otro), lo termina sin DKMS y fija GRUB en tu kernel de siempre.
- **Al abrir el script y antes de instalar cualquier kernel**, si una instalación anterior dejó apt trabado (paquetes a
  medias o dependencias rotas, lo que pide `apt --fix-broken install`), lo repara solo.

- Liquorix, XanMod y los de kernel.org **no están firmados**: requieren **Secure Boot desactivado** (el script lo comprueba).
- El kernel oficial se conserva siempre como respaldo. Si un kernel no arranca, elige el `generic`
  en *Opciones avanzadas* de GRUB (Shift/Esc al encender) y usa la opción 3.
- Los errores se muestran en pantalla y el detalle completo queda en el registro (`registros/ubuntu-ultimate-tools.log`, en la carpeta del programa).
- En Debian y Arch el menú de kernel es distinto: ver la sección [beta](#debian-y-arch-beta).

---

## ↩️ Revertir a distribución original (opción 13)

Deja tu Ubuntu como vino de fábrica, sea cual sea el sabor (muestra cuál detectó antes de empezar):

- Reinstala el meta-paquete de tu sabor **con todas sus aplicaciones** (`kubuntu-desktop`, `xubuntu-desktop`,
  `ubuntu-desktop-minimal`...). Si lo quitaste con la opción 14, recuerda cuál era: un Ubuntu mínimo no se
  convierte en uno completo.
- Reinstala todo lo que el script eliminó (incluidas dependencias); la lista está en
  `~/.local/share/ubuntu-ultimate-tools/paquetes-eliminados.txt`.
- Desbloquea Snap y **reinstala las apps snap que se quitaron** (Firefox, Centro de aplicaciones, VS Code...).
- Si instalaste el **Firefox .deb de Mozilla**, pregunta si vuelves al de Ubuntu o te quedas con el .deb.
- Solo en Kubuntu, si activaste KDE Rolling Release: quita el PPA backports y **baja Plasma a la versión
  oficial** (quitar el PPA no lo hace solo).
- Restaura los íconos del escritorio, el panel o el dock, y el **tema** (los colores de Plasma y el perfil de
  Konsole anteriores a Tokyo Night; en GNOME, el tema, el estilo, el perfil de GNOME Terminal, los colores de las
  apps Qt y tu `gtk.css` de antes).
- Vuelve a fábrica todos los ajustes (RAM, DNS, ZRAM, energía, indexador...).
- En Ubuntu Server hace lo que aplica: paquetes, Snap y ajustes.

No cambia el kernel (opción 16) ni el arranque (opción 22). Los programas que instaló el script se quitan
desde la opción 12.

---

## 🎨 Tema del escritorio: Tokyo Night completo (opción 10)

![Tema del escritorio](screenshots/35-tema-escritorio.png)

Un tema completo para todo el escritorio (la opción 9 queda solo para la terminal Alacritty, que ya trae los
colores Tokyo Night). Funciona también si corres el script **por SSH** (por ejemplo desde Termux): se aplica en tu
sesión abierta.

| | KDE Plasma | GNOME |
|---|---|---|
| **Colores** | Esquema Tokyo Night: ventanas, panel, barras de título y apps GTK (Breeze los sigue) | Tema GTK **Tokyonight** (ventanas y apps de GNOME) y modo oscuro; **apps Qt** con los mismos colores |
| **Íconos** | **Papirus-Dark** (repositorios oficiales) | **Papirus-Dark** |
| **Fondo** | Fondo Tokyo Night (también en la **pantalla de bloqueo**) | Fondo Tokyo Night |
| **Terminal** | Perfil Tokyo Night en **Konsole** | Perfil Tokyo Night en **GNOME Terminal** |

El fondo de pantalla lo dibuja el script (una ciudad de noche con los colores del tema), así que no depende de
descargas ni de licencias de terceros:

![Fondo Tokyo Night](screenshots/36-fondo-tokyo-night.png)

**Volver atrás:** 10 → 2 (o 13, Revertir) deja los colores, íconos, fondos y perfiles de terminal que tenías antes.

---

## 🔌 Periféricos: detectar e instalar (opción 19)

![Periféricos](screenshots/37-perifericos.png)

Muestra lo que está conectado (lo lee del sistema, sin instalar nada para mirar) y prepara cada cosa con paquetes
de los **repositorios oficiales** de tu distribución (nada de AUR ni descargas sueltas). Lo que instala se quita en
**19 → 10 → 4** o en 12 → 1 (solo lo que instaló el script).

| Opción | Qué hace |
|---|---|
| **1** Preparar todo lo detectado | Una sola confirmación y prepara cada periférico conectado |
| **2** Impresoras | CUPS, impresión **sin controlador** (IPP Everywhere, también por USB con `ipp-usb`) y el controlador de la marca detectada (HP `hplip`, Brother `brlaser`, Samsung `splix`, Epson `escpr`, otras `gutenprint`). Busca las impresoras **USB y de red**, la **agrega** y ofrece imprimir una página de prueba |
| **3** Escáneres | SANE y escaneo **sin controlador** (`sane-airscan`: casi todas las multifunción modernas, USB o Wi-Fi), y una app para escanear (Skanpage en Plasma, Escáner de documentos en el resto) |
| **4** Cámaras | Herramientas para la cámara web (`v4l-utils`) y las de fotos (`gphoto2`), y una app para probarla |
| **5** Bluetooth | BlueZ, el servicio activo y el adaptador encendido (desbloqueado si estaba bloqueado) |
| **6** Mandos de juego | Reglas para Xbox, PlayStation, Nintendo, 8BitDo y Steam Controller (`steam-devices`) |
| **7** Lector de huella | `fprintd`, registrar la huella y (Ubuntu/Debian) usarla para iniciar sesión y `sudo` |
| **8** Tabletas gráficas | Soporte de Wacom, Huion y XP-Pen (`libwacom`); la presión y los botones, en la configuración del escritorio |
| **9** Reinstalar controladores | Si algo dejó de andar: reinstala los paquetes del periférico que elijas, reinicia su servicio y lo vuelve a probar |
| **10** Quitar | **1** impresoras configuradas (solo su configuración), **2** desvincular dispositivos Bluetooth, **3** borrar las huellas (y dejar de pedirlas al iniciar sesión y en `sudo`), **4** desinstalar el soporte que instaló el script, con aviso de lo que se quitaría por dependencias. Cada cosa quitada se comprueba |

**Cada opción termina con una prueba** (🧪 ✓ funciona / ✗ falla y por qué): la impresora habilitada y la página de
prueba que sale de la cola (si queda trabada, avisa qué revisar), un escaneo de prueba, una imagen de la cámara,
Bluetooth encendido y los dispositivos cerca, y que el sistema reconozca el mando, la huella y la tableta. Si una
impresora **ya estaba configurada** pero no imprime (o Chrome no la ve), la muestra con su controlador y estado y le
pone el de su modelo (para HP, `hpcups`).

Los **controladores de video y Wi-Fi** se reinstalan en **15 → 5** (GPU) o **18 → 8** (Red): reinstala los que ya
tienes (NVIDIA, Mesa, firmware, microcódigo), recompila los módulos externos y rehace el arranque; después prueba
qué controlador usa cada placa. **18 → 6** (instalar los recomendados) también termina con esa prueba.

---

## 📦 Software opcional (opción 8)

Si un programa **no está en los repositorios** de tu distribución (por ejemplo **Telegram** en Ubuntu 24.04, KDE neon
y Linux Mint 22) o no se pudo bajar su .deb oficial, se instala desde **Flathub** (la versión oficial o verificada):
Telegram, generador de QR, FileZilla, OBS, Discord, VS Code, Chrome y Spotify. Se quitan en la opción 5.

Los **navegadores van juntos** al principio de la lista: Firefox, Chrome, Chromium, Brave, Edge, Tor Browser,
Tor (el servicio) y SeaMonkey.

| Programa | Para qué sirve | Origen |
|----------|----------------|--------|
| Google Chrome | Navegador web | `.deb` oficial de Google |
| Firefox (sin Snap) | Navegador web: el de Mozilla, se actualiza con el sistema. Si tenías el snap, copia tus marcadores y contraseñas y ofrece quitarlo | Repositorio oficial de Mozilla |
| Brave | Navegador basado en Chromium con bloqueo de anuncios y rastreadores | Repositorio oficial de Brave (si falla, Flathub) |
| Chromium | La base libre de Chrome, sin cuenta de Google | Ubuntu: Flathub (el de apt es Snap) · Debian: repos oficiales · Arch: repos oficiales |
| Microsoft Edge | Navegador de Microsoft | Repositorio oficial de Microsoft (`packages.microsoft.com`) · Arch: Flathub |
| Tor Browser | Navegación anónima por la red Tor | `torbrowser-launcher` de los repositorios oficiales (baja el navegador del sitio de Tor y **verifica su firma**); si la distro no lo trae (Debian sin `contrib`), Flathub |
| Tor (el servicio) | La conexión a la red Tor **para otros programas**, sin navegador («little-t tor»): queda corriendo y se usa por SOCKS5 en `127.0.0.1:9050` (por ejemplo con `torsocks`). Para navegar, Tor Browser, que trae su propio Tor | Ubuntu y Debian: **repositorio oficial de Tor Project** (`deb.torproject.org`, el que recomiendan; clave con huella fijada que se renueva sola); si no tiene tu versión o tu arquitectura, el `tor` de tu distribución · Arch: repos oficiales |
| SeaMonkey | Navegador, correo, editor HTML y chat de la comunidad de Mozilla | Descarga oficial de seamonkey-project.org en `/opt/seamonkey` (no está en ningún repositorio), **en castellano**, verificada con su suma oficial **SHA-512**. Se quita en 12 → 1 |
| Telegram | Mensajería | Ubuntu |
| Telnet | Cliente para conectarse a otros equipos o probar si un puerto responde | Ubuntu (`telnet`) · Arch: `inetutils` |
| FileZilla | Cliente FTP/SFTP | Ubuntu |
| Visual Studio Code | Editor de código | `.deb` oficial de Microsoft |
| VirtualBox | Máquinas virtuales | Ubuntu |
| Discord | Chat de voz y texto | `.deb` oficial |
| Steam | Juegos; incluye **Proton** para jugar juegos de Windows | `.deb` oficial de Valve (o el de Ubuntu) |
| Proton-GE | Proton de la comunidad, con arreglos para más juegos | Página oficial del proyecto (descarga verificada) |
| Wine + winetricks | Programas y juegos de Windows **fuera de Steam** (`wine programa.exe`); activa los 32 bits si hace falta | Repositorios de la distro · Arch: `multilib` |
| Spotify | Música | Repositorio de Spotify |
| OBS Studio | Grabar pantalla y hacer streaming | Ubuntu |
| Python 3, PIP y entornos virtuales | Programación | Ubuntu |
| Git | Control de versiones | Ubuntu |
| Curl y Wget | Descargas desde la terminal | Ubuntu |
| HTOP | Monitor del sistema | Ubuntu |
| Fastfetch | Información del sistema | Ubuntu (o `.deb` oficial si tu versión no lo trae) |
| Timeshift | Copias de seguridad del sistema | Ubuntu |
| GParted | Editor de particiones | Ubuntu |
| Vim | Editor de texto en la terminal | Ubuntu |
| Selector de emojis y Qrca | Emojis y códigos QR (de KDE) | Ubuntu |
| Compilar APK | Java (JDK) + SDK de Android + `adb`, sin Android Studio (~3 GB). Sirve también en un VPS sin escritorio | JDK y reglas USB de Ubuntu; SDK oficial de Google (descarga verificada) |
| Android Studio | Programar apps de Android, con emulador (~10 GB). Comprueba la virtualización (KVM) para que el emulador sea rápido | Oficial de Google en `/opt` (verificado con SHA-256) **o** Snap, a elegir |
| Flatpak + Flathub | Instalar apps Flatpak, también desde Discover o la tienda de GNOME | Ubuntu |
| Compilar Flatpaks | `flatpak-builder` y el SDK que elijas: KDE, GNOME o Freedesktop | Ubuntu + Flathub |
| Docker + Compose | Compilar con el `Dockerfile` de un proyecto (SDK, NDK y versiones exactas ya listos adentro). Sirve en un VPS | Ubuntu (`docker.io`, `docker-buildx`, `docker-compose-v2`) |

La columna *Origen* es la del script de Ubuntu. En Debian salen de sus repositorios (y de los oficiales de cada
programa); en Arch, de los repositorios oficiales y de Flathub, nunca del AUR.

Lo que ya tienes instalado aparece marcado "(ya instalado)".

### 🖥️ Instalar un escritorio (Ubuntu Server o agregar otro)

![Instalar un escritorio](screenshots/24-instalar-escritorio.png)

Primera opción de la lista de software opcional. Instala el escritorio que elijas encima de Ubuntu Server
(o al lado del que ya tengas), como hace `tasksel`, pero con protecciones:

| Escritorio | Paquete |
|---|---|
| KDE Plasma completo | `kubuntu-desktop` |
| KDE Plasma mínimo (liviano) | `plasma-desktop` + Dolphin, Konsole y red, sin recomendados |
| GNOME | `ubuntu-desktop-minimal` |
| Xfce | `xubuntu-desktop-minimal` (o `xubuntu-core`) |
| LXQt | `lubuntu-desktop` |
| MATE, Budgie, Cinnamon | sus metapaquetes de Ubuntu |

- **Solo Ubuntu**: en derivadas (Mint, Pop!_OS, Zorin...) el escritorio es parte de la distro y no se toca.
- **Se simula antes**: si apt fuera a **quitar un solo paquete**, no se instala nada. También revisa
  que el sistema de paquetes esté sano, el espacio libre y la RAM.
- **Si ya tienes escritorio**, se conserva tu pantalla de inicio de sesión (GDM, SDDM, LightDM).
- **Red**: en Server pasa la red a NetworkManager con `netplan try` (si en 60 s no confirmas, vuelve
  sola a como estaba). Por SSH no se cambia, para no dejarte sin conexión.
- **Otros escritorios** (instalados a mano o que ya venían): se quitan en la opción 12 → 12, con las mismas protecciones.
- **Se puede quitar**: opción 12 → 11 quita solo los paquetes que trajo, y vuelve el arranque y la red
  a como estaban (si quitarlo arrastrara algo que ya tenías, no se quita).

### 🤖 Compilar APK

Después de instalar las herramientas, en una terminal nueva:

```bash
cd mi-proyecto
./gradlew assembleDebug              # APK de prueba: app/build/outputs/apk/debug/
./gradlew tasks                      # proyectos con variantes: lista qué se puede compilar
```

- **NDK y CMake** (proyectos con C/C++): Gradle baja solo la versión exacta que pide el proyecto,
  porque ya aceptaste las licencias del SDK (el script te las muestra la primera vez).
- **Actualizar**: vuelve a usar la opción 8 → Compilar APK y se actualiza el SDK.
- El perfil `desarrollo` también instala las herramientas para compilar APK.
- **Quitar**: opción 12 → 7 (Android Studio y SDK; tus claves de firma en `~/.android` no se tocan)
  y 12 → 8 (SDK de Flatpak).

### 🐳 Compilar con Docker

Si el proyecto trae un `Dockerfile`, no hace falta instalar el SDK: Docker arma un contenedor con las
versiones exactas que eligió su autor.

```bash
cd mi-proyecto
docker build -t mi-compilador .                       # la primera vez tarda
docker run --rm -v "$PWD":/home/source mi-compilador  # la ruta la indica el README del proyecto
```

- Para usar `docker` sin `sudo`, el script ofrece sumar tu usuario al grupo `docker` (avisa que ese grupo
  equivale a ser administrador).
- Si había configuración de un Docker anterior, se guarda un respaldo antes de instalar.
- **Quitar** (opción 12 → 9): solo los programas, conservando imágenes y volúmenes; o la **eliminación
  nuclear**, que borra todo (datos, configuración y grupo) después de guardar un respaldo de la
  configuración y, si quieres, de tus volúmenes.

### 💾 Respaldos

Antes de borrar algo que no se puede recuperar, el script guarda un `.tar.gz` con fecha en
`~/respaldos-ubuntu-ultimate-tools/` (en Debian y Arch, `respaldos-debian-…` o `respaldos-arch-…`): la
configuración y los volúmenes de Docker, y tus claves de firma de Android (`~/.android`). Nunca se pisa un
respaldo anterior.

---

## 🗑️ Aplicaciones que puedes eliminar (opción 5)

Además de la lista conocida, **el script detecta solo todas las demás apps instaladas**, también en distros
derivadas que traen sus propias apps:

- **🔎 Detectadas en el menú:** cada app con ícono en el menú (`/usr/share/applications` y
  `/usr/local/share/applications`) se busca en el gestor de paquetes (`dpkg` en Ubuntu y Debian, `pacman` en Arch) y
  aparece con su **nombre y qué es**, en castellano si lo tiene (por ejemplo *"Configuración de GPU NVIDIA — Instale y
  administre el driver de video"*). También las herramientas propias de cada distro. No se ofrecen las ocultas, la
  terminal, las piezas del escritorio ni los paquetes que la distribución marca como imprescindibles (prioridad
  `required` o `important`).
- Las apps del menú que **no vienen de ningún paquete** (instaladas a mano) se nombran aparte: no se pueden quitar
  con el gestor de paquetes.
- **⚠ SISTEMA:** las herramientas del sistema o de tu distribución (configuración de la tarjeta gráfica, de red,
  de seguridad, gestores de particiones, terminales...) llevan esta marca en rojo. Se pueden quitar, pero si marcas
  alguna, el script pide confirmarlo nombrándolas.

  ![Advertencia de herramientas del sistema](screenshots/29-advertencia-sistema.png)

- **📦 Flatpak:** las apps de Flatpak instaladas (del sistema o del usuario) se quitan con `flatpak uninstall`, y
  después se limpian los runtimes que ya no usa ninguna.
- Al quitar, siguen valiendo las protecciones de siempre: si una app arrastrara una pieza esencial del sistema, no
  se quita, y se avisa qué otros paquetes se irían por dependencias.

La lista conocida sale de los **meta-paquetes reales de cada sabor**, con dos filtros:

- **Solo apps**: juegos, oficina, correo, multimedia, cámaras, escáneres, torrents, IRC, utilidades...
  Nunca se ofrecen las piezas del escritorio: gestor de archivos, configuración del sistema, panel, sesión,
  gestor de ventanas, red, sonido, Bluetooth, energía, notificaciones, portales o actualizaciones.
- **Solo las que tienes instaladas**: lista de tu escritorio + apps comunes a todos los Ubuntu.

Y un **seguro de dependencias**: antes de borrar, el script simula qué se llevaría el gestor de paquetes (`apt` o `pacman`). Si una app
arrastraría una pieza esencial (escritorio, sesión, gestor de inicio de sesión, red, sonido...), **no se
quita** y se explica por qué. Si arrastra otras cosas, se muestran antes de confirmar.

---

## 🔄 Flujo de trabajo recomendado

```mermaid
graph LR
    A[3: Ver información] --> B[2: Auditoría de seguridad]
    B --> C[4: Eliminar apps]
    C --> D[1: Actualizar]
    D --> E[18: Perfil automático]
    E --> F[7: Software opcional]
    F --> G[21: Reiniciar]
```

Si algo no te convence, la opción 12 deshace optimizaciones y quita programas, y la 13 vuelve a la distribución original.

---

## 🛡️ Seguridad

- ✅ **Reversible**: cada ajuste se puede deshacer (opción 12) y todo se puede revertir (opción 13).
- ✅ **Confirmaciones**: cada acción importante pide confirmación y muestra qué se va a cambiar.
- ✅ **Seguro de dependencias**: nunca quita una app que arrastre piezas esenciales del sistema.
- ✅ **Copias antes de tocar el arranque**: `/etc/default/grub` se guarda antes del primer cambio, y `/etc/grub.d` entero antes de deshacer Grub Customizer.
- ✅ **Kernel de respaldo**: el kernel oficial se conserva siempre y el que está en uso nunca se borra en caliente.
- ✅ **Orígenes oficiales y vigilados**: todo lo que se baja de afuera sale de su sitio oficial, y las direcciones
  están juntas en [`origenes.conf`](origenes.conf). Las claves de los repositorios se comprueban antes de agregarlos
  (con su huella, si está fijada) y se renuevan solas cada día antes de que venzan, y GitHub revisa cada semana que
  todo siga funcionando (ver [Orígenes externos](#-orígenes-externos)).
- ✅ **Aviso del primer uso**: antes de tocar nada explica la licencia y que el script modifica el sistema.
- ✅ **Registro**: todo queda en el registro de cada script, dentro de la carpeta del programa:
  `registros/ubuntu-ultimate-tools.log`, `registros/debian-ultimate-tools.log` o `registros/arch-ultimate-tools.log`
  (si esa carpeta no se puede escribir, en `~/.local/share/<script>/registros`).

### Reportar un problema de seguridad

Si encuentras un fallo de seguridad (el script haciendo con `sudo` algo que no debería, una comprobación de
descargas o de claves que se pueda saltar, un secreto expuesto en GitHub Actions...), **no lo publiques en un
issue**: repórtalo en privado desde la pestaña
**[Security → Report a vulnerability](https://github.com/george0884/linux-ultimate-tools/security)**. Solo lo ven
quien reporta y el mantenedor, y se arregla en una versión nueva antes de hacerlo público. Qué contar, qué cuenta
como problema de seguridad y qué versión recibe arreglos: [SECURITY.md](SECURITY.md).

Un error común (una opción que falla o no funciona en tu sistema) va en un
[issue](https://github.com/george0884/linux-ultimate-tools/issues) normal.

---

## 📸 Capturas

En la carpeta [**screenshots**](screenshots/) están las capturas de todos los menús: eliminar apps,
GPU, kernel, revertir, arranque y GRUB, red, energía, perfiles, deshacer, información del sistema,
Ubuntu Server, instalar un escritorio, auditoría de seguridad y crear un USB de instalación.

---

## ❓ Preguntas Frecuentes

**¿Funciona en mi sabor de Ubuntu?**

Sí: Ubuntu, Kubuntu, Xubuntu, Lubuntu, MATE, Budgie, Cinnamon, Unity, Studio, Edubuntu, Kylin y Server.
El banner muestra qué sabor y escritorio detectó. En distribuciones basadas en Ubuntu (Mint, Pop!_OS...)
funciona, pero está menos probado.

**¿Y en Debian, Arch, Manjaro o Fedora?**

Debian y sus derivadas tienen `debian-ultimate-tools.sh`, y Arch, Manjaro y EndeavourOS, `arch-ultimate-tools.sh`
(los dos en beta). En Fedora, openSUSE y otras sirven el menú de **arranque** (19: reparar y personalizar GRUB,
tarjeta de rescate, arranque de respaldo UEFI, reparación desde Live USB) y **descargar sistemas y crear un USB de instalación** (20).

**¿Qué pasa si elimino Snap?**

Se van Firefox y la tienda Snap. Al terminar, el script ofrece instalar **Firefox .deb del repositorio oficial de
Mozilla** (en Ubuntu `apt install firefox` solo instala el snap); también está en la opción 8. Snap se puede
reinstalar con la opción 11.

**¿Cómo vuelvo atrás?**

Para quitar ajustes o programas sueltos, usa la opción 12. Para volver del todo, la opción 13: reinstala el meta-paquete de tu sabor con todas sus apps y restaura Snap.

**¿Usaba la versión anterior, "Kubuntu Lite"?**

No hace falta hacer nada: la primera vez que ejecutes `ubuntu-ultimate-tools.sh`, pasa sola tu configuración
(entradas ocultas de GRUB, programas instalados, ajustes de RAM, DNS, etc.) a los nombres nuevos.

**¿Necesito reinstalar después de ejecutar el script?**

No es necesario, pero se recomienda reiniciar para aplicar todos los cambios correctamente.

---

## 🎨 Colores del script (opción T)

La opción **T) 🎨 Colores del script** del menú principal cambia los colores del script (no los de la terminal ni los
del escritorio). Cada tema se muestra con sus propios colores antes de elegirlo y queda guardado:

| Tema | Fondo, letra y matiz |
|---|---|
| Clásico | Los de siempre, con el fondo de tu terminal |
| Celeste y blanco 🇦🇷 | Fondo de la terminal, letra blanca, títulos celestes |
| Medianoche | Azul marino, gris claro y azul |
| Carbón y violeta | Gris carbón, blanco y violeta |
| Fósforo verde | Negro y verde, como los monitores de antes |
| Ámbar retro | Negro y ámbar |
| Rosa sobre ciruela | Ciruela, blanco y rosa |
| Papel | Fondo claro, letra negra y azul |
| Crema y naranja | Crema, gris oscuro y naranja |
| Alto contraste | Negro, blanco y colores fuertes en negrita |
| Sin colores | Solo negrita (también si la terminal pide `NO_COLOR`) |

Con **Personalizado** se arma la combinación en tres pasos: el **fondo** (el de la terminal, negro, gris carbón, azul
marino, ciruela, blanco papel o crema), la **letra** (automática, blanco, gris claro, celeste, verde fósforo, ámbar,
gris oscuro o negro) y el **matiz** de títulos y menús (celeste, azul, violeta, rosa, naranja, ámbar o verde). Si el
fondo y la letra casi no se distinguen, avisa antes de guardarlo. En todos los temas el verde, el amarillo y el rojo
siguen diciendo bien, cuidado y error. Son colores de 256, que muestran todas las terminales de hoy.

Arriba, al lado de la versión, se ve la **RAM en uso** del equipo (en verde, amarillo o rojo según cuánta queda) y la
que usa el script; se actualiza cada vez que se vuelve al menú.

## 🤝 Contribuciones

Las contribuciones son bienvenidas. Puedes:

1. Reportar errores en [Issues](https://github.com/george0884/linux-ultimate-tools/issues)
2. Sugerir nuevos programas para incluir en la lista opcional
3. Mejorar la documentación
4. Traducirlo a tu idioma: se hace con un solo archivo y sin saber programar ([TRANSLATING.md](TRANSLATING.md), en inglés)

### 🌐 Idiomas

El script está en español y también en **inglés**. Elige el idioma del sistema (si es uno que no está traducido, el
inglés); se cambia con la opción **L) 🌐 Idioma / Language** del menú principal, que queda guardada, o al abrirlo:

```bash
./ubuntu-ultimate-tools.sh --idioma en
```

Cada idioma es un archivo en `idiomas/` (`en.po` es el inglés) y `armar.sh` lo mete adentro de los scripts, que siguen
siendo un solo archivo. El inglés está completo: todas las opciones, submenús, listas de programas y mensajes.
Solo siguen en español los archivos que el script escribe en el sistema (como el reporte que se guarda en un
archivo o las reglas de auditoría). `bash idiomas.sh` pone al día los idiomas cuando cambian los textos, también
las descripciones de las listas de programas, escritorios, perfiles y DNS.

### 🧩 Cómo está organizado el código

Los tres scripts comparten mucho código (crear USB y Ventoy, GRUB, auditoría, red, energía...). Para no
editarlo tres veces, se guarda en piezas dentro de `partes/` y `armar.sh` las une:

```
partes/
  comun.sh  usb.sh  arranque.sh  auditoria.sh   ← compartidas por los tres
  apt.sh                                        ← compartida por Ubuntu y Debian
  ubuntu.sh  debian.sh  arch.sh                 ← lo propio de cada uno y el orden del script

bash armar.sh   →   ubuntu-ultimate-tools.sh   debian-ultimate-tools.sh   arch-ultimate-tools.sh
```

- **Para usarlo no cambia nada**: cada script sigue siendo un solo archivo completo, que se baja y se ejecuta igual.
- **Para cambiar algo**: edita la pieza en `partes/`, corre `bash armar.sh` y sube las piezas y los scripts.
  No edites los scripts finales a mano: la próxima vez que se armen, se pierde el cambio.
- **Versión**: está en `partes/comun.sh` (`UT_VERSION`) y se ve en la cabecera y con `--version`. Al subirla, agrega
  su entrada en [CHANGELOG.md](CHANGELOG.md); `armar.sh` no deja armar una versión sin su entrada.
- En cada PR, GitHub comprueba que los scripts coincidan con las piezas, la sintaxis y ShellCheck.

### 🌍 Orígenes externos

Todo lo que los scripts usan de afuera (repositorios apt y sus claves, descargas, páginas y APIs de donde sale la
última versión, código de GitHub) está en un solo archivo, [`origenes.conf`](origenes.conf):

```ini
[edge]
tipo    = apt
nombre  = Microsoft Edge
url     = https://packages.microsoft.com/repos/edge
suite   = stable
comp    = main
arq     = amd64
clave   = https://packages.microsoft.com/keys/microsoft.asc
huella  = BC528686B50D79E339D3721CEB3E94ADBE1229CF
```

- `armar.sh` lo mete en cada script como la tabla `ORIGEN` (solo los de esa distribución). En las piezas se usa
  `$(origen edge.url)` o `${ORIGEN[edge.url]}`; los `{nombre}` se completan al usarlo:
  `$(origen nvidia.url debian=13 version=1.1-1)`.
- Con **`huella`**, el script no agrega el repositorio si la clave bajada no es esa. Solo se escribe una huella
  comprobada en la página oficial del proyecto.
- **Revisarlo en tu PC**: `bash armar.sh --origenes`. Comprueba que cada dirección responda, que ninguna clave esté
  por vencer, que cada repositorio esté firmado con su clave y tenga lo que se usa, que las páginas sigan teniendo el enlace que buscan los scripts y
  si salió una versión más nueva de algo fijado. Opciones: `--distro debian`, `--enlaces` (los que solo se muestran
  en pantalla), `--isos` (las ISOs para crear USB), `--apt` (agrega de verdad cada repositorio y corre
  `apt-get update`, como root, para un contenedor de prueba).
- **Cada lunes lo revisa GitHub** ([`origenes.yml`](.github/workflows/origenes.yml)) en contenedores limpios de
  Ubuntu 22.04, 24.04 y 26.04, Debian 12 y 13 y Arch. Si algo se rompió abre un issue con el detalle, y lo cierra
  solo cuando vuelve a funcionar. También se corre en cada PR que toque los orígenes, y a mano desde **Actions →
  Revisar orígenes externos → Run workflow**.
- **Claves que vencen**: muchas claves de repositorios tienen fecha de vencimiento (la de Spotify, por ejemplo,
  vence cada tanto) y con una vencida `apt update` rechaza el repositorio. Por eso:
  - **En tu PC se renuevan solas**, uses o no el script para actualizar (Discover, el Centro de software o
    `sudo apt upgrade` también sirven): al agregar un repositorio de `origenes.conf`, el script instala un
    temporizador de systemd (`linux-ultimate-tools-claves.timer`) que una vez por día baja la clave, comprueba que
    tenga la huella fijada y, si cambió, la reemplaza. La dirección y la huella las lee de `origenes.conf` en
    GitHub, así que cuando un proyecto cambia de clave basta con fijar la nueva acá. La opción 1 lo corre también
    antes de `apt update`, y anota los repositorios que el script agregó con versiones anteriores. Nunca instala una
    clave cuya huella no esté fijada.
  - **GitHub avisa con tiempo**: la revisión de cada lunes mira la fecha de cada clave y, si alguna vence en los
    próximos 90 días o ya venció, abre el issue «Orígenes externos: claves por vencer». Se cierra solo cuando
    ninguna vence en ese plazo.
- **Versiones fijadas**: las de `origenes.conf` (como la llave del repositorio de NVIDIA) las vigila esa misma
  revisión, que avisa si salió una más nueva. Las de las acciones de GitHub las actualiza **Dependabot**
  ([`dependabot.yml`](.github/dependabot.yml)), con un PR cada lunes si hay versiones nuevas.

---

## 🔖 Versiones

Versión actual: **3.34.0** (2027-01-02). Todos los cambios, contados por versión, están en
[CHANGELOG.md](CHANGELOG.md). Para ver qué versión tienes: `./ubuntu-ultimate-tools.sh --version` (o el script de
tu distribución); también aparece en la cabecera del menú.

---

## 📄 Licencia

[GNU AGPL v3](LICENSE) (o posterior) © 2026 Oldtheone

Este proyecto está bajo la licencia **GNU AGPL v3** (o posterior). Ver el archivo [LICENSE](LICENSE).

En resumen: puedes usar, copiar, modificar y compartir los scripts libremente. Si distribuyes una
versión modificada, o la ofreces como servicio por red, debes publicar su código fuente bajo la
misma licencia AGPL v3.

### Aviso del primer uso

![Aviso del primer uso](screenshots/28-aviso-primer-uso.png)

La primera vez que se ejecuta, el script muestra un aviso **antes de pedir la contraseña o tocar nada**: la licencia,
que no tiene garantía, que **modifica el sistema** (y que casi todo se deshace con las opciones 12 y 13) y dónde están
los créditos. Si respondes que no, se cierra sin cambiar nada. Si respondes que sí, no vuelve a aparecer.

No es una condición para usar el programa: la AGPL permite ejecutarlo sin aceptar la licencia (sección 9), así que
el aviso solo confirma que entiendes lo que hace. Para servidores o tareas programadas, después de leerlo, agrega
`--entiendo`.

## 🙏 Créditos

El script instala software de muchos proyectos, cada uno con su propia licencia (algunos son
privativos, como Steam, Chrome, Discord, Spotify o los drivers de NVIDIA, y los instalas aceptando
sus condiciones). La lista completa con autores y licencias está en [CREDITOS.md](CREDITOS.md).

Las licencias del **SDK de Android** son de Google: el script te las muestra y las aceptas tú.

**Marcas:** este proyecto no está afiliado a Canonical, Debian, Arch Linux, Manjaro, KDE, Mozilla,
Brave, Google, Microsoft, Valve ni NVIDIA. Los nombres y logotipos son de sus dueños y se usan solo
para indicar compatibilidad.

---

<div align="center">

**👤 Autor:** Oldtheone – [george0884](https://github.com/george0884) · ✈️ Telegram: [@The_One_Ultimate_X](https://t.me/The_One_Ultimate_X)

**💬 Comunidad:** [grupo GNU/Linux en Telegram](https://t.me/GNULinuxGrupo), para preguntar, comentar o contar cómo te fue

🧉 Hecho en Argentina 🇦🇷 · Probá escribir `mate` en el menú principal

</div>

---

<div align="center">

⭐ ¿Te fueron útiles estos scripts? ¡Dale una estrella en GitHub!

</div>
