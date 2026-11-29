-- Executar depois da migração 015; tudo será revertido.
begin;
do $$
declare v_rede bigint; v_escola bigint; v_ano bigint; v_aluno bigint;
        v_matricula bigint; v_turma_a bigint; v_turma_b bigint;
        v_primeira bigint; v_segunda bigint; v_casos integer:=0; v_constr text;
        v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
        v_fim date:=make_date(extract(year from current_date)::integer,12,31);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia enturmação','ET'||txid_current()::text,'SP')
    returning id into v_rede;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(v_rede,'E'||txid_current()::text,'Escola fictícia enturmação',
           'Rua Teste','Centro','Teste','01001000') returning id into v_escola;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(v_rede,extract(year from current_date)::integer,'ativo')
    returning id into v_ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º A Temporal',7,'manha') returning id into v_turma_a;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º B Temporal',7,'tarde') returning id into v_turma_b;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício temporal',date '2012-01-01') returning id into v_aluno;
    insert into public.aluno(id,codigo_aluno)
    values(v_aluno,'ET'||txid_current()::text);
    insert into public.matricula_escolar(
        aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(v_aluno,v_escola,v_ano,'ET'||txid_current()::text,v_inicio)
    returning id into v_matricula;

    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,data_termino,situacao)
    values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio,v_inicio+89,'encerrada')
    returning id into v_primeira;
    v_casos:=v_casos+1;
    begin
        insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
            ano_letivo_id,data_inicio,data_termino,situacao)
        values(v_matricula,v_turma_b,v_escola,v_ano,v_inicio+89,v_inicio+150,'encerrada');
        raise exception 'Falha: interseção na data final foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,data_termino,situacao)
    values(v_matricula,v_turma_b,v_escola,v_ano,v_inicio+90,v_inicio+180,'encerrada')
    returning id into v_segunda;
    v_casos:=v_casos+1;
    begin
        insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
            ano_letivo_id,data_inicio,data_termino,situacao)
        values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio+160,v_inicio+220,'encerrada');
        raise exception 'Falha: sobreposição histórica foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,situacao)
    values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio+181,'ativa');
    v_casos:=v_casos+1;
    begin
        update public.enturmacao set data_termino=v_inicio+90 where id=v_primeira;
        raise exception 'Falha: ampliação retroativa sobreposta foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    if v_casos<>6 then raise exception 'Cobertura incompleta: %/6',v_casos; end if;
    raise notice '%/6 verificações temporais aprovadas',v_casos;
end; $$;
rollback;
select '' as margem,
       '6/6 verificações temporais aprovadas; transação revertida' as resultado;
