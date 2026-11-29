-- Consulta de inspeção executada após as migrações do bloco de frequência.
select
  (select count(*) from information_schema.tables
    where table_schema='public' and table_type='BASE TABLE') as tabelas_publicas,
  (select count(*) from information_schema.columns
    where table_schema='public' and table_name in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia')) as colunas_frequencia,
  (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia')
      and c.relrowsecurity) as tabelas_frequencia_com_rls,
  (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and not t.tgisinternal
      and t.tgname in
      ('aula_realizada_validar','frequencia_aluno_validar',
       'alteracao_frequencia_imutavel','enturmacao_proteger_frequencia',
       'aula_proteger_frequencia','ambiente_proteger_frequencia',
       'componente_turma_proteger_frequencia',
       'frequencia_aluno_operacao_controlada',
       'alteracao_frequencia_operacao_controlada')) as gatilhos_frequencia,
  (select count(*) from pg_views where schemaname='ead_internal'
    and viewname='resumo_frequencia_componente') as visoes_frequencia,
  (select count(*) from public.frequencia_aluno) as frequencias_persistidas;
