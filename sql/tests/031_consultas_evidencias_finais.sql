-- Consultas somente de leitura usadas nas capturas finais do SQL Editor.
-- Cada SELECT foi executado isoladamente para manter SQL e resultado legíveis.

-- Figura: supabase-008-resumo-esquema.png
select '' as margem,
       count(distinct c.table_name)||' tabelas / '||count(*)||' colunas' as resultado
from information_schema.columns c
join information_schema.tables t using(table_schema,table_name)
where c.table_schema='public' and t.table_type='BASE TABLE';

-- Figura: supabase-008-auditoria-rls.png
select '' as margem,
       count(*) filter(where c.relrowsecurity) as tabelas_com_rls,
       count(*) as total_de_tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';

-- Figura: supabase-008-inspecao-contas.png
select '' as margem,
       count(distinct table_name) as tabelas,
       count(*) as colunas,
       (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
         where n.nspname='public' and c.relrowsecurity and c.relname in
         ('conta_acesso','papel','permissao','papel_permissao','atribuicao_papel')) as rls
from information_schema.columns
where table_schema='public' and table_name in
      ('conta_acesso','papel','permissao','papel_permissao','atribuicao_papel');

-- Figura: supabase-008-inspecao-frequencia.png
select '' as margem,
       count(distinct table_name) as tabelas,
       count(*) as colunas,
       (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
         where n.nspname='public' and c.relrowsecurity and c.relname in
         ('aula_realizada','frequencia_aluno','alteracao_frequencia')) as rls
from information_schema.columns
where table_schema='public' and table_name in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia');

-- Figura: supabase-008-auditoria-truncate.png
select '' as margem,
       count(*) filter(where has_table_privilege('anon',c.oid,'TRUNCATE'))
         as anon_truncate,
       count(*) filter(where has_table_privilege('authenticated',c.oid,'TRUNCATE'))
         as autenticado_truncate,
       count(*) as tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';

-- Figura: supabase-008-auditoria-privilegios-futuros.png
select '' as margem,
       count(*) filter(where a.grantee='anon'::regrole) as novos_anon,
       count(*) filter(where a.grantee='authenticated'::regrole) as novos_autenticados,
       count(*) filter(where a.grantee='service_role'::regrole) as novos_servico
from pg_default_acl d cross join lateral aclexplode(d.defaclacl) a
where d.defaclrole='postgres'::regrole
  and d.defaclnamespace='public'::regnamespace
  and d.defaclobjtype='r';

-- Figura: supabase-008-auditoria-funcao.png
select '' as margem,
       has_function_privilege('anon',
         'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
         as anon_executa,
       has_function_privilege('authenticated',
         'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
         as autenticado_executa,
       (select count(*) from auth.users) as usuarios_auth;

-- Figura: supabase-008-rollback.png
select '' as margem,
       (select count(*) from public.rede_ensino where nome like 'Rede fictícia%')
         as redes_teste,
       (select count(*) from public.frequencia_aluno) as frequencias_teste,
       (select count(*) from public.atribuicao_papel) as atribuicoes_teste;

-- Figura: supabase-008-assinatura-colunas.png
-- Assinatura ordenada dos nomes e tipos físicos das colunas públicas.
select '' as margem,
       md5(string_agg(c.table_name||'.'||c.column_name||'='||c.udt_name,
                      ',' order by c.table_name,c.column_name)) as assinatura_colunas
from information_schema.columns c
join information_schema.tables t using(table_schema,table_name)
where c.table_schema='public' and t.table_type='BASE TABLE';
