-- EAD Estadual | migração 001: rede, escolas e calendário
-- Fonte: modelo lógico e dicionário de dados.
-- Execute uma única vez no SQL Editor do projeto Supabase.

begin;

create table public.rede_ensino (
    id bigint generated always as identity primary key,
    nome text not null constraint rede_ensino_nome_preenchido check (btrim(nome) <> ''),
    sigla text not null constraint rede_ensino_sigla_preenchida check (btrim(sigla) <> ''),
    unidade_federativa text not null
        constraint rede_ensino_uf_formato check (unidade_federativa ~ '^[A-Z]{2}$'),
    situacao text not null default 'ativa'
        constraint rede_ensino_situacao_valida check (situacao in ('ativa', 'inativa')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint rede_ensino_sigla_unica unique (sigla)
);

create table public.escola (
    id bigint generated always as identity primary key,
    rede_ensino_id bigint not null
        constraint escola_rede_ensino_fk references public.rede_ensino (id) on delete restrict,
    codigo_inep text not null
        constraint escola_codigo_inep_preenchido check (btrim(codigo_inep) <> ''),
    nome text not null constraint escola_nome_preenchido check (btrim(nome) <> ''),
    logradouro text not null constraint escola_logradouro_preenchido check (btrim(logradouro) <> ''),
    numero text,
    complemento text,
    bairro text not null constraint escola_bairro_preenchido check (btrim(bairro) <> ''),
    municipio text not null constraint escola_municipio_preenchido check (btrim(municipio) <> ''),
    cep text not null constraint escola_cep_formato check (cep ~ '^[0-9]{8}$'),
    situacao text not null default 'ativa'
        constraint escola_situacao_valida check (situacao in ('ativa', 'inativa')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint escola_codigo_inep_unico unique (codigo_inep)
);

create table public.ano_letivo (
    id bigint generated always as identity primary key,
    rede_ensino_id bigint not null
        constraint ano_letivo_rede_ensino_fk references public.rede_ensino (id) on delete restrict,
    ano smallint not null,
    descricao text,
    situacao text not null
        constraint ano_letivo_situacao_valida check (situacao in ('planejado', 'ativo', 'encerrado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint ano_letivo_rede_ano_unicos unique (rede_ensino_id, ano)
);

create table public.calendario_escolar (
    id bigint generated always as identity primary key,
    escola_id bigint not null
        constraint calendario_escolar_escola_fk references public.escola (id) on delete restrict,
    ano_letivo_id bigint not null
        constraint calendario_escolar_ano_letivo_fk references public.ano_letivo (id) on delete restrict,
    data_inicio date not null,
    data_fim date not null
        constraint calendario_escolar_periodo_valido check (data_fim >= data_inicio),
    versao smallint not null default 1
        constraint calendario_escolar_versao_positiva check (versao > 0),
    situacao text not null
        constraint calendario_escolar_situacao_valida check (situacao in ('rascunho', 'ativo', 'arquivado')),
    observacao text,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint calendario_escolar_versao_unica unique (escola_id, ano_letivo_id, versao)
);

create table public.evento_calendario (
    id bigint generated always as identity primary key,
    calendario_escolar_id bigint not null
        constraint evento_calendario_calendario_fk references public.calendario_escolar (id) on delete restrict,
    titulo text not null constraint evento_calendario_titulo_preenchido check (btrim(titulo) <> ''),
    descricao text,
    tipo text not null constraint evento_calendario_tipo_valido check (
        tipo in ('dia_letivo', 'feriado', 'recesso', 'avaliacao', 'reuniao', 'evento_escolar', 'outro')
    ),
    inicio_em timestamptz not null,
    fim_em timestamptz not null
        constraint evento_calendario_periodo_valido check (fim_em >= inicio_em),
    dia_letivo boolean not null default false,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint evento_calendario_tipo_dia_coerentes check (
        (tipo <> 'dia_letivo' or dia_letivo)
        and (tipo not in ('feriado', 'recesso') or not dia_letivo)
    )
);

create unique index calendario_escolar_um_ativo_por_ano_idx
    on public.calendario_escolar (escola_id, ano_letivo_id)
    where situacao = 'ativo';

create index escola_rede_ensino_idx on public.escola (rede_ensino_id);
create index ano_letivo_rede_ensino_idx on public.ano_letivo (rede_ensino_id);
create index calendario_escolar_ano_letivo_idx on public.calendario_escolar (ano_letivo_id);
create index evento_calendario_calendario_inicio_idx
    on public.evento_calendario (calendario_escolar_id, inicio_em);

-- As tabelas do schema public ficam fechadas para clientes até a fase de políticas.
alter table public.rede_ensino enable row level security;
alter table public.escola enable row level security;
alter table public.ano_letivo enable row level security;
alter table public.calendario_escolar enable row level security;
alter table public.evento_calendario enable row level security;

commit;
