-- ==========================================================================
-- RAKÜN · LIMPIEZA de los datos de ejemplo de la evaluación
-- Borra SOLO lo que se llama «PRUEBA APP DEMO …» y lo que cuelga de esos
-- clientes (en cascada: proyectos, posts, entregables, grabaciones, reuniones,
-- documentos, seguimiento, cotizaciones y sus pagos y comisiones, si el
-- profesor llegó a registrar alguno).
--
-- Paso 1: corre SOLO la consulta «QUÉ SE VA A BORRAR» y revisa los números.
-- Paso 2: si todo cuadra, corre el bloque «BORRAR».
--
-- Lo que NO limpia (revísalo a mano): cosas que el profesor haya creado con
-- otro nombre, archivos subidos a Storage y los mensajes del equipo que haya
-- escrito (esos se borran solos cuando quitas su cuenta en Equipo).
-- ==========================================================================

-- ---------- QUÉ SE VA A BORRAR ----------
with c as (select id from public.clients where name like 'PRUEBA APP DEMO%')
select
  (select count(*) from public.leads where name like 'PRUEBA APP DEMO%')                    as solicitudes,
  (select count(*) from c)                                                                   as clientes,
  (select count(*) from public.projects      where client_id in (select id from c))         as proyectos,
  (select count(*) from public.posts         where client_id in (select id from c))         as posts,
  (select count(*) from public.quotes        where client_id in (select id from c))         as cotizaciones,
  (select count(*) from public.quote_payments where quote_id in (select id from public.quotes where client_id in (select id from c))) as pagos,
  (select count(*) from public.clients where name like 'PRUEBA APP DEMO%' and user_id is not null) as clientes_con_acceso;

-- ---------- BORRAR ----------
-- (si «clientes_con_acceso» no es 0, primero quítale el acceso desde la app:
--  Clientes → el cliente → Eliminar; así también se borra su cuenta)
begin;
delete from public.clients where name like 'PRUEBA APP DEMO%' and user_id is null;
delete from public.leads   where name like 'PRUEBA APP DEMO%';
commit;
