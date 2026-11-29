begin;

insert into public.permissao(codigo,descricao,categoria,concessivel_escola)
values ('frequencia.registrar',
        'Lançar e corrigir a frequência escolar da própria rede ou escola',
        'frequencia',true);

create function ead_internal.exigir_rotina_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_op='DELETE' and tg_table_name='frequencia_aluno' then
        raise exception 'Frequência histórica não pode ser excluída'
            using errcode='23514', constraint='frequencia_aluno_sem_exclusao';
    end if;
    if current_setting('ead.frequencia_operacao',true) is distinct from 'controlada' then
        raise exception 'Use a rotina de registro de frequência'
            using errcode='23514', constraint='frequencia_operacao_controlada';
    end if;
    return new;
end; $$;

create trigger frequencia_aluno_operacao_controlada
    before insert or update or delete on public.frequencia_aluno
    for each row execute function ead_internal.exigir_rotina_frequencia();
create trigger alteracao_frequencia_operacao_controlada
    before insert on public.alteracao_frequencia
    for each row execute function ead_internal.exigir_rotina_frequencia();

create function public.registrar_frequencia(
    p_aula_realizada_id bigint,
    p_enturmacao_id bigint,
    p_situacao text,
    p_motivo text
) returns bigint
language plpgsql security definer set search_path=pg_catalog as $$
declare v_ator uuid;
        v_escola_id bigint;
        v_rede_id bigint;
        v_id bigint;
        v_anterior text;
begin
    v_ator:=auth.uid();
    if v_ator is null or not exists (
        select 1 from public.conta_acesso ca
        where ca.id=v_ator and ca.situacao='ativa'
    ) then
        raise exception 'Conta autenticada ativa é obrigatória'
            using errcode='42501';
    end if;
    if p_situacao is null or p_situacao not in ('presente','falta','falta_justificada')
       or nullif(btrim(p_motivo),'') is null then
        raise exception 'Situação válida e motivo não vazio são obrigatórios'
            using errcode='23514', constraint='frequencia_entrada_valida';
    end if;
    select t.escola_id,e.rede_ensino_id into v_escola_id,v_rede_id
      from public.aula_realizada ar
      join public.turma_componente_curricular tc
        on tc.id=ar.turma_componente_curricular_id
      join public.turma t on t.id=tc.turma_id
      join public.escola e on e.id=t.escola_id
     where ar.id=p_aula_realizada_id for share of ar,tc,t,e;
    if v_escola_id is null then
        raise exception 'Ocorrência escolar inexistente'
            using errcode='23503';
    end if;
    if not exists (
        select 1 from public.atribuicao_papel ap
        join public.papel p on p.id=ap.papel_id
        join public.papel_permissao pp on pp.papel_id=p.id
        join public.permissao pm on pm.id=pp.permissao_id
        join public.conta_acesso ca on ca.id=ap.conta_acesso_id
        where ap.conta_acesso_id=v_ator and ca.situacao='ativa'
          and ap.situacao='ativa' and ap.data_inicio<=current_date
          and p.situacao='ativo' and p.publico='profissional'
          and pp.data_inicio<=current_date
          and (pp.data_termino is null or pp.data_termino>=current_date)
          and pm.codigo='frequencia.registrar'
          and (p.origem='escola' or p.rede_ensino_id=v_rede_id)
          and ((p.escopo='rede' and ap.escola_id is null
                and ap.projeto_escolar_id is null)
               or (p.escopo='escola' and ap.escola_id=v_escola_id))
    ) then
        raise exception 'Conta sem permissão para registrar frequência nesta escola'
            using errcode='42501';
    end if;

    perform pg_advisory_xact_lock(hashtextextended(
        'frequencia:'||p_aula_realizada_id::text||':'||p_enturmacao_id::text,0));
    select id,situacao into v_id,v_anterior from public.frequencia_aluno
     where aula_realizada_id=p_aula_realizada_id
       and enturmacao_id=p_enturmacao_id for update;
    if v_id is not null and v_anterior=p_situacao then
        raise exception 'Estado de frequência já registrado; nenhuma correção necessária'
            using errcode='23514', constraint='frequencia_sem_transicao_duplicada';
    end if;
    perform set_config('ead.frequencia_operacao','controlada',true);
    if v_id is null then
        insert into public.frequencia_aluno(
            aula_realizada_id,enturmacao_id,situacao,justificada_em)
        values(p_aula_realizada_id,p_enturmacao_id,p_situacao,
               case when p_situacao='falta_justificada' then clock_timestamp() end)
        returning id into v_id;
    else
        update public.frequencia_aluno
           set situacao=p_situacao,
               justificada_em=case when p_situacao='falta_justificada'
                                   then clock_timestamp() end
         where id=v_id;
    end if;
    insert into public.alteracao_frequencia(
        frequencia_aluno_id,situacao_anterior,situacao_nova,motivo,conta_acesso_id)
    values(v_id,v_anterior,p_situacao,p_motivo,v_ator);
    perform set_config('ead.frequencia_operacao','',true);
    return v_id;
end; $$;

revoke all on function public.registrar_frequencia(bigint,bigint,text,text)
    from public,anon;
grant execute on function public.registrar_frequencia(bigint,bigint,text,text)
    to authenticated;

commit;
