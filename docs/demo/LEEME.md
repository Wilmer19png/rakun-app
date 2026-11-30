# Demo para la evaluación (profesor)

Decisión de Wilmer (2026-11-30): los datos de ejemplo van **en producción**, y el profesor
entra con acceso a todo como evaluador.

> Importante: el profesor también verá los **clientes y el dinero reales**, porque la base es la misma.

## 1. Cargar los datos de ejemplo

1. Supabase → **SQL Editor** → New query.
2. Pega todo `demo_datos.sql` → **Run**.
3. Al final debe mostrar: `solicitudes 4 · clientes 4 · proyectos 2 · posts 6`.

Qué crea (todo con el nombre «PRUEBA APP DEMO …»):
- 4 solicitudes, una en cada estado (te llegan **4 avisos por WhatsApp**: es normal).
- 4 clientes **sin acceso** al portal.
- 2 proyectos (Redes y Producción) con entregables y una parrilla de 6 posts en distintos estados.
- 2 grabaciones, 3 reuniones (una pedida por el cliente), 3 documentos (enlaces) y 2 tareas de seguimiento.
- 2 cotizaciones (DEMO-001 enviada, DEMO-002 en borrador). No usan la numeración real COT-….

**No crea dinero** (ni pagos, ni comisiones, ni pagos al equipo), para no alterar tus cifras.
Las solicitudes y las cotizaciones de ejemplo sí suman en Métricas mientras existan.

Se puede correr más de una vez: si ya están, no duplica nada.
Probado en una copia local de la base con todas las migraciones (schema + fase2 a fase20).

## 2. Cuenta del profesor

Desde la app (o el gestor web): **Más → Equipo → Invitar**, con el correo del profesor.
- La invitación crea una cuenta de **equipo** con permisos «Todo (como admin)»: ve y edita todas las secciones, incluido el dinero.
- Lo que no puede, por ser solo del admin: invitar al equipo, cambiar permisos, eliminar clientes o solicitudes,
  y ver o marcar las comisiones de otros (solo vería las suyas, que no tendrá).
- Si quieres que también pueda hacer eso, se le cambia el rol a admin con SQL. No lo recomiendo.
- El enlace para crear su contraseña se lo mandas tú. La contraseña no pasa por el chat.

Pídele que, si crea algo, lo nombre con «PRUEBA APP DEMO» para que la limpieza lo encuentre.

Al terminar la evaluación (no hay botón para esto ni en la app ni en la web): Supabase → **Authentication → Users** →
el correo del profesor → **Delete user**. Su perfil y sus mensajes al equipo se borran con él.

## 3. Limpieza

`demo_limpiar.sql`: primero corre la consulta «QUÉ SE VA A BORRAR» y revisa los números; luego el bloque «BORRAR».
Borra los clientes «PRUEBA APP DEMO …» (y todo lo que cuelga de ellos, en cascada) y las solicitudes de ejemplo.

## 4. Probar el portal del cliente

Para probarlo hace falta una cuenta de cliente. Recomendado: en **Clientes → PRUEBA APP DEMO · Clínica Dental Sonrisa →
Crear acceso**, pero cambiando antes su correo por uno tuyo de pruebas (el `example.com` no recibe correos).
Esa cuenta verá la parrilla, la grabación, la reunión y los documentos de ejemplo.
