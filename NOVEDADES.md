# Novedades de Islet

Lo que trae cada versión de Islet. Las versiones se nombran por su fecha, `AAAA.MM.DD` (una segunda versión el mismo día sería `AAAA.MM.DD.2`), su tag es `islet-AAAA.MM.DD` y cada una dice en qué versión de Vorssaint se basa. Los cambios de Vorssaint están en su propio [CHANGELOG.md](CHANGELOG.md).

Hasta 2026.12.10 la app se compilaba como «Vorssaint Personal»; desde 2026.12.12 se llama Islet.

## Sin publicar

### Cambios
- Liquid Glass más líquido: la isla deja ver lo que hay detrás y lo dobla en el borde, como una gota. La luz recorre tarjetas y botones, y un brillo sigue al puntero. La claridad se ajusta en Ajustes.
- Ajustar ventana desliza la ventana hasta su sitio en vez de saltar. Con Reducir movimiento se coloca de golpe.
- Abrir la isla gasta menos de la mitad de procesador. En reposo y al arrastrar con el mouse, Islet también trabaja menos.
- Modo normal y Ajustar ventana pasan de Explorar a Utilidades; el buscador de Explorar los sigue encontrando.
- El interruptor de AirDrop en Ajustes › Energía ya no lo apaga: tras 15 minutos abierto a todos sin recibir nada, lo devuelve a Solo contactos, así que tu iPhone sigue encontrando el Mac. Lo avisa en la isla.
- Trae Vorssaint 3.4.7 (ver [CHANGELOG.md](CHANGELOG.md)).
- Permisos en macOS 27.3: Islet distingue el acceso completo del parcial, cuando macOS solo le deja controlar algunas apps, y explica dónde cambiarlo.
- El limpiador y el desinstalador preguntan al sistema si tienen acceso al disco, en vez de probar a leer las carpetas de Safari, Mail y Mensajes.

### Arreglos
- Cortar y pegar en el Finder deja pasar ⌘X, ⌘C y ⌘V si Islet no tiene permiso sobre el Finder.
- Ajustar ventana avisa si Islet no puede controlar la app de delante, en vez de mover la ventana de otra.
- Un cambio de permisos durante el modo limpieza ya no reactiva antes de tiempo las funciones del mouse que tenía en pausa.
- El volumen del Finder elegido en el mezclador se mantiene cuando empieza a sonar una vista rápida.

## 2026.12.30

Basada en Vorssaint 3.4.6.

### Nuevo
- Herramientas multimedia: una herramienta PDF reduce un PDF remuestreando sus imágenes, en los tres niveles de compresión, sin tocar el texto ni los enlaces. No acepta PDF bloqueados y no guarda una copia que no ocupe menos. Optimizar multimedia, en la isla, también acepta un PDF.
- Ajustes › Energía: un interruptor apaga la recepción de AirDrop tras 15 minutos sin usarla.
- Ajustes › Acerca de muestra la versión de Islet y la de Vorssaint en la que se basa.
- Modo normal, un botón en Explorar y en Ajustes › Atajos: el teclado y el mouse funcionan por un rato como en cualquier Mac, y al apagarlo o reabrir Islet vuelven tus ajustes.
- Ajustar ventana, un botón en Explorar y el atajo ⌃⌥⌘2: la ventana de delante deja 215 px libres a la izquierda y llega hasta el borde derecho. Otra vez, y vuelve a como estaba. El espacio y el atajo se cambian en Ajustes.

### Cambios
- La tarjeta de memoria de la isla muestra el tipo de memoria elegido en el monitor, como el panel y el detalle que abre.
- Las apps del mezclador se ordenan por uso: la que tienes delante, las que suenan y las que más usas, con las fijadas siempre arriba. Se apaga en las opciones del mezclador.

## 2026.12.20

Basada en Vorssaint 3.4.6.

### Nuevo
- Trae Vorssaint 3.4.6 y sus arreglos posteriores: vidrio en la isla cerrada, Nuevo archivo en el menú del Finder y 284 cambios más (ver [CHANGELOG.md](CHANGELOG.md)).
- Calendario de la isla: la tira de la semana nombra el mes y el año (el día 1 nombra el mes nuevo), la cuadrícula y la vista alta llevan el mes de cabecera, y las citas son filas cortas con su hora, su lugar y cuánto falta para que empiecen o cuánto les queda.
- Batería en la isla: la carga con el tiempo que queda o el que falta para llenarse, las últimas 24 horas con las horas enchufado sombreadas, y la salud, la capacidad, los ciclos, la temperatura y el consumo.
- La línea de tiempo del reproductor muestra un mando bajo el puntero, de Liquid Glass donde la isla es de vidrio, que crece como una lente mientras lo sujetas.

### Cambios
- El mando de Liquid Glass de los deslizadores es blanco sólido en reposo, como el del sistema, así que el relleno de la barra ya no se ve a través de él.
- Nuevo archivo en el Finder usa la identidad de Islet (esquema `islet-new-file`): un clic en su menú nunca llega a la app oficial.
- El intercambio de Comando y Control y los clics con modificador se atienden fuera del hilo principal, así que una app ocupada ya no retiene las teclas ni los clics.
- Donde Vorssaint 3.4.6 choca con Islet, se queda lo de Islet: las imágenes del portapapeles se abren en Vista Previa, el volumen de las apps llega al 100 % y los avisos caducan a su hora.

## 2026.12.15

Basada en Vorssaint 3.4.5.

### Nuevo
- Teclado: una regla por tecla, como las modificaciones simples de Karabiner. Cada fila dice qué tecla funciona como cuál, entre los modificadores de los dos lados, Bloq Mayús, 🌐, Escape, Tab, Retorno, Borrar, Espacio y F13–F20. Mientras Islet está abierta se deshace el ajuste Teclas de modificación del Mac, así que el Comando derecho sigue siendo Comando salvo que una regla diga otra cosa. Los dos interruptores de antes pasan a ser las primeras reglas.
- Limpiador: la opción Datos del sistema, activada por defecto, revisa lo que macOS cuenta como Datos del sistema: cachés de apps Chromium (Code, Claude, navegadores), cachés de descarga de herramientas de desarrollo (uv, npm, Gradle, Cargo, Bun, Yarn) y simuladores de Xcode.

### Cambios
- Estante: la página Archivos crece con sus archivos, de fila en fila hasta tres, ordenados de izquierda a derecha, y la isla sigue fijada hasta que el estante se vacía.
- Cola: filas más compactas, doble clic en una canción para ponerla, sin barra de desplazamiento ni botón de actualizar, con el mismo estilo que el resto de la isla.
- Reproductor: aleatorio y la salida son glifos sencillos, como los de reproducción.
- El enlace al repositorio apunta a la cuenta de GitHub Fendrar.

### Arreglos
- Un sonido que ya terminó (una nota de voz de WhatsApp Web) ya no se queda en la isla cuando el navegador vuelve a un vídeo en pausa.

### Quitado
- Del `.github` de Islet: el calendario de Dependabot, el botón de patrocinio y los propietarios de código de Vorssaint.

## 2026.12.12

Basada en Vorssaint 3.4.5.

### Nuevo
- La app se llama Islet: nombre, icono, símbolo en la barra de menús e identificador propios (`io.github.comtex765.islet`), como pide [TRADEMARKS.md](TRADEMARKS.md) a las compilaciones no oficiales. No comparte ajustes, permisos ni actualizaciones con Vorssaint.
- Islet aparece con su nombre en todos los idiomas, en los avisos de permisos, en Acerca de y en Salir de todo. El código sigue diciendo Vorssaint para poder traer sus cambios; `Tools/islet-sources.py` cambia el nombre al compilar.

### Cambios
- Los botones de icono que van juntos comparten una cápsula de Liquid Glass en todas las páginas de la isla, como la fila del reproductor; un botón solo conserva su placa redonda.
- Teclado: el interruptor decide por sí solo si Comando y Control izquierdos se intercambian, aunque el ajuste Teclas de modificación del Mac ya los intercambie.

## 2026.12.10

Basada en Vorssaint 3.4.5.

### Nuevo
- Teclado (sustituye a Karabiner-Elements): Comando y Control izquierdos intercambiados y F13 como tecla 🌐 fn en todos los teclados, y Opción con brillo o volumen (o F1, F2, F11 y F12) para pasos de un cuarto. Espera mientras Karabiner siga abierto y deja las teclas como estaban al salir.
- Controles de Liquid Glass (macOS 26): los botones de icono, aleatorio, la salida y los silencios del mezclador van sobre vidrio interactivo; el mando del nivel es una cápsula de vidrio que crece como una lente mientras lo sujetas.
- Un control de transparencia del vidrio en los ajustes de la isla.
- Vuelven las herramientas multimedia (comprimir vídeos, imágenes y GIF), más claras: un archivo abre la herramienta que necesita, cada una dice qué hace y el resultado dice dónde quedó y cuánto ocupa menos.

### Cambios
- Vidrio esmerilado: negro solo hasta la fila de la cámara y después un tinte uniforme y más claro, que deja ver lo que hay detrás sin que el texto pierda legibilidad.
- Transiciones: cada cambio de página sale y entra desenfocado, como el panel de apps, y la isla se mueve algo más despacio y con menos rebote.
- Reproductor: la carátula sube junto a la cámara (unos 24 puntos menos de alto), la salida va frente a aleatorio, y la cola, la letra, Explorar y Mantener abierta comparten una cápsula junto a la cámara.
- Explorar y Utilidades comparten diseño de casilla: un símbolo de color sobre el nombre y, si cabe, una línea que dice qué hace la herramienta.
- El volumen de cada app llega hasta el 100 %, al final de su barra, en vez de un 200 % con el 100 % en medio.
- Abrir en Vista Previa crea un documento nuevo con el portapapeles, así que ⌘S pregunta dónde guardar.
- Botones de 28 puntos y texto de al menos 10 pt, legible sobre el vidrio y con Aumentar contraste.

### Arreglos
- Un navegador que pausa antes de avisar ya no deja un botón de pausa equivocado, y las pausas y reanudaciones de sus vídeos llegan a la isla al momento.
- Un error de reproducción desaparece a los pocos segundos.

## 2026.12.04

Basada en Vorssaint 3.4.5.

### Nuevo
- Mezclador rediseñado: una línea por app con su icono, nombre, barra y nivel, agrupadas en Mac y Apps, sin desplazamiento lateral. La salida y el micrófono comparten fila, cada app tiene su botón de silencio, y la cabecera Apps silencia o restablece todas.
- El reproductor que suena (Música, Spotify) muestra en el mezclador su propio volumen.

### Cambios
- La rueda solo desplaza la lista del mezclador; cada nivel tiene un mando redondo que se arrastra.
- El zoom con la rueda pulsa ⌘= o ⌘− en cada paso, como hacía LinearMouse.

### Quitado
- La limpieza de descargas de WhatsApp del Limpiador.

## 2026.11.30

Basada en Vorssaint 3.4.5. La primera versión personal.

### Nuevo
- Explorar es el único menú de la isla: reúne sus páginas y las herramientas del panel de la barra de menús, con las más usadas primero, y el icono de la barra de menús lo abre. Una casilla Utilidades agrupa todas las herramientas instaladas.
- Una sola página de inicio con reproductor, volumen, brillo y hasta cinco atajos elegidos en Ajustes.
- Ratón y trackpad (sustituye a LinearMouse): aceleración de la rueda, scroll del trackpad invertido (los gestos entre Espacios siguen en sentido natural) y clic derecho o central con una tecla para abrir Apps, Mission Control o las ventanas de la app.
- Desinstalación rápida: eliges o sueltas una app y confirmas una vez. También quita otras compilaciones de Vorssaint sin tocar los datos de la que está abierta.
- Extrae archivos RAR con el bsdtar del sistema, con doble clic o soltándolos en la isla.
- Quitar funciones: cada función, salvo la isla, tiene un botón Quitar en Funciones, y la tarjeta Quitadas las recupera.
- Las imágenes del portapapeles se abren en Vista Previa.
- Las notificaciones de apps del iPhone muestran su icono.

### Cambios
- Las notificaciones llegan a la isla y se quedan en el Centro de notificaciones.
- Reproductor más estrecho y compacto; cerrado, ocupa poco a cada lado de la cámara.
- Mantener abierta está en todas las páginas, junto a Explorar e Inicio.
- Vidrio Liquid Glass claro, como el del nuevo Siri.
- Exportar ajustes propone un archivo con fecha en Documentos.
- `Tools/upstream-news.sh` enseña lo que ha añadido Vorssaint.

### Arreglos
- Las vistas previas de vídeo al pasar el ratón (YouTube) ya no se adueñan de la isla.

### Quitado
- Captura y grabación de pantalla, reconocimiento de texto, cuentagotas, vista de cámara y la página de notificaciones de la isla.
