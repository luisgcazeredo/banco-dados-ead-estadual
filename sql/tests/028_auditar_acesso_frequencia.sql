-- Consulta de auditoria sem dados pessoais.
select
  has_function_privilege('anon',
    'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
    as anon_pode_executar,
  has_function_privilege('authenticated',
    'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
    as autenticado_pode_executar,
  (select count(*) from auth.users) as usuarios_auth_existentes,
  (select count(*) from public.atribuicao_papel) as papeis_atribuidos,
  (select count(*) from public.permissao
    where codigo='frequencia.registrar') as permissao_frequencia;
