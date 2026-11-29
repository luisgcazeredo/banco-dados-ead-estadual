-- Testes físicos do bloco de projetos; nenhum dado fictício permanece.
begin;
do $$
declare
    r bigint; r2 bigint; e bigint; e2 bigint; a bigint; a2 bigint;
    p bigint; v bigint; v2 bigint; pr bigint; ap bigint; env bigint;
    al bigint; al2 bigint; al3 bigint; m bigint; m2 bigint; m3 bigint;
    t6 bigint; t9 bigint; pp bigint;
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia projetos','P'||left(txid_current()::text,6),'SP') returning id into r;
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Outra rede fictícia projetos','Q'||left(txid_current()::text,6),'SP') returning id into r2;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'P'||txid_current()::text,'Escola fictícia projetos','Rua Teste','Centro','Teste','01001000') returning id into e;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'Q'||txid_current()::text,'Outra escola fictícia projetos','Rua Teste','Centro','Teste','01002000') returning id into e2;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r,2026,'ativo') returning id into a;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r2,2026,'ativo') returning id into a2;
    begin
        insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
        values(e,a2,'Rede errada',date '2026-01-01',date '2026-12-31');
        raise exception 'Falha: redes incompatíveis aceitas';
    exception when check_violation then null; end;

    insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
    values(e,a,'Projeto fictício',date '2026-01-01',date '2026-12-31') returning id into pr;
    begin
        update public.projeto_escolar set situacao='ativo' where id=pr;
        raise exception 'Falha: projeto sem líder ativado';
    exception when check_violation then null; end;

    insert into public.pessoa(nome_completo,data_nascimento)
    values('Docente fictício projeto',date '1980-01-01') returning id into p;
    insert into public.profissional(id,registro_funcional)
    values(p,'PROJ-'||txid_current()::text);
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(p,e,'efetivo',date '2026-01-01') returning id into v;
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(p,e2,'efetivo',date '2026-01-01') returning id into v2;
    begin
        insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
        values(pr,v2,'responsavel',date '2026-01-01');
        raise exception 'Falha: líder de outra escola aceito';
    exception when check_violation then null; end;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(pr,v,'responsavel',date '2026-01-01') returning id into ap;
    update public.projeto_escolar set situacao='ativo' where id=pr;
    insert into public.ambiente_aprendizagem(projeto_escolar_id,situacao)
    values(pr,'publicado') returning id into env;
    begin
        update public.projeto_escolar set situacao='planejado' where id=pr;
        raise exception 'Falha: projeto com ambiente publicado voltou a planejado';
    exception when check_violation then null; end;
    begin
        update public.projeto_escolar set data_termino=current_date-1 where id=pr;
        raise exception 'Falha: período de projeto ativo excluiu a data corrente';
    exception when check_violation then null; end;
    update public.ambiente_aprendizagem set situacao='arquivado' where id=env;
    begin
        insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
        values(pr,v,'responsavel',date '2026-06-01');
        raise exception 'Falha: função sobreposta aceita';
    exception when check_violation then null; end;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(pr,v,'colaborador',date '2026-06-01');

    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 6º',date '2013-01-01') returning id into al;
    insert into public.aluno(id,codigo_aluno) values(al,'PROJ-A-'||txid_current()::text);
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 9º',date '2010-01-01') returning id into al2;
    insert into public.aluno(id,codigo_aluno) values(al2,'PROJ-B-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al,e,a,'PROJ-A-'||txid_current()::text,date '2026-01-01') returning id into m;
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al2,e2,a,'PROJ-B-'||txid_current()::text,date '2026-01-01') returning id into m2;
    begin
        insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
        values(pr,m2,date '2026-03-01');
        raise exception 'Falha: matrícula de outra escola aceita';
    exception when check_violation then null; end;
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(pr,m,date '2026-03-01') returning id into pp;
    -- O projeto aceita estudantes de anos escolares distintos na mesma escola.
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 9º na escola',date '2010-02-01') returning id into al3;
    insert into public.aluno(id,codigo_aluno) values(al3,'PROJ-C-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al3,e,a,'PROJ-C-'||txid_current()::text,date '2026-01-01') returning id into m3;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno,situacao)
    values(e,a,'Projeto teste 6º',6,'manha','ativa') returning id into t6;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno,situacao)
    values(e,a,'Projeto teste 9º',9,'manha','ativa') returning id into t9;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(m,t6,e,a,date '2026-01-01');
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(m3,t9,e,a,date '2026-01-01');
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(pr,m3,date '2026-03-01');
    if (select count(distinct t.ano_escolar) from public.participacao_projeto x
        join public.enturmacao en on en.matricula_escolar_id=x.matricula_escolar_id
        join public.turma t on t.id=en.turma_id
        where x.projeto_escolar_id=pr)<>2 then
        raise exception 'Falha: participantes de séries diferentes não foram confirmados';
    end if;
    begin
        insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
        values(pr,m,date '2026-04-01');
        raise exception 'Falha: participação repetida aceita';
    exception when check_violation or unique_violation then null; end;
    begin
        update public.matricula_escolar set situacao='encerrada',data_saida=date '2026-08-01',
            motivo_encerramento='transferencia' where id=m;
        raise exception 'Falha: matrícula encerrou com participação ativa';
    exception when check_violation then null; end;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com participante ativo';
    exception when check_violation then null; end;
    begin
        delete from public.atuacao_projeto where id=ap;
        set constraints atuacao_projeto_lider_diferido_trg immediate;
        raise exception 'Falha: projeto ativo ficou sem líder';
    exception when check_violation then null; end;
    update public.participacao_projeto set situacao='encerrada',data_saida=date '2026-11-25' where id=pp;
    update public.participacao_projeto set situacao='encerrada',data_saida=date '2026-11-25'
     where projeto_escolar_id=pr and matricula_escolar_id=m3;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com atuação profissional aberta';
    exception when check_violation then null; end;
    update public.atuacao_projeto set data_termino=date '2026-11-25'
     where projeto_escolar_id=pr and data_termino is null;
    update public.ambiente_aprendizagem set situacao='publicado' where id=env;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com ambiente publicado';
    exception when check_violation then null; end;
    update public.ambiente_aprendizagem set situacao='arquivado' where id=env;
    update public.projeto_escolar set situacao='encerrado' where id=pr;
end; $$;
rollback;
select 'Cenários de projeto aprovados; transação revertida' as resultado,
       (select count(*) from public.projeto_escolar where nome='Projeto fictício') as projetos_ficticios_persistidos;
