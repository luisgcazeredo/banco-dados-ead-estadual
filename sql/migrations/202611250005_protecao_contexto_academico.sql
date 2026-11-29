-- EAD Estadual | migração 005: preserva contexto de rede após mudanças cadastrais.

begin;

create function ead_internal.proteger_rede_trajetoria() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='escola' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma t
            join public.ano_letivo a on a.id=t.ano_letivo_id
            where t.escola_id=old.id and a.rede_ensino_id<>new.rede_ensino_id
        ) or exists (
            select 1 from public.matricula_escolar m
            join public.ano_letivo a on a.id=m.ano_letivo_id
            where m.escola_id=old.id and a.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria turmas ou matrículas incompatíveis'
                using errcode='23514', constraint='trajetoria_escola_mesma_rede';
        end if;
    elsif tg_table_name='ano_letivo' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma t
            join public.escola e on e.id=t.escola_id
            where t.ano_letivo_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) or exists (
            select 1 from public.matricula_escolar m
            join public.escola e on e.id=m.escola_id
            where m.ano_letivo_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria turmas ou matrículas incompatíveis'
                using errcode='23514', constraint='trajetoria_ano_mesma_rede';
        end if;
    elsif tg_table_name='componente_curricular' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma_componente_curricular tc
            join public.turma t on t.id=tc.turma_id
            join public.escola e on e.id=t.escola_id
            where tc.componente_curricular_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria componente incompatível com turma'
                using errcode='23514', constraint='turma_componente_mesma_rede';
        end if;
    end if;
    return new;
end;
$$;

create trigger escola_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.escola
for each row execute function ead_internal.proteger_rede_trajetoria();

create trigger ano_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.ano_letivo
for each row execute function ead_internal.proteger_rede_trajetoria();

create trigger componente_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.componente_curricular
for each row execute function ead_internal.proteger_rede_trajetoria();

create function ead_internal.proteger_matricula_com_resultado() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if (new.situacao is distinct from old.situacao or new.data_saida is distinct from old.data_saida)
       and (new.situacao<>'finalizada' or new.data_saida is null)
       and (exists(select 1 from public.resultado_componente r where r.matricula_escolar_id=old.id)
            or exists(select 1 from public.resultado_anual r where r.matricula_escolar_id=old.id)) then
        raise exception 'Matrícula com resultado acadêmico não pode ser reaberta ou encerrada administrativamente'
            using errcode='23514', constraint='resultado_matricula_finalizada';
    end if;
    return new;
end;
$$;

create trigger matricula_proteger_resultado_trg
before update of situacao,data_saida on public.matricula_escolar
for each row execute function ead_internal.proteger_matricula_com_resultado();

commit;
