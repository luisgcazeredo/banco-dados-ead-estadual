-- Impede concessões automáticas a clientes em novas tabelas e sequências
-- criadas pelo papel postgres no esquema public. Preserva service_role.
begin;

alter default privileges for role postgres in schema public
  revoke all on tables from anon,authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon,authenticated;

commit;
