begin;

create table public.conta_acesso (
    id uuid primary key references auth.users(id) on delete restrict,
    pessoa_id bigint not null unique references public.pessoa(id) on delete restrict,
    situacao text not null default 'ativa' check (situacao in ('ativa','bloqueada')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now()
);

create table public.papel (
    id bigint generated always as identity primary key,
    nome text not null check (btrim(nome)<>''),
    origem text not null check (origem in ('rede','escola')),
    rede_ensino_id bigint references public.rede_ensino(id) on delete restrict,
    escola_criadora_id bigint references public.escola(id) on delete restrict,
    escopo text not null check (escopo in ('rede','escola','projeto')),
    publico text not null check (publico in ('aluno','profissional')),
    descricao text,
    situacao text not null default 'ativo' check (situacao in ('ativo','inativo')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint papel_origem_escopo_check check (
        (origem='rede' and rede_ensino_id is not null
            and escola_criadora_id is null)
        or (origem='escola' and rede_ensino_id is null
            and escola_criadora_id is not null and escopo<>'rede')
    )
);
create unique index papel_rede_nome_unico
    on public.papel (rede_ensino_id,lower(btrim(nome)))
    where origem='rede';
create unique index papel_escola_nome_unico
    on public.papel (escola_criadora_id,lower(btrim(nome))) where origem='escola';

create table public.permissao (
    id bigint generated always as identity primary key,
    codigo text not null unique check (btrim(codigo)<>''),
    descricao text not null check (btrim(descricao)<>''),
    categoria text not null check (btrim(categoria)<>''),
    concessivel_escola boolean not null default false,
    criado_em timestamptz not null default now()
);

create table public.papel_permissao (
    id bigint generated always as identity primary key,
    papel_id bigint not null references public.papel(id) on delete restrict,
    permissao_id bigint not null references public.permissao(id) on delete restrict,
    data_inicio date not null,
    data_termino date,
    criado_em timestamptz not null default now(),
    constraint papel_permissao_periodo_check
        check (data_termino is null or data_termino>=data_inicio)
);
create index papel_permissao_par_periodo_idx
    on public.papel_permissao(papel_id,permissao_id,data_inicio);

create table public.atribuicao_papel (
    id bigint generated always as identity primary key,
    conta_acesso_id uuid not null references public.conta_acesso(id) on delete restrict,
    papel_id bigint not null references public.papel(id) on delete restrict,
    escola_id bigint references public.escola(id) on delete restrict,
    projeto_escolar_id bigint references public.projeto_escolar(id) on delete restrict,
    data_inicio date not null,
    data_termino date,
    situacao text not null default 'ativa' check (situacao in ('ativa','encerrada')),
    motivo_encerramento text,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint atribuicao_papel_contexto_exclusivo
        check (num_nonnulls(escola_id,projeto_escolar_id)<=1),
    constraint atribuicao_papel_ciclo_check check (
        (situacao='ativa' and data_termino is null and motivo_encerramento is null)
        or (situacao='encerrada' and data_termino is not null
            and data_termino>=data_inicio
            and nullif(btrim(motivo_encerramento),'') is not null)
    )
);
create index atribuicao_papel_conta_periodo_idx
    on public.atribuicao_papel(conta_acesso_id,data_inicio);
create index atribuicao_papel_escola_idx
    on public.atribuicao_papel(escola_id) where escola_id is not null;
create index atribuicao_papel_projeto_idx
    on public.atribuicao_papel(projeto_escolar_id) where projeto_escolar_id is not null;

create trigger conta_acesso_touch before update on public.conta_acesso
    for each row execute function ead_internal.manter_auditoria();
create trigger papel_touch before update on public.papel
    for each row execute function ead_internal.manter_auditoria();
create trigger atribuicao_papel_touch before update on public.atribuicao_papel
    for each row execute function ead_internal.manter_auditoria();

alter table public.conta_acesso enable row level security;
alter table public.papel enable row level security;
alter table public.permissao enable row level security;
alter table public.papel_permissao enable row level security;
alter table public.atribuicao_papel enable row level security;

commit;
