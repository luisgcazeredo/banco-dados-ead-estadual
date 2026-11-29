-- Conferência posterior ao ROLLBACK do ensaio 036.
-- A conta em auth.users foi criada pela interface e permanece até limpeza separada.
select
  (select count(*) from public.rede_ensino
    where nome = 'Rede fictícia Auth frequência') as redes_ficticias,
  (select count(*) from public.pessoa
    where nome_completo in ('Aluno fictício Auth A', 'Aluno fictício Auth B',
                            'Profissional fictício Auth')) as pessoas_ficticias,
  (select count(*) from public.conta_acesso
    where id = '8f5857e4-dc01-4791-9433-258552c6a609'::uuid) as contas_academicas,
  (select count(*) from auth.users
    where id = '8f5857e4-dc01-4791-9433-258552c6a609'::uuid) as usuarios_auth;
