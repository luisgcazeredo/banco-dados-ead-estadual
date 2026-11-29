-- EAD Estadual | migração 013: participação no ambiente, atividades,
-- entregas, anexos e progresso pedagógico. Sem dados fictícios.
begin;

-- Chave candidata necessária à FK que mantém atividade e aula no mesmo ambiente.
alter table public.aula
    add constraint aula_id_ambiente_candidato unique (id,ambiente_aprendizagem_id);

create table public.participacao_ambiente (
    id bigint generated always as identity primary key,
    ambiente_aprendizagem_id bigint not null
        references public.ambiente_aprendizagem(id) on delete restrict,
    enturmacao_id bigint references public.enturmacao(id) on delete restrict,
    participacao_projeto_id bigint references public.participacao_projeto(id) on delete restrict,
    criado_em timestamptz not null default now(),
    constraint participacao_ambiente_origem_exclusiva check (
        num_nonnulls(enturmacao_id,participacao_projeto_id)=1
    ),
    constraint participacao_ambiente_enturmacao_unica
        unique (ambiente_aprendizagem_id,enturmacao_id),
    constraint participacao_ambiente_projeto_unica
        unique (ambiente_aprendizagem_id,participacao_projeto_id)
);

create table public.atividade (
    id bigint generated always as identity primary key,
    ambiente_aprendizagem_id bigint not null
        references public.ambiente_aprendizagem(id) on delete restrict,
    aula_id bigint,
    titulo text not null check (btrim(titulo)<>''),
    descricao text,
    prazo_entrega timestamptz not null,
    aceita_atraso boolean not null default false,
    avaliativa boolean not null default false,
    valor_maximo numeric(7,2),
    situacao text not null default 'rascunho'
        check (situacao in ('rascunho','publicada','arquivada')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint atividade_aula_mesmo_ambiente_fk
        foreign key (aula_id,ambiente_aprendizagem_id)
        references public.aula(id,ambiente_aprendizagem_id) on delete restrict,
    constraint atividade_valor_avaliacao check (
        (avaliativa and valor_maximo is not null and valor_maximo>0)
        or (not avaliativa and valor_maximo is null)
    )
);

create table public.entrega (
    id bigint generated always as identity primary key,
    atividade_id bigint not null references public.atividade(id) on delete restrict,
    participacao_ambiente_id bigint not null
        references public.participacao_ambiente(id) on delete restrict,
    texto text,
    primeiro_envio_em timestamptz not null,
    atualizado_em timestamptz not null default now(),
    reaberta_ate timestamptz,
    nota numeric(7,2),
    devolutiva text,
    situacao_correcao text not null default 'pendente'
        check (situacao_correcao in ('pendente','corrigida')),
    criado_em timestamptz not null default now(),
    constraint entrega_unica_por_atividade_participacao
        unique (atividade_id,participacao_ambiente_id),
    constraint entrega_nota_nao_negativa check (nota is null or nota>=0)
);

create table public.anexo_entrega (
    id bigint generated always as identity primary key,
    entrega_id bigint not null references public.entrega(id) on delete restrict,
    nome_arquivo text not null check (btrim(nome_arquivo)<>''),
    tipo_mime text not null check (btrim(tipo_mime)<>''),
    tamanho_bytes bigint not null check (tamanho_bytes>0),
    caminho_armazenamento text not null check (btrim(caminho_armazenamento)<>''),
    criado_em timestamptz not null default now(),
    constraint anexo_entrega_caminho_unico unique (entrega_id,caminho_armazenamento)
);

create table public.progresso_aula (
    id bigint generated always as identity primary key,
    aula_id bigint not null references public.aula(id) on delete restrict,
    participacao_ambiente_id bigint not null
        references public.participacao_ambiente(id) on delete restrict,
    situacao text not null default 'nao_iniciada'
        check (situacao in ('nao_iniciada','em_andamento','concluida')),
    percentual numeric(5,2) check (percentual between 0 and 100),
    iniciada_em timestamptz,
    concluida_em timestamptz,
    atualizado_em timestamptz not null default now(),
    constraint progresso_aula_unico unique (aula_id,participacao_ambiente_id),
    constraint progresso_aula_datas_coerentes check (
        (situacao='nao_iniciada' and iniciada_em is null and concluida_em is null
            and (percentual is null or percentual=0))
        or (situacao='em_andamento' and iniciada_em is not null and concluida_em is null
            and (percentual is null or percentual<100))
        or (situacao='concluida' and iniciada_em is not null
            and concluida_em is not null and concluida_em>=iniciada_em
            and percentual is not null and percentual=100)
    )
);

create index participacao_ambiente_enturmacao_idx
    on public.participacao_ambiente(enturmacao_id)
    where enturmacao_id is not null;
create index participacao_ambiente_projeto_idx
    on public.participacao_ambiente(participacao_projeto_id)
    where participacao_projeto_id is not null;
create index atividade_ambiente_idx on public.atividade(ambiente_aprendizagem_id);
create index atividade_aula_idx on public.atividade(aula_id) where aula_id is not null;
create index entrega_participacao_idx on public.entrega(participacao_ambiente_id);
create index progresso_aula_participacao_idx
    on public.progresso_aula(participacao_ambiente_id);

create trigger atividade_auditoria_trg before update on public.atividade
    for each row execute function ead_internal.manter_auditoria();
create trigger entrega_auditoria_trg before update on public.entrega
    for each row execute function ead_internal.manter_auditoria();
create trigger progresso_aula_auditoria_trg before update on public.progresso_aula
    for each row execute function ead_internal.manter_auditoria();

alter table public.participacao_ambiente enable row level security;
alter table public.atividade enable row level security;
alter table public.entrega enable row level security;
alter table public.anexo_entrega enable row level security;
alter table public.progresso_aula enable row level security;

commit;
