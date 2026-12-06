# Portal del cliente en la app · revisión y aprobación

Fecha: 2026-11-30 · Rama: `demo/profesor-y-portal`
Fuente: `rakun-web/portal.html` + `app/portal.js` (486 líneas) y las reglas de la base de datos (fase2, fase3, fase4).

El encargo original dejaba el portal fuera de alcance; Wilmer lo pidió el 2026-11-30 («es indispensable»).
Las pantallas usan el sistema de diseño ya aprobado (`DESIGN.md`). **No se monta nada en Flutter
hasta que Wilmer escriba `DISEÑO APROBADO` para el portal.**

Cómo abrirlo: doble clic en `design/ABRIR-PROTOTIPO.cmd` → sección **Portal del cliente**.
Capturas: `design/capturas/{oscuro,claro}/{360x800,390x844}/P*.png`.

## Dos variantes

- **A · sobria** (`portal-*.html`, capturas `P*`): listas y frases, como el gestor.
- **B · más gráfica** (`portal-b-*.html`, capturas `Q*`), pedida por Wilmer el 2026-11-30 («mucho texto confunde»):
  recuadros contorneados (el color solo en el ícono pequeño; ajuste de Wilmer) para lo que el cliente debe hacer, etapas del proyecto como íconos con
  «2/6» gigante, la parrilla como muro de piezas (color por formato e ícono de estado), fechas en bloque de
  calendario, «Ten listo» como fichas que se tocan para marcar, carpetas con ícono, y botones de decisión grandes
  (Aprobar / Cambiar algo) con atajos de cambio (texto, música, logo, fecha).
  Mismo sistema: radio 0, sin sombras ni degradados, Knuckle Down, colores de mundo y los colores de formato de la web.
  Lo nuevo frente a `DESIGN.md`: en el portal la marca «grita» también en el contenido (el cliente no es un usuario
  de trabajo diario); por eso B solo aplica al portal, no al gestor.
  Los datos son los mismos de la matriz de abajo; los atajos de cambio solo escriben en la nota (`client_note`).

Wilmer elige A o B (o una mezcla, pantalla por pantalla).

## Navegación

Barra inferior fija de 5 destinos (el cliente no tiene permisos variables):
**Inicio · Parrilla · Agenda · Documentos · Cuenta**.
La web tiene 5 pestañas (Resumen, Parrilla, Grabaciones, Documentos, Reuniones). En la app
Grabaciones y Reuniones se juntan en **Agenda**, igual que en el gestor, y la cuenta pasa a su propia pestaña.

Al entrar, la app mira `profiles.role`: `cliente` → portal; `admin`/`equipo` → gestor (como hoy).
La pantalla «Sin acceso» queda solo para cuentas sin rol válido.

## Matriz de paridad (portal web → app)

| Función web | Datos | App | Decisión |
|---|---|---|---|
| Saludo con nombre y fecha | `profiles` | Inicio | Igual |
| Proyectos activos con etapa (barra de etapas, «sigue…», entrega estimada) | `projects` (RLS: solo los suyos, sin terminados) | Inicio | Igual |
| Próxima grabación y próxima reunión | `shoots` programada futura · `meetings` confirmada futura | Inicio › «Próximo» | Igual |
| — | — | Inicio › «Te necesitamos» (piezas por aprobar + grabaciones sin confirmar) | **Nuevo** (mismos datos; resume lo pendiente) |
| «Hablemos 15 min» (Cal.com o correo) | `CALCOM_URL` (Cal.com 15 min), `CONTACT_EMAIL` | Inicio y Cuenta → hoja «Pedir reunión» con botón «Elegir horario en el calendario» | Igual |
| Cambiar contraseña | Auth | Cuenta | Igual |
| Salir | Auth | Cuenta | Igual |
| Parrilla por mes, selector de proyecto si hay varios de Redes | `posts` (RLS: oculta borrador y lista) | Parrilla | Igual, en lista por día (la web también usa lista en celular) |
| Ver pieza: formato, estado, fecha, redes, video/diseño, texto, texto TikTok/YouTube | `posts` | Hoja «Pieza» | Igual |
| Aprobar / pedir cambio (con nota obligatoria) | RPC `review_post` | Hoja «Pieza» | Igual |
| Ver publicación ya publicada | `posts.published_url` | Hoja «Publicada» | Igual |
| Grabaciones próximas: fecha, lugar, mapa, quién va, qué preparar | `shoots` + RPC `team_members` | Agenda → Grabación | Igual |
| Lista «para ese día» con casillas guardadas en el navegador | local | Grabación | Igual (guardado en el teléfono) |
| Confirmo / Necesito otra fecha (con nota) | RPC `respond_shoot` | Grabación | Igual |
| Grabaciones anteriores | `shoots` | Agenda › Anteriores (botón historial) | Igual |
| Reuniones: pedidas, próximas con link, anteriores con acuerdos | `meetings` + `team_members` | Agenda | Igual |
| Pedir reunión (tema + horarios) | insert `meetings` estado `solicitada` | Hoja «Pedir reunión» | Igual |
| Documentos por carpeta, estado, abrir (enlace firmado 5 min) | `documents` (RLS: solo visibles) | Documentos | Igual |
| Subir material: archivo (25 MB) o enlace | Storage `documentos/<cliente>/…` + insert `documents` categoría material | Hoja «Enviar material» | Adaptada: suma cámara y galería |
| Aviso «Estás viendo el portal como alguien del equipo» | `isStaff` | — | **No va**: en la app el equipo entra al gestor |
| — | — | Cuenta › «A cargo de tus proyectos» | **Nuevo** (`projects.owner_id` + `team_members`) |
| — | — | Cuenta › WhatsApp / Correo | **Nuevo**: necesito que Wilmer confirme el número y el correo de contacto |

Nada de la web se elimina, salvo el aviso para el equipo (no aplica en la app).

## Reglas que no cambian

- Todo lo que ve el cliente lo filtra la base de datos (RLS): sus proyectos, sus posts enviados, sus documentos visibles, sus grabaciones y reuniones. La app no filtra «a mano».
- No hace falta SQL nuevo: las RPC `review_post` y `respond_shoot`, y las reglas de inserción de `meetings` y `documents`, ya existen.
- En vivo: las tablas ya están publicadas (fase18); el cliente solo recibe lo suyo.

## Pendiente de Wilmer

- [ ] Revisar las 13 vistas del prototipo (oscuro y claro).
- [ ] Confirmar el WhatsApp y el correo de contacto para la pestaña Cuenta (o quitarlos).
- [ ] Escribir **`DISEÑO APROBADO`** para el portal.
- [ ] Para probarlo de verdad: una cuenta de cliente de prueba (ver `docs/demo/LEEME.md`).
