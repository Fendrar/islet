<p align="center">
  <img src="Resources/Brand/Islet/AppIcon-Default.png" width="160" alt="Islet icon">
</p>

<h1 align="center">Islet</h1>

<p align="center">
  Mi versión personal de una app de utilidades para la barra de menús del Mac,<br>
  centrada en la isla dinámica alrededor de la cámara y en Liquid Glass.
</p>

> **Fork no oficial.** Islet deriva de [Vorssaint](https://github.com/vorssaint/vorssaint-utils)
> (GPL-3.0-or-later). No está afiliado a Vorssaint ni a su autor, y ellos no lo respaldan.
> El nombre, el logo y la marca Vorssaint pertenecen a su dueño (ver [TRADEMARKS.md](TRADEMARKS.md)),
> por eso esta versión se compila con otro nombre, otro icono y otro identificador.
> El código fuente sigue diciendo «Vorssaint» porque viene de ahí y así se pueden seguir trayendo
> sus cambios; al compilar Islet, `Tools/islet-sources.py` cambia el nombre en los textos que ves en la app.
>
> *Unofficial personal fork of Vorssaint, not affiliated with or endorsed by the Vorssaint project.*

## Qué cambia respecto a Vorssaint

**Isla dinámica**
- Una página de inicio con reproductor, volumen, brillo y atajos.
- Explorar como único menú, con las utilidades más usadas primero.
- Controles en Liquid Glass (macOS 26): los iconos que van juntos comparten una cápsula de vidrio y los mandos del volumen son cápsulas de vidrio.
- Vidrio más translúcido, con un control de transparencia en Ajustes.
- Transiciones suaves y algo más lentas entre todas las páginas.
- Reproductor más compacto: la carátula sube junto a la cámara y la salida de audio va en la fila de reproducción, frente a aleatorio.

**Mezclador**
- Una línea por app, con botón de silencio propio y el volumen limitado al 100 %.
- La salida y el micrófono comparten fila.

**Teclado y ratón** (reemplaza Karabiner-Elements y LinearMouse)
- Intercambio de Comando y Control izquierdos, F13 como tecla 🌐 fn.
- Opción con brillo o volumen para pasos de un cuarto.
- Aceleración de la rueda, zoom con la rueda e inversión del scroll del trackpad.

**Otros**
- Al abrir una imagen del portapapeles en Vista Previa, ⌘S pregunta dónde guardar.
- Desinstalación rápida, extracción de RAR y herramientas multimedia más claras.
- Fuera de esta versión: captura y grabación de pantalla, la limpieza de WhatsApp y la página de notificaciones.

## Compilar e instalar

Necesitas macOS 14 o posterior y las herramientas de línea de comandos de Xcode (Xcode 26 para Liquid Glass).

```bash
./build.sh --personal --install
```

Se instala como `/Applications/Islet.app`, con su propio identificador (`io.github.comtex765.islet`), así que no comparte ajustes, permisos ni actualizaciones con Vorssaint. Islet no se actualiza solo: para traer novedades hay que compilar de nuevo.

Para probar cambios sin tocar la app instalada:

```bash
./build.sh --dev --install
```

```bash
./build.sh --test
```

## Versiones

Las versiones de Islet se nombran por su fecha, `AAAA.MM.DD`. Cada una tiene su tag `islet-AAAA.MM.DD` y su [release](https://github.com/Fendrar/islet/releases), y [NOVEDADES.md](NOVEDADES.md) cuenta qué trae y en qué versión de Vorssaint se basa. Ajustes › Acerca de muestra la versión de Islet compilada: `2026.12.20+3` son tres commits después de 2026.12.20.

La app sigue llevando dentro la versión de Vorssaint (3.4.6), porque sus avisos de novedades la comparan con las suyas. [CHANGELOG.md](CHANGELOG.md) es el de Vorssaint.

Para sacar una versión, anota lo nuevo bajo «Sin publicar» en NOVEDADES.md y luego:

```bash
Tools/islet-release.sh
```

```bash
Tools/islet-release.sh new
```

```bash
Tools/islet-release.sh publish
```

El primero enseña lo que aún no tiene versión; `new` crea la de hoy (commit y tag, solo en el Mac); `publish` sube `personal` a `main`, los tags `islet-*` y sus releases, y pregunta antes.

## Seguir a Vorssaint

El remoto `upstream` apunta al repositorio oficial y no admite `push`. Para ver qué ha añadido Vorssaint desde la última revisión:

```bash
Tools/upstream-news.sh
```

Los tags `v3.4.6` y demás vienen de Vorssaint: no uses `git push --tags`, que los subiría a este repositorio.

## Licencia

GPL-3.0-or-later, igual que Vorssaint. Ver [LICENSE](LICENSE). El copyright original de Vorssaint se mantiene en el código.
