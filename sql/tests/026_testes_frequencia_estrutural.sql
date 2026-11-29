-- Integridade e cálculo sem usuário Auth de teste.
-- A flag interna só é usada neste ensaio administrativo, dentro do ROLLBACK.
begin;
do $$
declare v_rede bigint; v_escola bigint; v_ano bigint; v_turma bigint;
        v_turma_outra bigint; v_componente bigint; v_tc bigint; v_tc_outra bigint;
        v_amb bigint; v_amb_outro bigint; v_aula bigint; v_aula_outra bigint;
        v_aluno bigint; v_matricula bigint; v_enturmacao bigint;
        v_ar bigint; v_ar_sem_lancamento bigint; v_ar_prevista bigint;
        v_casos integer:=0; v_constr text; v_cobertura numeric; v_percentual numeric;
        v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia frequência','FR'||txid_current()::text,'SP')
    returning id into v_rede;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(v_rede,'F'||txid_current()::text,'Escola fictícia frequência',
           'Rua Teste','Centro','Teste','01001000') returning id into v_escola;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(v_rede,extract(year from current_date)::integer,'ativo')
    returning id into v_ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º Frequência',7,'manha') returning id into v_turma;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'8º Frequência',8,'tarde') returning id into v_turma_outra;
    insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
    values(v_rede,'FR'||txid_current()::text,'Matemática fictícia frequência','obrigatorio')
    returning id into v_componente;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(v_turma,v_componente,100) returning id into v_tc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(v_turma_outra,v_componente,100) returning id into v_tc_outra;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(v_tc,'publicado') returning id into v_amb;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(v_tc_outra,'publicado') returning id into v_amb_outro;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(v_amb,'Aula fictícia frequência',1,'publicada') returning id into v_aula;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(v_amb_outro,'Aula de outra turma',1,'publicada') returning id into v_aula_outra;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício frequência',date '2012-01-01') returning id into v_aluno;
    insert into public.aluno(id,codigo_aluno) values(v_aluno,'FR'||txid_current()::text);
    insert into public.matricula_escolar(
        aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(v_aluno,v_escola,v_ano,'FR'||txid_current()::text,v_inicio)
    returning id into v_matricula;
    insert into public.enturmacao(
        matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(v_matricula,v_turma,v_escola,v_ano,v_inicio)
    returning id into v_enturmacao;

    insert into public.aula_realizada(turma_componente_curricular_id,aula_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_aula,v_inicio+30,time '08:00',50,'realizada')
    returning id into v_ar;
    v_casos:=v_casos+1;
    begin
        insert into public.aula_realizada(turma_componente_curricular_id,aula_id,
            data_aula,hora_inicio,duracao_minutos,situacao)
        values(v_tc,v_aula_outra,v_inicio+30,time '09:00',50,'realizada');
        raise exception 'Falha: conteúdo de outra turma aceito';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'aula_realizada_mesmo_componente' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.aula_realizada(turma_componente_curricular_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_inicio+31,time '08:00',100,'realizada')
    returning id into v_ar_sem_lancamento;
    v_casos:=v_casos+1;
    insert into public.aula_realizada(turma_componente_curricular_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_inicio+32,time '08:00',50,'prevista')
    returning id into v_ar_prevista;
    v_casos:=v_casos+1;

    select cobertura_aulas_percentual,frequencia_lancada_percentual
      into v_cobertura,v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_cobertura<>0 or v_percentual is not null then
        raise exception 'Falha: ausência de lançamentos deve ter cobertura 0 e frequência NULL';
    end if;
    v_casos:=v_casos+1;
    perform set_config('ead.frequencia_operacao','controlada',true);
    begin
        insert into public.frequencia_aluno(aula_realizada_id,enturmacao_id,situacao)
        values(v_ar_prevista,v_enturmacao,'presente');
        raise exception 'Falha: ocorrência prevista recebeu presença';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'frequencia_aluno_aula_realizada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.frequencia_aluno(aula_realizada_id,enturmacao_id,situacao)
    values(v_ar,v_enturmacao,'falta');
    v_casos:=v_casos+1;
    select cobertura_aulas_percentual,frequencia_lancada_percentual
      into v_cobertura,v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_cobertura<>50 or v_percentual<>0 then
        raise exception 'Falha: uma falta em duas aulas deve gerar cobertura 50%% e frequência 0%%';
    end if;
    v_casos:=v_casos+1;
    update public.frequencia_aluno
       set situacao='falta_justificada',justificada_em=clock_timestamp()
     where aula_realizada_id=v_ar and enturmacao_id=v_enturmacao;
    select frequencia_lancada_percentual into v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_percentual<>100 then
        raise exception 'Falha: falta justificada deve contar como presença';
    end if;
    v_casos:=v_casos+1;
    begin
        update public.enturmacao set data_inicio=v_inicio+31
         where id=v_enturmacao;
        raise exception 'Falha: período passou a excluir a frequência existente';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'frequencia_enturmacao_periodo_estavel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    perform set_config('ead.frequencia_operacao','',true);
    if v_casos<>10 then raise exception 'Cobertura incompleta: %/10',v_casos; end if;
    raise notice '%/10 verificações de estrutura e cálculo aprovadas',v_casos;
end; $$;
rollback;
select '' as margem,
       '10/10 verificações de estrutura e cálculo aprovadas; transação revertida' as resultado;
