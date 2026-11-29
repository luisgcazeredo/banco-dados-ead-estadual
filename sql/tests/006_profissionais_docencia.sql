-- Testes físicos para vínculos profissionais e atuações docentes.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_rede bigint;
    v_escola bigint;
    v_outra_escola bigint;
    v_ano bigint;
    v_turma bigint;
    v_outra_turma bigint;
    v_componente bigint;
    v_tc bigint;
    v_outra_tc bigint;
    v_pessoa_a bigint;
    v_pessoa_b bigint;
    v_prof_a bigint;
    v_prof_b bigint;
    v_vinculo_a bigint;
    v_vinculo_b bigint;
    v_vinculo_encerrado bigint;
    v_atuacao bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
begin
    insert into public.rede_ensino (nome,sigla,unidade_federativa)
    values ('Rede fictícia docência','D'||left(txid_current()::text,6),'SP') returning id into v_rede;
    insert into public.escola (rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values (v_rede,'D'||txid_current()::text,'Escola fictícia docência','Rua Teste','Centro','Teste','01001000')
    returning id into v_escola;
    insert into public.escola (rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values (v_rede,'X'||txid_current()::text,'Outra escola fictícia docência','Rua Teste','Centro','Teste','01002000')
    returning id into v_outra_escola;
    insert into public.ano_letivo (rede_ensino_id,ano,situacao)
    values (v_rede,2097,'ativo') returning id into v_ano;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_escola,v_ano,'9º Docência',9,'manha') returning id into v_turma;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_outra_escola,v_ano,'9º Outra',9,'tarde') returning id into v_outra_turma;
    insert into public.componente_curricular (rede_ensino_id,codigo,nome,tipo)
    values (v_rede,'DOC-'||txid_current()::text,'Componente fictício docência','obrigatorio')
    returning id into v_componente;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_turma,v_componente,100) returning id into v_tc;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_outra_turma,v_componente,100) returning id into v_outra_tc;

    insert into public.pessoa (nome_completo,data_nascimento)
    values ('Professor fictício docência A',date '1980-01-01') returning id into v_pessoa_a;
    insert into public.profissional (id,registro_funcional)
    values (v_pessoa_a,'DOC-A-'||txid_current()::text) returning id into v_prof_a;
    insert into public.pessoa (nome_completo,data_nascimento)
    values ('Professor fictício docência B',date '1981-01-01') returning id into v_pessoa_b;
    insert into public.profissional (id,registro_funcional)
    values (v_pessoa_b,'DOC-B-'||txid_current()::text) returning id into v_prof_b;

    -- O tipo livre exige descrição; demais tipos não a aceitam.
    begin
        insert into public.vinculo_profissional
            (profissional_id,escola_id,tipo,data_inicio)
        values (v_prof_a,v_escola,'outro',date '2097-01-01');
        raise exception 'Falha: vínculo de tipo outro sem descrição foi aceito';
    exception when check_violation then null;
    end;

    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
    values (v_prof_a,v_escola,'VINC-'||txid_current()::text,'efetivo',date '2097-01-01')
    returning id into v_vinculo_a;
    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
    values (v_prof_b,v_escola,'VINC-B-'||txid_current()::text,'temporario',date '2097-01-01')
    returning id into v_vinculo_b;
    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,descricao_outro_tipo,
         data_inicio,data_termino,situacao)
    values (v_prof_b,v_escola,'VINC-FIM-'||txid_current()::text,'outro','Contrato de teste',
            date '2097-01-01',date '2097-06-30','encerrado')
    returning id into v_vinculo_encerrado;

    -- O número de vínculo, quando informado, é único dentro da escola.
    begin
        insert into public.vinculo_profissional
            (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
        values (v_prof_b,v_escola,'VINC-'||txid_current()::text,'efetivo',date '2097-01-01');
        raise exception 'Falha: número de vínculo repetido na escola foi aceito';
    exception when unique_violation then null;
    end;

    -- Vínculo de uma escola não pode atuar em componente de outra.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_a,v_outra_tc,'titular',date '2097-02-01');
        raise exception 'Falha: atuação em outra escola foi aceita';
    exception when check_violation then null;
    end;

    -- Atuação precisa caber dentro do período do vínculo encerrado.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_encerrado,v_tc,'substituto',date '2097-06-01');
        raise exception 'Falha: atuação aberta fora do período do vínculo foi aceita';
    exception when check_violation then null;
    end;

    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio,data_termino)
    values (v_vinculo_a,v_tc,'titular',date '2097-02-01',date '2097-06-30')
    returning id into v_atuacao;

    -- Titulares não podem ter períodos sobrepostos, mesmo em dias de fronteira.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_b,v_tc,'titular',date '2097-06-30');
        raise exception 'Falha: período sobreposto de titular foi aceito';
    exception when check_violation then null;
    end;

    -- Atuação de titular em período posterior e tutoria simultânea são válidas.
    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
    values (v_vinculo_b,v_tc,'titular',date '2097-07-01');
    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio,data_termino)
    values (v_vinculo_a,v_tc,'tutor',date '2097-04-01',date '2097-05-01');

    -- Reduzir o vínculo abaixo do período docente ou trocar o profissional não apaga histórico.
    begin
        update public.vinculo_profissional
           set situacao='encerrado',data_termino=date '2097-06-29'
         where id=v_vinculo_a;
        raise exception 'Falha: vínculo incompatível com atuação existente foi aceito';
    exception when check_violation then null;
    end;
    begin
        update public.vinculo_profissional set profissional_id=v_prof_b where id=v_vinculo_a;
        raise exception 'Falha: profissional de vínculo histórico foi substituído';
    exception when check_violation then null;
    end;

    -- Auditoria mantém a criação original e renova a última alteração.
    select criado_em,atualizado_em into v_criado,v_atualizado
      from public.atuacao_docente where id=v_atuacao;
    update public.atuacao_docente
       set funcao='auxiliar',criado_em=timestamptz '2000-01-01 00:00:00+00'
     where id=v_atuacao;
    if not exists (
        select 1 from public.atuacao_docente
         where id=v_atuacao and criado_em=v_criado and atualizado_em>v_atualizado
    ) then
        raise exception 'Falha: auditoria da atuação docente inconsistente';
    end if;
end;
$$;

rollback;

select '12/12 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictício docência%')
       as pessoas_ficticias_persistidas;
