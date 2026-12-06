# RAKÜN Gestor (rakun-app) · memoria de trabajo para Claude Code

Responsable y aprobador único: **Wilmer Alejandro Buriticá** (RAKÜN Visual Design).
Hablar siempre en español claro; explicar cada término técnico en una frase.

El encargo completo está en `docs/PROMPT_RAKUN_APP.md`. **Léelo entero al empezar cada sesión.**
Es la fuente de las fases, reglas y puntos `ALTO`.

## Rutas
- Web (repo `Wilmer19png/rakun-web`, se publica en Netlify): `C:\Users\wburi\PÁGINA WEB RAKÜN`
  (la ruta tiene espacio, Á y Ü; no importa porque la web no se compila. No moverla).
- App (este repo, Flutter): `C:\Users\wburi\rakun-app` (ruta sin espacios ni tildes).
- Supabase de PRODUCCIÓN: `https://ajbydapzrtfagmcpglte.supabase.co` (llave publicable en `rakun-web/app/config.js`).
- Sitio público: https://rakundesigns.netlify.app
- Migraciones: SOLO en `rakun-web/supabase/` (no copiarlas aquí).

## Reglas que no se negocian (resumen; detalle en el prompt, sección 4)
1. Detenerse en cada `ALTO`. El diseño solo se aprueba con el texto exacto `DISEÑO APROBADO`.
2. Producción: nada de DROP/TRUNCATE/borrados masivos/cambios de estructura sin mostrar el SQL y recibir aprobación.
   Migraciones aditivas y re-ejecutables. Datos de prueba con prefijo `PRUEBA APP`, y limpiarlos.
   Nunca `delete_client` sobre reales, ni pagos/comisiones/invitaciones reales de prueba.
3. Secretos: no pedirlos por chat. Nunca subir `.env*`, `env.json`, `key.properties`, keystores ni `service_role`. Revisar antes de cada push.
4. `rakun-web`: nunca push a `main` (publica la página). Todo en rama; Wilmer decide cuándo fusionar.
5. Nada se elimina en silencio: matriz de paridad con decisión por función.
6. No inventar datos en la app real.
7. Comprobar antes de decir que algo funciona.
8. Versiones reales consultadas (pub.dev / flutter), no de memoria.
9. Mantener este archivo con el estado actual.

## Decisiones confirmadas
- Identificador Android: **`com.rakundesigns.app`** (permanente). Nombre visible: **RAKÜN Studio**.
  En Fase 4: `flutter create --org com.rakundesigns --project-name app` o ajustar `applicationId`/`namespace` y la etiqueta.
- El portal de clientes irá en esta MISMA app y con la misma marca (fase posterior). En v1, rol `cliente` → acceso negado.
- Usuario principal: Wilmer (admin). Usos: rodajes, calle entre citas, revisión rápida y también trabajo largo (cotizaciones).
- Skills del proyecto: Impeccable 4.8.1 (+hooks en `.claude/settings.local.json`, ignorado por Git) y frontend-design (commit 41bbe19).
- `PRODUCT.md` (plataforma android) y `DESIGN.md` (APROBADO, sistema móvil oficial) en la raíz. `.impeccable/design.json` copiado de la web.
- Al diseñar (Fase 3) cargar `.claude/skills/impeccable/reference/android.md`.
- Hay un repo Git vacío accidental en `C:\Users\wburi\.git` (sin commits ni remoto). No tocar sin permiso de Wilmer.

## PENDIENTES (Wilmer, 2026-11-30: «déjalo en pendientes») · retomar desde aquí
Todo fusionado a main (2026-12-06). APK publicado: build/app/outputs/flutter-apk/RAKUN-Studio.apk (0.6, firmado).
De Wilmer:
1. Probar el APK 0.5 en su teléfono: ícono (ojo sobre noche), entrada con barra, tema claro, Hoy con contadores y
   secciones numeradas, Proyectos con tarjetas desplegables, y el portal con la cuenta de ejemplo → si todo bien,
   **fusionar fase-7/portal a main** (incluye demo/profesor-y-portal).
2. Correo de invitaciones (hoy «Error sending invite email» porque Supabase no tiene SMTP propio): crear contraseña de
   aplicación en Gmail rakundesigns@gmail.com y ponerla en Supabase → Authentication → Emails → SMTP (smtp.gmail.com:465);
   pegar plantillas `docs/correos/invitacion.html` (asunto «Tu acceso a RAKÜN») y `recuperar.html` («Cambia tu contraseña
   de RAKÜN»); probar. Mientras tanto: usar «Enlace». Si un intento fallido dejó el usuario a medias → Auth → Delete user.
3. Demo para el profesor (datos ya cargados en producción): invitarlo (Más → Equipo → Invitar); cuenta de cliente de
   ejemplo con `docs/demo/demo_acceso_cliente.sql` (usuario sonrisa.demo@example.com creado a mano con Auto Confirm).
   Al terminar: borrar ambos usuarios en Auth y correr `docs/demo/demo_limpiar.sql`.
4. Limpiezas viejas: lead «PRUEBA APP · sincronización» y quizá una foto de prueba en Storage `entregas/`.
Ideas propuestas, sin decidir: acortar «Seguimiento de campañas» a «Campañas»; menos texto en filas (iniciales en vez de
«lo revisa X»); más datos al desplegar un proyecto (dinero, próxima grabación).
Después: Fase 7 (calidad) y Fase 8 (entrega: keystore, APK firmado, guía).
Nota: el emulador y el servidor del prototipo se cerraron por falta de memoria (no es un fallo); no reabrir sin pedirlo.

## Estado actual · 2026-11-30 (lo más reciente primero)
**PUBLICADO 2026-12-06 (Wilmer: «fusiona ya todo»):** web main 8db2ef9 (fase 21, Netlify ya sirve el pie y el bloque del portal);
app: fase-7/portal (incluye demo/profesor-y-portal) fusionada a main 9eb04df, 244 pruebas OK. No quedan ramas sin fusionar.
Pendiente: que Wilmer pruebe el APK 0.6 release en su teléfono.
**DESCARGA DE LA APP + APK FIRMADO (2026-12-06):** Wilmer eligió: aviso discreto en pie de página + bloque en el portal
web; archivo en Supabase Storage (bucket público `app`, SQL `rakun-web/supabase/fase21.sql`, SIN correr); APK firmado ya.
Llave: `C:\Users\wburi\rakun-llaves\rakun-studio.jks` + key.properties (copia en android/key.properties, ignorado). Si se
pierde, no se pueden publicar actualizaciones → Wilmer debe respaldar esa carpeta. Versión 0.6.0+6. APK universal = 65,9 MB
(> 50 MB del plan gratis) → se publica `--split-per-abi` arm64: build/app/outputs/flutter-apk/RAKUN-Studio.apk (23 MB).
Web: rama LOCAL `fase-21/descarga-app` (commit 00c5e10, SIN push). Enlace fijo:
https://ajbydapzrtfagmcpglte.supabase.co/storage/v1/object/public/app/RAKUN-Studio.apk. Falta: probar el APK release en un
teléfono y que Wilmer decida publicar la rama web. 2026-12-06: bucket creado y APK SUBIDO (enlace responde 200, 24.234.964 bytes = mismo archivo).
**ARREGLOS 2026-12-06 (rama fase-7/portal, commit 763d011):** casillas en ventanitas fallaban al cerrarse
(«TextEditingController used after being disposed», p. ej. «Otra» forma de pago) → `soltarAlCerrar()` en
lib/core/utils/soltar.dart (8 lugares); «Otra» vacía = cancelar. Recuperar contraseña: el código está bien; falla el
envío del correo (Supabase sin SMTP, pendiente 2); ahora el mensaje sale en español. Error al cambiar tema: NO
reproducido en pruebas (Más, 3 temas, letra grande) → falta que Wilmer diga en qué pantalla y qué dice el error.
**ESTILO DE BLOQUES EN EL GESTOR (2026-11-30):** Wilmer aprobó la combinación portal+gestor en Hoy y pidió llevarla a todo: RkGrupo(icono:, color:, numero:) dibuja el encabezado de bloque (lib/design_system/bloques.dart); sin ícono queda el mono de siempre (listas de opciones). Hoy con 3 contadores. Tema claro forzado UNA vez para todos (clave rk-tema-claro-2026-11-30 en apariencia.dart).
**ÍCONO + ENTRADA (2026-11-30):** ícono = solo el ojo sobre noche (tool/icono/generar_icono_test.dart + `dart run flutter_launcher_icons`, inset 0, fondo #010221); entrada con textura de la intro web y barra de carga real (entrada_page.dart, entradaListaProvider es Notifier). Probado en emulador.
**PORTAL MONTADO (rama fase-7/portal, versión 0.5.0+5).** Wilmer escribió «Diseño aprobado» (variante B) y pidió fondo predeterminado claro (hecho: Apariencia.claro por defecto). Cliente → `/portal` (rutas.dart decidirRuta); equipo no entra al portal. lib/features/portal/{domain,data,presentation}. Contacto = wa.me/573504461460 y rakundesigns@gmail.com (los públicos de la web). 235 pruebas OK (goldens portal-*). FALTA: probar con cuenta de cliente real y fusionar a main.
**Rama `demo/profesor-y-portal` (2026-11-30).** Wilmer pidió: (1) datos de ejemplo + cuenta de profesor «con acceso a todo»;
eligió **en PRODUCCIÓN** (se le advirtió que el profesor verá clientes y dinero reales). `docs/demo/`: demo_datos.sql (solo inserts,
«PRUEBA APP DEMO», sin pagos/comisiones, re-ejecutable, cotizaciones DEMO-001/002, 4 leads → 4 avisos WhatsApp), demo_limpiar.sql,
LEEME.md. Probado en PGlite con schema+fase2..20 (scratchpad, se pierde). PENDIENTE: Wilmer corre demo_datos.sql e invita al profesor
(Más → Equipo → Invitar = equipo con perms null). No hay botón para quitar a alguien del equipo: Supabase → Auth → Delete user.
(2) **Portal del cliente en la app** · variantes A (portal-*.html) y B más gráfica (portal-b-*.html, proto/portal-b.css, `?rol=cliente-b`, capturas Q*); Wilmer CORRIÓ demo_datos.sql 2026-11-30; («indispensable»; antes fuera de alcance). Prototipo: design/pantallas/portal-*.html (6) con
`?rol=cliente` (barra Inicio·Parrilla·Agenda·Documentos·Cuenta), galería «Portal del cliente», capturas P*.png,
matriz y lista en `design/APROBACION_PORTAL.md`. **ALTO: esperar `DISEÑO APROBADO` del portal** antes de Flutter.
Pendiente de Wilmer: WhatsApp/correo de contacto en Cuenta. Cliente no ve posts borrador/lista (RLS). Sin SQL nuevo.

## Estado anterior · 2026-11-09
**FASE 3 APROBADA 2026-11-09** ("DISEÑO APROBADO", etiqueta v0.1-diseno-aprobado; DESIGN.md = oficial; cambiarlo requiere consultar a Wilmer).
**FASE 4 CERRADA 2026-11-09** (Wilmer entró con su cuenta real; etiqueta v0.2-base, fusionada a main). **FASE 5 en curso (rama fase-5/sync).** Proyecto Flutter en la raíz (lib/core, lib/design_system,
lib/features, app.dart). Correr: `flutter run --dart-define-from-file=env.json` (env.json local, ignorado).
54 pruebas: `flutter test` (permisos = perms.js vía test/paridad/permisos.json; regenerar con
`node test/paridad/generar_permisos.mjs`), rutas, goldens en test/visual (actualizar: `flutter test test/visual --update-goldens`).
Comparación prototipo|app: `node design/tools/lado-a-lado.mjs` → design/capturas/comparacion/.
Íconos: usar SIEMPRE `Symbols.<nombre>_sharp` (Symbols.x a secas es Outlined). Isotipo de la app: assets/brand (sin <style>).
Fase 5: fase18.sql CORRIDO en producción por Wilmer (17 tablas). App: lib/core/sync (en_vivo.dart, cache_lectura.dart), diag Más→En vivo.
Web: rakun-web rama LOCAL fase-18/tiempo-real (2 commits: fase18.sql+LEEME, app/realtime.js+admin.js+app.css). SIN push (Netlify).
Medido: 0,54–0,73 s; anon recibe 0. PRUEBA APP creadas: 3 leads (nombre "PRUEBA APP · sincronización") → Wilmer las borra.
FASE 5 CERRADA (v0.3-sync). Wilmer: NO publicar la rama web en Netlify todavía (créditos). Limpieza de las 3 PRUEBA APP: SQL dado a Wilmer.
**FASE 6 COMPLETA 2026-11-28** (Wilmer: «quiero finalizarlo todo para luego tener el apk»). Hecho y fusionado ese día: seguimiento asignado en «Hoy» (lib/features/hoy/domain/seguimiento_mio.dart, paridad en metricas.json), 10 Equipo (lib/features/equipo: personas, área, permisos, invitar, carga con Reasignar, pagos y comisiones) — OJO: faltaba y se había dicho «P2 completo» por error —, Eliminar cliente (eliminar_cliente_hoja.dart), 08 Nuestro trabajo (lib/features/trabajo, flutter_image_compress 2.5.1 → WebP), 09 Planes y precios (lib/features/planes: Recibo, Inicio, Tarifas y pagos), ícono = isotipo sobre crema (assets/icono, flutter_launcher_icons 0.14.4, `dart run flutter_launcher_icons`), versión 0.4.0+4. 195 pruebas. WEB PUBLICADA 2026-11-28 (Wilmer: «hazlo todo tu»): rama local publicar/fases-18-19-20 (fase-20 + fase-18, conflicto solo en LEEME) → main 70d6516, push; Netlify sirve realtime.js, todayCO y register_quote_payment. Ya no quedan ramas web pendientes. Siguiente: ALTO · APK 0.4 a Wilmer y luego Fase 7 (calidad). PRUEBA APP borrados desde la app: «PRUEBA APP cliente» (cascada) y «PRUEBA APP trabajo». Queda «PRUEBA APP · sincronización» (adb no escribe «·» ni «ó»: que Wilmer lo borre en Clientes → Eliminar) y quizá la foto de prueba en Storage entregas/. Antes:
(Métricas fusionado (lib/features/metricas; paridad `node test/paridad/generar_metricas.mjs`, requiere hora de Colombia). ✅ Tarifario fusionado 2026-11-28): P1 en orden; rama por sección. HECHO y fusionado: Solicitudes, Clientes, Proyectos, Hoy, Agenda, Parrillas, Mensajes = P1 COMPLETO (2026-11-10; sin Seguimiento de campañas → Métricas; caché solo ante falta de conexión, no ante PostgrestException; file_picker 13 = `FilePicker.pickFiles()` estático) (probado en emulador 2026-11-10; reloj fijo `reloj` en core/utils/fechas.dart para goldens; OJO supabase_flutter `.order()` por defecto es DESCENDENTE: poner siempre `ascending:`) (+ share_plus, RkAcciones, hojas con useRootNavigator, lib/core/datos generado con `node tool/generar_colombia.mjs`). Siguiente: ALTO · APK de prueba (debug, build/app/outputs/flutter-apk/app-debug.apk) para que Wilmer lo instale y opine. Wilmer (2026-11-10): «por el momento me funciona todo como está»; pidió que «Para» se viera seleccionable (hecho). Próximo: P2, tras las 2 preguntas de negocio (H1–H10 ya decididos: se corrigen). OJO adb: el teclado del emulador escribe con deslizamientos (swipe typing) si se desliza sobre él. Si el emulador se traba: cerrar Opera (usa ~10 GB), matar adb colgados, arranque en frío. PRUEBA APP pendientes de borrar por Wilmer: 3 leads + 1 cliente "PRUEBA APP cliente" (prueba-app-cliente@ejemplo.com, sin acceso; al borrarlo cae en cascada "PRUEBA APP proyecto" y sus 6 entregables) + 1 foto de prueba en Storage `entregas/<id de PRUEBA APP proyecto>/…` (no cae en cascada).
Fase 3: decisiones de Wilmer = **tema oscuro (defecto) y claro crema a elección** (2026-11-09,
reemplaza "oscuro siempre"; en claro nunca rosa pequeño sobre crema → navy + marca rosa; barra inferior noche en ambos),
inicio en pantalla "Hoy", barra inferior por rol, **Solicitudes = dirección A** (por estado). Mapa de navegación confirmado.
Prototipo hecho: `design/index.html` (galería) + `design/pantallas/*.html` (21) + `design/proto/` (app.css, app.js, eye.js copia, fuentes).
Abrir: doble clic en `design/ABRIR-PROTOTIPO.cmd` (o `node design/servir.mjs`) → http://localhost:5173. Con file:// falla (CORS): la galería lo avisa.
Capturas: `cd design/tools && npm install && npm run capturas` (Playwright 1.65.0, Chrome instalado) → `design/capturas/{oscuro,claro}/{360x800,390x844}`.
OJO al editar con `node -e "..."` en Bash: los `$(...)`, `$$` y las comillas invertidas se interpretan; usar la herramienta Edit.
Docs: `design/DESIGN_MOVIL.md`, `design/APROBACION.md`. Revisión: detector + critique (2 subagentes) → `design/REVISION.md`.
Hecho: etiqueta, DESIGN_MOVIL → DESIGN.md, fusión a main. Capturas en design/capturas/{oscuro,claro}/{360x800,390x844}.

**FASE 2 CERRADA (2026-11-08)**: Wilmer aprobó alcance y prioridad P1/P2/P3 y las 3 funciones "solo web".
Pendiente sin bloquear: decisión sobre hallazgos H1–H10 (no tocar rakun-web), validar barra inferior por rol en Fase 3,
2 preguntas de negocio antes de P2. **Siguiente: FASE 3 (diseño) en la rama `fase-3/diseno`.**
Hallazgos clave (NO corregidos): H1 autoaprobación de entregables vía API; H2 comprobantes en bucket `entregas` legibles por todo staff;
H4 fechas "hoy" en UTC (comprobado); H6 comisión mal calculada si se quita la grabación a un plan "con grabación" (comprobado con Node).
DECIDIDO 2026-11-10: se corrigen. Rama LOCAL rakun-web `fase-19/hallazgos` (commit 0fe1059, SIN push): fase19.sql (H1 H2 H3 H7 H10), invitar (H9), H4 `todayCO()` en app/util.js, H6 en comisiones.js. Wilmer (2026-11-10) dijo «listo»: corrió fase19.sql y desplegó invitar (invitar responde 401 sin sesión = OK). COMPROBADO 2026-11-27: Wilmer corrió supabase/fase19_comprobar.sql → «H1 OK · H2 OK · H3 OK · H7 OK · H10 OK» (la consulta se ajustó: toma cualquier persona rol equipo y le restringe perms solo dentro de la prueba; commit e4b4dc7 en fase-19/hallazgos, SIN push). La rama web fase-19/hallazgos sigue sin publicar (Wilmer decide).
PREGUNTAS DE NEGOCIO RESUELTAS 2026-11-27: (a) el descuento de la cotización SIGUE todos los meses en Redes, PROPORCIONAL (planes × (suma−descuento)/suma, redondeo al final); la comisión del manager se calcula SIN descuento (como hoy). Hecho en web commit fff7e6f (quote-calc.js: planPrice, payShare, blockMonthly, monthly; admin-dinero.js charge). La app debe portar ESTA versión. (b) ronda extra: se decide a ojo (sin contar devoluciones), igual que la web.
**P2 en curso (2026-11-27).** ✅ 07 Documentos (lib/features/documentos; Más→Documentos; paridad test/paridad/documentos.json con `node test/paridad/generar_documentos.mjs`; escáner `google_mlkit_document_scanner` 0.7.2, cancelar = PlatformException "Operation cancelled"; el mes agrupa con hora de Colombia, la web con UTC). Probado en emulador con PRUEBA APP documento (creado y borrado desde la app). Siguiente P2: Cotizaciones y pagos (portar quote-calc con el descuento proporcional fff7e6f, comisiones SIN descuento, H4 fechas Colombia, H6 corregido, H5 como RPC → consultar SQL a Wilmer), luego Métricas, Tarifario.
Cotizaciones (rama app fase-6/cotizaciones): paso 1–2 HECHOS (lib/features/cotizaciones/domain: js, calculo, piezas, fuentes, pagos, comisiones; datos de fábrica lib/core/datos/catalogo_web.dart con `node tool/generar_catalogo.mjs`; paridad `node test/paridad/generar_cotizaciones.mjs` → 9 pruebas OK). Paso 3: rakun-web rama LOCAL fase-20/pago-en-un-paso (sale de fase-19, commit c749389): supabase/fase20.sql = `register_quote_payment(p jsonb)` security invoker, todo o nada, probado en PGlite (scratchpad/pg/prueba20.mjs). Wilmer APROBÓ y CORRIÓ fase20.sql (2026-11-27; comprobado: anon recibe 42501 = existe). Wilmer: «tanto en la página como en la app todo igual» → la web también usa la RPC (rakun-web fase-20 commit a508cf2: payQuote y pago del mes; SIN probar en navegador, SIN push). Paso 4 HECHO y fusionado: Más→Cotizaciones, /cotizaciones/:id (?cliente&solicitud&titulo&mundo), editor, cambios al plan, enviar, pago (pago_hoja.dart). PRUEBA APP: COT-2026-009 «PRUEBA APP cotizacion» + pago $1.000 + proyecto «Redes · PRUEBA APP cliente» (6 entregables), todo cae al borrar PRUEBA APP cliente. HECHO también (rama fase-6/dinero, fusionada): «Cotizar» en ficha de solicitud y pestaña «Dinero» en ficha de proyecto (dinero_proyecto.dart, domain/dinero.dart). PRUEBA APP nuevos: cliente «PRUEBA APP · sincronización» (creado al Cotizar; la solicitud PRUEBA quedó en Propuesta), pay_amount $720.000 en «Ediciones del mes» del proyecto de prueba. WEB fase-20 PROBADA 2026-11-27 por Wilmer en localhost (servidor local, sin publicar): pago de cotización y «pago del mes» (Mes 2) con la RPC → la app los ve (3 pagos de $1.000 en PRUEBA APP, sin comisiones). La rama web fase-20/pago-en-un-paso queda lista para publicar cuando Wilmer decida (incluye fase-19). SIGUIENTE: Métricas, Tarifario.
OJO adb en Git Bash: usar `export MSYS_NO_PATHCONV=1` (si no, /sdcard se convierte en ruta de Windows). Después: P2 (tras las 2 preguntas de negocio). En la app (P2): fechas de Colombia (H4), H6 corregido, H5 como RPC. Prueba local de SQL: PGlite (@electric-sql/pglite) en el scratchpad.

**FASE 1 COMPLETA.**

**FASE 0 COMPLETA y verificada (2026-11-08, tras reinicio).**
- Modo desarrollador = 1; VirtualizationFirmwareEnabled = True; HypervisorPresent = True.
- `emulator -accel-check`: WHPX instalado y usable. AVD `Pixel_10` (Android 16, x86_64) arranca en ~30 s; `adb devices` → emulator-5554.
- App de prueba temporal: compiló (~1 min), se instaló y corrió en el emulador (captura OK); luego desinstalada y borrada.
- RAM 15,8 GB (5,3 libres con emulador); disco C: 232 GB libres, W: 330 GB libres.
- Nota: para capturas usar `adb shell screencap` + `adb pull` (redirigir `exec-out` en PowerShell corrompe el PNG).

(Lo de abajo es el registro previo al reinicio; los pendientes ya están resueltos.)

Hecho y comprobado:
- Windows 11 Pro → objetivo Android (iOS fuera: requiere Mac).
- `rakun-web` en `main`, al día con origin, último commit `cd85fe1`, sin cambios locales (salvo `PROMPT_RAKUN_APP.md` sin seguimiento).
- Git 2.55 (identidad Wilmer19png), gh 2.102 con acceso `repo`, Node 24.22 / npm 11.19.
- Flutter actualizado 3.47.5 → **3.47.9 stable**, Dart 3.13.x, en `W:\Programas\dev\flutter`. `flutter doctor` sin problemas.
- JDK 25 (el de Android Studio, `W:\Programas\Android Studio Setup\jbr`); Gradle 9.3.1 / AGP 9.1.0 / Kotlin 2.4.0 de la plantilla lo aceptan.
- Android SDK en `C:\Users\wburi\AppData\Local\Android\sdk`: platform-tools 37, android-36 y 37, build-tools 36, cmdline-tools 23, licencias OK.
- **NDK 28.2.13676358 instalado** (faltaba; con él compiló). Nota: `sdkmanager.bat` desde PowerShell parte `ndk;x` por el `;` → usar `--package_file=archivo.txt`.
- App de prueba temporal compiló `app-debug.apk` (1,3 min) y se borró.
- Supabase responde: auth health 200, `plan_catalog` 200, `leads` anónimo → `[]` (RLS OK).
- Skill Impeccable instalada a nivel usuario. frontend-design NO está (se añade en Fase 1).
- Netlify publica la raíz del repo: son públicos `DESIGN.md`, `PRODUCT.md`, `supabase/LEEME.md`, `supabase/*.sql`, `app/config.js`
  (`/supabase/` como carpeta, `.gitignore`, `_headers`, `.impeccable/` dan 404). Solo reportado, no se cambió.

Pendiente del usuario (se hace en un reinicio):
- [ ] Correr `herramientas\preparar_windows.ps1` como administrador (modo desarrollador + Plataforma del hipervisor). El intento automático fue cancelado en la ventana UAC.
- [ ] En la BIOS: activar **SVM Mode** (AMD Ryzen 5 5600G; hoy `VirtualizationFirmwareEnabled = False`).
- [ ] Opcional: depuración USB en el celular.

Al retomar, verificar:
1. `(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock').AllowDevelopmentWithoutDevLicense` = 1
2. `(Get-CimInstance Win32_Processor).VirtualizationFirmwareEnabled` = True y `HypervisorPresent` = True
3. `emulator -accel-check` y arrancar el AVD `Pixel_10` (imagen android-36.1 x86_64); `adb devices`.
4. Si todo OK → cerrar Fase 0 con la tabla final y pasar a **FASE 1** (proponer id `com.rakundesign.gestor` y esperar confirmación).

Desde la Fase 1 existen: repo Git (rama `main`), remoto privado `Wilmer19png/rakun-app`, README, .gitignore.
