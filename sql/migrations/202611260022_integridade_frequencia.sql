begin;

create function ead_internal.validar_aula_realizada() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_componente_ambiente bigint;
begin
    if new.aula_id is not null then
        select amb.turma_componente_curricular_id into v_componente_ambiente
          from public.aula a
          join public.ambiente_aprendizagem amb on amb.id=a.ambiente_aprendizagem_id
         where a.id=new.aula_id for share of a,amb;
        if v_componente_ambiente is distinct from new.turma_componente_curricular_id then
            raise exception 'Aula EAD deve pertencer ao componente da ocorrência'
                using errcode='23514', constraint='aula_realizada_mesmo_componente';
        end if;
    end if;
    if tg_op='UPDATE' and exists (
        select 1 from public.frequencia_aluno where aula_realizada_id=old.id
    ) and (new.turma_componente_curricular_id,new.aula_id,new.data_aula,
           new.hora_inicio,new.duracao_minutos,new.situacao)
       is distinct from
          (old.turma_componente_curricular_id,old.aula_id,old.data_aula,
           old.hora_inicio,old.duracao_minutos,old.situacao) then
        raise exception 'Ocorrência com frequência não pode mudar contexto ou peso'
            using errcode='23514', constraint='aula_realizada_com_frequencia_estavel';
    end if;
    return new;
end; $$;

create function ead_internal.validar_frequencia_aluno() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_aula public.aula_realizada%rowtype;
        v_enturmacao public.enturmacao%rowtype;
        v_turma bigint;
begin
    if tg_op='UPDATE' and
       (new.aula_realizada_id,new.enturmacao_id,new.registrada_em)
       is distinct from
       (old.aula_realizada_id,old.enturmacao_id,old.registrada_em) then
        raise exception 'Origem e primeiro registro da frequência são imutáveis'
            using errcode='23514', constraint='frequencia_aluno_origem_imutavel';
    end if;
    select * into v_aula from public.aula_realizada
     where id=new.aula_realizada_id for share;
    select * into v_enturmacao from public.enturmacao
     where id=new.enturmacao_id for share;
    if v_aula.id is null or v_enturmacao.id is null then
        return new; -- as FKs fornecerão o erro de referência
    end if;
    select turma_id into v_turma from public.turma_componente_curricular
     where id=v_aula.turma_componente_curricular_id for share;
    if v_aula.situacao<>'realizada' then
        raise exception 'Frequência exige ocorrência realizada'
            using errcode='23514', constraint='frequencia_aluno_aula_realizada';
    end if;
    if v_enturmacao.turma_id is distinct from v_turma
       or v_aula.data_aula<v_enturmacao.data_inicio
       or (v_enturmacao.data_termino is not null
           and v_aula.data_aula>v_enturmacao.data_termino) then
        raise exception 'Enturmação deve abranger a data da aula na mesma turma'
            using errcode='23514', constraint='frequencia_aluno_enturmacao_vigente';
    end if;
    if tg_op='UPDATE' then
        new.atualizada_em:=clock_timestamp();
    end if;
    return new;
end; $$;

create function ead_internal.proibir_edicao_alteracao_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    raise exception 'Histórico de frequência é imutável'
        using errcode='23514', constraint='alteracao_frequencia_imutavel';
end; $$;

create function ead_internal.proteger_pais_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='enturmacao' then
        if new.matricula_escolar_id is distinct from old.matricula_escolar_id
           or new.turma_id is distinct from old.turma_id then
            if exists(select 1 from public.frequencia_aluno
                      where enturmacao_id=old.id) then
                raise exception 'Enturmação com frequência não pode trocar matrícula ou turma'
                    using errcode='23514', constraint='frequencia_enturmacao_origem_estavel';
            end if;
        end if;
        if exists (
            select 1 from public.frequencia_aluno f
            join public.aula_realizada ar on ar.id=f.aula_realizada_id
            where f.enturmacao_id=old.id
              and (ar.data_aula<new.data_inicio
                   or (new.data_termino is not null
                       and ar.data_aula>new.data_termino))
        ) then
            raise exception 'Período da enturmação não pode excluir frequência registrada'
                using errcode='23514', constraint='frequencia_enturmacao_periodo_estavel';
        end if;
    elsif tg_table_name='aula' then
        if new.ambiente_aprendizagem_id is distinct from old.ambiente_aprendizagem_id
           and exists(select 1 from public.aula_realizada where aula_id=old.id) then
            raise exception 'Aula EAD ligada a ocorrência não pode mudar de ambiente'
                using errcode='23514', constraint='aula_frequencia_ambiente_estavel';
        end if;
    elsif tg_table_name='ambiente_aprendizagem' then
        if (new.turma_componente_curricular_id,new.projeto_escolar_id)
           is distinct from
           (old.turma_componente_curricular_id,old.projeto_escolar_id)
           and exists (
               select 1 from public.aula a
               join public.aula_realizada ar on ar.aula_id=a.id
               where a.ambiente_aprendizagem_id=old.id
           ) then
            raise exception 'Ambiente com ocorrência ligada não pode mudar de origem'
                using errcode='23514', constraint='ambiente_frequencia_origem_estavel';
        end if;
    elsif tg_table_name='turma_componente_curricular' then
        if (new.turma_id,new.componente_curricular_id)
           is distinct from (old.turma_id,old.componente_curricular_id)
           and exists(select 1 from public.aula_realizada
                      where turma_componente_curricular_id=old.id) then
            raise exception 'Componente da turma com ocorrência não pode mudar de origem'
                using errcode='23514', constraint='componente_frequencia_origem_estavel';
        end if;
    end if;
    return new;
end; $$;

create trigger aula_realizada_validar before insert or update on public.aula_realizada
    for each row execute function ead_internal.validar_aula_realizada();
create trigger frequencia_aluno_validar before insert or update on public.frequencia_aluno
    for each row execute function ead_internal.validar_frequencia_aluno();
create trigger alteracao_frequencia_imutavel before update or delete
    on public.alteracao_frequencia
    for each row execute function ead_internal.proibir_edicao_alteracao_frequencia();
create trigger enturmacao_proteger_frequencia
    before update of matricula_escolar_id,turma_id,data_inicio,data_termino
    on public.enturmacao for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger aula_proteger_frequencia
    before update of ambiente_aprendizagem_id on public.aula for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger ambiente_proteger_frequencia
    before update of turma_componente_curricular_id,projeto_escolar_id
    on public.ambiente_aprendizagem for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger componente_turma_proteger_frequencia
    before update of turma_id,componente_curricular_id
    on public.turma_componente_curricular for each row
    execute function ead_internal.proteger_pais_frequencia();

commit;
