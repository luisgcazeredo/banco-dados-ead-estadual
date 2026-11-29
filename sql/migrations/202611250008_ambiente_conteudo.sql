-- EAD Estadual | migração 008: ambiente de aprendizagem e conteúdo.
-- A origem projeto_escolar será ligada em migração posterior, após criar a tabela.

begin;

create table public.ambiente_aprendizagem (
    id bigint generated always as identity primary key,
    turma_componente_curricular_id bigint unique
        references public.turma_componente_curricular(id) on delete restrict,
    projeto_escolar_id bigint unique,
    situacao text not null default 'rascunho'
        check (situacao in ('rascunho','publicado','arquivado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint ambiente_aprendizagem_origem_exclusiva check (
        num_nonnulls(turma_componente_curricular_id,projeto_escolar_id)=1
    )
);

create table public.modulo (
    id bigint generated always as identity primary key,
    ambiente_aprendizagem_id bigint not null
        references public.ambiente_aprendizagem(id) on delete restrict,
    titulo text not null check (btrim(titulo)<>''),
    descricao text,
    ordem integer not null check (ordem>0),
    situacao text not null default 'rascunho'
        check (situacao in ('rascunho','publicado','arquivado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint modulo_ordem_ambiente_unica unique (ambiente_aprendizagem_id,ordem),
    constraint modulo_id_ambiente_candidato unique (id,ambiente_aprendizagem_id)
);

create table public.aula (
    id bigint generated always as identity primary key,
    ambiente_aprendizagem_id bigint not null
        references public.ambiente_aprendizagem(id) on delete restrict,
    modulo_id bigint,
    titulo text not null check (btrim(titulo)<>''),
    descricao text,
    ordem integer not null check (ordem>0),
    situacao text not null default 'rascunho'
        check (situacao in ('rascunho','publicada','arquivada')),
    publicada_em timestamptz,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint aula_ordem_ambiente_unica unique (ambiente_aprendizagem_id,ordem),
    constraint aula_modulo_mesmo_ambiente_fk
        foreign key (modulo_id,ambiente_aprendizagem_id)
        references public.modulo(id,ambiente_aprendizagem_id) on delete restrict,
    constraint aula_publicacao_tem_data check (situacao<>'publicada' or publicada_em is not null)
);

create table public.material (
    id bigint generated always as identity primary key,
    aula_id bigint not null references public.aula(id) on delete restrict,
    titulo text not null check (btrim(titulo)<>''),
    tipo text not null check (tipo in ('arquivo','link')),
    nome_arquivo text,
    caminho_armazenamento text,
    url_externa text,
    ordem integer not null check (ordem>0),
    situacao text not null default 'rascunho'
        check (situacao in ('rascunho','publicado','arquivado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint material_ordem_aula_unica unique (aula_id,ordem),
    constraint material_destino_por_tipo check (
        (tipo='arquivo'
            and nome_arquivo is not null and btrim(nome_arquivo)<>''
            and caminho_armazenamento is not null and btrim(caminho_armazenamento)<>''
            and url_externa is null)
        or
        (tipo='link'
            and url_externa is not null and btrim(url_externa)<>''
            and nome_arquivo is null and caminho_armazenamento is null)
    )
);

create index modulo_ambiente_idx on public.modulo(ambiente_aprendizagem_id);
create index aula_ambiente_idx on public.aula(ambiente_aprendizagem_id);
create index aula_modulo_idx on public.aula(modulo_id) where modulo_id is not null;
create index material_aula_idx on public.material(aula_id);

create function ead_internal.validar_publicacao_conteudo()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
    v_situacao_ambiente text;
    v_situacao_modulo text;
    v_situacao_aula text;
begin
    if tg_table_name='modulo' then
        if new.situacao='publicado' then
            select situacao into v_situacao_ambiente
              from public.ambiente_aprendizagem where id=new.ambiente_aprendizagem_id for share;
            if v_situacao_ambiente is distinct from 'publicado' then
                raise exception 'Módulo só pode ser publicado em ambiente publicado'
                    using errcode='23514', constraint='modulo_exige_ambiente_publicado';
            end if;
        end if;
    elsif tg_table_name='aula' then
        if new.situacao='publicada' then
            select situacao into v_situacao_ambiente
              from public.ambiente_aprendizagem where id=new.ambiente_aprendizagem_id for share;
            if v_situacao_ambiente is distinct from 'publicado' then
                raise exception 'Aula só pode ser publicada em ambiente publicado'
                    using errcode='23514', constraint='aula_exige_ambiente_publicado';
            end if;
            if new.modulo_id is not null then
                select situacao into v_situacao_modulo
                  from public.modulo where id=new.modulo_id for share;
                if v_situacao_modulo is distinct from 'publicado' then
                    raise exception 'Aula agrupada só pode ser publicada em módulo publicado'
                        using errcode='23514', constraint='aula_exige_modulo_publicado';
                end if;
            end if;
            if new.publicada_em is null then
                new.publicada_em := clock_timestamp();
            end if;
        end if;
        if tg_op='UPDATE' and old.publicada_em is not null then
            new.publicada_em := old.publicada_em;
        end if;
    elsif tg_table_name='material' and new.situacao='publicado' then
        select a.situacao,e.situacao,m.situacao
          into v_situacao_aula,v_situacao_ambiente,v_situacao_modulo
          from public.aula a
          join public.ambiente_aprendizagem e on e.id=a.ambiente_aprendizagem_id
          left join public.modulo m on m.id=a.modulo_id
         where a.id=new.aula_id for share of a,e;
        if v_situacao_aula is distinct from 'publicada'
           or v_situacao_ambiente is distinct from 'publicado'
           or (v_situacao_modulo is not null and v_situacao_modulo<>'publicado') then
            raise exception 'Material só pode ser publicado com aula e ancestrais publicados'
                using errcode='23514', constraint='material_exige_conteudo_publicado';
        end if;
    end if;
    return new;
end;
$$;

create trigger modulo_validar_publicacao_trg
before insert or update of ambiente_aprendizagem_id,situacao on public.modulo
for each row execute function ead_internal.validar_publicacao_conteudo();
create trigger aula_validar_publicacao_trg
before insert or update of ambiente_aprendizagem_id,modulo_id,situacao,publicada_em on public.aula
for each row execute function ead_internal.validar_publicacao_conteudo();
create trigger material_validar_publicacao_trg
before insert or update of aula_id,situacao on public.material
for each row execute function ead_internal.validar_publicacao_conteudo();

create trigger ambiente_aprendizagem_auditoria_trg before update on public.ambiente_aprendizagem
for each row execute function ead_internal.manter_auditoria();
create trigger modulo_auditoria_trg before update on public.modulo
for each row execute function ead_internal.manter_auditoria();
create trigger aula_auditoria_trg before update on public.aula
for each row execute function ead_internal.manter_auditoria();
create trigger material_auditoria_trg before update on public.material
for each row execute function ead_internal.manter_auditoria();

alter table public.ambiente_aprendizagem enable row level security;
alter table public.modulo enable row level security;
alter table public.aula enable row level security;
alter table public.material enable row level security;

commit;
