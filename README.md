# Codex Usage

Aplicación nativa de macOS para la barra de menú. Muestra el porcentaje **restante** de la ventana de 5 horas y, al abrirla, el saldo restante de 5 horas y semanal con sus horarios de reset. Las barras comienzan llenas al 100% y disminuyen con el consumo. Se actualiza al recibir `account/rateLimits/updated`, al iniciar, al abrir el menú, al pulsar **Actualizar** y cada 120 segundos como respaldo.

El encabezado reúne **Actualizar** (⌘R), el menú de opciones y **Cerrar panel** (Esc). La X oculta el panel y deja la app funcionando en la barra de menú. El menú de tres puntos contiene **Iniciar con macOS** y **Salir de Codex Usage** (⌘Q), que cierra la app por completo. El pie muestra los reinicios disponibles a la izquierda y la última actualización a la derecha. Al pulsar el contador se abre el listado con vencimientos y un botón **Usar** por reinicio. El uso es directo, sin confirmación; mientras se procesa se bloquean los botones y luego se actualiza el saldo. Los reintentos de un resultado incierto conservan la clave de idempotencia. Las pruebas de consumo utilizan exclusivamente el servidor simulado de `Tests/FakeAppServer.py`.

## Datos y arquitectura

Usa exclusivamente el ejecutable local de Codex. Inicia un `codex app-server --stdio` persistente, envía `initialize`, `initialized` y `account/rateLimits/read` como mensajes JSON por línea, y escucha `account/rateLimits/updated` para aplicar cambios sin una consulta adicional. Lee el bucket `codex` de `rateLimitsByLimitId` e identifica las ventanas por `windowDurationMins` (300 y 10080). No lee cookies, no guarda credenciales y no envía telemetría propia. El app-server usa la sesión de Codex ya iniciada.

Las notificaciones se reciben en la conexión de esta app. Si un cambio producido en otra instancia de Codex no llega por esa conexión, la consulta de respaldo lo refleja dentro de los siguientes 120 segundos.

El cliente busca Codex en `/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`, extensiones de VS Code y PATH. Esto permite ejecutarla desde Finder aunque PATH sea diferente. La interfaz usa SwiftUI `MenuBarExtra`; `LSUIElement` evita que aparezca en el Dock. El inicio con macOS intenta `SMAppService.mainApp`; si macOS devuelve `notFound` para la firma local, usa un LaunchAgent de usuario. Puede cambiarse desde el menú.

## Compilar e instalar

Requiere macOS 15 o posterior y Swift 6 con Command Line Tools. No requiere Xcode completo.

```sh
./build.sh
ditto "build/Codex Usage.app" "/Applications/Codex Usage.app"
open "/Applications/Codex Usage.app"
```

Tests:

```sh
swiftc -swift-version 5 -o /tmp/codex-usage-model-tests CodexUsage/Models/*.swift Tests/ModelTests.swift
/tmp/codex-usage-model-tests
swiftc -swift-version 5 -o /tmp/codex-usage-client-tests CodexUsage/Models/*.swift CodexUsage/Services/ProcessRunner.swift CodexUsage/Services/CodexAppServerClient.swift Tests/ClientTests.swift
/tmp/codex-usage-client-tests
swiftc -swift-version 5 -framework ServiceManagement -o /tmp/codex-usage-timer-tests CodexUsage/Models/*.swift CodexUsage/Services/*.swift CodexUsage/Utilities/Diagnostics.swift CodexUsage/ViewModels/UsageViewModel.swift Tests/TimerTests.swift
/tmp/codex-usage-timer-tests
```

## Diagnóstico

Los eventos de actualización y errores se guardan sin credenciales en `~/Library/Logs/Codex Usage.log`. Para problemas:

- **Codex CLI no encontrado:** instalar o reparar Codex CLI o la extensión oficial de VS Code. La búsqueda se repite al volver a actualizar.
- **Iniciá sesión en Codex:** ejecutar `codex login` con un CLI funcional.
- **App-server no disponible:** comprobar `codex app-server --help`; actualizar Codex si la versión instalada es incompatible.
- **Uso no disponible:** Codex respondió sin ventanas de rate limit para la cuenta actual. La app conserva el último dato válido ante errores temporales.

## Desinstalar

Desactivar **Iniciar con macOS** en el menú, elegir **Salir de Codex Usage** en el menú de tres puntos, y mover `/Applications/Codex Usage.app` a la Papelera. El código fuente permanece independiente. El archivo de log se puede borrar manualmente si se desea.
