-- Ensaio isolado do mesmo bloqueio consultivo usado por registrar_frequencia.
-- Executar a sessão A em uma conexão e, durante pg_sleep, a sessão B em outra.
-- IDs fictícios não correspondem a linhas; nenhuma tabela é modificada.

-- SESSÃO A
begin;
select pg_advisory_xact_lock(
  hashtextextended('frequencia:999999:999999', 0));
select pg_sleep(30);
commit;
select 'C1: bloqueio liberado' as resultado;

-- SESSÃO B (executar somente este SELECT em outra conexão)
select not pg_try_advisory_xact_lock(
         hashtextextended('frequencia:999999:999999', 0))
         as mesma_chave_bloqueada,
       pg_try_advisory_xact_lock(
         hashtextextended('frequencia:999999:999998', 0))
         as chave_distinta_livre;

-- Esperado durante o bloqueio da sessão A: true, true.
-- Este ensaio verifica a exclusão por chave, não as transições completas
-- de registrar_frequencia nem a autenticação por JWT.
