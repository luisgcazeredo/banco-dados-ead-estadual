-- Testes físicos para turmas, matrículas, componentes e resultados.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_rede bigint;
    v_outra_rede bigint;
    v_escola bigint;
    v_outra_escola bigint;
    v_ano bigint;
    v_ano_outra_rede bigint;
    v_pessoa bigint;
    v_aluno bigint;
    v_matricula bigint;
    v_turma bigint;
    v_turma_8 bigint;
    v_componente bigint;
    v_componente_outra_rede bigint;
    v_turma_componente bigint;
    v_enturmacao bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
begin
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Rede fictícia trajetória', 'T' || left(txid_current()::text, 6), 'SP')
    returning id into v_rede;
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Outra rede fictícia trajetória', 'O' || left(txid_current()::text, 6), 'RJ')
    returning id into v_outra_rede;

    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values (v_rede, 'T' || txid_current()::text, 'Escola fictícia', 'Rua Teste', 'Centro', 'Teste', '01001000')
    returning id into v_escola;
    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values (v_outra_rede, 'O' || txid_current()::text, 'Outra escola fictícia', 'Rua Teste', 'Centro', 'Teste', '20010000')
    returning id into v_outra_escola;
    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede, 2098, 'ativo') returning id into v_ano;
    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_outra_rede, 2098, 'ativo') returning id into v_ano_outra_rede;

    -- A escola e o ano devem pertencer à mesma rede.
    begin
        insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
        values (v_escola, v_ano_outra_rede, 'Turma incompatível', 9, 'manha');
        raise exception 'Falha: turma com escola e ano de redes distintas foi aceita';
    exception when check_violation then null;
    end;

    insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
    values (v_escola, v_ano, '9º A', 9, 'manha') returning id into v_turma;
    insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
    values (v_escola, v_ano, '8º A', 8, 'tarde') returning id into v_turma_8;
    insert into public.componente_curricular (rede_ensino_id, codigo, nome, tipo)
    values (v_rede, 'MAT-' || txid_current()::text, 'Matemática fictícia', 'obrigatorio') returning id into v_componente;
    insert into public.componente_curricular (rede_ensino_id, codigo, nome, tipo)
    values (v_outra_rede, 'MAT-X-' || txid_current()::text, 'Matemática de outra rede', 'obrigatorio') returning id into v_componente_outra_rede;

    -- Componente de outra rede não pode ser ofertado na turma.
    begin
        insert into public.turma_componente_curricular (turma_id, componente_curricular_id, carga_horaria)
        values (v_turma, v_componente_outra_rede, 100);
        raise exception 'Falha: componente de outra rede foi associado à turma';
    exception when check_violation then null;
    end;
    insert into public.turma_componente_curricular (turma_id, componente_curricular_id, carga_horaria, situacao)
    values (v_turma, v_componente, 120, 'ativo') returning id into v_turma_componente;

    -- Mudanças cadastrais posteriores não podem quebrar a rede do histórico.
    begin
        update public.escola set rede_ensino_id=v_outra_rede where id=v_escola;
        raise exception 'Falha: escola com turma vinculada mudou de rede';
    exception when check_violation then null;
    end;
    begin
        update public.ano_letivo set rede_ensino_id=v_outra_rede where id=v_ano;
        raise exception 'Falha: ano com turma vinculada mudou de rede';
    exception when check_violation then null;
    end;
    begin
        update public.componente_curricular set rede_ensino_id=v_outra_rede where id=v_componente;
        raise exception 'Falha: componente vinculado mudou de rede';
    exception when check_violation then null;
    end;

    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Aluno fictício trajetória', date '2012-01-01') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
    values (v_aluno, v_escola, v_ano, 'MAT-' || txid_current()::text, date '2098-02-01')
    returning id into v_matricula;

    -- Índice parcial mantém uma única matrícula ativa do aluno no ano.
    begin
        insert into public.matricula_escolar
            (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
        values (v_aluno, v_escola, v_ano, 'DUP-' || txid_current()::text, date '2098-02-01');
        raise exception 'Falha: matrícula ativa duplicada foi aceita';
    exception when unique_violation then null;
    end;

    insert into public.enturmacao (matricula_escolar_id, turma_id, escola_id, ano_letivo_id, data_inicio)
    values (v_matricula, v_turma, v_escola, v_ano, date '2098-02-01') returning id into v_enturmacao;

    -- Resultado só pode ser lançado após fechamento normal da matrícula.
    begin
        insert into public.resultado_componente
            (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
             frequencia_percentual, fechado_em)
        values (v_matricula, v_componente, 'aprovado', 8.5, 95, now());
        raise exception 'Falha: resultado de matrícula ativa foi aceito';
    exception when check_violation then null;
    end;

    -- A enturmação encerra junto com a matrícula, mantendo o histórico.
    update public.enturmacao set situacao = 'encerrada', data_termino = date '2098-12-15'
    where id = v_enturmacao;
    update public.matricula_escolar
       set situacao = 'finalizada', data_saida = date '2098-12-15'
     where id = v_matricula;

    -- Mesmo finalizada, a matrícula não recebe resultado de componente não cursado.
    begin
        insert into public.resultado_componente
            (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
             frequencia_percentual, fechado_em)
        values (v_matricula, v_componente_outra_rede, 'aprovado', 8.5, 95, now());
        raise exception 'Falha: resultado de componente não cursado foi aceito';
    exception when check_violation then null;
    end;

    insert into public.resultado_componente
        (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
         frequencia_percentual, fechado_em)
    values (v_matricula, v_componente, 'aprovado', 8.5, 95, now());

    -- Conclusão da etapa exige aprovação e passagem pelo 9º ano.
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
        values (v_matricula, 'reprovado', true, now());
        raise exception 'Falha: conclusão da etapa com reprovação foi aceita';
    exception when check_violation then null;
    end;
    insert into public.resultado_anual
        (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
    values (v_matricula, 'aprovado', true, now());

    -- Matrícula com resultados não pode ser reaberta.
    begin
        update public.matricula_escolar
           set situacao='ativa', data_saida=null
         where id=v_matricula;
        raise exception 'Falha: matrícula com resultados foi reaberta';
    exception when check_violation then null;
    end;

    -- Aprovação no 8º ano não conclui o Ensino Fundamental II.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Aluno fictício do oitavo ano', date '2013-02-02') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-8-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
    values (v_aluno, v_escola, v_ano, 'MAT-8-' || txid_current()::text, date '2098-02-01')
    returning id into v_matricula;
    insert into public.enturmacao
        (matricula_escolar_id, turma_id, escola_id, ano_letivo_id, data_inicio)
    values (v_matricula, v_turma_8, v_escola, v_ano, date '2098-02-01') returning id into v_enturmacao;
    update public.enturmacao set situacao='encerrada', data_termino=date '2098-12-15'
    where id=v_enturmacao;
    update public.matricula_escolar set situacao='finalizada', data_saida=date '2098-12-15'
    where id=v_matricula;
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
        values (v_matricula, 'aprovado', true, now());
        raise exception 'Falha: conclusão foi aceita sem passagem pelo 9º ano';
    exception when check_violation then null;
    end;

    -- Encerramento administrativo/transferência não recebe resultado anual.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Outro aluno fictício', date '2013-01-01') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-X-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada, data_saida,
         situacao, motivo_encerramento)
    values (v_aluno, v_escola, v_ano, 'MAT-X-' || txid_current()::text, date '2098-02-01',
            date '2098-06-30', 'encerrada', 'transferencia') returning id into v_matricula;
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, fechado_em)
        values (v_matricula, 'reprovado', now());
        raise exception 'Falha: matrícula encerrada recebeu resultado anual';
    exception when check_violation then null;
    end;

    -- Auditoria mantém criação original e atualiza alteração.
    select criado_em, atualizado_em into v_criado, v_atualizado
      from public.turma_componente_curricular where id = v_turma_componente;
    update public.turma_componente_curricular
       set carga_horaria = 121, criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_turma_componente;
    if not exists (
        select 1 from public.turma_componente_curricular
         where id = v_turma_componente and criado_em = v_criado and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria da associação curricular inconsistente';
    end if;
end;
$$;

rollback;

select '15/15 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictício%')
       as pessoas_ficticias_persistidas;
