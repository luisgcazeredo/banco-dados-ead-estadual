-- Inspeção pós-migrações 009, 010 e 011 executável no SQL Editor do Supabase.
select
    c.relname as tabela,
    (select count(*) from information_schema.columns i
      where i.table_schema='public' and i.table_name=c.relname) as colunas,
    exists (select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as pk,
    c.relrowsecurity as rls,
    (select count(*) from pg_trigger t
      where t.tgrelid=c.oid and not t.tgisinternal) as triggers
from pg_class c
join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public'
  and c.relname in ('projeto_escolar','participacao_projeto','atuacao_projeto')
order by c.relname;
