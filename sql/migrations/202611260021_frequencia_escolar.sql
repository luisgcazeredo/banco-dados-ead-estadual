begin;

create table public.aula_realizada (
    id bigint generated always as identity primary key,
    turma_componente_curricular_id bigint not null
        references public.turma_componente_curricular(id) on delete restrict,
    aula_id bigint references public.aula(id) on delete restrict,
    data_aula date not null,
    hora_inicio time not null,
    duracao_minutos integer not null check (duracao_minutos>0),
    situacao text not null default 'prevista'
        check (situacao in ('prevista','realizada','cancelada')),
    criado_em timestamptz not null default now(),
    atualizado_em timestamptz not null default now()
);

create table public.frequencia_aluno (
    id bigint generated always as identity primary key,
    aula_realizada_id bigint not null references public.aula_realizada(id) on delete restrict,
    enturmacao_id bigint not null references public.enturmacao(id) on delete restrict,
    situacao text not null check (situacao in ('presente','falta','falta_justificada')),
    justificada_em timestamptz,
    registrada_em timestamptz not null default now(),
    atualizada_em timestamptz not null default now(),
    constraint frequencia_aluno_unica unique (aula_realizada_id,enturmacao_id),
    constraint frequencia_aluno_justificativa_coerente check (
        (situacao='falta_justificada' and justificada_em is not null)
        or (situacao<>'falta_justificada' and justificada_em is null)
    )
);

create table public.alteracao_frequencia (
    id bigint generated always as identity primary key,
    frequencia_aluno_id bigint not null references public.frequencia_aluno(id) on delete restrict,
    situacao_anterior text check (situacao_anterior in ('presente','falta','falta_justificada')),
    situacao_nova text not null check (situacao_nova in ('presente','falta','falta_justificada')),
    motivo text not null check (btrim(motivo)<>''),
    conta_acesso_id uuid not null references public.conta_acesso(id) on delete restrict,
    registrada_em timestamptz not null default now()
);

create index aula_realizada_turma_data_idx
    on public.aula_realizada(turma_componente_curricular_id,data_aula);
create index aula_realizada_aula_idx on public.aula_realizada(aula_id)
    where aula_id is not null;
create index frequencia_aluno_enturmacao_idx
    on public.frequencia_aluno(enturmacao_id);
create index alteracao_frequencia_historico_idx
    on public.alteracao_frequencia(frequencia_aluno_id,registrada_em,id);
create index alteracao_frequencia_autor_idx
    on public.alteracao_frequencia(conta_acesso_id);

create trigger aula_realizada_auditoria before update on public.aula_realizada
    for each row execute function ead_internal.manter_auditoria();

alter table public.aula_realizada enable row level security;
alter table public.frequencia_aluno enable row level security;
alter table public.alteracao_frequencia enable row level security;

commit;
