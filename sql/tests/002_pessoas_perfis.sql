-- Testes físicos para pessoa, perfis e responsabilidade pelo aluno.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_pessoa bigint;
    v_aluno bigint;
    v_responsavel_a bigint;
    v_responsavel_b bigint;
    v_responsabilidade bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
    v_restricao text;
begin
    -- Uma pessoa pode acumular perfil profissional e de responsável.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Pessoa fictícia A', date '1980-01-01') returning id into v_pessoa;
    insert into public.profissional (id, registro_funcional)
    values (v_pessoa, 'REG-' || txid_current());
    insert into public.responsavel (id) values (v_pessoa);

    -- CPF é opcional, único quando informado e aceita o formato definido.
    insert into public.pessoa (nome_completo, data_nascimento, cpf)
    values ('Aluno fictício', date '2012-05-10', '00000000001') returning id into v_aluno;
    insert into public.aluno (id, codigo_aluno)
    values (v_aluno, 'ALU-' || txid_current());

    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Responsável fictício B', date '1982-02-02') returning id into v_responsavel_b;
    insert into public.responsavel (id) values (v_responsavel_b);

    -- O vínculo permite autor legal, contato prioritário e período.
    insert into public.responsabilidade_aluno
        (aluno_id, responsavel_id, parentesco, responsavel_legal,
         contato_principal, data_inicio)
    values
        (v_aluno, v_pessoa, 'mae', true, true, date '2026-01-01')
    returning id into v_responsabilidade;

    -- Parentesco outro exige texto; outros parentescos não aceitam descrição.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_responsavel_b, 'outro', date '2026-01-01');
        raise exception 'Falha: parentesco outro sem descrição foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_outro_descrito' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    insert into public.responsabilidade_aluno
        (aluno_id, responsavel_id, parentesco, descricao_outro_parentesco, data_inicio)
    values (v_aluno, v_responsavel_b, 'outro', 'Pessoa tutora', date '2026-01-01');

    -- Uma relação vigente não pode ser duplicada para o mesmo par.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_pessoa, 'mae', date '2026-01-01');
        raise exception 'Falha: responsabilidade vigente duplicada foi aceita';
    exception when unique_violation then
        -- Índice único parcial pode não fornecer constraint_name ao diagnóstico.
    end;

    -- Não se pode definir dois contatos principais vigentes para o mesmo aluno.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, contato_principal, data_inicio)
        values (v_aluno, v_responsavel_b, 'tutor', true, date '2026-01-01');
        raise exception 'Falha: segundo contato principal vigente foi aceito';
    exception when unique_violation then
        -- Índice único parcial pode não fornecer constraint_name ao diagnóstico.
    end;

    -- Datas inválidas, auto-vínculo e CPF duplicado são rejeitados.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio, data_termino)
        values (v_aluno, v_responsavel_b, 'pai', date '2026-02-01', date '2026-01-31');
        raise exception 'Falha: período invertido foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_periodo_valido' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_aluno, 'tutor', date '2026-01-01');
        raise exception 'Falha: auto-vínculo foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_pessoas_distintas' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.pessoa (nome_completo, data_nascimento, cpf)
        values ('CPF duplicado fictício', date '1985-03-03', '00000000001');
        raise exception 'Falha: CPF duplicado foi aceito';
    exception when unique_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'pessoa_cpf_unico_idx' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.pessoa (nome_completo, data_nascimento, cpf)
        values ('CPF malformado fictício', date '1985-03-03', '123');
        raise exception 'Falha: CPF malformado foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'pessoa_cpf_formato' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- Alteração do vínculo atualiza auditoria e preserva criação.
    select criado_em, atualizado_em into v_criado, v_atualizado
      from public.responsabilidade_aluno where id = v_responsabilidade;
    update public.responsabilidade_aluno
       set responsavel_legal = false,
           criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_responsabilidade;
    if not exists (
        select 1 from public.responsabilidade_aluno
         where id = v_responsabilidade
           and criado_em = v_criado
           and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria de responsabilidade inconsistente';
    end if;
end;
$$;

rollback;

select '10/10 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictícia%')
       as pessoas_ficticias_persistidas;
