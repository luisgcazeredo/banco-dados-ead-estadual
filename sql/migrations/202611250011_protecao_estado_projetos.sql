-- EAD Estadual | migração 011: impede regressão com ambiente publicado
-- e redução do período que deixa projeto ativo fora da data corrente.
begin;

create function ead_internal.proteger_estado_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if old.situacao='ativo' and new.situacao='planejado'
       and exists (select 1 from public.ambiente_aprendizagem a
                   where a.projeto_escolar_id=old.id and a.situacao='publicado') then
        raise exception 'Arquive o ambiente publicado antes de voltar o projeto a planejado'
            using errcode='23514', constraint='projeto_escolar_sem_publicacao_no_planejamento';
    end if;
    if old.situacao='ativo' and new.situacao='ativo'
       and (new.data_inicio,new.data_termino) is distinct from (old.data_inicio,old.data_termino)
       and current_date not between new.data_inicio and new.data_termino then
        raise exception 'Alteração de período deixaria projeto ativo fora da data corrente'
            using errcode='23514', constraint='projeto_escolar_ativo_dentro_periodo';
    end if;
    return new;
end; $$;

create trigger projeto_escolar_proteger_estado_trg
before update of situacao,data_inicio,data_termino on public.projeto_escolar
for each row execute function ead_internal.proteger_estado_projeto();

commit;
