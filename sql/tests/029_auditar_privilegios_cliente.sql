-- Antes da correção: ambos os perfis possuíam TRUNCATE nas 39 tabelas.
-- Depois da correção: as quatro primeiras contagens são zero.
select
  count(*) filter(where has_table_privilege('anon',c.oid,'TRUNCATE'))
    as anon_truncate,
  count(*) filter(where has_table_privilege('authenticated',c.oid,'TRUNCATE'))
    as autenticado_truncate,
  count(*) filter(where has_table_privilege('anon',c.oid,'SELECT'))
    as anon_select,
  count(*) filter(where has_table_privilege('authenticated',c.oid,'SELECT'))
    as autenticado_select,
  count(*) as tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';
