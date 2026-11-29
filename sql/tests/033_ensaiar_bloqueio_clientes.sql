-- A1 e A2: blocos executados no SQL Editor. Nenhum dado e gravado.
begin;
set local role anon;
do $$ begin
  perform 1 from public.frequencia_aluno limit 1;
  raise exception 'Falha: anon leu a tabela';
exception when insufficient_privilege then raise notice 'A1 aprovado'; end $$;
rollback;

begin;
set local role authenticated;
do $$ begin
  perform 1 from public.frequencia_aluno limit 1;
  raise exception 'Falha: authenticated leu a tabela';
exception when insufficient_privilege then raise notice 'A2 aprovado'; end $$;
rollback;
select 'A1 e A2: leitura direta negada' as resultado;

-- A3: executar separadamente para obter resultado e captura próprios.
begin;
set local role authenticated;
do $$
begin
  perform public.registrar_frequencia(0,0,'falta','Ensaio sem conta Auth');
  raise exception 'Falha: rotina aceitou sessão sem conta';
exception when insufficient_privilege then
  raise notice 'A3 aprovado: conta Auth ativa obrigatória';
end $$;
rollback;
select 'A3: chamada sem conta Auth rejeitada com 42501' as resultado;
