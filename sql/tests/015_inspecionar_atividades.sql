-- Inspeção somente leitura das cinco tabelas do bloco 013.
with alvo(nome) as (
    values ('participacao_ambiente'),('atividade'),('entrega'),
           ('anexo_entrega'),('progresso_aula')
)
select a.nome,
       (select count(*) from information_schema.columns c
         where c.table_schema='public' and c.table_name=a.nome) as colunas,
       exists(select 1 from pg_constraint k
               where k.conrelid=t.oid and k.contype='p') as pk,
       coalesce(t.relrowsecurity,false) as rls,
       (select count(*) from pg_trigger g
         where g.tgrelid=t.oid and not g.tgisinternal) as triggers_usuario
  from alvo a
  left join pg_class t on t.oid=to_regclass('public.'||a.nome)
 order by a.nome;
