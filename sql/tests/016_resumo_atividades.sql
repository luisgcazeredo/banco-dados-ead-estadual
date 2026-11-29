-- Totais do projeto e prova de que o ROLLBACK removeu os dados fictícios.
select
 (select count(*) from information_schema.tables
   where table_schema='public' and table_type='BASE TABLE') as tabelas_publicas,
 (select count(*) from information_schema.columns c
   join information_schema.tables t
     on t.table_schema=c.table_schema and t.table_name=c.table_name
   where c.table_schema='public' and t.table_type='BASE TABLE') as colunas_publicas,
 (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='ead_internal' and p.proname in (
     'validar_participacao_ambiente','validar_atividade','validar_entrega',
     'validar_anexo_entrega','exigir_conteudo_entrega','validar_progresso_aula',
     'proteger_pais_atividades')) as funcoes_bloco,
 (select count(*) from public.rede_ensino
   where nome='Rede fictícia atividades') as dados_teste_persistidos;
