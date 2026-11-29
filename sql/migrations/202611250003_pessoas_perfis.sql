-- EAD Estadual | migração 003: pessoa e perfis com chave compartilhada.

begin;

create table public.pessoa (
    id bigint generated always as identity primary key,
    nome_completo text not null
        constraint pessoa_nome_preenchido check (btrim(nome_completo) <> ''),
    data_nascimento date not null,
    cpf text
        constraint pessoa_cpf_formato check (cpf is null or cpf ~ '^[0-9]{11}$'),
    email_principal text,
    telefone_principal text,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now()
);

create unique index pessoa_cpf_unico_idx on public.pessoa (cpf) where cpf is not null;

create table public.aluno (
    id bigint primary key
        constraint aluno_pessoa_fk references public.pessoa (id) on delete restrict,
    codigo_aluno text not null
        constraint aluno_codigo_preenchido check (btrim(codigo_aluno) <> ''),
    situacao text not null default 'ativo'
        constraint aluno_situacao_valida check (situacao in ('ativo', 'inativo')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint aluno_codigo_unico unique (codigo_aluno)
);

create table public.profissional (
    id bigint primary key
        constraint profissional_pessoa_fk references public.pessoa (id) on delete restrict,
    registro_funcional text not null
        constraint profissional_registro_preenchido check (btrim(registro_funcional) <> ''),
    situacao text not null default 'ativo'
        constraint profissional_situacao_valida check (situacao in ('ativo', 'inativo')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint profissional_registro_unico unique (registro_funcional)
);

create table public.responsavel (
    id bigint primary key
        constraint responsavel_pessoa_fk references public.pessoa (id) on delete restrict,
    situacao text not null default 'ativo'
        constraint responsavel_situacao_valida check (situacao in ('ativo', 'inativo')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now()
);

create table public.responsabilidade_aluno (
    id bigint generated always as identity primary key,
    aluno_id bigint not null
        constraint responsabilidade_aluno_aluno_fk references public.aluno (id) on delete restrict,
    responsavel_id bigint not null
        constraint responsabilidade_aluno_responsavel_fk references public.responsavel (id) on delete restrict,
    parentesco text not null
        constraint responsabilidade_aluno_parentesco_valido
        check (parentesco in ('mae', 'pai', 'avo', 'irmao', 'tio', 'tutor', 'outro')),
    descricao_outro_parentesco text,
    responsavel_legal boolean not null default false,
    contato_principal boolean not null default false,
    data_inicio date not null,
    data_termino date,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint responsabilidade_aluno_outro_descrito check (
        (parentesco = 'outro' and descricao_outro_parentesco is not null
            and btrim(descricao_outro_parentesco) <> '')
        or (parentesco <> 'outro' and descricao_outro_parentesco is null)
    ),
    constraint responsabilidade_aluno_periodo_valido check (
        data_termino is null or data_termino >= data_inicio
    ),
    constraint responsabilidade_aluno_pessoas_distintas check (aluno_id <> responsavel_id)
);

create unique index responsabilidade_aluno_par_vigente_idx
    on public.responsabilidade_aluno (aluno_id, responsavel_id)
    where data_termino is null;

create unique index responsabilidade_aluno_contato_principal_vigente_idx
    on public.responsabilidade_aluno (aluno_id)
    where contato_principal and data_termino is null;

create index responsabilidade_aluno_responsavel_idx
    on public.responsabilidade_aluno (responsavel_id);

create trigger pessoa_auditoria_trg before update on public.pessoa
for each row execute function ead_internal.manter_auditoria();
create trigger aluno_auditoria_trg before update on public.aluno
for each row execute function ead_internal.manter_auditoria();
create trigger profissional_auditoria_trg before update on public.profissional
for each row execute function ead_internal.manter_auditoria();
create trigger responsavel_auditoria_trg before update on public.responsavel
for each row execute function ead_internal.manter_auditoria();
create trigger responsabilidade_aluno_auditoria_trg before update on public.responsabilidade_aluno
for each row execute function ead_internal.manter_auditoria();

alter table public.pessoa enable row level security;
alter table public.aluno enable row level security;
alter table public.profissional enable row level security;
alter table public.responsavel enable row level security;
alter table public.responsabilidade_aluno enable row level security;

commit;
