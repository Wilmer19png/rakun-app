-- ==========================================================================
-- RAKÜN · ACCESO DE EJEMPLO al portal del cliente (sin correo real)
--
-- ANTES de correr esto, crea el usuario a mano (la contraseña la escribes tú,
-- no pasa por el chat):
--   Supabase → Authentication → Users → Add user → Create new user
--     Email:     sonrisa.demo@example.com
--     Password:  la que inventes
--     [x] Auto Confirm User   ← así no intenta mandar correo
--
-- Qué hace este SQL: liga ese usuario al cliente de ejemplo
-- «PRUEBA APP DEMO · Clínica Dental Sonrisa» y le pone nombre «Laura Demo».
-- Solo cambia esas dos filas. Se puede correr varias veces.
-- ==========================================================================

do $$
declare
  u uuid;
  c uuid;
begin
  select id into u from auth.users where email = 'sonrisa.demo@example.com';
  if u is null then
    raise exception 'Primero crea el usuario sonrisa.demo@example.com en Authentication → Users (con Auto Confirm).';
  end if;

  select id into c from public.clients where name = 'PRUEBA APP DEMO · Clínica Dental Sonrisa';
  if c is null then
    raise exception 'No encontré el cliente de ejemplo. ¿Corriste demo_datos.sql?';
  end if;

  update public.profiles
     set role = 'cliente', full_name = 'Laura Demo', email = 'sonrisa.demo@example.com'
   where id = u;
  update public.clients set user_id = u where id = c;
  raise notice 'Listo: la cuenta de ejemplo ya entra al portal.';
end $$;

-- Comprobación: debe mostrar una fila con rol «cliente» y el nombre del cliente de ejemplo
select p.email, p.role, p.full_name, c.name as cliente
  from public.profiles p
  join public.clients c on c.user_id = p.id
 where p.email = 'sonrisa.demo@example.com';
