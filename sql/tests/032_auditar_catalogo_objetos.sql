-- Catálogo remoto de objetos programáveis. Consulta somente de leitura.
-- Execute cada SELECT separadamente no SQL Editor para evidência legível.

select '' as margem,
       count(*) as gatilhos_public,
       count(*) filter (where t.tgname like '%_auditoria_trg') as auditoria
from pg_trigger t
join pg_class c on c.oid=t.tgrelid
join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and not t.tgisinternal;

select '' as margem,
       count(*) filter (where n.nspname='ead_internal') as funcoes_internas,
       count(*) filter (where n.nspname='public'
         and p.proname='registrar_frequencia') as funcao_publica
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='ead_internal'
   or (n.nspname='public' and p.proname='registrar_frequencia');

select '' as margem,
       count(*) as visoes_internas
from pg_views
where schemaname='ead_internal';
