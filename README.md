# RAKÜN Studio

**App móvil de RAKÜN Visual Design.**
Dirección y producción: **Wilmer Alejandro Buriticá**.

> Nombre interno del proyecto: *RAKÜN Gestor*. Nombre visible en el celular: **RAKÜN Studio**.
> Identificador de la app en Android: `com.rakundesigns.app` (no se puede cambiar después de publicar).

---

## 1. Qué es

RAKÜN Studio es la versión para celular del **gestor interno** de la página web de RAKÜN
(la sección `admin.html` del repositorio `rakun-web`). Sirve para manejar el estudio desde el teléfono:
solicitudes, clientes, proyectos, parrillas, grabaciones, reuniones, documentos, cotizaciones y pagos,
equipo y métricas. Cada persona ve solo lo que sus permisos le dejan ver.

La misma app tiene también el **portal de clientes**: si entra una cuenta de cliente, va a su portal
(Inicio, Parrilla, Agenda, Documentos y Cuenta) y no puede abrir el gestor.

## 2. Cómo se relaciona con la página web

La web y la app son **dos programas distintos que leen y escriben en la misma base de datos** (Supabase).
Por eso lo que entra por la web aparece en la app, y lo que cambia en la app aparece en la web.

```
   ┌──────────────────────┐            ┌──────────────────────┐
   │  rakun-web (página)  │            │  rakun-app (celular) │
   │  Netlify · admin.html│            │  Flutter · Android   │
   └──────────┬───────────┘            └───────────┬──────────┘
              │      misma llave publicable        │
              └──────────────┐      ┌──────────────┘
                             ▼      ▼
                  ┌────────────────────────────┐
                  │  Supabase (producción)     │
                  │  · Auth (cuentas)          │
                  │  · Base de datos + RLS     │
                  │  · Archivos (Storage)      │
                  │  · Funciones (Edge)        │
                  └────────────────────────────┘
```

- **RLS** (Row Level Security): reglas dentro de la base de datos que deciden qué filas puede ver cada cuenta.
  Protegen los datos aunque alguien intente saltarse la app.
- Los cambios a la estructura de la base de datos (migraciones) viven **solo** en `rakun-web/supabase/`.
  Este repositorio no los copia.

## 3. Requisitos (equipo de desarrollo)

Comprobados el 2026-11-08 en Windows 11 Pro:

| Herramienta | Versión probada | Para qué sirve |
|---|---|---|
| Git | 2.55 | Guardar el historial de cambios |
| GitHub CLI (`gh`) | 2.102 | Crear y subir el repositorio desde la terminal |
| Flutter (canal stable) | 3.47.9 (Dart 3.13) | El kit con el que se construye la app |
| JDK | 25 (el que trae Android Studio) | Java, necesario para compilar en Android |
| Android SDK | platform-tools 37, android-36/37, build-tools 36, cmdline-tools 23, NDK 28.2.13676358 | Las piezas de Android para compilar e instalar |
| Node / npm | 24.22 / 11.19 | Herramientas de diseño (Impeccable) |
| VS Code + extensiones Dart y Flutter | 1.145 | Editor (opcional) |

En Windows además hace falta:
- **Modo desarrollador** activado (lo piden los complementos de Flutter).
- **Virtualización** activada en la BIOS (en este equipo AMD: *SVM Mode*) y la *Plataforma del hipervisor* de Windows, para que el emulador sea rápido.
  El script `herramientas/preparar_windows.ps1` activa ambas cosas de Windows (se corre como administrador y luego se reinicia).

**Instalación desde cero** (con lo de arriba ya instalado):

```powershell
git clone https://github.com/Wilmer19png/rakun-app.git C:\Users\<tu-usuario>\rakun-app
cd C:\Users\<tu-usuario>\rakun-app
copy env.example.json env.json      # luego pon los valores reales (ver sección 6)
flutter pub get                     # descarga los paquetes (versiones fijas en pubspec.lock)
flutter test                        # deben pasar todas las pruebas
```

## 4. Cómo correr la app (sin Android Studio)

**En el emulador** (celular virtual):

```powershell
& "$env:LOCALAPPDATA\Android\sdk\emulator\emulator.exe" -avd Pixel_10   # 1) encenderlo
adb devices                                                              # 2) debe decir: emulator-5554   device
flutter run --dart-define-from-file=env.json                            # 3) compila, instala y abre la app
```

**En tu celular:** activa *Opciones de desarrollador → Depuración USB*, conéctalo por cable, acepta el aviso en
el teléfono y usa el mismo `flutter run --dart-define-from-file=env.json` (`flutter devices` lo debe listar).

- Siempre con `--dart-define-from-file=env.json`: sin eso la app muestra "Falta en env.json…".
- La versión de prueba (*debug*) tarda unos 9 s en abrir en el emulador; la final abre en 1–2 s.
- Galería de componentes para comparar con el diseño: entrar como admin → **Más → Galería de componentes**.

## 5. Estructura de carpetas

```
rakun-app/
├── CLAUDE.md         memoria de trabajo para las sesiones de Claude Code (estado y reglas)
├── PRODUCT.md        qué es el producto, para quién y con qué reglas
├── DESIGN.md         identidad visual heredada de la web (base; el diseño móvil se aprueba en la Fase 3)
├── README.md         este documento
├── pubspec.yaml      paquetes de la app (cada uno con su motivo) · pubspec.lock = versiones exactas
├── env.example.json  modelo de la configuración (env.json real: solo en tu equipo, no va a Git)
├── lib/              el código de la app
│   ├── main.dart     arranque: lee env.json, conecta Supabase, abre la app
│   ├── app.dart      tema (oscuro/claro), idioma español y navegación
│   ├── core/         config, conexión y sesión, permisos (copia de perms.js), errores en español, navegación
│   ├── design_system/ colores, letras, tema Material, componentes, el ojo (puerto de eye.js)
│   └── features/     una carpeta por sección (hoy, solicitudes, clientes, proyectos, agenda, portal…),
│                     cada una con data/ (consultas a Supabase), domain/ (modelos y reglas) y presentation/ (pantallas)
├── assets/           fuentes (Knuckle Down, Jost, JetBrains Mono + licencias) e isotipo/onda
├── android/          proyecto Android (nombre "RAKÜN Studio", id com.rakundesigns.app)
├── test/             pruebas: permisos con paridad contra la web, rutas y capturas visuales
├── tool/             utilidades (svg_sin_estilos.mjs)
├── docs/             encargo completo y documentos de análisis (auditoría del gestor, Fase 2)
├── design/           prototipo en HTML/CSS aprobado (Fase 3) y capturas de comparación
├── herramientas/     scripts de apoyo (preparar Windows)
├── .impeccable/      configuración de la herramienta de diseño Impeccable (design.json copiado de la web)
└── .claude/          skills del proyecto: impeccable y frontend-design
```

## 6. Variables y configuración

La app lee su configuración de **`env.json`**, que **no se sube a Git**. El modelo es `env.example.json`:

| Clave | Qué es | De dónde sale |
|---|---|---|
| `SUPABASE_URL` | Dirección del proyecto Supabase | Supabase → Project Settings → API (o `rakun-web/app/config.js`) |
| `SUPABASE_PUBLISHABLE_KEY` | Llave **publicable** (`sb_publishable_…`), la misma de la web | Igual que arriba |
| `CUENTA_URL` | Página de la web donde terminan invitaciones y "olvidé mi contraseña" | `https://rakundesigns.netlify.app/cuenta.html` |
| `WEB_URL` | Página pública (portal del cliente, gestor web) | `https://rakundesigns.netlify.app` |

La llave `service_role`/secreta **nunca** va en la app: si alguien la pone, la app se niega a arrancar.

## 7. Generar el APK e instalarlo

**Versión actual:** `0.6.0+6` (en `pubspec.yaml`). Nombre visible **RAKÜN Studio**, id `com.rakundesigns.app`,
ícono = el ojo de RAKÜN sobre fondo noche (`assets/icono/`, se regenera con `dart run flutter_launcher_icons`).

**Firma.** El APK de release se firma con la llave del estudio. La llave y sus contraseñas **no están en Git**:
- `android/key.properties` (ignorado) apunta a un archivo `.jks` guardado fuera del repositorio.
- Formato de `key.properties`: `storeFile=…`, `storePassword=…`, `keyAlias=…`, `keyPassword=…`.
- Sin `key.properties` (otro computador), Gradle firma con la llave de depuración para poder probar; ese APK
  **no** sirve para actualizar la app instalada.
- Si la llave se pierde, no se pueden publicar actualizaciones: guardar una copia de respaldo fuera del equipo.

**Compilar** (release, un APK por arquitectura; el universal pesa ~66 MB):

```powershell
flutter build apk --release --split-per-abi --dart-define-from-file=env.json
copy build\app\outputs\flutter-apk\app-arm64-v8a-release.apk build\app\outputs\flutter-apk\RAKUN-Studio.apk
```

**Comprobar la firma** (Android SDK build-tools; necesita `JAVA_HOME`):

```powershell
apksigner verify --print-certs build\app\outputs\flutter-apk\RAKUN-Studio.apk
# Debe decir: Verifies · Signer #1 certificate DN: CN=RAKUN Visual Design, O=RAKUN Visual Design, L=Pereira, C=CO
```

**Instalar:**
- En el celular: descargar desde
  https://ajbydapzrtfagmcpglte.supabase.co/storage/v1/object/public/app/RAKUN-Studio.apk
  (también desde el pie de la página web), abrirlo y permitir "Instalar apps de origen desconocido".
- Por cable: `adb install -r build\app\outputs\flutter-apk\RAKUN-Studio.apk`.
- El APK `arm64` sirve en casi todos los Android actuales; para el emulador x86_64 usar `app-x86_64-release.apk`.

La etiqueta de Git `v0.6.0` marca el commit con el que se compiló el APK entregado.

## 8. Solución de problemas

| Problema | Causa | Solución |
|---|---|---|
| La app de prueba no compilaba en Android | Faltaba el **NDK** (kit nativo de Android) que pide la plantilla de Flutter | Instalar `ndk;28.2.13676358` con `sdkmanager` |
| `sdkmanager.bat "ndk;28.2..."` falla desde PowerShell | PowerShell parte el texto en el `;` | Escribir el paquete en un archivo y usar `sdkmanager --package_file=archivo.txt` |
| El emulador no arrancaba con aceleración | Virtualización apagada en la BIOS (`VirtualizationFirmwareEnabled = False`) | Activar *SVM Mode* en la BIOS y correr `herramientas/preparar_windows.ps1` como administrador; reiniciar |
| El prototipo muestra errores al abrir `design/index.html` con doble clic | Chrome bloquea los scripts de una página abierta como archivo (`file://`) | Abrirlo con `design/ABRIR-PROTOTIPO.cmd` (servidor local en http://localhost:5173) |
| La primera compilación de la app instaló **CMake 3.22.1** sola | Uno de los paquetes lo necesita; Gradle lo descarga | Nada que hacer: tarda ~3 min la primera vez, luego ~20 s |
| El isotipo salía **negro** en la app | El SVG oficial pone los colores en `<style>` y `flutter_svg` no lo aplica | Copia para la app con los colores en cada forma: `node tool/svg_sin_estilos.mjs entrada.svg assets/brand/rakun-isotipo.svg` |
| Blanco con logo de Flutter al abrir | Pantalla nativa de la plantilla | Fondo noche en `android/app/src/main/res` e ícono propio con `flutter_launcher_icons` |
| `adb shell screencap -p /sdcard/c.png` falla en Git Bash | Git Bash convierte `/sdcard/...` en una ruta de Windows | Anteponer `MSYS_NO_PATHCONV=1` o usar PowerShell |
| Las capturas automáticas (golden) cambiaban en cada corrida | El ojo mira al azar | Se toman con "reducir movimiento" activado: el ojo queda quieto |
| La captura de pantalla del emulador salía dañada | En PowerShell, `adb exec-out screencap -p > archivo.png` altera los bytes | `adb shell screencap -p /sdcard/c.png` y luego `adb pull /sdcard/c.png` |

## 9. Bitácora

### 2026-11-08 · Fase 0: ambiente de desarrollo
- **Qué se hizo:** revisión completa del equipo; Flutter actualizado de 3.47.5 a 3.47.9; NDK instalado;
  modo desarrollador e hipervisor activados con `herramientas/preparar_windows.ps1`; SVM activado en la BIOS.
- **Por qué:** sin estas piezas no se puede compilar ni probar la app en un emulador rápido.
- **Comandos:** `flutter upgrade`, `flutter doctor -v`, `sdkmanager --package_file=...`, `emulator -accel-check`, `adb devices`.
- **Resultado:** `flutter doctor` sin problemas; aceleración WHPX lista; el emulador `Pixel_10` (Android 16) arranca en ~30 s.
  Una app de prueba temporal compiló en ~1 min, se instaló y abrió en el emulador; luego se desinstaló y se borró.
  Supabase responde (auth 200, `plan_catalog` 200, `leads` sin sesión devuelve vacío: RLS funciona).
- **Cómo comprobarlo:** `emulator -accel-check` debe decir *WHPX ... is installed and usable*; `adb devices` debe listar el emulador.
- **Hallazgo reportado (sin cambiar nada):** Netlify publica la raíz de `rakun-web`, así que se pueden leer en internet
  `DESIGN.md`, `PRODUCT.md`, `supabase/LEEME.md`, `supabase/*.sql` y `app/config.js`.

### 2026-11-08 · Fase 1: repositorio y organización
- **Qué se hizo:** decidido el identificador `com.rakundesigns.app` y el nombre visible **RAKÜN Studio**
  (neutros, para que la app sirva también al portal de clientes más adelante). Se inició Git, se crearon
  `README.md`, `.gitignore`, `docs/`, `design/`, `PRODUCT.md` y `DESIGN.md`; se instalaron las skills
  Impeccable 4.8.1 (`npx impeccable install --providers=claude --scope=project`) y frontend-design
  (desde `github.com/anthropics/skills`, commit `41bbe19`). Repositorio privado `Wilmer19png/rakun-app`.
- **Por qué:** dejar el proyecto ordenado, versionado y con el contexto de producto y marca antes de auditar y diseñar.
- **Resultado y comprobación:** ver la sección *Estado actual*.

### 2026-11-08 · Fase 2: auditoría funcional del gestor web
- **Qué se hizo:** lectura completa del gestor de `rakun-web` (commit `cd85fe1`): `admin.html`, los `app/admin*.js`,
  permisos, lógica de dinero, `planes/`, los 17 SQL y las 3 Edge Functions. Resultado en `docs/AUDITORIA_GESTOR.md`.
- **Por qué:** antes de diseñar hay que saber todo lo que hace la web, para que nada se pierda en silencio.
- **Comandos:** solo lectura (`cat`, `grep`); dos comprobaciones ejecutando con Node el código original de la web,
  sin modificarlo (cálculo de comisiones y fechas en hora universal).
- **Resultado:** matriz de paridad con 107 funciones y su decisión; mapa de permisos por rol; inventario de la lógica
  a portar; 10 hallazgos para revisar en la web (ninguno corregido); prioridad P1/P2/P3 propuesta.
- **Cómo comprobarlo:** abrir `docs/AUDITORIA_GESTOR.md`.

### 2026-11-08/09 · Fase 3: diseño (prototipo navegable)
- **Qué se hizo:** mapa de navegación y flujos (`design/MAPA_NAVEGACION.md`), sistema móvil (`design/DESIGN_MOVIL.md`),
  prototipo HTML/CSS con 21 pantallas, sus estados y la barra inferior de 5 roles (`design/index.html`), 43 capturas en
  dos tamaños (`design/capturas/`), revisión con el detector y la crítica de Impeccable (`design/REVISION.md`) y la lista
  para aprobar (`design/APROBACION.md`).
- **Por qué:** el encargo exige aprobar el diseño antes de tocar Flutter.
- **Comandos:** doble clic en `design/ABRIR-PROTOTIPO.cmd` o `node design/servir.mjs` (abrir; NO con doble clic en index.html), `cd design/tools && npm install && npm run capturas` (capturas),
  `npx impeccable detect …` (revisión automática).
- **Resultado:** ver `design/REVISION.md`. Cambios pedidos: tema claro a elección y Solicitudes en dirección A.
  **DISEÑO APROBADO** por Wilmer el 2026-11-09 → etiqueta `v0.1-diseno-aprobado`; `DESIGN_MOVIL.md` pasó a `DESIGN.md`.
- **Cómo comprobarlo:** abrir http://localhost:5173 con el servidor encendido.

### 2026-11-09 · Fase 4: base de la app
- **Qué se hizo:** proyecto Flutter (`com.rakundesigns.app`, "RAKÜN Studio"); paquetes con la versión estable
  consultada en pub.dev ese día (supabase_flutter 2.18.3, flutter_riverpod 3.5.0, go_router 18.1.3,
  material_symbols_icons 4.2960.0, shared_preferences 2.5.6, flutter_svg 2.3.2, url_launcher 6.3.3);
  sistema de diseño aprobado en Flutter (dos temas, fuentes locales, radio 0, componentes, el ojo con la física de `eye.js`);
  sesión que se mantiene, cuenta de cliente → acceso negado, barra inferior por permisos, Más con Apariencia,
  cambiar contraseña y salir; galería de componentes.
- **Por qué:** dejar lista la base sobre la que se montan las secciones (Fase 6) y la sincronización (Fase 5).
- **Comandos:** `flutter create`, `flutter pub add`, `flutter analyze`, `flutter test`, `flutter build apk --debug --dart-define-from-file=env.json`.
- **Resultado:** `flutter analyze` sin problemas; **54 pruebas** pasan (permisos idénticos a `perms.js` en 14 perfiles × 13
  secciones, rutas, barra por rol y 19 capturas visuales). La app compila, abre en el emulador y muestra el login.
  Comparación lado a lado con el prototipo en `design/capturas/comparacion/`.
- **Prueba con cuenta real:** Wilmer entró con su cuenta en el emulador y vio todo (saludo, barra, Más). Etiqueta `v0.2-base`.
- **Cómo comprobarlo:** `flutter test` y `flutter run --dart-define-from-file=env.json`.

### 2026-11-09 · Fase 5: sincronización en vivo
- **Qué se hizo:**
  - `rakun-web/supabase/fase18.sql` (rama local `fase-18/tiempo-real` de la web): publica en Supabase Realtime las 17 tablas
    del gestor, solo si cada una tiene RLS. **Wilmer lo corrió en producción: 17 tablas publicadas.** No publica
    `meta_tokens`, `page_events` ni `app_settings`.
  - App (`lib/core/sync/`): un canal escucha las 17 tablas; de cada aviso solo usa **qué tabla cambió** y la vuelve a
    consultar (mandan RLS y el permiso de dinero). Agrupa ráfagas, se reconecta sola (espera creciente), recarga al volver
    a la app, franja "Sin conexión" tras 4 s y caché de lectura por persona (se borra al salir). Diagnóstico en
    Más → En vivo (solo admin).
  - Web (`rakun-web/app/realtime.js`, misma rama local): el gestor también se actualiza solo, **sin interrumpir** fichas,
    ventanas, campos en uso ni editores (muestra "Hay cambios · Actualizar").
- **Prueba medida** (2026-11-09, emulador Pixel_10, cuenta real de Wilmer). Solicitud `PRUEBA APP` creada igual que el
  formulario público (misma llave y regla; sin el píxel de Meta para no ensuciar campañas). Reloj del emulador
  corregido (iba 1,563 s ± 0,025 s atrasado):

  | Prueba | Creada | Llegó a la app | Demora |
  |---|---|---|---|
  | 1 | 16:36:32.130 | ≈16:36:32.6–33.1 (sin milisegundos) | < 1 s |
  | 2 | 16:38:46.812 | 16:38:47.542 | **0,73 s** |
  | 3 | 16:38:56.174 | 16:38:56.711 | **0,54 s** |

  Objetivo < 3 s: **cumplido**. Un cliente **sin sesión** escuchando `leads` recibió **0 avisos** en las 3 pruebas (RLS
  funciona en vivo). Corte de red: a los 4 s sale "Sin conexión" y al volver se reconecta solo a "En vivo".
- **Con Wilmer (2026-11-09):** probó el gestor web local (cambios entre pestañas y en la app). Las 3 solicitudes `PRUEBA APP`
  se borran con un SQL exacto (solo esas 3 filas) que corre Wilmer: la app no tiene permiso de borrar.
- **Web sin publicar:** por decisión de Wilmer la rama `fase-18/tiempo-real` de rakun-web queda local (no Netlify) hasta que él diga.
  "Cambio en la app → se ve en la web" se prueba cuando exista la primera sección que escribe (Fase 6).

### 2026-11-09 · Fase 6 · 01 Solicitudes
- **Qué se hizo:** lista por estado (dirección A) con contador, filtro por mundo, buscador, llamar a un toque, píldora
  "N nuevas" en vivo; ficha con Llamar · WhatsApp (mismo mensaje de la web) · Correo, plan elegido, anuncio, estado y
  responsable en hojas, notas que se guardan solas, "Hacer cliente" + acceso al portal (Edge Function `invitar`, enlace por
  `cuenta.html`), eliminar (solo admin). Sin conexión: se ve lo guardado y no se escribe. "Cotizar" llega con P2.
- **Paridad:** `util.js` (waNumber, safeUrl, initials) probado contra el original; encontró que el navegador normaliza los
  enlaces (barra final, dominios inválidos) y se igualó.
- **Probado:** 72 pruebas; capturas con datos de ejemplo en los dos temas (`design/capturas/comparacion/solicitud*`);
  en el emulador con datos reales: lista y ficha, y **cambio de estado de una solicitud PRUEBA APP desde la app** (pasó a Reunión).
  No se probó crear accesos reales (regla: nada de invitaciones reales de prueba).

### 2026-11-09 · Fase 6 · 02 Clientes
- **Qué se hizo:** lista con buscador y filtro Todos / Con acceso / Sin acceso, mundos de cada cliente (sacados de sus
  proyectos), llamar a un toque, "Crear acceso" en la fila; ficha en hoja con Llamar · WhatsApp · Correo, datos y
  "Crear acceso / Nuevo enlace"; "+" → Nuevo cliente (nombre, marca, correo, WhatsApp, departamento → ciudad con buscador)
  que al guardar abre el acceso, igual que la web. El enlace de acceso ahora también se comparte con la hoja de Android
  (`share_plus` 13.3.1). Eliminar cliente queda en la web (P3).
- **Paridad:** la lista de 33 departamentos / 1104 municipios se **genera** desde `colombia.js` de la web
  (`node tool/generar_colombia.mjs`); `parse` de `ubicacion.js` probado contra el original (`test/paridad/ubicacion.json`).
- **Ajustes de diseño:** botones Llamar · WhatsApp · Correo pasan a un componente común (`RkAcciones`, ícono arriba:
  no parte palabras en 360 dp); las hojas inferiores tapan la barra de abajo; Más dice "Abrir" en lo que ya funciona.
- **Probado:** 87 pruebas; capturas de ejemplo `52-clientes`, `53-nuevo-cliente`, `54-cliente` (dos temas); en el emulador
  con datos reales: lista (2 clientes, mundos correctos) y **crear un cliente PRUEBA APP desde la app** (se guardó como
  "Manizales, Caldas" y abrió el acceso; no se creó el acceso). No se probó en el teléfono el aviso de correo repetido.

### 2026-11-09 · Fase 6 · 03 Proyectos (rama fase-6/proyectos, fusionada 2026-11-10)
- **Qué se hizo:** lista con filtro Activos / Redes / Producción / Web / Míos / Terminados, buscador, etapa y "N vencidos";
  ficha con etapa (la ve el cliente), estado y a cargo en hojas, fechas y enlace a su cotización; entregables como
  tarjetas que se editan en una hoja (nombre, tipo, fecha límite, lo hace, lo revisa, estado, brief, ver entrega, quitar);
  "+" nuevo entregable; cargar la plantilla del mundo; "+" nuevo proyecto (cliente, tipo, nombre, plan, fechas, a cargo).
  «Dinero del proyecto» y la pestaña Cotizaciones llegan con P2. Parrilla del proyecto llega con 04 Parrillas.
- **Paridad:** etapas, plantillas, tipos y estados se **generan** desde content.js y quote-sources.js
  (`node tool/generar_proyectos.mjs`); fechas límite a las 6 p. m. como la web; plazos (vencido/hoy/semana) como `bucket`.
- **Común:** `RkOpcion`, `elegirEnHoja` (con buscador), `RkCampoElegible`, `RkAvatar`; Solicitudes y Clientes los usan.
- **Probado:** 98 pruebas; capturas `60-proyectos`, `61-proyecto`, `62-entregable` (dos temas, reloj fijo).
  **Emulador, datos reales (2026-11-10):** lista con los 2 proyectos reales; se creó `PRUEBA APP proyecto` bajo
  `PRUEBA APP cliente` (sin a cargo), se cargó la plantilla de Redes (6 entregables, fechas desde hoy), se cambió un
  entregable a "En curso" y la etapa a "Guiones"; la lista y la ficha se actualizaron solas.
- **Arreglos tras la prueba:** en supabase_flutter `.order()` sin dirección ordena de **mayor a menor** (en la web es al
  revés): clientes, equipo y orden de entregables ahora `ascending: true`. Aire bajo la ficha para que el "+" no tape
  el último botón. El reloj fijo `reloj` pasó a `core/utils/fechas.dart` y Hoy lo usa (su captura cambiaba cada día).

### 2026-11-10 · Fase 6 · 00 Hoy (rama fase-6/hoy)
- **Qué se hizo:** saludo + resumen ("Tienes N pendientes en M proyectos · X vencidos · Y para hoy"); mis pendientes en
  grupos Vencido · Te toca revisar · Hoy · Esta semana · Más adelante · Sin fecha; Pendientes / Terminados y filtros
  Proyecto y Tipo (en hojas); solicitudes nuevas (3); mensajes sin ver (3) con «Marcar visto»; «Lo que ganas»
  (por cobrar y en curso). **Tarea**: estado, quién revisa, tipo, brief, mi entrega, nota y lo que gano; **Entregar** con
  enlace o archivo (cámara, galería o archivos, hasta 50 MB, a la carpeta privada `entregas`). **Revisar**: ver la entrega,
  Aprobar o Devolver con nota (y ronda extra pagada si la tarea tiene valor de ronda, RPC `extra_round`).
  Avisos en la barra: pendientes en Hoy y solicitudes nuevas en Solicitudes.
- **Paridad:** mismas consultas que `viewPending`; regla al entregar (revisor distinto de mí → En revisión, si no →
  Aprobado); nota "Devuelto: …"; ruta del archivo como `uploadDelivery`; `pesos()` = `cop()`.
- **Paquetes nuevos:** `file_picker 13.3.3` y `image_picker 1.2.4` (pub.dev). OJO: file_picker 13 cambió a
  `FilePicker.pickFiles()` estático que devuelve una lista.
- **Quedan para después (anotado en la auditoría):** «Agenda de hoy» llega con 02 Agenda; «Seguimiento de campañas»
  con 11 Métricas.
- **Probado:** 115 pruebas (9 nuevas de Hoy) y capturas 10–15 en los dos temas. **Emulador con datos reales:** en
  `PRUEBA APP proyecto` se asignó una tarea a Wilmer y otra para que él la revise; se entregó una **foto de la cámara**
  (subió a `entregas` y se abrió con enlace firmado), se **devolvió** con nota y se **aprobó**; los avisos y las listas
  se actualizaron solos.

### 2026-11-10 · Fase 6 · 05·06 Agenda (rama fase-6/agenda)
- **Qué se hizo:** grabaciones y reuniones en una sola agenda (Todo / Grabaciones / Reuniones); «Pedidas por clientes»
  arriba con CONFIRMAR («Ponle fecha»); luego por día (Hoy, Mañana, fecha); el reloj muestra las anteriores.
  **Grabación**: cuándo, estado y respuesta del cliente, Cómo llegar (Google Maps), Llamar y WhatsApp al cliente,
  lugar, proyecto, equipo y qué prepara el cliente. **Programar/editar/eliminar** grabación (cliente, proyecto, fecha,
  hora, duración, estado, lugar con buscador, dirección, equipo obligatorio, qué prepara, «ya acordamos la nueva fecha»)
  y reunión (cliente, tema, tipo, fecha, hora, Meet, con quién, duración, estado, acuerdos).
  **Hoy** ya muestra «Agenda de hoy» (grabaciones y reuniones de hoy + pedidas). Aviso en la barra: reuniones pedidas.
- **Paridad:** tipos y estados se **generan** de content.js (`node tool/generar_agenda.mjs`); el buscador de lugares es
  Photon/OpenStreetMap como places.js y `toPlace` se compara con el ORIGINAL (`node test/paridad/generar_lugares.mjs`);
  mismas reglas: próximas desde hace 2 h, equipo obligatorio salvo cancelada, la respuesta del cliente se reinicia al
  cambiar la fecha.
- **Arreglo general:** la caché sin conexión ya no tapa errores de la base de datos (antes, un registro borrado se
  mostraba como "sin conexión"); solo se usa cuando de verdad no hay conexión.
- **Probado:** 131 pruebas (8 de Agenda) y capturas 70–73. **Emulador con datos reales:** se vio una grabación real
  anterior; se programó una grabación PRUEBA APP con lugar buscado ("Teatro Fundadores", Manizales), se abrió Cómo
  llegar en Google Maps, se editó y se **eliminó**; se agendó y **eliminó** una reunión PRUEBA APP. No quedó nada.
  Sin probar con datos reales: confirmar una reunión pedida (hoy no hay ninguna) y Llamar/WhatsApp (el cliente de
  prueba no tiene teléfono).

### 2026-11-10 · Fase 6 · 04 Parrillas (rama fase-6/parrillas)
- **Qué se hizo:** proyecto de Redes + mes (‹ ›); vista **lista por día** o **mes** (calendario con una marca por pieza
  del color de su estado; tocar un día muestra sus piezas o agrega una); contadores por estado; «Ver red» atenúa lo que
  no va en esa red; barra **Enviar al cliente** (lo "Lista" pasa a "Por aprobar", con confirmación); **Duplicar al mes
  siguiente** como borrador (con confirmación); **ficha de pieza** en hoja: aviso del cambio que pidió el cliente,
  título, formato, estado, fecha, hora, redes, texto, texto para TikTok/YouTube, enlaces (video/diseño, guion, post
  publicado), a cargo, pauta, eliminar. **Ir a la parrilla** desde la ficha de un proyecto de Redes.
- **Paridad:** redes, formatos y estados se **generan** de content.js (`node tool/generar_parrilla.mjs`); duplicar copia
  igual que la web (día recortado al último del mes, `copy_variants` entero, sin enlace publicado).
- **Probado:** 143 pruebas (6 de Parrillas) y capturas 80–82. **Emulador con datos reales:** «Ir a la parrilla» desde
  `PRUEBA APP proyecto`; se creó una pieza PRUEBA APP "Lista", se **envió al cliente** (pasó a "Por aprobar"), se
  **duplicó** a diciembre como borrador y se **eliminaron** las dos. No quedó nada. Los proyectos reales no tienen piezas
  en noviembre, así que la vista con datos reales llenos se ve en las capturas de ejemplo.

### 2026-11-10 · Fase 6 · Mensajes (rama fase-6/mensajes)
- **Qué se hizo:** pantalla propia (en la web está dentro de 10 Equipo): Todos / Para mí / Fijados; tarjetas con autor,
  destino ("todo el equipo", "para Sofía", "equipo de Videoclip"), NUEVO y MARCAR VISTO, "Visto por N" (o Visto / Sin
  ver si es para una persona) para quien lo escribió o el admin; fijar/desfijar y borrar (con confirmación); escribir
  abajo con «Para»: todo el equipo, una persona o el equipo de un proyecto activo, y «Fijar arriba». Aviso en la barra:
  mensajes sin ver. Quién lo ve lo decide la base de datos (`message_for_me`), igual que en la web.
- **Probado:** 150 pruebas (5 de Mensajes) y captura 90. **Emulador con datos reales:** se publicó un mensaje PRUEBA APP
  solo para el equipo de `PRUEBA APP proyecto` (solo Wilmer), se fijó y se **borró**. No quedó nada. Arreglado: el
  teclado volvía a abrirse solo al cerrar un menú. Tras la revisión de Wilmer: «Para» ahora se ve como campo elegible (borde y flecha).

### 2026-11-27 · Fase 19 de la web comprobada y preguntas de negocio
- **Qué se hizo:** Wilmer corrió `supabase/fase19_comprobar.sql` en producción → «H1 OK · H2 OK · H3 OK · H7 OK · H10 OK».
  La consulta se ajustó porque no había nadie del equipo sin Proyectos ni plata: ahora usa cualquier persona del equipo
  y le quita esos permisos solo durante la prueba (todo se deshace).
- **Decisiones de Wilmer:** el descuento de una cotización **sigue todos los meses** en Redes, repartido en proporción
  (Redes $1.000.000 + Web $2.000.000 con $300.000 de descuento → Redes paga $900.000 cada mes); la comisión del manager
  se calcula **sin** descuento, como antes. La ronda extra se sigue decidiendo a ojo.
- **Dónde:** rakun-web, rama local `fase-19/hallazgos` (commit fff7e6f), **sin publicar**. Probado con Node en 5 casos.

### 2026-11-27 · Fase 6 · 07 Documentos (rama fase-6/documentos) · empieza P2
- **Qué se hizo:** Más → Documentos: filtro por cliente, carpetas con su cuenta, mes y orden (más recientes, más
  antiguos, A–Z), agrupado por mes, búsqueda; cada fila con tipo (PDF, JPEG, LINK…), cliente, proyecto, fecha, peso,
  quién lo subió, «lo ve el cliente» y estado. Abrir = enlace temporal de 5 minutos. Opciones: estado, «lo ve el cliente»
  y eliminar (borra también el archivo). Subir: **Escanear**, Galería, Archivos (máx. 25 MB, privado) o guardar un enlace.
- **Paquete nuevo:** `google_mlkit_document_scanner` 0.7.2 (pub.dev, 10-nov-2026): el escáner de Google para el botón
  «Escanear» del diseño aprobado. La primera vez Android descarga el módulo (unos segundos).
- **Probado:** 158 pruebas (8 de Documentos, con paridad contra `content.js` original: nombres de archivo, pesos,
  carpetas, estados y límite). **Emulador con datos reales:** se abrió un documento real (Chrome con el enlace de 5 min);
  se escaneó una hoja, se guardó como «PRUEBA APP documento» en `PRUEBA APP cliente` (solo equipo), se le cambió el
  estado y se **eliminó** desde la app: la fila ya no está. El archivo se borra con la misma orden de la web; no pude
  listar Storage desde aquí para verlo; si quedara, estaría en `documentos/<id de PRUEBA APP cliente>/` (Storage no se borra en cascada).

### 2026-11-27 · Fase 6 · 03 Cotizaciones y pagos (rama fase-6/cotizaciones)
- **Qué se hizo:** Más → Cotizaciones: pestañas Borrador / Enviada / Aceptada / Anticipo / Archivo, con lo pagado y si el
  cliente la abrió. Editor que se guarda solo: cliente, nombre, validez, quién atiende; bloques (Redes, Producción, Página),
  líneas desde planes, cambios al plan, carta del club, librería, tarifas o línea libre; **cambiar partes de un plan**;
  descuento, IVA, forma de pago y cuotas; enviar (WhatsApp, correo, compartir); rechazar y eliminar; **registrar pago**
  (con el primero se crean los proyectos con sus entregables).
- **Cuentas iguales a la web:** `lib/features/cotizaciones/domain` porta quote-calc, piezas, quote-plan, quote-sources, pagos y
  comisiones. Los datos de fábrica se generan desde la web (`node tool/generar_catalogo.mjs`). Paridad:
  `node test/paridad/generar_cotizaciones.mjs` ejecuta el JS original → 40 cotizaciones, 42 planes con cambios y 960 juegos de
  comisiones idénticos (con el descuento proporcional y el arreglo H6).
- **Pago en un solo paso (H5):** rakun-web `supabase/fase20.sql` (`register_quote_payment`), probado primero en una base de
  práctica (PGlite) y corrido por Wilmer en producción. La web lo usa igual (rama `fase-20/pago-en-un-paso`, sin publicar).
- **Probado en emulador con datos reales (con permiso de Wilmer):** «PRUEBA APP cotización» (COT-2026-009) en
  `PRUEBA APP cliente`: plan con la grabación quitada ($1.990.000 → $1.290.000), enviada, y un pago de $1.000 sin comprobante
  y sin invitación → «Anticipo pagado», saldo $1.289.000 y el proyecto «Redes · PRUEBA APP cliente» con sus 6 entregables
  (fechas correctas). El segundo pago ya no ofrece crear proyectos. Todo cae al borrar `PRUEBA APP cliente`.

### 2026-11-27 · Fase 6 · «Cotizar» desde la solicitud y Dinero del proyecto (rama fase-6/dinero)
- **Cotizar:** en la ficha de la solicitud, «Hacer cliente» + «Cotizar» (como el diseño). Crea el cliente si no existe,
  pasa la solicitud a Propuesta (si estaba antes) y abre una cotización nueva con el plan y el mundo que pidió.
- **Dinero del proyecto:** pestaña «Dinero» en la ficha (solo quien ve plata): cobra el cliente (en Redes, el mes con el
  descuento proporcional), pagos al equipo, comisión del manager, queda RAKÜN; lo sugerido por 09 → Tarifas y pagos;
  «Llenar los pagos vacíos con lo sugerido»; editar el pago de cada tarea; «Registrar pago del mes N» en un solo paso
  (fase20.sql); pagos del cliente y comisiones. Cuentas en `lib/features/proyectos/domain/dinero.dart` (4 pruebas).
- **Probado en emulador:** en «Redes · PRUEBA APP cliente»: cobra $1.290.000, pagado $1.000, comisión del mes $0 (Wilmer
  ve todas: el pago de prueba no creó comisión), sugerido Manager $129.000 · Edición $720.000 (cuadra a mano), y
  «Llenar pagos» puso $720.000 en «Ediciones del mes». «Cotizar» en la solicitud «PRUEBA APP · sincronización» creó el
  cliente `PRUEBA APP · sincronización` y la pasó a Propuesta; la cotización no se guardó (no se tocó).

### 2026-11-28 · Fase 6 · 11 Métricas (rama fase-6/metricas)
- **Qué se hizo:** Más → Métricas con las pestañas del diseño: **RAKÜN** (visitas, solicitudes, WhatsApp, cotizaciones,
  vendido y cobrado; por anuncio con su costo por solicitud; páginas, «¿Qué buscas?», embudo, de dónde llegan, WhatsApp
  por página/botón/anuncio, planes pedidos y vendidos), **Campañas** (8 indicadores con semáforo de forma y color, la «i»
  con su explicación, campañas → conjuntos → anuncios → quién llenó el formulario, orden y fijadas, y el **seguimiento**:
  tareas, revisiones del día N, la regla de responder en 15 min, plantilla de lanzamiento) y **Clientes** (resultados de
  su cuenta de Meta). La «?» abre el glosario; el admin cambia los rangos y puede «Actualizar ahora». Conectar cuentas de
  Meta y su token queda en la web (decisión de la auditoría).
- **Paridad:** metricas.json: 7 totales · 88 formatos · 7 anuncios · 4 campañas · 12 órdenes · 16 tareas ejecuta metas.js, admin-meta.js y admin-campanas.js originales con
  un reloj fijo y la hora de Colombia → 8 pruebas idénticas (métricas, formatos, rangos, anuncios, campañas, orden,
  vencimientos, regla de leads, pista de la revisión).
- **Probado en emulador con datos reales:** RAKÜN (219 visitas, 2 solicitudes, vendido ,4 M), Campañas (la campaña real
  con sus conjuntos y anuncios, «Día 40», y su seguimiento con la regla asignada a Santiago) y Clientes (ninguna cuenta
  conectada: estado vacío). Arreglado de paso: las rejillas dejaban un espacio en blanco arriba (también en la parrilla).

### 2026-11-28 · Fase 6 · 12 Tarifario (rama fase-6/tarifario) · P2 completo
- **Qué se hizo:** Más → Tarifario: todo lo que se vende (planes de Redes, carta del club, web y producción) con pestañas y
  buscador; «Tu pago» (lo que se lleva quien mira según 09 → Tarifas y pagos; el admin ve lo que se le paga al manager);
  «Piezas de cada plan» con el aviso de si la suma cuadra con lo publicado. Al tocar un producto: precios, «Tu pago» por
  partes, «Armar cotización», WhatsApp y Copiar.
- **Paridad:** `node test/paridad/generar_tarifario.mjs` → 3 pruebas idénticas (productos de fábrica y publicados, «Tu pago»
  de 4 personas con distintas partes, piezas de cada plan).
- **Probado en emulador con datos reales:** precios publicados, «Tu pago» (Equilibrio: edición $720.000, grabación $420.000)
  y las piezas («✓ Cuadra con el precio publicado»). No había pantalla en el prototipo: se usó el sistema aprobado.

### 2026-11-28 · Fase 6 · Seguimiento en Hoy, 10 Equipo, Eliminar cliente y P3 (ramas fase-6/seguimiento-hoy, equipo y p3)
- **Hoy:** la caja «Seguimiento de campañas» con lo asignado a cada persona (como Mis pendientes de la web: la línea «Hoy es
  la revisión día N…», atrasadas y la regla de los leads) y suma al aviso de Hoy. Paridad con myFollowups/myFollowupsBadge
  originales (`node test/paridad/generar_metricas.mjs`). Día de campaña limitado a 0–365 con mensaje claro.
- **10 Equipo** (faltaba; era P1/P2): Personas (área y permisos para el admin; invitar con el mismo «Crear acceso»), Carga de
  trabajo con «Reasignar» (en la web se arrastra) y Pagos y comisiones (marcar pagado, con confirmación).
- **Eliminar cliente** (admin): muestra qué se borra y pide escribir el nombre; borra primero los archivos y luego
  `delete_client`, como la web.
- **08 Nuestro trabajo** (simplificada aprobada): lista con filtro, publicar/borrador, ★ en el Inicio (máx. 4), videoteca,
  orden ↑↓, editar textos y portada (WebP de máx. 2000 px con flutter_image_compress 2.5.1), crear en borrador y eliminar
  con sus archivos. Videos, galerías, reels y manual en PDF siguen en la web.
- **09 Planes y precios:** Recibo en consulta (y métodos de pago para el admin), Inicio (prender/apagar testimonios y
  publicar) y 🔒 Tarifas y pagos (comisión del manager, pagos por pieza y quién cubre cada rol) con las mismas cuentas de
  la web. El catálogo y las piezas siguen en la web (decisión de Fase 2).
- **Ícono:** el isotipo sobre crema (assets/icono, flutter_launcher_icons 0.14.4); antes salía el de Flutter.
- **Probado en emulador con datos reales**, sin tocar nada real: permisos (solo mirar), reasignar ida y vuelta una tarea de
  prueba, Tarifas (cambiar un % y descartar). Creados y borrados desde la app: una tarea «PRUEBA APP seguimiento», el cliente
  «PRUEBA APP cliente» (con su proyecto, cotización y pagos de prueba) y un proyecto «PRUEBA APP trabajo» con su portada.

### 2026-11-30 · Datos de ejemplo para la evaluación y prototipo del portal del cliente (rama demo/profesor-y-portal)
- **Qué:** (1) `docs/demo/`: datos de ejemplo «PRUEBA APP DEMO» para que un profesor evalúe la app, su limpieza y la guía
  (`docs/demo/LEEME.md`). (2) Prototipo del **portal del cliente** dentro de la app: 6 pantallas en `design/pantallas/portal-*.html`
  y la matriz de paridad contra `portal.js` en `design/APROBACION_PORTAL.md`.
- **Por qué:** Wilmer decidió cargar los datos en producción (sabiendo que el profesor también verá lo real) y pidió el portal
  porque es indispensable. El portal estaba fuera del encargo original, así que primero va el diseño.
- **Cómo se comprobó:** los datos de ejemplo se corrieron en PGlite (Postgres local) después de cargar schema.sql y fase2 a fase20.
  La primera corrida crea 4 solicitudes, 4 clientes, 2 proyectos y 6 posts; la segunda no duplica nada; la limpieza deja todo en 0.
  Las capturas del portal salieron con `SOLO=P npm run capturas` (en `design/tools`).
- **Falta:** Wilmer corre `demo_datos.sql` e invita al profesor; `DISEÑO APROBADO` del portal antes de montarlo en Flutter.

### 2026-11-30 · Portal del cliente en la app (rama fase-7/portal) · versión 0.5
- **Qué:** Wilmer aprobó el diseño del portal (variante B, «Diseño aprobado») y pidió que el **fondo predeterminado sea
  claro** (crema). Hecho:
  - Tema claro por defecto para toda la app (quien ya eligió uno lo conserva): `lib/design_system/apariencia.dart`.
  - Un cliente que entra ya no ve «Sin acceso»: va a **su portal** (`/portal`); el equipo no puede abrir el portal.
  - `lib/features/portal/`: Inicio (01 Te toca · 02 Tus proyectos con línea de tiempo · 03 Lo próximo · 04 ¿Hablamos?),
    Parrilla (muro de piezas, aprobar o pedir cambio con atajos), Agenda (+ pedir reunión con Cal.com o escribiendo),
    Grabación (Confirmo · Otra fecha · Cómo llegar · quién va · «Ten listo» guardado en el teléfono), Documentos
    (carpetas, abrir con enlace de 5 min, enviar material por foto, galería, archivo o enlace) y Cuenta (WhatsApp y correo
    públicos de RAKÜN, quién está a cargo, apariencia, contraseña, salir).
  - Mismas consultas y RPC que `portal.js` (`review_post`, `respond_shoot`, `team_members`); lo que ve el cliente lo filtra RLS.
    No hizo falta SQL nuevo.
- **Cómo se comprobó:** `flutter analyze` sin problemas; **235 pruebas** OK (nuevas: `test/features/portal_test.dart` con la
  lógica, 8 casos de rutas del cliente y `test/visual/portal_test.dart` con 18 capturas del portal en los dos temas).
- **Falta:** probarlo con una cuenta de cliente real (ver `docs/demo/LEEME.md`, punto 4) en el teléfono.

### 2026-11-30 · Ícono negro con el ojo y entrada con barra de carga (rama fase-7/portal)
- **Ícono:** solo el ojo de la app sobre la noche (#010221). Se genera con el mismo componente del ojo:
  `flutter test tool/icono/generar_icono_test.dart` y luego `dart run flutter_launcher_icons`
  (`adaptive_icon_foreground_inset: 0`, porque el margen de 16 % que pone el paquete achicaba el ojo).
- **Entrada:** el ojo sobre la textura de la intro web (grano y polvo que hierve) y la barra de carga de la web con sus
  mensajes. La barra solo llega al 100 % cuando cargaron la sesión, el perfil y la primera pantalla (Hoy o el portal), así que
  al entrar ya no aparece la lista «cargando».
- **Comprobado en el emulador** (Pixel_10) con la cuenta de Wilmer: ícono en la pantalla de inicio, entrada con «Listo,
  bajemos 090 %» y Hoy con sus datos al terminar. 241 pruebas OK. Nota: la versión de prueba (debug) tarda ~10 s en mostrar
  la primera pantalla en el emulador; la versión final es mucho más rápida.

## 10. Estado actual y próximos pasos

- ✅ Fase 0 · ambiente listo y comprobado.
- ✅ Fase 1 · repositorio y organización.
- ✅ Fase 2 · auditoría (`docs/AUDITORIA_GESTOR.md`). Wilmer aprobó el alcance, la prioridad P1/P2/P3 y las funciones "solo web".
- ✅ Fase 3 · diseño **aprobado** el 2026-11-09 (etiqueta `v0.1-diseno-aprobado`). Sistema oficial en `DESIGN.md`.
- ✅ Fase 4 · base de la app (etiqueta `v0.2-base`), probada con la cuenta real de Wilmer.
- ✅ Fase 5 · en vivo (etiqueta `v0.3-sync`, medido < 1 s). La parte web queda en rama local de rakun-web, sin publicar.
- ⏭️ Fase 6 · montaje por secciones (P1): ✅ Solicitudes · ✅ Clientes · ✅ Proyectos · ✅ Hoy (sin campañas) · ✅ Agenda · ✅ Parrillas · ✅ Mensajes. **P1 completo** y probado por Wilmer en su teléfono. P2: ✅ Documentos · ✅ Cotizaciones y pagos · ✅ Cotizar desde la solicitud · ✅ Dinero del proyecto · ✅ Métricas · ✅ Tarifario. **P2 completo.** ✅ Equipo · ✅ Seguimiento en Hoy. P3: ✅ Nuestro trabajo · ✅ Planes y precios (Recibo, Inicio, Tarifas) · ✅ Permisos, áreas e invitar · ✅ Eliminar cliente. **Fase 6 completa** (2026-11-28). Sigue: APK de prueba (0.4) y Fase 7 (calidad).
