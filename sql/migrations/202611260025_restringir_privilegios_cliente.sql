-- RLS não se aplica a TRUNCATE. Restringe o acesso SQL direto dos clientes.
-- As operações do cliente serão concedidas de forma específica com políticas.
begin;

revoke all privileges on all tables in schema public from anon,authenticated;
revoke all privileges on all sequences in schema public from anon,authenticated;

commit;
