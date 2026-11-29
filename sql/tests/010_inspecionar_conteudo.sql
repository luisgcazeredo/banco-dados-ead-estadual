-- Inspeção do bloco de conteúdo aplicada no Supabase.
select c.relname as tabela,
       (select count(*) from pg_attribute a where a.attrelid=c.oid and a.attnum>0 and not a.attisdropped) as colunas,
       c.relrowsecurity as rls_ativa,
       exists(select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as tem_pk,
       (select count(*) from pg_trigger t where t.tgrelid=c.oid and not t.tgisinternal) as qtd_triggers
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r'
  and c.relname in ('ambiente_aprendizagem','modulo','aula','material')
order by c.relname;
