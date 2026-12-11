# Política de seguridad

Linux Ultimate Tools se ejecuta con permisos de administrador (`sudo`): instala y quita paquetes, agrega
repositorios, toca el arranque (GRUB y EFI) y cambia la configuración del sistema. Por eso un problema de seguridad
se toma en serio y se arregla antes que cualquier otra cosa.

## Versiones con soporte

Los arreglos salen en una **versión nueva**: solo la última recibe arreglos de seguridad.

| Versión | Con soporte |
|---|---|
| La última publicada ([Releases](https://github.com/george0884/linux-ultimate-tools/releases)) | ✅ |
| Las anteriores | ❌ Actualiza a la última |

Cómo actualizar según cómo lo instalaste: [Formas de abrirlo y actualizaciones](README.md#formas-de-abrirlo-y-actualizaciones).

## Cómo reportar un problema de seguridad

**No lo publiques en un issue**, en una discusión ni en un PR: quedaría a la vista de todos antes de que esté
arreglado.

Repórtalo en privado desde GitHub:

1. Entra a la pestaña **[Security](https://github.com/george0884/linux-ultimate-tools/security)** del repositorio.
2. Toca **Report a vulnerability**.
3. Cuenta qué encontraste, en español o en inglés:
   - qué script y qué opción (por ejemplo, `ubuntu-ultimate-tools.sh`, opción 16);
   - la versión (`--version`) y el sistema (por ejemplo, Kubuntu 24.04);
   - cómo reproducirlo, paso a paso;
   - qué podría hacer alguien con eso.

Solo lo ven quien reporta y el mantenedor.

## Qué cuenta como problema de seguridad

- El script hace con permisos de administrador algo que no debería, o algo que otro usuario de la PC podría
  aprovechar (archivos temporales, permisos de archivos que crea, órdenes que arma con datos de afuera).
- Se puede saltar una comprobación: la suma SHA-256 de lo que baja al actualizarse (`SHA256SUMS`) o de las ISOs,
  la huella de la clave de un repositorio (`origenes.conf`), o la firma del repositorio apt.
- Baja algo de un sitio que no es el oficial, o por una conexión sin cifrar donde importa.
- Un workflow de GitHub Actions expone un secreto (como la clave que firma el repositorio apt) o se puede abusar
  con un PR.

Un error común (una opción que falla, un texto equivocado, algo que no funciona en tu sistema) va en un
[issue](https://github.com/george0884/linux-ultimate-tools/issues) normal.

## Qué pasa después

1. Se responde el reporte y se confirma si es un problema de seguridad.
2. Se arregla en una versión nueva, con su entrada en el [CHANGELOG](CHANGELOG.md).
3. Si hace falta, se publica un aviso de seguridad (*security advisory*) en el repositorio, con crédito para quien
   lo reportó, si quiere.

Es un proyecto de una sola persona, en su tiempo libre: los tiempos dependen de eso, pero un problema de seguridad
va primero.

## Lo que ya protege al proyecto

- Las versiones nuevas del script se comprueban con las sumas SHA-256 publicadas antes de reemplazarse.
- El repositorio apt está firmado, y GitHub lo prueba en Ubuntu y Debian limpios antes de publicarlo.
- Las claves de los repositorios externos se comprueban con su huella fijada antes de agregarlos, y se renuevan solas.
- GitHub revisa cada semana los orígenes externos (claves, repositorios, descargas) y cada PR pasa ShellCheck.

Más detalle en la sección [Seguridad](README.md#️-seguridad) del README.
