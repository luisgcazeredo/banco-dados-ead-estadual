-- Testes físicos do bloco rede, escola e calendário.
-- Executar após as migrações 001 e 002. ROLLBACK remove os dados sintéticos.

begin;

do $$
declare
    v_rede_a bigint;
    v_rede_b bigint;
    v_escola bigint;
    v_ano_a bigint;
    v_ano_b bigint;
    v_calendario bigint;
    v_evento bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
    v_restricao text;
begin
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Teste físico rede A', 'TESTE_A_' || txid_current(), 'SP')
    returning id into v_rede_a;

    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Teste físico rede B', 'TESTE_B_' || txid_current(), 'RJ')
    returning id into v_rede_b;

    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values
        (v_rede_a, 'TESTE_' || txid_current(), 'Teste físico escola',
         'Rua de teste', 'Centro', 'Cidade de teste', '01001000')
    returning id into v_escola;

    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede_a, 2026, 'ativo') returning id into v_ano_a;

    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede_b, 2027, 'planejado') returning id into v_ano_b;

    -- 1: calendário com escola e ano da mesma rede é aceito.
    insert into public.calendario_escolar
        (escola_id, ano_letivo_id, data_inicio, data_fim, situacao)
    values
        (v_escola, v_ano_a, date '2026-02-01', date '2026-12-15', 'ativo')
    returning id into v_calendario;

    -- 2: outra rede é rejeitada na inserção.
    begin
        insert into public.calendario_escolar
            (escola_id, ano_letivo_id, data_inicio, data_fim, situacao)
        values
            (v_escola, v_ano_b, date '2027-02-01', date '2027-12-15', 'rascunho');
        raise exception 'Falha: calendário aceitou redes diferentes';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 3: outra rede é rejeitada na alteração do calendário.
    begin
        update public.calendario_escolar
           set ano_letivo_id = v_ano_b where id = v_calendario;
        raise exception 'Falha: calendário mudou para ano de outra rede';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 4: a escola não pode mudar de rede deixando calendário incompatível.
    begin
        update public.escola set rede_ensino_id = v_rede_b where id = v_escola;
        raise exception 'Falha: escola mudou de rede com calendário existente';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 5: o ano não pode mudar de rede deixando calendário incompatível.
    begin
        update public.ano_letivo set rede_ensino_id = v_rede_b where id = v_ano_a;
        raise exception 'Falha: ano mudou de rede com calendário existente';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 6: no máximo uma versão ativa para a mesma escola e ano.
    begin
        insert into public.calendario_escolar
            (escola_id, ano_letivo_id, data_inicio, data_fim, versao, situacao)
        values
            (v_escola, v_ano_a, date '2026-02-01', date '2026-12-15', 2, 'ativo');
        raise exception 'Falha: duas versões ativas foram aceitas';
    exception when unique_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_um_ativo_por_ano_idx' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 7 e 8: tipo de evento e indicador letivo precisam ser coerentes.
    begin
        insert into public.evento_calendario
            (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
        values
            (v_calendario, 'Dia letivo inválido', 'dia_letivo', now(), now(), false);
        raise exception 'Falha: dia letivo falso foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'evento_calendario_tipo_dia_coerentes' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.evento_calendario
            (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
        values
            (v_calendario, 'Feriado inválido', 'feriado', now(), now(), true);
        raise exception 'Falha: feriado letivo foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'evento_calendario_tipo_dia_coerentes' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 9: alteração mantém a data de criação e renova a data de atualização.
    insert into public.evento_calendario
        (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
    values
        (v_calendario, 'Reunião de teste', 'reuniao', now(), now(), false)
    returning id, criado_em, atualizado_em into v_evento, v_criado, v_atualizado;

    update public.evento_calendario
       set titulo = 'Reunião atualizada',
           criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_evento;

    if not exists (
        select 1 from public.evento_calendario
         where id = v_evento
           and criado_em = v_criado
           and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria de atualização inconsistente';
    end if;
end;
$$;

rollback;

select '9/9 cenários aprovados' as resultado,
       (select count(*) from public.rede_ensino
         where nome like 'Teste físico rede %') as redes_de_teste_persistidas;
