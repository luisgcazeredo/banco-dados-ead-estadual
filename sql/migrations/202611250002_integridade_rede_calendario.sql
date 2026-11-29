-- EAD Estadual | migração 002: integridade entre rede, escola e calendário.
-- Mantém o modelo lógico sem duplicar rede_ensino_id em calendario_escolar.

begin;

create schema if not exists ead_internal;

create function ead_internal.manter_auditoria()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
    new.criado_em := old.criado_em;
    new.atualizado_em := clock_timestamp();
    return new;
end;
$$;

create trigger rede_ensino_auditoria_trg
before update on public.rede_ensino
for each row execute function ead_internal.manter_auditoria();

create trigger escola_auditoria_trg
before update on public.escola
for each row execute function ead_internal.manter_auditoria();

create trigger ano_letivo_auditoria_trg
before update on public.ano_letivo
for each row execute function ead_internal.manter_auditoria();

create trigger calendario_escolar_auditoria_trg
before update on public.calendario_escolar
for each row execute function ead_internal.manter_auditoria();

create trigger evento_calendario_auditoria_trg
before update on public.evento_calendario
for each row execute function ead_internal.manter_auditoria();

create function ead_internal.validar_rede_calendario()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
    v_rede_escola bigint;
    v_rede_ano bigint;
begin
    select e.rede_ensino_id into v_rede_escola
      from public.escola e where e.id = new.escola_id for share;
    select a.rede_ensino_id into v_rede_ano
      from public.ano_letivo a where a.id = new.ano_letivo_id for share;

    -- As FKs rejeitam referências inexistentes; esta regra compara o contexto.
    if v_rede_escola is not null and v_rede_ano is not null
       and v_rede_escola <> v_rede_ano then
        raise exception 'Escola e ano letivo devem pertencer à mesma rede'
            using errcode = '23514', constraint = 'calendario_escolar_mesma_rede';
    end if;
    return new;
end;
$$;

create trigger calendario_escolar_rede_trg
before insert or update of escola_id, ano_letivo_id
on public.calendario_escolar
for each row execute function ead_internal.validar_rede_calendario();

create function ead_internal.proteger_rede_escola_calendario()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
    if new.rede_ensino_id <> old.rede_ensino_id
       and exists (
           select 1
             from public.calendario_escolar c
             join public.ano_letivo a on a.id = c.ano_letivo_id
            where c.escola_id = old.id
              and a.rede_ensino_id <> new.rede_ensino_id
       ) then
        raise exception 'Alteração da rede deixaria calendário incompatível'
            using errcode = '23514', constraint = 'calendario_escolar_mesma_rede';
    end if;
    return new;
end;
$$;

create trigger escola_rede_calendario_trg
before update of rede_ensino_id on public.escola
for each row execute function ead_internal.proteger_rede_escola_calendario();

create function ead_internal.proteger_rede_ano_calendario()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
    if new.rede_ensino_id <> old.rede_ensino_id
       and exists (
           select 1
             from public.calendario_escolar c
             join public.escola e on e.id = c.escola_id
            where c.ano_letivo_id = old.id
              and e.rede_ensino_id <> new.rede_ensino_id
       ) then
        raise exception 'Alteração da rede deixaria calendário incompatível'
            using errcode = '23514', constraint = 'calendario_escolar_mesma_rede';
    end if;
    return new;
end;
$$;

create trigger ano_letivo_rede_calendario_trg
before update of rede_ensino_id on public.ano_letivo
for each row execute function ead_internal.proteger_rede_ano_calendario();

commit;
