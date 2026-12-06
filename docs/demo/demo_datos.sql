-- ==========================================================================
-- RAKÜN · DATOS DE EJEMPLO para la evaluación (profesor)
-- Base: PRODUCCIÓN (decisión de Wilmer, 2026-11-30).
--
-- Qué hace: SOLO inserta filas nuevas. No cambia estructura, no borra nada.
-- Todo lleva el prefijo «PRUEBA APP DEMO» en el nombre del cliente o de la
-- solicitud, para reconocerlo y limpiarlo con demo_limpiar.sql.
--
-- Crea:
--   4 solicitudes (una por estado: nueva, contactado, reunión, propuesta)
--   4 clientes sin acceso al portal
--   2 proyectos (Redes y Producción) con entregables y parrilla de 6 posts
--   2 grabaciones, 3 reuniones, 3 documentos (enlaces), 2 tareas de seguimiento
--   2 cotizaciones (una enviada, una en borrador) con números DEMO-001 y DEMO-002
--
-- NO crea dinero: ni pagos, ni comisiones, ni pagos al equipo. Así no se
-- alteran tus cifras reales de Dinero, Pagos y Comisiones.
--
-- OJO: cada solicitud nueva dispara el aviso por WhatsApp (aviso-lead).
-- Te llegarán 4 avisos «Nuevo lead en RAKÜN: PRUEBA APP DEMO · …».
--
-- Se puede correr varias veces: si ya existen los datos, no hace nada.
-- Correr en: Supabase → SQL Editor → pegar todo → Run.
-- ==========================================================================

do $$
declare
  yo   uuid;           -- el primer admin (tú): responsable de todo lo de ejemplo
  c1 uuid; c2 uuid; c3 uuid; c4 uuid;
  l3 uuid; l4 uuid;
  p1 uuid; p2 uuid;
  -- día d (desde hoy) a la hora h, en hora de Colombia
  co text := 'America/Bogota';
begin
  if exists (select 1 from public.clients where name like 'PRUEBA APP DEMO%') then
    raise notice 'Los datos de ejemplo ya existen. No se hizo nada.';
    return;
  end if;

  select id into yo from public.profiles where role = 'admin' order by created_at limit 1;
  if yo is null then raise exception 'No encontré un admin en profiles.'; end if;

  -- ---------- Solicitudes ----------
  insert into public.leads (world, plan, plan_detail, price_label, name, email, phone, city, occupation, goal, contact_via, contact_time, consent, page, created_at)
  values ('marca', 'Agenda llena', 'Redes con grabación', '$1.800.000 / mes', 'PRUEBA APP DEMO · Laura Gómez', 'laura.demo@example.com', '3000000001',
          'Medellín', 'Odontóloga', 'Quiero llenar la agenda de mi consultorio con pacientes de ortodoncia.', 'WhatsApp', 'Mañana', true, '/redes', now() - interval '2 hours');

  insert into public.leads (world, plan, name, email, phone, city, occupation, goal, contact_via, contact_time, consent, page, created_at)
  values ('web', 'Tienda en línea', 'PRUEBA APP DEMO · Andrés Restrepo', 'andres.demo@example.com', '3000000002',
          'Bogotá', 'Tienda de bicicletas', 'Necesito vender en línea y recibir pagos.', 'Llamada', 'Tarde', true, '/web', now() - interval '1 day');
  update public.leads set status = 'contactado', assigned_to = yo, notes = 'Llamado el martes. Pide propuesta con pasarela de pagos.'
   where name = 'PRUEBA APP DEMO · Andrés Restrepo';

  insert into public.leads (world, plan, name, email, phone, city, occupation, goal, contact_via, contact_time, consent, page, created_at)
  values ('web', 'Sitio corporativo', 'PRUEBA APP DEMO · Estudio Jurídico Andes', 'andes.demo@example.com', '3000000003',
          'Bogotá', 'Abogados', 'Renovar el sitio y aparecer en Google.', 'Correo', 'Mañana', true, '/web', now() - interval '6 days')
  returning id into l3;
  update public.leads set status = 'propuesta', assigned_to = yo where id = l3;

  insert into public.leads (world, plan, name, email, phone, city, occupation, goal, contact_via, contact_time, consent, page, created_at)
  values ('produccion', 'Video de marca', 'PRUEBA APP DEMO · Panadería Trigal', 'trigal.demo@example.com', '3000000004',
          'Cali', 'Panadería artesanal', 'Un video para la apertura de la segunda sede.', 'WhatsApp', 'Tarde', true, '/produccion', now() - interval '4 days')
  returning id into l4;
  update public.leads set status = 'reunion', assigned_to = yo where id = l4;

  -- ---------- Clientes (sin acceso al portal) ----------
  insert into public.clients (name, company, email, phone, city, notes)
  values ('PRUEBA APP DEMO · Clínica Dental Sonrisa', 'Clínica Dental Sonrisa S.A.S.', 'sonrisa.demo@example.com', '3000000011', 'Medellín', 'Cliente de ejemplo para la evaluación.')
  returning id into c1;
  insert into public.clients (name, company, email, phone, city, notes)
  values ('PRUEBA APP DEMO · Café La Montaña', 'Café La Montaña', 'montana.demo@example.com', '3000000012', 'Pereira', 'Cliente de ejemplo para la evaluación.')
  returning id into c2;
  insert into public.clients (name, company, email, phone, city, lead_id, notes)
  values ('PRUEBA APP DEMO · Estudio Jurídico Andes', 'Andes Abogados', 'andes.cliente.demo@example.com', '3000000003', 'Bogotá', l3, 'Cliente de ejemplo para la evaluación.')
  returning id into c3;
  insert into public.clients (name, company, email, phone, city, lead_id, notes)
  values ('PRUEBA APP DEMO · Panadería Trigal', 'Trigal', 'trigal.cliente.demo@example.com', '3000000004', 'Cali', l4, 'Cliente de ejemplo para la evaluación.')
  returning id into c4;

  -- ---------- Proyectos ----------
  insert into public.projects (client_id, world, name, plan, stage, status, start_date, end_date, owner_id)
  values (c1, 'marca', 'Redes · Clínica Dental Sonrisa', 'Agenda llena · con grabación', 'Guiones', 'activo', current_date - 20, current_date + 70, yo)
  returning id into p1;
  insert into public.projects (client_id, world, name, plan, stage, status, start_date, end_date, owner_id)
  values (c2, 'produccion', 'Video de marca · Café La Montaña', 'Video de marca 60 s', 'Rodaje', 'activo', current_date - 10, current_date + 25, yo)
  returning id into p2;

  -- ---------- Entregables ----------
  insert into public.deliverables (project_id, title, kind, assignee_id, reviewer_id, due_at, status, sort) values
    (p1, 'Estrategia del mes',          'estrategia', yo, yo, now() - interval '12 days', 'aprobado',    1),
    (p1, 'Guiones de 4 reels',          'guion',      yo, yo, now() + interval '2 days',  'en_curso',    2),
    (p1, 'Grabación del mes',           'grabacion',  yo, yo, now() + interval '6 days',  'por_hacer',   3),
    (p1, 'Edición de reels',            'edicion',    yo, yo, now() + interval '12 days', 'por_hacer',   4),
    (p2, 'Guion y plan de rodaje',      'guion',      yo, yo, now() - interval '3 days',  'aprobado',    1),
    (p2, 'Rodaje en la finca',          'grabacion',  yo, yo, now() + interval '3 days',  'por_hacer',   2),
    (p2, 'Montaje y color',             'edicion',    yo, yo, now() + interval '15 days', 'por_hacer',   3);

  -- ---------- Parrilla (Redes · Clínica Dental Sonrisa) ----------
  insert into public.posts (project_id, client_id, publish_at, format, title, networks, copy, status, client_note, assigned_to) values
    (p1, c1, ((current_date - 5)::timestamp + time '18:00') at time zone co, 'reel',      'Antes y después: blanqueamiento',     '{IG,TT}', '¿Sabías que un blanqueamiento dura hasta 2 años? 🦷', 'publicada', null, yo),
    (p1, c1, ((current_date - 1)::timestamp + time '12:00') at time zone co, 'carrusel',  '5 mitos de la ortodoncia',            '{IG,FB}', 'Desmentimos los 5 mitos más comunes.',                'aprobada',  null, yo),
    (p1, c1, ((current_date + 2)::timestamp + time '18:00') at time zone co, 'reel',      'Un día en la clínica',                '{IG,TT}', 'Así se vive un día con nuestro equipo.',              'por_aprobar', null, yo),
    (p1, c1, ((current_date + 4)::timestamp + time '19:00') at time zone co, 'historias', 'Encuesta: ¿qué te da miedo del odontólogo?', '{IG}', null,                                           'cambios',   'Cambiar la segunda historia: el logo se ve pequeño.', yo),
    (p1, c1, ((current_date + 7)::timestamp + time '12:00') at time zone co, 'post',      'Promoción de limpieza',               '{IG,FB}', 'Limpieza + valoración con 20 % de descuento.',         'lista',     null, yo),
    (p1, c1, ((current_date + 10)::timestamp + time '18:00') at time zone co, 'reel',     'Testimonio de paciente (pendiente)',  '{IG,TT,YT}', null,                                             'borrador',  null, yo);

  -- ---------- Grabaciones ----------
  insert into public.shoots (client_id, project_id, starts_at, duration_hours, location, address, crew, prep, status)
  values (c1, p1, ((current_date + 6)::timestamp + time '09:00') at time zone co, 3, 'Consultorio', 'Calle 10 # 40-20, Medellín (ejemplo)', array[yo],
          array['Bata limpia y planchada', 'Dos pacientes que acepten salir en cámara', 'Revisar los guiones que te enviamos'], 'programada');
  insert into public.shoots (client_id, project_id, starts_at, duration_hours, location, address, crew, prep, status, client_response)
  values (c2, p2, ((current_date + 3)::timestamp + time '06:00') at time zone co, 6, 'Finca cafetera', 'Vereda El Cedral, Pereira (ejemplo)', array[yo],
          array['Café recién tostado para las tomas de producto', 'Ropa de trabajo de la finca'], 'programada', 'confirmada');

  -- ---------- Reuniones ----------
  insert into public.meetings (client_id, project_id, title, kind, starts_at, duration_min, link, status, owner_id)
  values (c1, p1, 'Revisión de la parrilla del mes', 'revision', ((current_date + 1)::timestamp + time '15:00') at time zone co, 30, 'https://meet.google.com/demo-ejemplo', 'confirmada', yo);
  insert into public.meetings (client_id, title, kind, status, client_note)
  values (c2, 'Dudas sobre la música del video', 'dudas', 'solicitada', '¿Podemos usar una canción de un artista local?');
  insert into public.meetings (client_id, title, kind, starts_at, duration_min, status, owner_id, summary)
  values (c3, 'Arranque: sitio corporativo', 'arranque', ((current_date - 5)::timestamp + time '10:00') at time zone co, 45, 'realizada', yo,
          'Acordamos 5 páginas, blog y formulario de contacto. Ellos envían textos y fotos del equipo.');

  -- ---------- Documentos (enlaces de ejemplo) ----------
  insert into public.documents (client_id, project_id, category, title, kind, url, status, visible, uploaded_by) values
    (c1, p1, 'estrategia', 'Estrategia de redes · mes 1', 'link', 'https://example.com/estrategia-demo', 'aprobado',   true, yo),
    (c1, p1, 'guion',      'Guiones · semana 2',          'link', 'https://example.com/guiones-demo',    'por_aprobar', true, yo),
    (c2, p2, 'contrato',   'Contrato de producción',      'link', 'https://example.com/contrato-demo',   'firmado',    true, yo);

  -- ---------- Seguimiento ----------
  insert into public.followups (created_by, client_id, kind, title, note, assignee_id, due_at, steps)
  values (yo, c1, 'tarea', 'Revisar respuestas de la campaña de ortodoncia', 'Responder comentarios y mensajes del fin de semana.', yo, now() + interval '1 day',
          '[{"t":"Revisar comentarios","done":true},{"t":"Responder mensajes","done":false}]'::jsonb);
  insert into public.followups (created_by, client_id, kind, title, assignee_id, due_at)
  values (yo, c3, 'tarea', 'Llamar para resolver dudas de la cotización', yo, now() + interval '2 days');

  -- ---------- Cotizaciones (sin pagos) ----------
  insert into public.quotes (number, client_id, lead_id, title, status, valid_days, blocks, discount, iva, split, note, total, owner_id, sent_at)
  values ('DEMO-001', c3, l3, 'Sitio corporativo · Andes Abogados', 'enviada', 15,
          '[{"world":"web","title":"Página web","meta":{},"lines":[
             {"name":"Sitio corporativo de 5 páginas","detail":"Inicio, nosotros, servicios, blog y contacto","source":"libre","qty":1,"unit":"proyecto","price":4500000},
             {"name":"Redacción de textos","detail":"Textos optimizados para Google","source":"libre","qty":1,"unit":"proyecto","price":800000}]}]'::jsonb,
          300000, false, '{50,50}', 'Ejemplo para la evaluación.', 5000000, yo, now() - interval '2 days');
  insert into public.quotes (number, client_id, lead_id, title, status, valid_days, blocks, discount, iva, split, note, total, owner_id)
  values ('DEMO-002', c4, l4, 'Video de apertura · Panadería Trigal', 'borrador', 15,
          '[{"world":"produccion","title":"Producción audiovisual","meta":{},"lines":[
             {"name":"Jornada de rodaje","detail":"Equipo de 3 personas","source":"libre","qty":1,"unit":"jornada","price":2200000},
             {"name":"Edición y color","detail":"Video de 60 s y 3 recortes verticales","source":"libre","qty":1,"unit":"video","price":1300000}]}]'::jsonb,
          0, false, '{50,50}', 'Ejemplo para la evaluación.', 3500000, yo);

  raise notice 'Listo: datos de ejemplo creados.';
end $$;

-- Comprobación: debe mostrar 4 · 4 · 2 · 6
select
  (select count(*) from public.leads    where name like 'PRUEBA APP DEMO%') as solicitudes,
  (select count(*) from public.clients  where name like 'PRUEBA APP DEMO%') as clientes,
  (select count(*) from public.projects p join public.clients c on c.id = p.client_id where c.name like 'PRUEBA APP DEMO%') as proyectos,
  (select count(*) from public.posts    p join public.clients c on c.id = p.client_id where c.name like 'PRUEBA APP DEMO%') as posts;
