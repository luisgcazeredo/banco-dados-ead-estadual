-- Testes do bloco 013/014. Executar somente após as migrações.
-- Todas as linhas fictícias são revertidas ao final da transação.
begin;
do $$
declare
    r bigint; e bigint; ano bigint; t bigint; t2 bigint; cc bigint;
    tc bigint; tc2 bigint; amb bigint; amb2 bigint; aluno_id bigint;
    mat bigint; ent bigint; pa bigint; aula_id bigint; aula2 bigint;
    atv bigint; atv_tardia bigint; atv_proj bigint;
    entrega_id bigint; entrega_anexo bigint;
    anexo_id bigint; v_constr text; v_casos integer:=0;
    prof bigint; vinc bigint; proj bigint; pp bigint; amb_proj bigint; pa_proj bigint;
    v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
    v_fim date:=make_date(extract(year from current_date)::integer,12,31);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia atividades','A'||left(txid_current()::text,6),'SP') returning id into r;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'A'||txid_current()::text,'Escola fictícia atividades','Rua Teste','Centro','Teste','01001000') returning id into e;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r,extract(year from current_date)::integer,'ativo') returning id into ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(e,ano,'7º Atividades',7,'manha') returning id into t;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(e,ano,'8º Atividades',8,'tarde') returning id into t2;
    insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
    values(r,'ATV-'||txid_current()::text,'Componente fictício atividades','obrigatorio') returning id into cc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(t,cc,100) returning id into tc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(t2,cc,100) returning id into tc2;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(tc,'publicado') returning id into amb;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(tc2,'publicado') returning id into amb2;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(amb,'Aula fictícia',1,'publicada') returning id into aula_id;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(amb2,'Outra aula fictícia',1,'publicada') returning id into aula2;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício atividades',date '2013-01-01') returning id into aluno_id;
    insert into public.aluno(id,codigo_aluno)
    values(aluno_id,'ATV-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(aluno_id,e,ano,'ATV-'||txid_current()::text,v_inicio) returning id into mat;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(mat,t,e,ano,v_inicio) returning id into ent;

    insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
    values(amb,ent) returning id into pa;
    v_casos:=v_casos+1;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
        values(amb2,ent);
        raise exception 'Falha: enturmação entrou em ambiente de outra turma';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_enturmacao_contexto' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Responsável fictício projeto',date '1980-01-01') returning id into prof;
    insert into public.profissional(id,registro_funcional)
    values(prof,'ATV-P-'||txid_current()::text);
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(prof,e,'efetivo',v_inicio) returning id into vinc;
    insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
    values(e,ano,'Projeto fictício atividades',v_inicio,v_fim) returning id into proj;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(proj,vinc,'responsavel',v_inicio);
    update public.projeto_escolar set situacao='ativo' where id=proj;
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(proj,mat,v_inicio) returning id into pp;
    insert into public.ambiente_aprendizagem(projeto_escolar_id,situacao)
    values(proj,'publicado') returning id into amb_proj;
    insert into public.participacao_ambiente(ambiente_aprendizagem_id,participacao_projeto_id)
    values(amb_proj,pp) returning id into pa_proj;
    v_casos:=v_casos+1;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,participacao_projeto_id)
        values(amb,pp);
        raise exception 'Falha: participação de projeto entrou em ambiente regular';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_projeto_contexto' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
        values(amb,ent);
        raise exception 'Falha: participação regular duplicada';
    exception when unique_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_enturmacao_unica' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        insert into public.atividade(ambiente_aprendizagem_id,aula_id,titulo,prazo_entrega,situacao)
        values(amb,aula2,'Aula incompatível',now()+interval '1 day','publicada');
        raise exception 'Falha: atividade vinculada à aula de outro ambiente';
    exception when foreign_key_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_aula_mesmo_ambiente_fk' then raise; end if;
        v_casos:=v_casos+1;
    end;

    insert into public.atividade(ambiente_aprendizagem_id,aula_id,titulo,prazo_entrega,
                                 avaliativa,valor_maximo,situacao)
    values(amb,aula_id,'Atividade fictícia',now()+interval '1 day',true,10,'publicada')
    returning id into atv;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv,pa,'Resposta fictícia') returning id into entrega_id;
    v_casos:=v_casos+1;
    begin
        insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
        values(atv,pa,'Outra resposta');
        raise exception 'Falha: entrega duplicada aceita';
    exception when unique_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_unica_por_atividade_participacao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.atividade set situacao='rascunho' where id=atv;
        raise exception 'Falha: atividade com entrega voltou a rascunho';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_com_entregas_nao_rascunho' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.atividade set prazo_entrega=now()+interval '2 days' where id=atv;
        raise exception 'Falha: prazo mudou após entrega';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_regras_historicas' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.aula set situacao='arquivada' where id=aula_id;
        raise exception 'Falha: aula arquivada com atividade publicada';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'aula_atividade_publicada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.ambiente_aprendizagem set situacao='arquivado' where id=amb;
        raise exception 'Falha: ambiente arquivado com atividade publicada';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'ambiente_atividade_publicada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.entrega set nota=11 where id=entrega_id;
        raise exception 'Falha: nota acima do máximo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_nota_compativel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    update public.entrega set nota=8.5,situacao_correcao='corrigida' where id=entrega_id;
    v_casos:=v_casos+1;
    begin
        update public.entrega set primeiro_envio_em=now()+interval '1 hour' where id=entrega_id;
        raise exception 'Falha: primeiro envio alterado';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_origem_envio_imutaveis' then raise; end if;
        v_casos:=v_casos+1;
    end;

    insert into public.atividade(ambiente_aprendizagem_id,titulo,prazo_entrega,situacao)
    values(amb_proj,'Atividade fictícia projeto',now()+interval '1 day','publicada')
    returning id into atv_proj;
    begin
        insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
        values(atv_proj,pa_proj,null);
        set constraints entrega_conteudo_diferido_trg immediate;
        raise exception 'Falha: entrega sem texto nem anexo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_exige_conteudo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv_proj,pa_proj,'Resposta fictícia do projeto');
    v_casos:=v_casos+1;

    insert into public.atividade(ambiente_aprendizagem_id,titulo,prazo_entrega,
                                 aceita_atraso,situacao)
    values(amb,'Arquivo tardio fictício',now()-interval '1 day',true,'publicada')
    returning id into atv_tardia;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv_tardia,pa,null) returning id into entrega_anexo;
    insert into public.anexo_entrega(entrega_id,nome_arquivo,tipo_mime,tamanho_bytes,caminho_armazenamento)
    values(entrega_anexo,'foto.jpg','image/jpeg',100,'ficticio/foto.jpg') returning id into anexo_id;
    v_casos:=v_casos+1;
    set constraints entrega_conteudo_diferido_trg immediate;
    set constraints entrega_conteudo_diferido_trg deferred;
    begin
        delete from public.anexo_entrega where id=anexo_id;
        set constraints anexo_entrega_conteudo_diferido_trg immediate;
        raise exception 'Falha: último anexo removido da entrega sem texto';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_exige_conteudo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.entrega set texto='Edição sem reabertura' where id=entrega_anexo;
        raise exception 'Falha: edição após prazo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_edicao_texto_no_prazo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    update public.entrega set reaberta_ate=now()+interval '1 day' where id=entrega_anexo;
    update public.entrega set texto='Edição reaberta' where id=entrega_anexo;
    v_casos:=v_casos+1;
    begin
        insert into public.progresso_aula(aula_id,participacao_ambiente_id,situacao,percentual)
        values(aula_id,pa,'concluida',null);
        raise exception 'Falha: conclusão sem datas/percentual aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'progresso_aula_datas_coerentes' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.progresso_aula(aula_id,participacao_ambiente_id,
                                      situacao,percentual,iniciada_em,concluida_em)
    values(aula_id,pa,'concluida',100,now()-interval '1 hour',now());
    v_casos:=v_casos+1;
    begin
        insert into public.progresso_aula(aula_id,participacao_ambiente_id)
        values(aula2,pa);
        raise exception 'Falha: progresso em outro ambiente aceito';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'progresso_aula_mesmo_ambiente' then raise; end if;
        v_casos:=v_casos+1;
    end;
    if v_casos<>24 then
        raise exception 'Contagem inesperada de cenários: %',v_casos;
    end if;
    raise notice '% cenários de atividades preparados',v_casos;
end; $$;
rollback;
select '' as margem,
       '24/24 cenários de atividades aprovados; transação revertida' as resultado;
