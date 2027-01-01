-- El juego nunca toca las tablas directamente: todo pasa por las funciones Edge (service_role).
-- RLS ya lo bloquea; quitar también los permisos evita que una política mal puesta las abra.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
