-- Complementa o índice único parcial de enturmação ativa da migração 004.
begin;

create function ead_internal.impedir_sobreposicao_enturmacao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    perform pg_advisory_xact_lock(hashtextextended(
        'enturmacao-periodo:'||new.matricula_escolar_id::text,0));
    if exists (
        select 1 from public.enturmacao e
        where e.matricula_escolar_id=new.matricula_escolar_id
          and e.id is distinct from new.id
          and daterange(e.data_inicio,e.data_termino,'[]')
              && daterange(new.data_inicio,new.data_termino,'[]')
    ) then
        raise exception 'Uma matrícula não pode ocupar turmas em períodos sobrepostos'
            using errcode='23514', constraint='enturmacao_periodos_sem_sobreposicao';
    end if;
    return new;
end; $$;

create trigger enturmacao_sem_sobreposicao
    before insert or update of matricula_escolar_id,data_inicio,data_termino
    on public.enturmacao
    for each row execute function ead_internal.impedir_sobreposicao_enturmacao();

commit;
