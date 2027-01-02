# Registro de cambios

Todas las versiones de **Linux Ultimate Tools** (antes Ubuntu Ultimate Tools y Kubuntu Transformer). Los números siguen
[Versionado Semántico](https://semver.org/lang/es/): **MAYOR** cuando cambia el alcance del proyecto o algo deja de
funcionar como antes, **MENOR** cuando se agregan opciones, **PARCHE** cuando solo se arreglan errores.

Los tres scripts (`ubuntu-`, `debian-` y `arch-ultimate-tools.sh`) comparten la misma versión. Para ver cuál tienes:

```bash
./ubuntu-ultimate-tools.sh --version
```

## Resumen

| Versión | Fecha | Hito | Cambios | Líneas agregadas | Líneas quitadas |
|---|---|---|---:|---:|---:|
| [3.34.0](#3340--2027-01-02) | 2027-01-02 | Colores del script y la RAM arriba | 4 | | |
| [3.33.0](#3330--2027-01-01) | 2027-01-01 | Todo el script en inglés | 7 | | |
| [3.32.1](#3321--2027-01-01) | 2027-01-01 | La demo de la web abre todos los submenús | 2 | | |
| [3.32.0](#3320--2027-01-01) | 2027-01-01 | Arranque y Sistemas y USB en inglés; la web en los buscadores | 5 | | |
| [3.31.0](#3310--2027-01-01) | 2027-01-01 | Actualizar y el aviso del primer uso en inglés; la web en inglés | 4 | | |
| [3.30.0](#3300--2027-01-01) | 2027-01-01 | En inglés y preparado para más idiomas; demo en la web | 5 | | |
| [3.29.2](#3292--2026-12-30) | 2026-12-30 | La actualización dice cuánto espacio liberó | 1 | | |
| [3.29.1](#3291--2026-12-28) | 2026-12-28 | La web del proyecto desde el script, y contacto por Telegram | 2 | | |
| [3.29.0](#3290--2026-12-28) | 2026-12-28 | Web del proyecto | 1 | | |
| [3.28.1](#3281--2026-12-25) | 2026-12-25 | Saludos de Navidad y Año Nuevo | 1 | | |
| [3.28.0](#3280--2026-12-25) | 2026-12-25 | Tails con su propio menú de instalación, y fuera de Ventoy | 3 | | |
| [3.27.0](#3270--2026-12-24) | 2026-12-24 | Tails: grabarlo en un USB y mantenerlo al día; «USB» en vez de «pendrive» | 4 | | |
| [3.26.0](#3260--2026-12-14) | 2026-12-14 | Tor, el servicio, y SeaMonkey verificado | 4 | | |
| [3.25.0](#3250--2026-12-13) | 2026-12-13 | Pantalla negra al arrancar: modo seguro de video y rescate del driver de NVIDIA | 2 | | |
| [3.24.0](#3240--2026-12-12) | 2026-12-12 | Backports y demás actualizaciones en Orígenes del software | 2 | | |
| [3.23.1](#3231--2026-12-12) | 2026-12-12 | La despedida se ve al abrirlo desde el menú de aplicaciones | 1 | | |
| [3.23.0](#3230--2026-12-12) | 2026-12-12 | Paquete de Arch: .pkg.tar.zst y PKGBUILD en cada versión | 1 | | |
| [3.22.0](#3220--2026-12-12) | 2026-12-12 | Despedida distinta cada vez e «Ir al repositorio» en el menú | 3 | | |
| [3.21.0](#3210--2026-12-11) | 2026-12-11 | Hecho en Argentina: firma, fechas patrias y mate escondido | 6 | | |
| [3.20.0](#3200--2026-12-11) | 2026-12-11 | Aviso de versión nueva también instalado como programa | 1 | | |
| [3.19.1](#3191--2026-12-10) | 2026-12-10 | Los kernels se instalan solo después de confirmar | 1 | | |
| [3.19.0](#3190--2026-12-10) | 2026-12-10 | Claves de repositorios que no vencen sin aviso | 2 | | |
| [3.18.1](#3181--2026-12-10) | 2026-12-10 | Ubuntu sin depender de Launchpad | 3 | | |
| [3.18.0](#3180--2026-12-09) | 2026-12-09 | Rescate del arranque desde Live, apt para Debian y actualización de lo instalado por fuera | 20 | | |
| [3.17.1](#3171--2026-12-09) | 2026-12-09 | Huellas fijadas de Mozilla, Brave y XanMod | 1 | | |
| [3.17.0](#3170--2026-12-09) | 2026-12-09 | Orígenes externos en un solo lugar, revisados cada semana | 6 | | |
| [3.16.0](#3160--2026-12-08) | 2026-12-08 | Menú de drivers de NVIDIA | 5 | | |
| [3.15.2](#3152--2026-12-08) | 2026-12-08 | Títulos legibles en terminales angostas (celular) | 1 | | |
| [3.15.1](#3151--2026-12-08) | 2026-12-08 | Se llama Linux Ultimate Tools en pantalla; se abre también con sh | 3 | | |
| [3.15.0](#3150--2026-12-08) | 2026-12-08 | SysMonitorPro en Información del sistema | 3 | | |
| [3.14.0](#3140--2026-12-07) | 2026-12-07 | Instalable como programa: paquetes para PPA y AUR | 4 | | |
| [3.13.2](#3132--2026-12-06) | 2026-12-06 | Avance visible al instalar desde Flathub | 1 | | |
| [3.13.1](#3131--2026-12-06) | 2026-12-06 | Tecla del menú de arranque según la marca de la placa | 2 | | |
| [3.13.0](#3130--2026-12-06) | 2026-12-06 | Orígenes del software | 2 | | |
| [3.12.2](#3122--2026-11-30) | 2026-11-30 | Windows solo se descarga; sin Ventoy en la descarga | 2 | | |
| [3.12.1](#3121--2026-11-30) | 2026-11-30 | Windows en las opciones 1 y 3, con Ventoy | 1 | | |
| [3.12.0](#3120--2026-11-30) | 2026-11-30 | Windows 11 y 10 para Ventoy | 1 | | |
| [3.11.5](#3115--2026-11-30) | 2026-11-30 | Vista previa de KDE neon | 2 | | |
| [3.11.4](#3114--2026-11-30) | 2026-11-30 | Espejo sin borrar listas y subida de KDE neon | 3 | | |
| [3.11.3](#3113--2026-11-29) | 2026-11-29 | KDE neon: apt full-upgrade, como su documentación | 2 | | |
| [3.11.2](#3112--2026-11-29) | 2026-11-29 | Servidores de Ubuntu que no responden | 3 | | |
| [3.11.1](#3111--2026-11-29) | 2026-11-29 | Subir de versión en KDE neon | 2 | | |
| [3.11.0](#3110--2026-11-29) | 2026-11-29 | Menús numerados en orden | 4 | | |
| [3.10.0](#3100--2026-11-29) | 2026-11-29 | Subir de versión | 1 | | |
| [3.9.0](#390--2026-11-29) | 2026-11-29 | Limpiar el menú de arranque de la BIOS (F8) | 1 | | |
| [3.8.0](#380--2026-11-29) | 2026-11-29 | Apps que se quitan del todo, Telegram y menú en orden | 5 | | |
| [3.7.0](#370--2026-11-28) | 2026-11-28 | Kernels sin fallas también en Debian y Arch | 4 | | |
| [3.6.5](#365--2026-11-28) | 2026-11-28 | htop en las vistas rápidas | 1 | | |
| [3.6.4](#364--2026-11-28) | 2026-11-28 | Adaptar los paquetes del kernel antes de instalar | 2 | | |
| [3.6.3](#363--2026-11-28) | 2026-11-28 | Kernels de kernel.org en Ubuntu 24.04 | 1 | | |
| [3.6.2](#362--2026-11-28) | 2026-11-28 | Comprobación de apt sin sudo | 1 | | |
| [3.6.1](#361--2026-11-28) | 2026-11-28 | Kernel dañado y barra de avance | 2 | | |
| [3.6.0](#360--2026-11-28) | 2026-11-28 | Instalar kernels resolviendo las fallas | 3 | | |
| [3.5.9](#359--2026-11-28) | 2026-11-28 | Reparar apt con dependencias rotas | 2 | | |
| [3.5.8](#358--2026-11-28) | 2026-11-28 | Si falla un kernel, vuelve solo al de antes | 3 | | |
| [3.5.7](#357--2026-11-28) | 2026-11-28 | Kernel de kernel.org sin dejar apt trabado | 4 | | |
| [3.5.6](#356--2026-11-28) | 2026-11-28 | Snap: qué hay antes de eliminar | 3 | | |
| [3.5.5](#355--2026-11-28) | 2026-11-28 | Kernel de kernel.org más a la vista | 1 | | |
| [3.5.4](#354--2026-11-28) | 2026-11-28 | KDE neon: respaldo con apt | 2 | | |
| [3.5.3](#353--2026-11-28) | 2026-11-28 | Actualizar copias de git | 1 | | |
| [3.5.2](#352--2026-11-28) | 2026-11-28 | KDE neon y actualización sin caché | 2 | | |
| [3.5.1](#351--2026-11-28) | 2026-11-28 | Actualizar KDE neon | 2 | | |
| [3.5.0](#350--2026-11-28) | 2026-11-28 | Kernel de kernel.org | 4 | | |
| [3.4.0](#340--2026-11-27) | 2026-11-27 | Quitar periféricos y actualización al iniciar | 8 | | |
| [3.3.0](#330--2026-11-27) | 2026-11-27 | Pruebas y reinstalar controladores | 8 | | |
| [3.2.0](#320--2026-11-27) | 2026-11-27 | Temas, periféricos y versionado | 7 | 3.025 | 284 |
| [3.1.0](#310--2026-11-26) | 2026-11-26 | Descargar sistemas, Ventoy y código en piezas | 14 | 24.386 | 727 |
| [3.0.0](#300--2026-11-24) | 2026-11-24 | Linux Ultimate Tools | 20 | 5.932 | 692 |
| [2.1.0](#210--2026-11-20) | 2026-11-20 | Debian y Arch (beta) | 8 | 15.431 | 710 |
| [2.0.0](#200--2026-11-15) | 2026-11-15 | Ubuntu Ultimate Tools | 10 | 3.898 | 648 |
| [1.1.0](#110--2026-11-09) | 2026-11-09 | Menú de arranque | 8 | 1.146 | 133 |
| [1.0.0](#100--2026-11-01) | 2026-11-01 | Primera versión completa (Kubuntu) | 8 | 3.065 | 590 |
| [0.1.0](#010--2026-05-22) | 2026-05-22 | Kubuntu Transformer | 8 | 2.270 | 0 |
| **Total** | | | **250** | **59.153** | **3.784** |

Hoy: **3 scripts** (Ubuntu, Debian y Arch), **23 opciones** en el menú principal, más de **40 sistemas** para descargar y
el código en **8 piezas** (`partes/`) que `armar.sh` une.

## Sin publicar

Lo que ya está en `main` y va a salir en la próxima versión (se prueba con `git pull`).

## [3.34.0] — 2027-01-02

**Colores del script y la RAM arriba.**

4 cambios

- **Colores del script** (opción **T** del menú principal, en Ubuntu, Debian y Arch): 11 temas armados (Clásico,
  Celeste y blanco 🇦🇷, Medianoche, Carbón y violeta, Fósforo verde, Ámbar retro, Rosa sobre ciruela, Papel, Crema y
  naranja, Alto contraste y Sin colores), cada uno mostrado con sus propios colores, y uno **personalizado** en tres
  pasos: fondo, letra y matiz de títulos y menús. Avisa si la letra casi no se lee sobre el fondo elegido. Queda
  guardado, y el verde, el amarillo y el rojo siguen diciendo bien, cuidado y error. Cambia solo el script, no la
  terminal ni el escritorio. Con `NO_COLOR` en la terminal sale sin colores.
- **La RAM arriba**, al lado de la versión, como en Plaython: la que está en uso en el equipo (verde, amarillo o rojo
  según cuánta queda) y la que usa el script. Se actualiza cada vez que se vuelve al menú, y si la ventana es angosta
  pasa a la línea de abajo.
- **La demo de la web tiene la opción T**: se elige un tema (o se arma uno) y la terminal de la demo cambia de colores.
- Los grises de las opciones que no aplican y de la firma usan los colores del tema, y con un tema de fondo la
  pantalla se limpia con ese fondo; al salir, la terminal vuelve a sus colores.

## [3.33.0] — 2027-01-01

**Todo el script en inglés.**

7 cambios

- **Última parte de la traducción al inglés** (Ubuntu, Debian y Arch): ahora está todo. Las 25 opciones del menú
  principal con todos sus submenús (orígenes del software, drivers, kernel, software opcional y escritorios,
  perfiles automáticos, red, energía, optimizaciones, deshacer, información del sistema, periféricos, Snap...),
  las guías (rescate de GRUB paso a paso, compilar APK, Flatpak y Docker, tarjeta de rescate), los avisos y
  errores, la ayuda (`--ayuda`) y los mensajes del arranque (sudo, Live USB). Son 2.617 textos nuevos; el archivo
  del inglés tiene 3.526. En español todo se ve igual que antes.
- **Las listas de programas también se traducen**: las descripciones del software opcional, de «Eliminar
  aplicaciones», de los escritorios, los perfiles (y sus pasos), los proveedores de DNS y los sistemas para
  descargar en «SISTEMAS Y USB». Se arman en español y se traducen al mostrarlas. También las listas con casillas
  («SISTEMA», «Aceptar», «Cancelar» y la ayuda de las teclas).
- **El informe de información del sistema sale en el idioma elegido**, y al guardarlo para compartir se siguen
  ocultando la red Wi-Fi, el usuario y el nombre del equipo también en inglés.
- **Los perfiles automáticos aceptan «yes»** al confirmar, como el resto de las preguntas.
- **Arreglo en la tarjeta de rescate del arranque**: decía «… o 19 -> 3 (reparación completa)» con un número viejo
  del menú. Ahora usa el número real de la opción de arranque en cada distribución.
- **Para traducir a otro idioma**, `bash idiomas.sh` junta ahora también las descripciones de las listas, y la guía
  ([TRANSLATING.md](TRANSLATING.md)) explica los `%-12s` que alinean columnas.
- **La demo de la web, toda en inglés** en la página inglesa: el menú principal, las 24 opciones que se abren y los
  submenús de segundo nivel.

## [3.32.1] — 2027-01-01

**La demo de la web abre todos los submenús.**

2 cambios

- **La demo de la web muestra todas las opciones**: antes 12 opciones del menú principal (como el 8, el software
  opcional) salían con un candado y no se podían ver. Ahora las 25 abren su pantalla real, y 34 submenús de segundo
  nivel también (por ejemplo Sistemas y USB → Ventoy, Arranque → las guías, Kernel → los oficiales o los perfiles
  automáticos). En las listas se marcan y desmarcan programas escribiendo los números o tocándolos, y las preguntas
  se responden con s/n (o tocando el botón); con 0 se vuelve al menú anterior. Sigue sin ejecutarse nada.
- **En «Deshacer» (opción 12 → 1), los números de los otros menús estaban viejos** («kernel (14), distribución
  original (11), Snap (9)...», de cuando el menú tenía menos opciones). Ahora se calculan solos con el menú de cada
  distribución (en Ubuntu: kernel 16, distribución original 13, Snap 11, accesos directos 7, red 18 y energía 20).

## [3.32.0] — 2027-01-01

**Arranque y Sistemas y USB en inglés; la web aparece en los buscadores.**

5 cambios

- **Tercera parte de la traducción al inglés** (Ubuntu, Debian y Arch): todo el menú de arranque (GRUB y EFI:
  diagnóstico, reparaciones, sistema por defecto, orden UEFI, arranque detallado, tarjeta de rescate, arranque de
  respaldo y video) y todo el de sistemas y USB (descargar y grabar ISOs, Ventoy y Tails). Son 909 textos.
  Con el script en inglés, grabar un USB se confirma escribiendo «ERASE» (en español sigue siendo «BORRAR») y las
  guías de Tails abren su versión en inglés.
- **La web aparece en Google y otros buscadores**: ahora tiene `sitemap.xml` con las dos páginas (español e inglés)
  y cada una dice cuál es su dirección principal. Con la web nueva publicada, Google la encuentra solo; para que
  sea más rápido se puede enviar el sitemap desde Google Search Console (es gratis).
- **La demo de la web muestra Sistemas y USB en inglés** en la página inglesa.
- **Arreglo en el menú de arranque**: en una PC que arranca en modo BIOS y sin GRUB, la opción 4 decía que el
  equipo arrancaba en modo UEFI. Ahora explica el motivo real.
- **La tecla del menú de arranque** («F12 en tu notebook Lenovo», «F8, F11 o F12 según tu placa») también sale en
  inglés.

## [3.31.0] — 2027-01-01

**Actualizar y el aviso del primer uso en inglés; la web en inglés.**

4 cambios

- **Segunda parte de la traducción al inglés** (Ubuntu, Debian y Arch): el aviso del primer uso, la búsqueda de
  versiones nuevas al abrirse, toda la opción 1 (actualizar paquetes, subir de versión y la limpieza) y lo que se ve
  en todos los menús: «Presiona Enter para continuar», las preguntas sí/no, los errores y la barra de progreso.
  También «sin escritorio» y «modo arranque» en la cabecera. Son 292 textos; las preguntas aceptan «y» además de «s».
- **La web en inglés** (george0884.github.io/linux-ultimate-tools/en/): toda la página traducida, con **ES / EN**
  arriba para pasar de una a otra, como en Plaython. La demo arranca en inglés y el menú de actualizar ya sale en
  inglés.
- **Los títulos en recuadro quedan centrados** aunque el texto cambie de largo con el idioma, y el borde no se
  corre con los emoji ni cuando el idioma del sistema no está instalado.
- **En el menú de actualizar, «⬆️ Subir de versión» alineado** con la otra opción.

## [3.30.0] — 2027-01-01

**En inglés y preparado para más idiomas; demo en la web.**

5 cambios

- **Idiomas** (Ubuntu, Debian y Arch): el script sale en el idioma del sistema, español o **inglés** (con el sistema
  en un idioma sin traducción, en inglés; sin idioma, como en servidores, en español). Se cambia con la opción nueva
  **L) 🌐 Idioma / Language** del menú principal, que queda guardada, o al abrirlo con `--idioma en` (también
  `--lang en`). Por ahora están traducidos el menú principal, la cabecera, las fechas especiales, la despedida y
  `--version`; lo demás llega en las próximas versiones y mientras tanto se ve en español.
- **Cualquiera puede traducirlo**: cada idioma es un archivo en `idiomas/` que `armar.sh` mete adentro de los scripts
  (siguen siendo un solo archivo). `bash idiomas.sh` saca los textos del código y pone al día los idiomas, y
  [TRANSLATING.md](TRANSLATING.md) explica cómo sumar uno con Poedit o un editor de texto, sin saber programar.
- **Demo en la web**: la sección nueva «Pruébalo sin instalar» muestra el menú en una terminal que responde: se
  escribe el número o se toca la opción, se entra a los submenús, se cambia el idioma con **L** y se sale con **0**.
  Son las pantallas reales del script; los datos del equipo son de ejemplo y no se ejecuta nada. En el README, arriba,
  los enlaces a la web con la demo, instalar, descargas, cambios y traducir, como en los demás proyectos.
- **La opción 2 del menú principal queda alineada con las demás** (Ubuntu): después del emoji 🗂️ había un espacio de
  más y en muchas terminales el texto quedaba corrido. Lo mismo en «⬆️ Subir de versión» (opción 1).
- **© 2026 Oldtheone** en los scripts (también en `--version`), el README, la web, la página de manual y el paquete.

## [3.29.2] — 2026-12-30

**La actualización dice cuánto espacio liberó.**

1 cambio

- **Cuánto se liberó, en cada paso de limpieza de la actualización** (opción 1): al terminar «Eliminando paquetes
  huérfanos» y «Limpiando caché de paquetes» aparece, por ejemplo, «✓ Se liberaron 245,3 MiB», en KiB, MiB o GiB
  según lo que se borró. Si no se borró nada, no se muestra. Los huérfanos se cuentan por lo que ocupaban instalados
  (solo los que de verdad se quitaron) y la caché por lo que pesaban los paquetes guardados. En Ubuntu, Debian y Arch
  (en Arch también al quitar huérfanos desde otras opciones).

## [3.29.1] — 2026-12-28

**La web del proyecto desde el script, y contacto por Telegram.**

2 cambios

- **La web del proyecto, también desde el script**: la opción «Ir al repositorio» del menú principal ahora es
  «🌐 Web del proyecto y repositorio»: abre la web en el navegador y muestra también el repositorio y el grupo de
  Telegram (sin escritorio, los enlaces y un código QR de la web para el celular). La web aparece además en
  `--version`, en `man linux-ultimate-tools` y como página del paquete (`apt show linux-ultimate-tools`).
- **Contacto por Telegram** en la web y en el README: el perfil del autor
  ([@The_One_Ultimate_X](https://t.me/The_One_Ultimate_X)) y el [grupo GNU/Linux](https://t.me/GNULinuxGrupo) para
  preguntar, comentar o contar cómo te fue.

## [3.29.0] — 2026-12-28

**Web del proyecto.**

1 cambio

- **Linux Ultimate Tools tiene su web**: https://george0884.github.io/linux-ultimate-tools, con qué hace, capturas
  reales y los comandos para instalarlo en Ubuntu, Debian y Arch (o probarlo sin instalar), listos para copiar. La
  versión, la fecha y la huella de la clave se ponen solas en cada versión. Con transiciones suaves (quietas si el
  sistema pide menos movimiento) y el mate escondido: al tocar el 🧉 del pie se calienta el agua como en el script, y
  a veces se hierve. Vive en la misma dirección que el repositorio apt, que no cambia: la clave, el `.sources`, el
  paquete y sus índices salen igual que antes, y GitHub sigue probando la instalación en Debian 12 y 13 y Ubuntu
  22.04, 24.04 y 26.04 limpios antes de publicar.

## [3.28.1] — 2026-12-25

**Saludos de Navidad y Año Nuevo.**

1 cambio

- **Saludos de Navidad y Año Nuevo, todos los años y para todo el mundo**: en la cabecera, «¡Feliz Nochebuena!»
  (24/12), «¡Feliz Navidad!» (25/12), «¡Feliz fin de año! Que el 2027 venga con todo» (31/12) y «¡Feliz Año
  Nuevo 2027!» (1/1), y la despedida al salir también saluda. El año se calcula solo y la fecha sale de la **zona
  horaria del equipo**: el saludo cambia a la medianoche de cada uno.

## [3.28.0] — 2026-12-25

**Tails con su propio menú de instalación, y fuera de Ventoy.**

3 cambios

- **La opción 6 de Sistemas y USB ahora es el menú de Tails**, con su propio proceso: **1) Instalar Tails en un
  USB** (descarga oficial verificada con la firma de Tails, grabación y primeros pasos), **2) ver si tu USB con
  Tails está al día y actualizarlo**, y **3) descargar la ISO** para una máquina virtual o un DVD. Explica antes
  qué es Tails y qué necesita: un USB solo para él, de 8 GB o más.
- **Tails ya no aparece en la lista de Ventoy.** Tails no lo admite (puede no arrancar, o arrancar sin
  Almacenamiento Persistente ni actualizaciones): si igual intentas copiar su imagen, el script lo explica con el
  enlace a la guía oficial y te manda a 6 → 1.
- **Arreglo: el USB con Tails no se detectaba** en sistemas con `util-linux` 2.39 o más nuevo (como Ubuntu
  24.04): la consulta a `lsblk` usaba dos formatos de salida a la vez, que esas versiones rechazan. Ahora además,
  si udev no tiene el nombre de la partición, lo lee del propio disco con `blkid`, y si no se puede montar la
  partición de Tails, lee la versión con `mtools`. Probado con un USB grabado de verdad.

## [3.27.0] — 2026-12-24

**Tails: grabarlo en un USB y mantenerlo al día; «USB» en vez de «pendrive».**

4 cambios

- **Tails en Descargar sistemas y crear USB**, en un grupo nuevo, «Privacidad y anonimato»: la imagen para USB
  (`.img`) o la ISO para una máquina virtual o un DVD. Se baja de la API oficial de Tails y se comprueba con su
  SHA-256 y además con la **firma GPG de Tails** (la huella de su llave queda fijada en `origenes.conf`). Pide un
  USB de 8 GB o más y, al terminar, explica los primeros pasos (el Almacenamiento Persistente, las
  actualizaciones). Ventoy no lo agrega: Tails advierte que dentro de Ventoy no funciona bien.
- **Nueva opción 6 en Crear USB: Tails, ver si tu USB está al día y actualizarlo.** Detecta el USB con
  Tails, lee qué versión tiene y la compara con la última. Si Tails pide actualizar a mano (o la automática
  falló), sigue el camino oficial: graba un Tails «intermedio» en **otro** USB (el tuyo no aparece en la
  lista, así no se borra por error) y explica cómo actualizar con **Tails Cloner** sin perder el Almacenamiento
  Persistente. Al grabar cualquier sistema sobre un USB que tiene Tails con Almacenamiento Persistente, avisa
  en rojo que esos datos cifrados se pierden.
- **El control semanal de orígenes revisa también las llaves de las descargas firmadas** (por ahora, Tails), no
  solo las de los repositorios apt: que tengan la huella fijada y avise antes de que venzan.
- **«USB» en vez de «pendrive»** en los tres scripts, el README y los créditos, una palabra que se entiende en
  todos los países. Y la opción del menú principal ahora dice lo que incluye: **«Sistemas y USB: descargar ISOs,
  crear USB de instalación, Ventoy y Tails»**.

## [3.26.0] — 2026-12-14

**Tor, el servicio, y SeaMonkey verificado.**

4 cambios

- **Nuevo en Software opcional: Tor, el servicio** («little-t tor»), junto a Tor Browser: la conexión a la red Tor
  para otros programas, sin navegador. Queda corriendo y se usa por SOCKS5 en `127.0.0.1:9050`. En Ubuntu y Debian
  viene del **repositorio oficial de Tor Project** (`deb.torproject.org`), el que recomiendan porque el de las
  distribuciones suele ir atrasado: su clave se comprueba con la huella fijada en `origenes.conf` y se renueva sola
  como las demás. Si Tor Project no tiene tu versión o tu arquitectura (solo publica amd64 y arm64), se usa el
  `tor` de tu distribución. En Arch, el de los repositorios oficiales. Al quitarlo (Deshacer → 1) se va también
  su repositorio.
- **SeaMonkey se verifica de verdad**: publica sus sumas en `SHA512SUMS.txt` (con otro formato), y el script las
  buscaba como `SHA512SUMS`, así que nunca las encontraba y preguntaba si instalar sin verificar. Ahora la
  descarga (en castellano) se comprueba con la suma oficial SHA-512.
- **Arreglo**: leer un dato que no está en `/etc/os-release` (por ejemplo `UBUNTU_CODENAME` en Debian) mostraba
  un error de variable sin definir.
- **Crear USB: Linux Mint y LMDE se buscan en un mirror que no se corta.** El que se usaba
  (`mirrors.kernel.org`) cortaba muchas conexiones o tardaba, y entonces Mint, Mint Xfce, Mint MATE o LMDE
  salían como «no se encontró la ISO o su suma oficial». Ahora se usa `mirror.rackspace.com`, de la lista oficial
  de mirrors de Linux Mint (las mismas ISOs y sumas). Además, cada consulta de la búsqueda de ISOs se reintenta
  hasta 3 veces si se corta la red (un archivo que no existe no se reintenta, así no se demora).

## [3.25.0] — 2026-12-13

**Pantalla negra al arrancar: modo seguro de video y rescate del driver de NVIDIA.**

2 cambios

- **Nueva opción del menú de arranque: 18) Video** (pantalla negra o trabada al arrancar, lo típico con NVIDIA
  después de actualizar el kernel). Funciona en todas las distribuciones del menú de arranque (Ubuntu, Debian,
  Arch, Manjaro, Fedora y openSUSE) y **también desde un Live USB**: entra al sistema del disco y lo arregla ahí,
  sin que tenga que arrancar.
  - **Modo seguro de video (`nomodeset`)**: arranca con video básico para poder entrar y arreglar el driver. Se
    quita desde la misma opción. También está en Personalizar menú → Parámetros del kernel (9 → 5 → 4).
  - **Recompilar el driver de NVIDIA** para cada kernel instalado (`akmods` en Fedora, DKMS en las demás). Avisa
    si a un kernel le faltan los headers, o si el driver viene ya armado para el kernel (Ubuntu, `nvidia-open` de
    Arch) y qué hacer en ese caso.
  - **Quitar el driver de NVIDIA** y volver al driver libre (nouveau): quita sus paquetes (no el firmware que usa
    nouveau), apaga los bloqueos de nouveau de `/etc/modprobe.d` (los renombra), saca los parámetros que dejó
    (`rd.driver.blacklist=nouveau`, `nvidia-drm.modeset=1`...) y rearma el initramfs.
- **Arreglo en el README**: desde un Live USB la reparación es la opción 12, no la 10.

## [3.24.0] — 2026-12-12

**Backports y demás actualizaciones en Orígenes del software.**

2 cambios

- **Orígenes del software (opción 2) muestra las actualizaciones**, como la pestaña «Actualizaciones» de la ventana
  de Ubuntu: la de seguridad (siempre activa), las recomendadas (`-updates`), **backports** (`-backports`, versiones
  más nuevas de algunos programas) y las que están en pruebas (`-proposed`, con advertencia). Se prenden y apagan
  con 6, 7 y 8, y se guardan con 10 igual que el resto: comprueba que existan en el servidor, muestra el cambio y
  guarda una copia. El servidor pasa a la 9, Guardar a la 10 y Volver atrás a la 12.
- **Instalar desde backports (opción 2 → 11)**: con backports activo, muestra lo que tienes instalado que tiene una
  versión más nueva ahí (de cuál a cuál) y, si aceptas, lo instala. Después se sigue actualizando desde backports.

## [3.23.1] — 2026-12-12

**La despedida se ve al abrirlo desde el menú de aplicaciones.**

1 cambio

- **Abierto desde el menú de aplicaciones, la ventana ya no se cierra de golpe al salir con 0**: la despedida queda
  a la vista unos segundos («La ventana se cierra sola en unos segundos») y Enter la cierra antes. En la terminal
  sigue saliendo directo, como siempre. El acceso del menú ahora abre `linux-ultimate-tools --desde-menu`; llega
  con la actualización del paquete (apt, PPA, Arch o `make install`).

## [3.23.0] — 2026-12-12

**Paquete de Arch: .pkg.tar.zst y PKGBUILD en cada versión.**

1 cambio

- **Linux Ultimate Tools como paquete de Arch** (y Manjaro, EndeavourOS, CachyOS...). Cada Release trae el paquete
  ya armado (`linux-ultimate-tools-X.Y.Z-1-any.pkg.tar.zst`, se instala con `sudo pacman -U`) y su **PKGBUILD**,
  para armarlo uno mismo con `makepkg -si`, como con el AUR. Queda en el menú de aplicaciones, con
  `man linux-ultimate-tools`, y se quita con `sudo pacman -R linux-ultimate-tools`. Lo arma «Publicar versión» en
  un Arch limpio y lo instala en otro para probarlo antes de publicarlo. Como no viene de un repositorio,
  `pacman -Syu` no lo actualiza: al abrirse avisa si hay una versión nueva y muestra los comandos para instalarla.
  El README tiene los pasos en «Arch y derivadas».

## [3.22.0] — 2026-12-12

**Despedida distinta cada vez e «Ir al repositorio» en el menú.**

3 cambios

- **La despedida al salir con 0 cambia cada vez**: una frase al azar («¡Nos vemos! Que la PC te ande joya», «¡Listo!
  Andá a cebarte unos mates, que la compu quedó al día»...) y el pedido de la ⭐. Ya no repite «Hecho en Argentina»,
  que está justo arriba, al pie del menú. El menú de arranque (en las distribuciones que no son la del script)
  también se despide así.
- **Nueva opción «🌐 Ir al repositorio»**, antes de Apagar (25 en Ubuntu, 21 en Debian y Arch): abre la página del
  proyecto en el navegador. Sin escritorio (por SSH o en un servidor) muestra el enlace y, si está `qrencode`, un
  código QR para abrirlo desde el celular. **Apagar / Reiniciar pasa a ser la 25 (Ubuntu) y la 21 (Debian y Arch).**
- **Arreglo: en el menú de arranque de Ubuntu (en otras distribuciones) los números del menú completo apuntaban a
  la opción anterior** (21, 22 y 23 en vez de 22, 23 y 24). Ahora salen de la lista del menú y no se desordenan.

## [3.21.0] — 2026-12-11

**Hecho en Argentina: firma del creador, fechas patrias y un mate escondido.**

6 cambios

- **Firma del creador en el script**: al pie del menú principal («🧉 Hecho en Argentina por Oldtheone»), en
  `--version`, en la despedida al salir con 0 y en la cabecera de cada script (autor, repositorio y licencia; la
  cabecera vieja decía «Versión 7.0» y «0.1 BETA», que ya no correspondían). La página de manual tiene su sección
  **AUTOR**.
- **Fechas especiales en la cabecera**: el **9 de Julio** (Día de la Independencia), el **2 de Abril** (veteranos
  y caídos en Malvinas), el **30 de noviembre** (Día Nacional del Mate) y el **Día del Programador** (día 256 del
  año) los ve todo el mundo. Las demás fechas patrias (25 de Mayo, Güemes, Día de la Bandera, San Martín, Día de la
  Soberanía) y el 24 de Marzo (Memoria, Verdad y Justicia), solo con la PC en hora de Argentina. Las fechas de
  memoria van sin «feliz» ni humor.
- **El mate escondido**: escribiendo `mate` (o 🧉) en el menú principal, el script calienta el agua y ceba un mate,
  con una frase al azar («¡Guarda que no se hierva el agua!»). A veces el agua se pasa de 80° y el mate se lava.
  También prende o apaga el **tono criollo**: algunos mensajes de éxito suman un «¡Quedó joya!» y las
  actualizaciones largas un «🧉 Mientras tanto, cebate un mate». Nunca cambia las advertencias ni las preguntas, y
  en el modo automático de los perfiles queda apagado.
- **`--version` mostraba una fecha vieja**: de la 3.18.1 a la 3.20.0 decía 2026-12-09. Ahora `bash armar.sh`
  comprueba que la fecha de la versión sea la de su entrada en el CHANGELOG.
- **Política de seguridad (`SECURITY.md`)**: cómo reportar en privado un problema de seguridad (pestaña
  *Security → Report a vulnerability*, sin publicarlo en un issue), qué cuenta como tal, qué versión recibe arreglos
  y qué pasa después. En el README, dentro de «Seguridad», el apartado «Reportar un problema de seguridad».
- **Revisión de los scripts con permisos mínimos**: el workflow `revisar.yml` (ShellCheck y comprobación de los
  scripts en cada PR) ahora declara que solo lee el repositorio, como los demás. Lo marcó CodeQL: sin eso, GitHub
  le da al token los permisos por defecto, que pueden incluir escribir.

## [3.20.0] — 2026-12-11

**Aviso de versión nueva también instalado como programa.**

1 cambio

- **Instalado con apt o con `make install`, ahora avisa al abrirse si hay una versión nueva** y cómo actualizar.
  Antes no decía nada: el script suelto y la copia de `git clone` se actualizaban solos, pero como programa
  dependía de que la persona corriera `apt upgrade` o `git pull && sudo make install` por su cuenta. En Arch
  (`make install`) nunca se enteraba, y con el PPA trabado apt decía que estaba al día. Ahora, según cómo se
  instaló:
  - **Repositorio apt de GitHub**: el comando de `apt` para actualizar (o Discover / el Centro de software).
  - **PPA de Launchpad**: si ya tiene la versión nueva, lo mismo; si está atrasado, lo dice y muestra los comandos
    para pasarse al repositorio de GitHub.
  - **`make install`**: `git pull && sudo make install` en la carpeta de `git clone`.
  - La versión nueva es la del último Release de GitHub (la publicada). Solo avisa, no cambia nada; sin internet
    no dice nada.

## [3.19.1] — 2026-12-10

**Los kernels se instalan solo después de confirmar.**

1 cambio

- **Cambiar de kernel ahora pregunta antes de instalar**, con un resumen de lo que va a pasar. Antes, al elegir un
  kernel del menú, se instalaba enseguida y, en el caso del oficial, también se quitaban otros kernels sin avisar.
  - **Ubuntu**: oficial **LTS / GA, HWE o versión específica** (firmado por Ubuntu, funciona con Secure Boot), el de
    **Livepatch**, **Liquorix** y **XanMod**. El resumen dice qué kernel entra, si está firmado, qué kernels de
    terceros y qué línea oficial (LTS/HWE) se quitan, y cómo queda GRUB. El de kernel.org ya preguntaba.
  - **Debian**: **oficial** (firmado por Debian), **backports** (también cuando el repositorio ya estaba activo),
    **Liquorix** y **XanMod**.
  - **Arch**: `linux`, `linux-lts` y `linux-zen`, y en **Manjaro** el elegido de la lista. Si Secure Boot está
    activado, avisa que esos kernels no vienen firmados (arrancan solo si los firmas, por ejemplo con `sbctl`).
  - Con **0** o **n** se vuelve al menú sin cambiar nada.

## [3.19.0] — 2026-12-10

**Claves de repositorios que no vencen sin aviso.**

2 cambios

- **Las claves de los repositorios externos se renuevan solas** (Ubuntu y Debian): Spotify, Brave, Edge, Firefox de
  Mozilla, XanMod y Liquorix. Con una clave vencida, `apt update` rechaza el repositorio y el programa deja de
  actualizarse; la de Spotify, por ejemplo, vence el 14 de febrero de 2027. Al agregar uno de esos repositorios, el
  script instala un temporizador de systemd (`linux-ultimate-tools-claves.timer`) que cada día baja la clave,
  comprueba que tenga la huella fijada y, si cambió, la reemplaza: funciona aunque se actualice con Discover, el
  Centro de software o `apt`, sin pasar por el script. La dirección y la huella las lee de `origenes.conf` en
  GitHub, así una clave nueva llega sola en cuanto se fija ahí. La opción 1 lo corre también antes de `apt update`
  y anota los repositorios agregados con versiones anteriores. Nunca instala una clave con otra huella, y se quita
  solo cuando ya no queda ninguno de esos repositorios (o con `sudo linux-ultimate-tools-claves --quitar`).
- **GitHub avisa antes de que venza una clave**: la revisión de cada lunes mira la fecha de vencimiento de cada
  clave de `origenes.conf` y, si alguna vence en los próximos 90 días o ya venció, abre el issue «Orígenes
  externos: claves por vencer» (aparte del de fallas). Dependabot no sirve para esto: solo vigila las acciones de
  GitHub.

## [3.18.1] — 2026-12-10

**Ubuntu sin depender de Launchpad.**

3 cambios

- **`subir-ppa.sh` con varias claves GPG**: si el correo de git no tiene clave, muestra las claves de la PC y se
  elige con un número (antes había que escribir `DEBEMAIL="..."`). La clave del repositorio apt de Debian no se
  ofrece (no es la de Launchpad): si queda una sola, la usa directo.
- **Ubuntu sin depender de Launchpad**: el repositorio apt de GitHub (el de Debian) sirve también en Ubuntu, y ahora
  GitHub lo prueba en Ubuntu 22.04, 24.04 y 26.04 limpios antes de publicarlo. En el README pasa a ser la forma
  recomendada en Ubuntu (tiene cada versión apenas sale); el PPA queda como opción, avisando que puede estar atrasado.
- **README: sección «Desinstalar»** con los comandos para el repositorio apt de GitHub, el PPA, `make install` y el
  script sin instalar.

## [3.18.0] — 2026-12-09

**Rescate del arranque desde un Live USB, repositorio apt para Debian y actualización de lo instalado por fuera.**

20 cambios

- **Repositorio apt para Debian** en GitHub Pages (`george0884.github.io/linux-ultimate-tools`): el paquete
  `linux-ultimate-tools` se instala y se actualiza con apt, como el PPA en Ubuntu. GitHub lo arma, lo firma, lo
  instala en Debian 12, Debian 13 y Ubuntu 24.04 limpios para probarlo y recién después lo publica.
- **Publicar una versión es un botón** (*Actions → Publicar versión*): crea la etiqueta y el Release de GitHub con
  las notas del CHANGELOG y los tres scripts, y publica el repositorio de Debian.
- **Dependabot** mantiene al día las acciones de GitHub que usan las revisiones: cada lunes abre un PR si hay
  versiones nuevas (las que había usaban Node 20, que GitHub retira).
- **Se retira el paquete del AUR** (`PKGBUILD` y `subir-aur.sh`): el AUR no acepta cuentas nuevas por el spam. En
  Arch se usa el script, o `sudo make install` para tenerlo como programa.
- **La copia de `git clone` vuelve a avisar al iniciar** cuando hay cambios nuevos en `main`, aunque la versión siga
  igual: ahora se compara el commit (preguntado al mismo remoto que usa `git pull`, sin depender de la API de
  GitHub) y no solo el número. Ofrece `git pull` y vuelve a abrir el script. Si la copia
  tiene commits propios más nuevos, no pregunta. Los scripts bajados sueltos siguen actualizándose con cada versión.
- **Ubuntu: la opción 1 actualiza también las apps Flatpak** (`flatpak update`), como ya lo hacían Debian y Arch y
  como decía el README.
- **La opción 1 revisa también lo instalado por fuera de los repositorios**, en los tres scripts:
  - **Proton-GE**: si salió una versión nueva, la baja. Las anteriores quedan, por si algún juego las usa.
  - **SeaMonkey y Android Studio** (en `/opt`): la carpeta pasa a tu usuario, así funciona su propio actualizador.
    Antes estaban a nombre de root y no podían actualizarse; las instalaciones que ya existen se pasan solas.
  - **Tema Tokyo Night GTK** (GNOME): avisa cuando su repositorio tiene una versión nueva.
  - **Kernels de kernel.org** (Ubuntu): avisa si salió uno más nuevo de la misma serie, porque no se instalan solos.
  - **SysMonitorPro**: se compara con su repositorio y se reemplaza si cambió (antes quedaba como se instaló).
- **Liquorix (Debian): huella de la clave fijada**. Si la clave que sirve liquorix.net cambia, el script no agrega
  el repositorio. Son las dos claves de su mantenedor: la actual, `C5ADB4F3…9AE4078033F8024D`, que es la misma de
  su repositorio oficial, y la vieja, `70C4F178…3EFF4F272FB2CD80`, que el llavero todavía trae.
- **Arranque desde un Live USB: encuentra solo el sistema instalado.** Cada partición muestra qué tiene: el
  sistema con su nombre (por ejemplo, «Kubuntu 26.04 LTS»), tu `/home` con las carpetas de usuario, o datos. Se
  revisa solo para leer, sin cambiar nada. Si hay un solo sistema, se elige solo. Al entrar al menú de arranque
  desde el Live, dice arriba qué sistema encontró; el menú se muestra completo, con todas las opciones automáticas
  y manuales.
- **Desde un Live USB funcionan todas las opciones del menú de arranque**, no solo la reparación: diagnóstico,
  reparación rápida o completa, partición EFI, sistema por defecto, otros sistemas, personalizar, verbose,
  limpiar la BIOS, tarjeta de rescate y arranque de respaldo. El script monta el sistema del disco (con `/boot`,
  la EFI y lo necesario para bajar paquetes), corre la opción adentro como si estuviera arrancado y al volver lo
  desmonta.
- **Arranque de respaldo UEFI con la ruta de Windows**: si la placa va directo a Windows aunque se elija el sistema
  en el menú de la BIOS, ahora se puede poner GRUB en `\EFI\BOOT\BOOTX64.EFI` (antes se negaba). Se pregunta
  antes y se guarda una copia; Windows sigue arrancando con su propia entrada y desde el menú de GRUB.
- **Arranque detallado (verbose): restaurar funciona aunque falte la nota del script.** Por ejemplo, desde un Live
  USB, o si la nota se perdió: antes «restaurar la pantalla de carga» no veía el cambio y no lo deshacía. Ahora se
  reconoce por su archivo en `/etc/default/grub.d` y se borra.
- **En un Live USB, el script usa siempre lo último**: al iniciar compara con `main` y, si cambió, lo baja, lo
  comprueba con SHA256SUMS y se vuelve a abrir, aunque la versión sea la misma. En el Live no hay `git`, así que
  una copia de `git clone` ahí se actualiza bajando el archivo. Fuera del Live no cambia nada.
- **Aviso cuando GRUB arranca Windows por defecto.** Con `GRUB_DEFAULT=saved`, si lo último que se arrancó fue
  Windows, GRUB lo vuelve a elegir solo; si el menú pasa rápido, parece que la PC «va directo a Windows» aunque GRUB
  esté bien. El diagnóstico y la reparación desde el Live ahora lo detectan y dicen cómo arreglarlo (opción 6).
- **Aviso y arreglo cuando Windows se pone primero en la placa.** Windows suele ponerse primero en el orden de
  arranque UEFI al actualizarse, y sin tocar nada arranca Windows. El diagnóstico lo avisa, y la reparación desde
  el Live pone el sistema primero sola. Para dejarlo fijo: en la BIOS, Boot Option #1.
- **Menú principal: la opción de arranque dice más**: «reparar GRUB/EFI, orden y sistema por defecto, rescate
  desde USB».
- **Live USB de Arch y Manjaro (entran como root)**: los scripts de Debian y Arch ahora se abren ahí. Antes se
  negaban a correr como root, y en esos Live no hay otro usuario. Si el Live no tiene `sudo`, los comandos se
  ejecutan directo.
- **El aviso de cambios en la copia de `git clone` vuelve a mostrar qué trae**: los títulos de «Sin publicar»
  del CHANGELOG antes de preguntar, y después del `git pull` la lista de los cambios que llegaron.
- **Live USB: el menú de arranque se sale con un solo 0.** Cada opción entra al sistema del disco, la hace y
  vuelve sola al menú del Live (antes mostraba otro menú adentro y había que salir dos veces).
- **Live USB: al pedir permisos avisa que no hay contraseña**: si la pide, se sigue con Enter.

## [3.17.1] — 2026-12-09

**Huellas fijadas de Mozilla, Brave y XanMod.**

1 cambio

- Las claves de los repositorios de **Mozilla**, **Brave** (sus tres claves) y **XanMod** tienen ahora su huella en
  `origenes.conf`: si la clave que se baja no es esa, el script no agrega el repositorio. Son las que mostró el
  control semanal en todos los contenedores, que además comprobó que cada repositorio esté firmado con ellas.
  Con Edge y Spotify, ya son cinco de seis; falta Liquorix, que no respondió en la revisión.

## [3.17.0] — 2026-12-09

**Orígenes externos en un solo lugar, revisados cada semana.**

6 cambios

- **`origenes.conf`**: todas las direcciones de afuera que usan los scripts (repositorios apt con su clave,
  descargas de `.deb`, páginas y APIs de donde sale la última versión, código de GitHub) están ahora en un solo
  archivo. `armar.sh` lo mete en cada script (con solo los orígenes de esa distribución), así que se sigue bajando
  un solo archivo. Cambiar una dirección es cambiar una línea.
- **Claves comprobadas**: los repositorios de Mozilla, Brave, Edge, Spotify, XanMod y Liquorix bajan su clave con
  una sola función que comprueba que sea una clave válida y, si `origenes.conf` tiene su huella, que sea esa: si
  no coincide, no agrega el repositorio y explica por qué. La de Microsoft (Edge) ya está fijada; las demás se
  fijan cuando el control semanal muestre su huella y se compruebe en la página oficial.
- **Control de orígenes**: `bash armar.sh --origenes` (o `revisar-origenes.sh`) revisa que cada dirección responda,
  que cada repositorio apt esté firmado con su clave y tenga la suite, los componentes y las arquitecturas que se
  usan, que las páginas sigan teniendo el enlace que buscan los scripts, y avisa si hay una versión más nueva de
  algo fijado (la llave del repositorio de NVIDIA) o si NVIDIA ya publica para la siguiente versión de Debian.
  Con `--apt` agrega de verdad cada repositorio y corre `apt-get update`; con `--enlaces`, los enlaces que solo se
  muestran; con `--isos`, las ISOs para crear USB.
- **GitHub lo revisa cada lunes** en contenedores limpios (Ubuntu 22.04, 24.04 y 26.04, Debian 12 y 13, Arch) y
  abre un issue si algo se rompió; lo cierra solo cuando vuelve a funcionar. También se puede correr a mano desde
  Actions. Los scripts aceptan `--probar-descargas`, la prueba de ISOs del menú de crear USB.
- **Android Studio** se volvía a poder instalar: Google movió la descarga (`edgedl.me.gvt1.com`) y el archivo ya no
  lleva la versión sino el nombre clave (`android-studio-rabbit3-linux.tar.gz`); el script no la encontraba. Lo
  detectó el control nuevo en su primera corrida.
- **Spotify (Debian)**: Spotify cambió la clave con la que firma su repositorio y la vieja hacía fallar `apt update`.
  Ahora se usa la nueva (`pubkey_5384CE82BA52C83A.gpg`, huella fijada) y se renueva cada vez que se instala
  Spotify, también si ya estaba agregado. También lo encontró el control.

## [3.16.0] — 2026-12-08

**Menú de drivers de NVIDIA.**

5 cambios

- GPU → **NVIDIA** ya no instala un driver sin preguntar: abre un **menú de drivers** que muestra la tarjeta, su
  generación (serie RTX 50, 40, 30, 20/GTX 16 o anterior), el driver en uso y si Secure Boot está activo, y deja
  **elegir qué driver instalar**, con el recomendado marcado. Solo muestra los que funcionan con esa tarjeta (la
  serie RTX 50 necesita el driver abierto 570 o más nuevo; las anteriores a la GTX 16, el propietario) y dice
  cuántos ocultó. En los tres scripts.
- **Ubuntu:** lista las versiones que ofrece `ubuntu-drivers` (abiertas y propietarias), con el módulo ya compilado y
  firmado por Ubuntu cuando existe. Antes `ubuntu-drivers install` instalaba todos los drivers recomendados (también
  los de Wi-Fi) y no dejaba elegir versión.
- **Debian:** driver de Debian propietario o abierto, el de backports si es más nuevo, y el del **repositorio oficial
  de NVIDIA** para Debian 12 y 13, el único que funciona con la serie RTX 50 (Debian trae el 550). Antes de usarlo
  quita los paquetes de NVIDIA de Debian para no mezclarlos. Con una RTX 50, `nvidia-detect` no daba ningún driver y
  el script sugería el kernel de backports, que no lo arreglaba.
- **Arch:** `nvidia-open`/`nvidia-open-lts` ya compilado o `nvidia-open-dkms` para cualquier kernel; cambiar entre
  ellos quita antes el que choca. **Manjaro:** el que elige `mhwd` o cualquiera de sus configuraciones.
- En los tres: **volver al driver libre** (nouveau), **CUDA** y **modo persistente** con el servicio
  `nvidia-persistenced` (antes `nvidia-smi -pm 1`, que se perdía al reiniciar). Con Secure Boot y un módulo
  compilado en la PC, pide registrar la clave (MOK). README: sección nueva de GPU; CREDITOS: el repositorio de NVIDIA.

## [3.15.2] — 2026-12-08

**Títulos legibles en terminales angostas (celular).**

1 cambio

- En una terminal de menos de 70 columnas (por ejemplo, por SSH desde el teléfono) los recuadros de los títulos se
  partían en pedazos. Ahí ahora van sin bordes, con una raya del ancho de la terminal; en una terminal normal se ven
  igual que antes. En los tres scripts y en todos los menús.

## [3.15.1] — 2026-12-08

**Se llama Linux Ultimate Tools en pantalla; se abre también con `sh`.**

3 cambios

- El nombre que se ve pasa a ser **Linux Ultimate Tools** en los tres scripts: cartel del menú (con "DEBIAN (BETA)" y
  "ARCH (BETA)" en los otros dos), título de la terminal, aviso de licencia, informe, tarjeta de rescate y registro.
  Los archivos (`ubuntu-`, `debian-` y `arch-ultimate-tools.sh`), su carpeta de estado y las marcas que dejan en
  archivos del sistema **no cambian**, así que todo lo hecho con versiones anteriores se sigue reconociendo y
  deshaciendo.
- `sh ubuntu-ultimate-tools.sh` daba "Syntax error: "(" unexpected" (en Ubuntu y Debian `sh` es dash): ahora el script
  se vuelve a abrir solo con `bash`. Lo mismo si `sh` es bash en modo POSIX.
- README: cómo abrirlo (`bash script.sh` sin `chmod`, `./script.sh`, el comando `linux-ultimate-tools` del paquete o de
  `make install`), cómo se actualiza cada forma y que todas comparten lo hecho, sin conflicto.

## [3.15.0] — 2026-12-08

**SysMonitorPro en Información del sistema.**

3 cambios

- Información del sistema → **5 · SysMonitorPro**, junto a fastfetch, inxi y htop: el monitor en vivo del mismo autor
  (CPU por núcleo, temperaturas, RAM, GPU, red, discos, procesos y FPS con MangoHud). Si ya lo tienes, lo abre; si no,
  **temporal** (se baja a una carpeta que se borra al salir y, si falta `psutil`, usa el paquete oficial de la
  distribución sin instalarlo) o **instalado** (`psutil` de los repositorios, programa en `/opt/sysmonitorpro`, comando
  `sysmonitor` y acceso en el menú de aplicaciones; si hay una versión nueva en GitHub, ofrece actualizarlo). En los tres
  scripts; las opciones siguientes de ese menú suben un número (6 a 17).
- Deshacer → Quitar programas: SysMonitorPro aparece para quitarlo (su configuración en `~/.config/sysmonitorpro` se
  queda). No toca el comando `sysmonitor` que deja el instalador propio de SysMonitorPro.
- README: la tabla de Información del sistema con la opción nueva y los números corridos.

## [3.14.0] — 2026-12-07

**Instalable como programa: paquetes para PPA y AUR.**

4 cambios

- Nuevo comando **`linux-ultimate-tools`**: abre solo el script del sistema (Ubuntu, Debian o Arch y sus derivadas).
  Con acceso en el **menú de aplicaciones** (con ícono) y página de ayuda (`man linux-ultimate-tools`). Se instala
  desde el repositorio con `sudo make install`.
- Paquete **.deb** listo para un **PPA de Launchpad** (carpeta `debian/`) y **PKGBUILD** para el **AUR** de Arch.
  `empaquetado/subir-ppa.sh` lo arma, lo firma y lo sube para Ubuntu 22.04, 24.04 y 26.04 (con `--probar` solo arma
  el .deb para probarlo); `empaquetado/subir-aur.sh` lo publica en el AUR. Los pasos, en `empaquetado/LEEME.md`.
- Instalado como paquete, el script **no se actualiza solo**: lo actualiza `apt` o `pacman` con el resto del sistema.
- README: cómo instalarlo como programa.

## [3.13.2] — 2026-12-06

**Avance visible al instalar desde Flathub.**

1 cambio

- Al instalar desde Flathub (Telegram, Brave, Chromium, Tor Browser, las apps que no están en tus repositorios y los
  SDK) ya no queda solo "Instalando …" sin saber si está colgado: muestra qué se descarga, cuánto pesa y la barra de
  avance con la velocidad, y avisa que la primera vez también baja la base que usa la app. Lo que se ve queda igual
  en el registro.

## [3.13.1] — 2026-12-06

**Tecla del menú de arranque según la marca de la placa.**

2 cambios

- Arranque → 11 (Limpiar el menú de arranque de la BIOS) ya no dice siempre **F8**: muestra la tecla de **tu** placa o
  notebook según la marca (ASUS F8 / notebook Esc, MSI F11, Gigabyte F12, ASRock F11, Dell F12, HP F9, Lenovo F12,
  Acer F12, Toshiba F12, Sony F11, Biostar F9, Samsung F10, Intel NUC F10, Huawei F12, Framework F12). Si la marca no se
  reconoce dice "F8, F11 o F12 según tu placa". Lo mismo en el aviso de la ruta de respaldo UEFI.
- Crear USB: al terminar de grabar, además de la lista general de teclas, dice cuál es la de esta PC.

## [3.13.0] — 2026-12-06

**Orígenes del software.**

2 cambios

- Nueva opción **2 · Orígenes del software**, solo en **Ubuntu y sus sabores oficiales** (Kubuntu, Xubuntu, Lubuntu...), como la ventana de Ubuntu: activar **universe**, **restricted**, **multiverse** y el **código fuente** (main siempre queda) y elegir el **servidor de descarga** (principal, el de tu país u otro espejo). Antes de guardar comprueba en el servidor que exista cada repositorio, muestra qué cambia, guarda una copia y actualiza la lista de paquetes; si los repositorios de Ubuntu no responden con el cambio, vuelve solo a como estaba. Solo toca las entradas oficiales de Ubuntu (PPAs y terceros no) y lee y escribe los dos formatos de fuentes (`.list` y `.sources`). En KDE neon, Linux Mint, Pop!_OS y las demás derivadas aparece en gris "(no aplica en …)" y no toca nada: manejan sus repositorios a su manera y tocarlos puede romperlas (dice qué herramienta usar). Probado con las fuentes de Ubuntu 24.04 y 22.04 (y, para comprobar que nunca toca lo ajeno, con las de Mint, Pop!_OS y neon), y con el apt real descargando de verdad con las fuentes reescritas
- El menú principal del script de Ubuntu se arma solo desde su lista de opciones: los números siempre quedan seguidos (del 2 en adelante subieron uno). README actualizado con los números nuevos (y arreglados dos que ya estaban mal: "10 → 1" de SeaMonkey y "20 → Ventoy")

## [3.12.2] — 2026-11-30

**Windows solo se descarga; sin Ventoy en la descarga.**

2 cambios

- Elegir Windows en "Descargar un sistema y grabarlo" (1) ahora solo la descarga, como dice su lista ("solo descargar"), sin preguntar por Ventoy. Se quitó lo que hacía la 3.12.1 (llevarla a un pendrive con Ventoy desde las opciones 1 y 3): una ISO de Windows en "Grabar una ISO que ya tengo" (3) solo avisa que con `dd` no arranca
- La descarga de ISOs ya no menciona Ventoy en ningún sistema (nombres de la lista, consejos al terminar y avisos): Ventoy tiene su propia opción (4), desde donde se puede bajar cualquier sistema, Windows incluido, directo al pendrive. Probado recorriendo los menús: 1 y 2 con Windows (con y sin pendrive Ventoy conectado), Microsoft rechazando el pedido, 3 con una ISO de Windows y 4 → Agregar → Windows

## [3.12.1] — 2026-11-30

**Windows en las opciones 1 y 3, con Ventoy.**

1 cambio

- Arreglo: elegir Windows en "Descargar un sistema y grabarlo" (1) terminaba en un error. Ahora, como Windows no arranca grabado con `dd`, se pone en un pendrive con Ventoy: si hay uno con Ventoy conectado se agrega ahí sin borrar nada; si no, se instala Ventoy (pidiendo BORRAR) y después se baja Windows directo al pendrive. Lo mismo con una ISO de Windows que ya tengas en "Grabar una ISO que ya tengo" (3): se comprueba con la suma de Microsoft y se copia al pendrive con Ventoy. Probado recorriendo los menús con el pendrive, Ventoy y Microsoft simulados: con y sin Ventoy, Microsoft rechazando el pedido, cancelando en BORRAR, solo descargar, y una ISO de Linux (sigue con `dd` como siempre)

## [3.12.0] — 2026-11-30

**Windows 11 y 10 para Ventoy.**

1 cambio

- Descargar sistemas: nueva familia **Windows** con Windows 11 y Windows 10 en español latinoamericano, para Ventoy o una máquina virtual. Se baja de Microsoft con el mismo enlace temporal que da su página (como Fido, de Rufus) y se verifica con la SHA-256 que Microsoft publica para ese idioma. También sirve "Ventoy → Agregar sistemas" (baja directo al pendrive) y comprobar una ISO de Windows que ya tengas. No se ofrece grabarla con `dd` (no arrancaría). Si Microsoft rechaza el pedido automático, muestra la página en español y la suma oficial para bajarla desde el navegador

## [3.11.5] — 2026-11-30

**Vista previa de KDE neon.**

2 cambios

- Subir de versión en KDE neon: neon publica primero su versión nueva como vista previa (la que su aviso de escritorio ofrece en modo de pruebas, con `--devel-release`). Si la lista normal no tiene versión nueva, ahora también se mira la de vista previa; si está, se avisa que es vista previa, se pregunta y se sube con `do-release-upgrade -d`, igual que el aviso. Sin esto, la herramienta fallaba con "No hay una versión de desarrollo de una LTS"
- En KDE neon ya no se ofrece pasar a versiones intermedias (no LTS): neon solo sale sobre versiones LTS de Ubuntu

## [3.11.4] — 2026-11-30

**Espejo sin borrar listas y subida de KDE neon.**

3 cambios

- Arreglo: al usar el espejo temporal (3.11.2), apt borraba las listas de paquetes de los repositorios oficiales y de terceros, y después no encontraba ningún paquete hasta la siguiente actualización normal. Ahora se conservan (`APT::Get::List-Cleanup=false`). Probado con el apt real
- Subir de versión cuando la versión nueva solo se ve como tu usuario (pasaba en KDE neon, y la ventana del propio aviso de neon fallaba igual con "No hay una versión de desarrollo de una LTS"): root y tu usuario guardan cada uno su copia de la lista de versiones. Ahora se renueva la de tu usuario; si así ya no aparece, se avisa que el aviso era viejo y no hay versión publicada todavía. Si aparece, se le pasa esa misma lista a root y se sube con la herramienta normal. Si root aun así no la ve, no se intenta la subida y el diagnóstico queda en el registro
- Root recibe el proxy de tu usuario al buscar versiones (sudo no lo pasa y sin él no puede bajar la lista)

## [3.11.3] — 2026-11-29

**KDE neon: apt full-upgrade, como su documentación.**

2 cambios

- KDE neon se actualiza como indica su documentación (neon.kde.org/faq): `apt update` y `apt full-upgrade`, nunca `apt upgrade`. Ya no se usa `pkcon` (la 3.5.1 lo había puesto por error: neon no lo recomienda y fue lo que dejó trabado `packagekit-tools`). Se mantiene la comprobación previa: muestra qué se quita o vuelve a la versión que neon fija y pide confirmación. Así neon también queda cubierto si los servidores de Ubuntu no responden
- Si el espejo tampoco responde, la actualización vuelve a las fuentes oficiales en vez de seguir con la copia temporal

## [3.11.2] — 2026-11-29

**Servidores de Ubuntu que no responden.** Arreglos con el registro de la PC real, durante una caída de los servidores de Canonical.

3 cambios

- Arreglo: si los servidores de Ubuntu no respondían, apt pasaba casi 9 minutos reintentando, terminaba con advertencias y el script decía "¡Sistema actualizado completamente!" sin haber actualizado nada. Ahora detecta qué repositorios no respondieron, reintenta por IPv4 y, si son los de Ubuntu, busca un espejo que funcione y ofrece usarlo solo para esa actualización (con una copia temporal de las fuentes: no cambia nada del sistema). Si aun así no se puede, avisa que quedó a medias (Ubuntu y Debian)
- Arreglo: la búsqueda de versión nueva comprueba primero que responda el servidor de versiones de Ubuntu; si no responde lo dice, en lugar de borrar la copia guardada y mostrar un aviso equivocado
- Subir de versión no sigue si la actualización previa quedó a medias

## [3.11.1] — 2026-11-29

**Subir de versión en KDE neon.** Arreglos de la prueba en la PC real.

2 cambios

- Arreglo: en KDE neon la búsqueda decía "Hay una versión nueva: 26.04.1 LTS" pero la subida respondía "No hay una versión de desarrollo de una LTS disponible" (el mensaje que la herramienta muestra cuando no encuentra nada). La búsqueda corría como usuario y la subida como administrador, y cada uno guarda su propia copia de la lista de versiones: la de root estaba vieja. Ahora se busca como administrador; si no ve nada, se borra su copia (es una caché) y se vuelve a buscar; y si solo el usuario ve la versión nueva, se explica que se use el aviso de KDE neon en lugar de fallar
- La subida se hace en modo escritorio (`do-release-upgrade -m desktop`, como el aviso de KDE neon); antes usaba el modo servidor, que es el que toma la herramienta si no se le indica

## [3.11.0] — 2026-11-29

**Menús numerados en orden.** Cambian los números del menú principal.

4 cambios

- Menú principal numerado seguido en los tres scripts: Tema del escritorio pasa a 9 y Periféricos a 18 (estaban en 22 y 23 en medio de la lista), y las que venían después se corren. Ubuntu: Deshacer 11, Revertir 12, Configurar 13, GPU 14, Kernel 15, RAM 16, Red 17, Energía 19, Perfiles 20, Arranque 21, Descargar sistemas 22, Apagar 23. Debian y Arch, sin saltos (no tienen Snap ni perfiles): del 1 al 20. Tabla de equivalencias en el README
- Todos los mensajes del script calculan el número de la opción según el script que se usa (`menu_n`), así no vuelven a quedar viejos; se corrigieron además dos que ya estaban mal ("18 → 10" y "18 → 8" para el menú de arranque)
- Arranque: numerado seguido por grupos (Arranque detallado 10, Limpiar menú F8 11, Reparar desde Live USB 12, guías 13 a 15, Tarjeta de rescate 16, Arranque de respaldo UEFI 17); las opciones que no sirven en el equipo se muestran en gris con "no aplica" en lugar de ocultarse, así los números no saltan
- Menús que saltaban números según el equipo, ahora seguidos: kernel de Manjaro (1 a 4), kernel de Debian testing (sin backports), y el menú reducido de arranque (1 a 3, acepta también los números del menú completo). Se quitaron dos líneas viejas que nunca se usaban (avisos de Snap en Debian y Arch)

## [3.10.0] — 2026-11-29

**Subir de versión.**

1 cambio

- Actualizar sistema (1) ahora es un submenú: 1) Actualizar paquetes (lo de siempre) y 2) Subir de versión, con la herramienta oficial de cada sistema: `do-release-upgrade` en Ubuntu y KDE neon, `mintupgrade` en Linux Mint, `pop-upgrade` en Pop!_OS; en Debian, el procedimiento de sus notas de publicación (fuentes oficiales a la versión siguiente con respaldo, `upgrade --without-new-pkgs` y `full-upgrade`); en Arch y Manjaro explica que son rolling. Antes pone el sistema al día y avisa qué conviene hacer

## [3.9.0] — 2026-11-29

**Limpiar el menú de arranque de la BIOS (F8).**

1 cambio

- Arranque (19) → 17: quita las entradas UEFI de sistemas que ya no están (las que se ven en el menú F8 de la placa). Marca las viejas (su partición o su archivo ya no existen) y las repetidas, y se eligen con casillas; nunca toca la del sistema en uso, la de Windows ni las que agrega la placa. Guarda antes la lista completa y, si ninguna entrada la usa, ofrece borrar la carpeta vieja de la partición EFI dejando una copia. En los tres scripts

## [3.8.0] — 2026-11-29

**Apps que se quitan del todo, Telegram y menú en orden.** Pedidos de la prueba en una PC real con KDE neon.

5 cambios

- El registro va en la carpeta del programa (`registros/`), no en la carpeta personal; los registros que dejaban las versiones anteriores ahí se mueven solos (si la carpeta del programa no se puede escribir, va en `~/.local/share/<script>/registros`)
- Arreglo: eliminar aplicaciones (4) dejaba el programa instalado en casos como VLC, donde el paquete elegido es solo el ícono del menú (`vlc`) y el programa son otros paquetes (`vlc-bin`, complementos). Ahora también se quitan los paquetes del mismo programa que quedaron sin uso (nunca lo que usa el escritorio u otras apps, ni kernels) y se comprueba que no quedó nada instalado (Ubuntu y Debian)
- Arreglo: Telegram no está en los repositorios de Ubuntu 24.04 (ni de KDE neon o Linux Mint 22): el software opcional (7) ahora lo instala desde Flathub. Lo mismo para cualquier programa de la lista que falte en tus repositorios o cuyo .deb oficial no se pueda bajar (QR, FileZilla, OBS, Discord, VS Code, Chrome, Spotify)
- Arreglo: el selector de emojis usa `plasma-widgets-addons` en Plasma 5 (Ubuntu 24.04) y `kdeplasma-addons` en Plasma 6
- Información del sistema (3): los números en orden (htop pasa a ser el 4, y el resto se corre uno), en los tres scripts

## [3.7.0] — 2026-11-28

**Kernels sin fallas también en Debian y Arch.**

4 cambios

- Debian (14): el kernel oficial, el de backports, Liquorix y XanMod usan lo mismo que Ubuntu: antes de instalar se repara apt si quedó trabado, si la instalación falla se resuelve la causa y se sigue (DKMS, apt ocupado, descarga, espacio en /boot, dependencias), y solo si no se puede vuelve a como estaba y deja el kernel por defecto. Al abrir el script se repara apt si una instalación anterior lo dejó trabado
- Arch (14): antes de poner un kernel por defecto se comprueba que pueda arrancar (vmlinuz e initramfs); si falta el initramfs se vuelve a generar y, si no se puede, se quita el kernel nuevo y GRUB sigue con el de siempre. Si la instalación falla por firmas viejas, se actualiza el llavero y se reintenta. Igual con los kernels de Manjaro (mhwd-kernel)
- Los tres scripts: si el kernel nuevo quedó sin algún controlador DKMS (p. ej. NVIDIA), se pregunta si arrancarlo por defecto; si no, ya no dice "Reinicia para usarlo"
- El código de reparación y reintentos ahora es una sola pieza compartida por Ubuntu y Debian (`partes/apt.sh`)

## [3.6.5] — 2026-11-28

**htop en las vistas rápidas.**

1 cambio

- Información del sistema (3): htop aparece en "Vistas rápidas", junto a Fastfetch e inxi; conserva su número (13) en los tres scripts

## [3.6.4] — 2026-11-28

**Adaptar los paquetes del kernel antes de instalar.** Arreglo de la prueba en la PC real con KDE neon.

2 cambios

- Arreglo: los kernels de kernel.org seguían fallando con "run-parts: missing operand" en Ubuntu 24.04 y KDE neon. Ahora, antes de instalar, se adaptan los scripts de los paquetes (imagen y módulos) para que llamen a `run-parts` con una sola carpeta; el kernel y los módulos no se tocan (los 6958 archivos quedan idénticos, comprobado con las sumas del paquete original). El `run-parts` de transición queda como respaldo
- El registro anota la versión del script en la primera línea, para saber cuál corrió

## [3.6.3] — 2026-11-28

**Kernels de kernel.org en Ubuntu 24.04.** Causa real de la falla en la PC con KDE neon, encontrada en su registro.

1 cambio

- Arreglo: los kernels de kernel.org de ahora se compilan para la Ubuntu más nueva y sus scripts llaman a `run-parts` con dos carpetas; el `run-parts` de Ubuntu 24.04 (y KDE neon) solo acepta una ("missing operand") y la instalación fallaba antes de copiar nada. Mientras se instala o se quita uno de esos kernels se pone un `run-parts` de transición que acepta varias carpetas; al terminar se corrigen los scripts instalados de esos kernels (para poder quitarlos después sin él) y se saca. Probado con los scripts reales del paquete 7.3.6

## [3.6.2] — 2026-11-28

**Comprobación de apt sin sudo.** Arreglo con el registro de la PC real con KDE neon.

1 cambio

- Arreglo: la comprobación de apt (`apt-get check`) corría sin sudo y sin permisos siempre falla (no puede tomar el bloqueo de apt): el script veía apt "trabado" aunque estuviera sano y no instalaba el kernel. Ahora comprueba sin bloqueo y solo cuenta las dependencias rotas de verdad. Probado como usuario común, no como root

## [3.6.1] — 2026-11-28

**Kernel dañado y barra de avance.** Arreglos con el registro de la PC real con KDE neon.

2 cambios

- Arreglo: un kernel que dpkg marcó "necesita ser reinstalado" (estado muy malo e inconsistente) no se podía quitar y apt seguía trabado: ahora se quita a la fuerza (`--force-remove-reinstreq`), si no es el kernel en uso. Probado con el dpkg real
- Arreglo: la barra de avance de apt fallaba con "Permiso denegado" en sistemas con `fs.protected_regular` (Ubuntu y derivadas): el archivo de avance ahora va en una carpeta propia

## [3.6.0] — 2026-11-28

**Instalar kernels resolviendo las fallas.** Pedido de la prueba en una PC real con KDE neon.

3 cambios

- Si la instalación de un kernel (kernel.org, oficial, HWE, Liquorix o XanMod) falla, el script busca la causa en el error, la resuelve y sigue con la instalación, hasta 3 reintentos: DKMS que no compila un controlador (se termina sin compilarlo), apt ocupado por otro programa (espera), instalación interrumpida (la completa), descarga cortada (actualiza y reintenta), falta de espacio en /boot (quita kernels viejos sin usar y la caché) y dependencias rotas (las repara)
- Solo si no hay forma de resolverlo, vuelve a como estaba y deja el kernel por defecto
- Si el kernel nuevo quedó sin algún controlador (p. ej. NVIDIA), pregunta si arrancarlo por defecto; si no, GRUB sigue con el kernel de siempre y no se borran los kernels anteriores

## [3.5.9] — 2026-11-28

**Reparar apt con dependencias rotas.** Arreglo de la prueba en una PC real con KDE neon.

2 cambios

- Arreglo: la reparación al abrir el script no detectaba un paquete instalado pero incompleto (un kernel 7.3.6 sin sus módulos, de un intento anterior): apt daba "unmet dependencies" en todo. Ahora se comprueba con `apt-get check` y se repara como `apt --fix-broken install` (si quitaría algo que no sea un kernel sin usar, pregunta antes)
- La reparación corre también antes de instalar cualquier kernel (kernel.org, oficial, HWE, Liquorix, XanMod); si no se puede reparar, no se instala nada

## [3.5.8] — 2026-11-28

**Si falla un kernel, vuelve solo al de antes.** Pedido de la prueba en una PC real con KDE neon.

3 cambios

- Si falla la instalación de cualquier kernel (Liquorix, XanMod, oficial, HWE o kernel.org), el script vuelve solo a como estaba: quita lo que entró en ese intento (aunque haya quedado a medias), repara apt y GRUB vuelve a arrancar el kernel que estaba por defecto
- Si un kernel nuevo no se puede quitar porque otro paquete lo necesita, se termina de configurar sin DKMS y GRUB queda fijo en el kernel que estabas usando
- Al abrir el script, si una instalación anterior quedó cortada y dejó paquetes a medias (apt trabado, código 100 en todo), se repara sola

## [3.5.7] — 2026-11-28

**Kernel de kernel.org sin dejar apt trabado.** Arreglos de la prueba en una PC real con KDE neon.

4 cambios

- Arreglo: instalar un kernel de kernel.org fallaba (código 100) en Ubuntu 24.04 y derivadas: sus headers piden `libssl4` y, sin headers, DKMS no puede compilar los controladores y corta la instalación. Ahora se simula antes, se avisa qué controladores DKMS no van a funcionar con ese kernel y, si aceptas, se instala salteando DKMS solo para él
- Arreglo: si la instalación falla, se quita lo que quedó a medio instalar; antes quedaba así y cada instalación con apt (incluido el kernel HWE) volvía a fallar. Al abrir el script se arregla solo si un intento anterior lo dejó así
- Cuando una instalación falla, se muestra el motivo (las líneas de error de apt o dpkg), no solo el código
- Los textos del kernel oficial dicen "tu versión LTS de Ubuntu" en vez del número (24.04), que cambia con los años

## [3.5.6] — 2026-11-28

**Snap: qué hay antes de eliminar.** Pedido de la prueba en una PC real con KDE neon.

3 cambios

- Eliminación nuclear de Snap (5): antes de las advertencias muestra lo detectado: paquetes y servicio snapd, cada app snap con su versión, bases y bibliotecas, espacio que ocupa, si ya está bloqueado y si Firefox es .deb o snap. Si no hay Snap, lo dice y solo ofrece bloquearlo
- Durante la eliminación se ve cada snap y paquete quitado, y al final un resultado: snapd quitado, MB liberados y apps anotadas para reinstalar
- Si Firefox ya es .deb (como en KDE neon), no se ofrece instalarlo de nuevo

## [3.5.5] — 2026-11-28

**Kernel de kernel.org más a la vista.**

1 cambio

- El menú principal dice "Kernel: Liquorix, XanMod, oficial o el más nuevo de kernel.org", y la lista de versiones oficiales de Ubuntu (14 → 3 → 3) avisa que las más nuevas de kernel.org (estables y de prueba) están en 14 → 6

## [3.5.4] — 2026-11-28

**KDE neon: respaldo con apt.** Arreglo de la prueba en una PC real con KDE neon.

2 cambios

- Arreglo: si `pkcon update` no puede resolver las dependencias (p. ej. `packagekit-tools` 1.3.1 exige `packagekit` 1.3.1 y neon ya trae la 1.4.0), se completa con `apt full-upgrade`, que sí puede quitar paquetes. Antes muestra qué se quita y qué vuelve a la versión de neon, y pide confirmación
- Arreglo: si falta `pkcon`, se actualiza con apt en vez de instalar `packagekit-tools` (que podía ser la versión que no encaja)

## [3.5.3] — 2026-11-28

**Actualizar copias de git.** Si el script se bajó con `git clone`, la actualización al iniciar ya no se queda en el aviso.

1 cambio

- Arreglo: en una copia hecha con `git clone`, al haber una versión nueva ofrece hacer `git pull` y se vuelve a abrir actualizado (antes solo decía que había versión nueva y seguía con la anterior). Si tienes cambios propios en la copia, no toca nada y avisa

## [3.5.2] — 2026-11-28

**KDE neon y actualización sin caché.** Arreglos de la prueba en una PC real con KDE neon.

2 cambios

- Arreglo: la actualización al iniciar baja del último commit exacto de GitHub; antes, en los 5 minutos después de publicar una versión, GitHub podía entregar la anterior (se actualizaba a la 3.5.0 en vez de la 3.5.1)
- Arreglo: KDE neon se reconoce como "KDE neon" (con su edición, p. ej. Testing Edition) y no como Kubuntu: no se le ofrece el PPA KDE Rolling Release de Kubuntu y su meta-paquete es `neon-desktop`

## [3.5.1] — 2026-11-28

**Actualizar KDE neon.** Arreglos de la opción 1 probada en una PC real con KDE neon.

2 cambios

- Arreglo: KDE neon se actualiza con su comando oficial (`pkcon refresh` y `pkcon update`); con `apt full-upgrade` fallaba porque quería volver a versiones anteriores de paquetes que neon fija
- Arreglo: si la actualización falla ya no dice "¡Sistema actualizado completamente!": avisa que no terminó y dónde ver el error

## [3.5.0] — 2026-11-28

**Kernel de kernel.org.** En el menú del kernel (14) de Ubuntu, la opción 6 muestra los 3 estables más nuevos y el
de prueba, como en la portada de kernel.org, y los instala.

4 cambios

- Kernel → 6: los 3 estables más nuevos (estable y largo plazo) y el de prueba (rc) de kernel.org, con cuál está instalado y en uso
- Se instalan las compilaciones para Ubuntu de kernel.ubuntu.com, comprobadas con sus sumas SHA-256; si Ubuntu aún no compiló la última, se ofrece la más nueva de esa serie
- Si los headers no se pueden instalar, el kernel se instala sin ellos y avisa; GRUB queda arrancando el nuevo y el oficial de respaldo
- Kernel → 6 → Quitar: borra un kernel de kernel.org que no esté en uso

## [3.4.0] — 2026-11-27

**Quitar periféricos y actualización al iniciar.** El menú de periféricos (23) tiene la opción 10 para quitar lo
que ya no usas, y los tres scripts buscan al abrirse si hay una versión nueva en el repositorio.

8 cambios

- Al abrirse, cada script busca una versión nueva en el repositorio oficial; si la hay, muestra qué cambió y ofrece actualizarse y volver a abrirse
- La actualización se comprueba con las sumas SHA-256 publicadas (`SHA256SUMS`) antes de reemplazar nada, y la versión anterior queda de respaldo
- Sin internet sigue sin decir nada; se salta con `UT_SIN_ACTUALIZAR=1`; en una copia de git avisa que se use `git pull`
- Periféricos → 10 → 1: quitar impresoras configuradas (solo su configuración; con casillas y prueba de que se fue)
- Periféricos → 10 → 2: desvincular dispositivos Bluetooth
- Periféricos → 10 → 3: borrar las huellas registradas y dejar de pedirlas para iniciar sesión y `sudo`
- Periféricos → 10 → 4: desinstalar el soporte de periféricos que instaló el script (nunca lo que traía el sistema), avisando antes qué más se quitaría por dependencias
- Cada cosa quitada se comprueba (🧪 ✓ / ✗)

## [3.3.0] — 2026-11-27

**Pruebas y reinstalar controladores.** Cada instalación de periféricos y controladores se prueba sola y dice si
funciona; los controladores se pueden reinstalar desde los menús. Incluye los arreglos de la prueba en una PC real
(Debian 13 con una HP Ink Tank 110).

8 cambios

- Periféricos: prueba automática después de preparar cada uno (✓ funciona / ✗ falla y por qué): impresora habilitada y página de prueba que sale de la cola, escaneo de prueba, imagen de la cámara, Bluetooth encendido y dispositivos cerca, mando, huella registrada y tableta reconocidos
- Periféricos → 9: reinstalar los controladores de un periférico, reiniciar su servicio y volver a probar
- GPU (13 → 5) y Red (16 → 8): reinstalar los controladores de video, Wi-Fi, firmware y microcódigo instalados, recompilar DKMS, rehacer el arranque y probar
- Red → 6: después de instalar los drivers recomendados, prueba qué controlador usa cada placa (y si NVIDIA responde y el Wi-Fi aparece)
- Arreglo: los controladores USB de la placa ("xHCI Host Controller") ya no aparecen como mandos de juego
- Arreglo: las impresoras ya configuradas se reconocen con su controlador y estado, y se arreglan (controlador del modelo, hpcups para HP; habilitada y aceptando trabajos)
- Arreglo: las impresoras USB nuevas se agregan primero con el controlador de su modelo y después sin controlador
- Cómo ver la impresora en Chrome después de configurarla

## [3.2.0] — 2026-11-27

**Temas, periféricos y versionado.** Tema Tokyo Night completo para Plasma y GNOME (22), periféricos (23), htop a la vista, arreglos de descargas y número de versión con este registro de cambios.

7 cambios · +3.025 / −284 líneas

- Tema Tokyo Night para GNOME (opción 8)
- Tokyo Night en GNOME también para las apps Qt
- Opción 22: tema del escritorio Tokyo Night completo (Plasma y GNOME)
- Información del sistema: htop como opción 13, a la vista
- Descargas: arreglo de Zorin OS y openSUSE Leap
- Opción 23: periféricos, detectar e instalar
- Versionado (SemVer): versión en la cabecera y con `--version`, y este registro de cambios

## [3.1.0] — 2026-11-26

**Descargar sistemas, Ventoy y código en piezas.** Más de 40 distribuciones para descargar verificadas, Ventoy con persistencia, código compartido en `partes/` con `armar.sh` y revisión automática, perfil gaming-extremo, Wine y menús que vuelven al submenú correcto.

14 cambios · +24.386 / −727 líneas

- Crear USB: KDE neon y comprobación de las ISO que ya tienes
- Crear USB: las tres ediciones de KDE neon (User, Testing y Unstable)
- Crear USB: más de 30 sistemas para descargar, agrupados por base
- Descargar sistemas y crear USB: familia Red Hat, openSUSE Leap, Slackware, Gentoo, Void y NixOS
- Ventoy: varios sistemas en un solo pendrive, con persistencia (opción 20 → 4)
- Código en piezas: lo compartido por los tres scripts se escribe una sola vez
- Descargas: KDE neon en su carpeta nueva, Pop!_OS 24.04 y prueba de todas las distros
- Descargas: GoldenDog Linux en la familia Debian
- README: capturas del menú de auditoría y de linaudit
- Menú principal: la opción 2 nombra a linaudit junto a Lynis
- Perfil gaming-extremo al estilo CachyOS (Ubuntu) y Wine en el software opcional
- Menús: 0 vuelve al submenú de donde vino, no al principal
- Listas con casillas en Termux: dialog sin ratón y números en pantallas angostas
- Listas con casillas también en el celular

## [3.0.0] — 2026-11-24

**Linux Ultimate Tools.** Un repositorio para todas las distribuciones. Auditoría de seguridad (Lynis, auditd, linaudit), crear USB de instalación, barra de avance, detección de la distribución y de todas las apps, listas con casillas y salida con 0 en todas las preguntas.

20 cambios · +5.932 / −692 líneas

- Auditoría de seguridad: Lynis sin instalar y registro de auditoría con auditd
- Auditoría de seguridad como ítem propio (19) en los tres scripts
- linaudit de Alexia Michelle en Auditoría de seguridad (19 → 2), con compilación temporal
- Auditoría de seguridad pasa a la opción 2 del menú principal
- Arranque: opción para ver los mensajes al arrancar (quitar el splash)
- Arranque detallado (verbose): nombre correcto y restaurar la pantalla de carga
- Crear USB de instalación (opción 20), fácil y a prueba de errores
- Aviso del primer uso: licencia AGPL, sin garantía y que el script modifica el sistema
- Barra de avance al instalar, quitar y actualizar paquetes; nombre del script en la terminal
- Todas las preguntas tienen salida: 0 o Enter vuelve sin error
- Cada script detecta la distribución y ofrece el script correcto
- Eliminar aplicaciones detecta todas las apps instaladas, también Flatpak
- Apps detectadas: con descripción, herramientas de configuración y LibreOffice suelto
- Listas con casillas: línea del cursor resaltada y nada se sale del recuadro
- Listas con casillas: el renglón resaltado y el botón activo se leen en cualquier terminal
- Proyecto Linux Ultimate Tools: un repositorio para todas las distribuciones
- README revisado: números, repositorio público, betas y preguntas frecuentes
- Listas con casillas: se adaptan al agrandar o achicar la terminal
- Al quitar apps, cada dependencia dice qué es; Python, Perl, apt y dpkg protegidos
- Navegadores juntos (+Edge, Tor, SeaMonkey), telnet, swap, htop, salida 0 y ⚠ SISTEMA

## [2.1.0] — 2026-11-20

**Debian y Arch (beta).** Scripts beta para Debian y Arch con los mismos números de menú. Navegadores, licencia AGPL v3, instalar y quitar escritorios.

8 cambios · +15.431 / −710 líneas

- Versiones beta para Debian y Arch ([#20](https://github.com/george0884/linux-ultimate-tools/pull/20))
- Navegadores Firefox (sin Snap) y Brave en los tres scripts ([#21](https://github.com/george0884/linux-ultimate-tools/pull/21))
- Licencia AGPL v3, créditos del software usado y aceptación manual de las licencias del SDK de Android
- Firefox .deb: queda registrado y se puede quitar, con fecha y origen
- Chromium en software opcional (Ubuntu desde Flathub, Debian de sus repos)
- Instalar un escritorio (Ubuntu Server o agregar otro), a prueba de errores
- README, capturas y créditos: instalar un escritorio y Ubuntu Server
- Quitar otros escritorios (los que no instaló el script), a prueba de errores

## [2.0.0] — 2026-11-15

**Ubuntu Ultimate Tools.** Nuevo nombre y todos los sabores de Ubuntu. Información del sistema, Steam y Proton, Revertir, tarjeta de rescate, desarrollo (APK, Android Studio, Flatpak, Docker) y arranque compatible con otras distribuciones.

10 cambios · +3.898 / −648 líneas

- Ubuntu Ultimate Tools: nuevo nombre y compatibilidad con todos los sabores de Ubuntu ([#10](https://github.com/george0884/linux-ultimate-tools/pull/10))
- Información del sistema y hardware, Rolling Release solo Kubuntu y carpeta screenshots ([#11](https://github.com/george0884/linux-ultimate-tools/pull/11))
- README: quitar contenido viejo y ordenar las secciones ([#12](https://github.com/george0884/linux-ultimate-tools/pull/12))
- Steam y Proton (software opcional y perfil gaming) + Revertir a distribución original ([#13](https://github.com/george0884/linux-ultimate-tools/pull/13))
- Arranque: tarjeta de rescate, arranque de respaldo UEFI y guías personalizadas ([#14](https://github.com/george0884/linux-ultimate-tools/pull/14))
- Desarrollo: compilar APK, Android Studio, Flatpak y Docker, con respaldos y eliminación nuclear ([#15](https://github.com/george0884/linux-ultimate-tools/pull/15))
- Menú principal agrupado y alineación de todos los menús ([#16](https://github.com/george0884/linux-ultimate-tools/pull/16))
- Capturas: tarjeta de rescate con la opción 18 y perfiles sin cortes ([#17](https://github.com/george0884/linux-ultimate-tools/pull/17))
- Arranque (opción 18) compatible con Debian, Arch, Manjaro, Fedora y openSUSE ([#18](https://github.com/george0884/linux-ultimate-tools/pull/18))
- Menú de arranque: muestra solo las opciones que sirven en el equipo (UEFI, BIOS, Live USB, sin GRUB) ([#19](https://github.com/george0884/linux-ultimate-tools/pull/19))

## [1.1.0] — 2026-11-09

**Menú de arranque.** GRUB y EFI sin programas externos: sistema por defecto, otros sistemas, orden UEFI, ocultar entradas y reparación completa. 0 para volver en todos los menús.

8 cambios · +1.146 / −133 líneas

- Menú de arranque y EFI: sistema por defecto, os-prober, UEFI y herramientas ([#5](https://github.com/george0884/linux-ultimate-tools/pull/5))
- MangoHud configurado al instalar las herramientas de juego ([#4](https://github.com/george0884/linux-ultimate-tools/pull/4))
- Arranque sin programas externos: personalizar menú, reparación completa y menú ordenado ([#6](https://github.com/george0884/linux-ultimate-tools/pull/6))
- GRUB: mostrar en pantalla el error de update-grub
- GRUB: ocultar entradas sueltas, deshacer Grub Customizer y arreglo de "otros primero"
- GRUB: ocultar entradas ofrece deshacer Grub Customizer en el momento
- GRUB: ocultar UEFI y memtest sin romper update-grub, con vuelta atrás automática
- Menús: 0 para volver en todos los submenús y para salir en el principal ([#9](https://github.com/george0884/linux-ultimate-tools/pull/9))

## [1.0.0] — 2026-11-01

**Primera versión completa (Kubuntu).** Perfiles automáticos, red y DNS, energía, kernels, reparación de GRUB desde Live USB, tema Tokyo Night, deshacer y licencia libre.

8 cambios · +3.065 / −590 líneas

- Arreglar cambio de kernels, rollback y accesos directos ([#1](https://github.com/george0884/linux-ultimate-tools/pull/1))
- Perfiles automáticos, red/DNS/drivers, energía y apt más rápido ([#2](https://github.com/george0884/linux-ultimate-tools/pull/2))
- Reparación de GRUB desde Live USB y listas con barra espaciadora
- README para repositorio privado y menú con colores legibles
- Licencia GPL v3 y tema Tokyo Night incluido en el script
- Arreglos: idioma español en apt, BBR, fastfetch, GRUB y energía en gaming
- Deshacer optimizaciones, registro de programas y arreglo de GRUB/energía
- Deshacer: mostrar qué ajustes están cambiados y avisar al cancelar

## [0.1.0] — 2026-05-22

**Kubuntu Transformer.** Primer script para limpiar y transformar Kubuntu (`Kubuntu-clean.sh`).

8 cambios · +2.270 / −0 líneas

- Primer commit del repositorio
- Script `Kubuntu-clean.sh` para transformar el sistema
- README con los detalles de Kubuntu Transformer
- Nombre del autor en el README
- Script reorganizado y mejorado
- Opciones del menú principal
- Mensaje de salida
- Mensaje de salida
