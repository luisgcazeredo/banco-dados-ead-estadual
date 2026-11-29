-- Inspeção de estrutura executada após as migrações 004 e 005.
select c.relname as tabela,
       (select count(*) from pg_attribute a where a.attrelid=c.oid and a.attnum>0 and not a.attisdropped) as colunas,
       c.relrowsecurity as rls_ativa,
       exists(select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as tem_pk
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r'
  and c.relname in ('turma','matricula_escolar','enturmacao','componente_curricular','turma_componente_curricular','resultado_componente','resultado_anual')
order by c.relname;
