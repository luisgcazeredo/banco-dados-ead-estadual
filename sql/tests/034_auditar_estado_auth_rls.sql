-- Consulta de leitura executada antes do ensaio de acesso.
select (select count(*) from auth.users) as usuarios_auth,
       (select count(*) from pg_policies where schemaname='public')
         as politicas_publicas,
       (select count(*) from pg_tables where schemaname='public' and rowsecurity)
         as tabelas_com_rls,
       has_function_privilege('authenticated',
         'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
         as authenticated_executa_frequencia;
