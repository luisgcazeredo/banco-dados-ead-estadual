-- EAD Estadual | migração 006: vínculos profissionais e atuação docente.

begin;

create table public.vinculo_profissional (
    id bigint generated always as identity primary key,
    profissional_id bigint not null references public.profissional(id) on delete restrict,
    escola_id bigint not null references public.escola(id) on delete restrict,
    numero_vinculo text,
    tipo text not null check (tipo in ('efetivo','temporario','terceirizado','voluntario','outro')),
    descricao_outro_tipo text,
    data_inicio date not null,
    data_termino date,
    situacao text not null default 'ativo' check (situacao in ('ativo','encerrado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    unique (id,escola_id),
    check (numero_vinculo is null or btrim(numero_vinculo)<>''),
    check (
        (tipo='outro' and descricao_outro_tipo is not null and btrim(descricao_outro_tipo)<>'')
        or (tipo<>'outro' and descricao_outro_tipo is null)
    ),
    check (data_termino is null or data_termino>=data_inicio),
    check (
        (situacao='ativo' and data_termino is null)
        or (situacao='encerrado' and data_termino is not null)
    )
);

create unique index vinculo_profissional_numero_escola_unico_idx
    on public.vinculo_profissional(escola_id,numero_vinculo)
    where numero_vinculo is not null;
create index vinculo_profissional_profissional_idx
    on public.vinculo_profissional(profissional_id);

create table public.atuacao_docente (
    id bigint generated always as identity primary key,
    vinculo_profissional_id bigint not null references public.vinculo_profissional(id) on delete restrict,
    turma_componente_curricular_id bigint not null references public.turma_componente_curricular(id) on delete restrict,
    funcao text not null check (funcao in ('titular','tutor','auxiliar','substituto')),
    data_inicio date not null,
    data_termino date,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    check (data_termino is null or data_termino>=data_inicio)
);
create index atuacao_docente_vinculo_idx on public.atuacao_docente(vinculo_profissional_id);
create index atuacao_docente_componente_idx on public.atuacao_docente(turma_componente_curricular_id);

create function ead_internal.validar_vinculo_atuacao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare
    v_escola_vinculo bigint;
    v_escola_turma bigint;
    v_inicio_vinculo date;
    v_termino_vinculo date;
    v_situacao_vinculo text;
begin
    if tg_table_name='atuacao_docente' then
        select escola_id,data_inicio,data_termino,situacao
          into v_escola_vinculo,v_inicio_vinculo,v_termino_vinculo,v_situacao_vinculo
          from public.vinculo_profissional
         where id=new.vinculo_profissional_id
         for share;
        select e.id into v_escola_turma
          from public.turma_componente_curricular tc
          join public.turma t on t.id=tc.turma_id
          join public.escola e on e.id=t.escola_id
         where tc.id=new.turma_componente_curricular_id
         for share of tc,t,e;

        if v_escola_vinculo is distinct from v_escola_turma then
            raise exception 'Vínculo profissional e componente da turma devem pertencer à mesma escola'
                using errcode='23514', constraint='atuacao_docente_mesma_escola';
        end if;
        if new.data_inicio<v_inicio_vinculo
           or (v_termino_vinculo is not null and
               (new.data_termino is null or new.data_termino>v_termino_vinculo))
           or (new.data_termino is null and v_situacao_vinculo<>'ativo') then
            raise exception 'Período da atuação deve estar contido no vínculo profissional ativo'
                using errcode='23514', constraint='atuacao_docente_periodo_no_vinculo';
        end if;

        if new.funcao='titular' then
            perform pg_advisory_xact_lock(hashtextextended('titular:'||new.turma_componente_curricular_id::text,0));
            if exists (
                select 1 from public.atuacao_docente a
                 where a.turma_componente_curricular_id=new.turma_componente_curricular_id
                   and a.funcao='titular'
                   and (tg_op<>'UPDATE' or a.id<>new.id)
                   and daterange(a.data_inicio,
                       case when a.data_termino is null then null else a.data_termino+1 end,'[)')
                       && daterange(new.data_inicio,
                       case when new.data_termino is null then null else new.data_termino+1 end,'[)')
            ) then
                raise exception 'Períodos de titulares do mesmo componente não podem se sobrepor'
                    using errcode='23514', constraint='atuacao_docente_titular_sem_sobreposicao';
            end if;
        end if;
    elsif tg_table_name='vinculo_profissional' then
        if new.profissional_id is distinct from old.profissional_id
           and exists(select 1 from public.atuacao_docente a where a.vinculo_profissional_id=old.id) then
            raise exception 'Profissional de vínculo com atuações registradas não pode ser substituído'
                using errcode='23514', constraint='vinculo_profissional_historico';
        end if;
        if exists (
            select 1 from public.atuacao_docente a
            join public.turma_componente_curricular tc on tc.id=a.turma_componente_curricular_id
            join public.turma t on t.id=tc.turma_id
            where a.vinculo_profissional_id=old.id
              and (t.escola_id<>new.escola_id
                   or a.data_inicio<new.data_inicio
                   or (new.data_termino is not null and
                       (a.data_termino is null or a.data_termino>new.data_termino))
                   or (a.data_termino is null and new.situacao<>'ativo'))
        ) then
            raise exception 'Alteração do vínculo deixaria atuações docentes incompatíveis'
                using errcode='23514', constraint='atuacao_docente_periodo_no_vinculo';
        end if;
    end if;
    return new;
end;
$$;

create trigger atuacao_docente_validar_vinculo_trg
before insert or update of vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio,data_termino
on public.atuacao_docente for each row execute function ead_internal.validar_vinculo_atuacao();

create trigger vinculo_profissional_proteger_atuacao_trg
before update of profissional_id,escola_id,data_inicio,data_termino,situacao
on public.vinculo_profissional for each row execute function ead_internal.validar_vinculo_atuacao();

create trigger vinculo_profissional_auditoria_trg before update on public.vinculo_profissional
for each row execute function ead_internal.manter_auditoria();
create trigger atuacao_docente_auditoria_trg before update on public.atuacao_docente
for each row execute function ead_internal.manter_auditoria();

alter table public.vinculo_profissional enable row level security;
alter table public.atuacao_docente enable row level security;

commit;
