-- EAD Estadual | migração 009: projetos escolares, equipe e participantes.
-- A migração 010 acrescenta as validações entre relações.

begin;

create table public.projeto_escolar (
    id bigint generated always as identity primary key,
    escola_id bigint not null references public.escola(id) on delete restrict,
    ano_letivo_id bigint not null references public.ano_letivo(id) on delete restrict,
    nome text not null check (btrim(nome) <> ''),
    descricao text,
    data_inicio date not null,
    data_termino date not null,
    situacao text not null default 'planejado'
        check (situacao in ('planejado','ativo','encerrado')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint projeto_escolar_periodo_valido check (data_termino >= data_inicio),
    constraint projeto_escolar_nome_unico unique (escola_id,ano_letivo_id,nome),
    constraint projeto_escolar_id_contexto_unico unique (id,escola_id,ano_letivo_id)
);

create table public.participacao_projeto (
    id bigint generated always as identity primary key,
    projeto_escolar_id bigint not null references public.projeto_escolar(id) on delete restrict,
    matricula_escolar_id bigint not null references public.matricula_escolar(id) on delete restrict,
    data_entrada date not null,
    data_saida date,
    situacao text not null default 'ativa' check (situacao in ('ativa','encerrada')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint participacao_projeto_par_unico unique (projeto_escolar_id,matricula_escolar_id),
    constraint participacao_projeto_periodo_valido check (data_saida is null or data_saida >= data_entrada),
    constraint participacao_projeto_saida_coerente check (
        (situacao='ativa' and data_saida is null)
        or (situacao='encerrada' and data_saida is not null)
    )
);

create table public.atuacao_projeto (
    id bigint generated always as identity primary key,
    projeto_escolar_id bigint not null references public.projeto_escolar(id) on delete restrict,
    vinculo_profissional_id bigint not null references public.vinculo_profissional(id) on delete restrict,
    funcao text not null check (funcao in ('responsavel','coordenador','colaborador')),
    data_inicio date not null,
    data_termino date,
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now(),
    constraint atuacao_projeto_periodo_valido check (data_termino is null or data_termino >= data_inicio)
);

create index projeto_escolar_ano_idx on public.projeto_escolar(ano_letivo_id);
create index participacao_projeto_matricula_idx on public.participacao_projeto(matricula_escolar_id);
create index atuacao_projeto_vinculo_idx on public.atuacao_projeto(vinculo_profissional_id);
create index atuacao_projeto_lider_idx on public.atuacao_projeto(projeto_escolar_id,data_inicio,data_termino)
    where funcao in ('responsavel','coordenador');

alter table public.ambiente_aprendizagem
    add constraint ambiente_aprendizagem_projeto_escolar_fk
    foreign key (projeto_escolar_id) references public.projeto_escolar(id) on delete restrict;

create trigger projeto_escolar_auditoria_trg before update on public.projeto_escolar
for each row execute function ead_internal.manter_auditoria();
create trigger participacao_projeto_auditoria_trg before update on public.participacao_projeto
for each row execute function ead_internal.manter_auditoria();
create trigger atuacao_projeto_auditoria_trg before update on public.atuacao_projeto
for each row execute function ead_internal.manter_auditoria();

alter table public.projeto_escolar enable row level security;
alter table public.participacao_projeto enable row level security;
alter table public.atuacao_projeto enable row level security;

commit;
