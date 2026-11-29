select
    c.relname as tabela,
    count(distinct a.attnum) as colunas,
    c.relrowsecurity as rls_ativa,
    exists (
        select 1 from pg_constraint p
        where p.conrelid = c.oid and p.contype = 'p'
    ) as tem_pk
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
join pg_attribute a on a.attrelid = c.oid
    and a.attnum > 0 and not a.attisdropped
where n.nspname = 'public'
  and c.relkind = 'r'
  and c.relname in (
      'rede_ensino', 'escola', 'ano_letivo',
      'calendario_escolar', 'evento_calendario'
  )
group by c.oid, c.relname, c.relrowsecurity
order by c.relname;
