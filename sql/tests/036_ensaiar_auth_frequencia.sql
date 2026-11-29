-- A4-A10: lógica de autorização com usuário real em auth.users.
-- Executado no SQL Editor em 28/11/2026; o estado posterior foi conferido pela consulta 037.
-- O SQL Editor simula o papel authenticated e o claim sub; não valida JWT pela API.
-- Toda a massa acadêmica fictícia e seus lançamentos são revertidos.
begin;

do $$
declare
  v_rede bigint; v_escola_a bigint; v_escola_b bigint; v_ano bigint;
  v_turma_a bigint; v_turma_b bigint; v_comp bigint; v_tc_a bigint; v_tc_b bigint;
  v_aluno_a bigint; v_aluno_b bigint; v_mat_a bigint; v_mat_b bigint;
  v_ent_a bigint; v_ent_b bigint; v_aula_a bigint; v_aula_b bigint;
  v_prof bigint; v_papel bigint; v_perm bigint;
  v_inicio date := make_date(extract(year from current_date)::integer,1,1);
  v_prefixo text := 'AT' || txid_current()::text;
begin
  if not exists (select 1 from auth.users
                 where id='8f5857e4-dc01-4791-9433-258552c6a609'::uuid) then
    raise exception 'Conta fictícia Auth não encontrada';
  end if;
  insert into public.rede_ensino(nome,sigla,unidade_federativa)
  values('Rede fictícia Auth frequência',v_prefixo,'SP') returning id into v_rede;
  insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
  values(v_rede,v_prefixo||'A','Escola fictícia A','Rua Teste','Centro','Teste','01001000')
  returning id into v_escola_a;
  insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
  values(v_rede,v_prefixo||'B','Escola fictícia B','Rua Teste','Centro','Teste','01001000')
  returning id into v_escola_b;
  insert into public.ano_letivo(rede_ensino_id,ano,situacao)
  values(v_rede,extract(year from current_date)::integer,'ativo') returning id into v_ano;
  insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
  values(v_rede,v_prefixo,'Matemática fictícia Auth','obrigatorio') returning id into v_comp;
  insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
  values(v_escola_a,v_ano,'7º Auth A',7,'manha') returning id into v_turma_a;
  insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
  values(v_escola_b,v_ano,'7º Auth B',7,'manha') returning id into v_turma_b;
  insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
  values(v_turma_a,v_comp,100) returning id into v_tc_a;
  insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
  values(v_turma_b,v_comp,100) returning id into v_tc_b;
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Aluno fictício Auth A',date '2012-01-01') returning id into v_aluno_a;
  insert into public.aluno(id,codigo_aluno) values(v_aluno_a,v_prefixo||'A');
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Aluno fictício Auth B',date '2012-01-01') returning id into v_aluno_b;
  insert into public.aluno(id,codigo_aluno) values(v_aluno_b,v_prefixo||'B');
  insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
  values(v_aluno_a,v_escola_a,v_ano,v_prefixo||'A',v_inicio) returning id into v_mat_a;
  insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
  values(v_aluno_b,v_escola_b,v_ano,v_prefixo||'B',v_inicio) returning id into v_mat_b;
  insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
  values(v_mat_a,v_turma_a,v_escola_a,v_ano,v_inicio) returning id into v_ent_a;
  insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
  values(v_mat_b,v_turma_b,v_escola_b,v_ano,v_inicio) returning id into v_ent_b;
  insert into public.aula_realizada(turma_componente_curricular_id,data_aula,hora_inicio,duracao_minutos,situacao)
  values(v_tc_a,current_date,time '08:00',50,'realizada') returning id into v_aula_a;
  insert into public.aula_realizada(turma_componente_curricular_id,data_aula,hora_inicio,duracao_minutos,situacao)
  values(v_tc_b,current_date,time '08:00',50,'realizada') returning id into v_aula_b;
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Profissional fictício Auth',date '1980-01-01') returning id into v_prof;
  insert into public.profissional(id,registro_funcional) values(v_prof,v_prefixo);
  insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
  values(v_prof,v_escola_a,'efetivo',v_inicio);
  insert into public.conta_acesso(id,pessoa_id)
  values('8f5857e4-dc01-4791-9433-258552c6a609'::uuid,v_prof);
  insert into public.papel(nome,origem,escola_criadora_id,escopo,publico)
  values('Responsável por frequência fictício','escola',v_escola_a,'escola','profissional')
  returning id into v_papel;
  select id into v_perm from public.permissao where codigo='frequencia.registrar';
  if v_perm is null then raise exception 'Permissão de frequência ausente'; end if;
  insert into public.papel_permissao(papel_id,permissao_id,data_inicio)
  values(v_papel,v_perm,v_inicio);
  perform set_config('ead.test.aula_a',v_aula_a::text,true);
  perform set_config('ead.test.aula_b',v_aula_b::text,true);
  perform set_config('ead.test.ent_a',v_ent_a::text,true);
  perform set_config('ead.test.ent_b',v_ent_b::text,true);
  perform set_config('ead.test.papel',v_papel::text,true);
  perform set_config('ead.test.escola_a',v_escola_a::text,true);
end $$;

select set_config('request.jwt.claim.sub','8f5857e4-dc01-4791-9433-258552c6a609',true);
set local role authenticated;
do $$
begin
  if auth.uid() is distinct from '8f5857e4-dc01-4791-9433-258552c6a609'::uuid then
    raise exception 'Claim de ensaio não foi aplicado';
  end if;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'falta','A4 sem papel');
    raise exception 'A4: ausência de papel aceita';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

insert into public.atribuicao_papel(conta_acesso_id,papel_id,escola_id,data_inicio)
values('8f5857e4-dc01-4791-9433-258552c6a609'::uuid,
       current_setting('ead.test.papel')::bigint,
       current_setting('ead.test.escola_a')::bigint,
       make_date(extract(year from current_date)::integer,1,1));

set local role authenticated;
do $$
declare v_id bigint; v_constr text;
begin
  v_id:=public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
    current_setting('ead.test.ent_a')::bigint,'falta','A5 registro inicial');
  if v_id is null then raise exception 'A5: ID não retornado'; end if;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_b')::bigint,
      current_setting('ead.test.ent_b')::bigint,'falta','A6 outra escola');
    raise exception 'A6: outra escola aceita';
  exception when insufficient_privilege then null;
  end;
  perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
    current_setting('ead.test.ent_a')::bigint,'falta_justificada','A7 justificativa aceita');
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'falta_justificada','A8 sem mudança');
    raise exception 'A8: repetição aceita';
  exception when check_violation then
    get stacked diagnostics v_constr=constraint_name;
    if v_constr<>'frequencia_sem_transicao_duplicada' then raise; end if;
  end;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'invalida','A10 situação inválida');
    raise exception 'A10: situação inválida aceita';
  exception when check_violation then
    get stacked diagnostics v_constr=constraint_name;
    if v_constr<>'frequencia_entrada_valida' then raise; end if;
  end;
end $$;
reset role;

do $$
declare v_qtd_f integer; v_qtd_h integer; v_estado text;
begin
  select count(*),min(situacao) into v_qtd_f,v_estado
    from public.frequencia_aluno
   where aula_realizada_id=current_setting('ead.test.aula_a')::bigint;
  select count(*) into v_qtd_h from public.alteracao_frequencia af
    join public.frequencia_aluno f on f.id=af.frequencia_aluno_id
   where f.aula_realizada_id=current_setting('ead.test.aula_a')::bigint;
  if v_qtd_f<>1 or v_qtd_h<>2 or v_estado<>'falta_justificada' then
    raise exception 'A5-A8: estado ou histórico incoerente: %, %, %',v_qtd_f,v_qtd_h,v_estado;
  end if;
end $$;
update public.conta_acesso set situacao='bloqueada'
 where id='8f5857e4-dc01-4791-9433-258552c6a609'::uuid;
set local role authenticated;
do $$
begin
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'presente','A9 conta bloqueada');
    raise exception 'A9: conta bloqueada aceita';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
rollback;
select 'A4-A10: 7 casos aprovados; dados acadêmicos revertidos' as resultado;
