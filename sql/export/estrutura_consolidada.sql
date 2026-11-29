-- Export lógico consolidado da estrutura do banco EAD estadual.
-- Gerado a partir das migrações versionadas, em ordem lexicográfica.
-- Não é um pg_dump da instância remota; não inclui dados acadêmicos.
-- Aplicar uma única vez em projeto Supabase vazio, com auth e extensões do serviço.
-- As transações BEGIN/COMMIT originais foram preservadas.

-- ===== 202611250001_rede_calendario.sql =====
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


-- ===== 202611250002_integridade_rede_calendario.sql =====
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


-- ===== 202611250003_pessoas_perfis.sql =====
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


-- ===== 202611250004_trajetoria_academica.sql =====
-- EAD Estadual | migração 004: turmas, matrículas, componentes e resultados.

begin;

create table public.turma (
 id bigint generated always as identity primary key,
 escola_id bigint not null references public.escola(id) on delete restrict,
 ano_letivo_id bigint not null references public.ano_letivo(id) on delete restrict,
 nome text not null check (btrim(nome) <> ''),
 ano_escolar smallint not null check (ano_escolar between 6 and 9),
 turno text not null check (turno in ('manha','tarde','noite','integral')),
 situacao text not null default 'planejada' check (situacao in ('planejada','ativa','encerrada')),
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 unique(escola_id,ano_letivo_id,nome), unique(id,escola_id,ano_letivo_id)
);

create table public.matricula_escolar (
 id bigint generated always as identity primary key,
 aluno_id bigint not null references public.aluno(id) on delete restrict,
 escola_id bigint not null references public.escola(id) on delete restrict,
 ano_letivo_id bigint not null references public.ano_letivo(id) on delete restrict,
 numero_matricula text not null check (btrim(numero_matricula) <> ''),
 data_entrada date not null, data_saida date,
 situacao text not null default 'ativa' check (situacao in ('ativa','finalizada','encerrada')),
 motivo_encerramento text check (motivo_encerramento in ('transferencia','abandono','cancelamento','falecimento','outro')),
 descricao_outro_motivo text,
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 unique(escola_id,ano_letivo_id,numero_matricula),
 unique(id,escola_id,ano_letivo_id),
 check(data_saida is null or data_saida >= data_entrada),
 check((situacao='ativa' and data_saida is null and motivo_encerramento is null)
    or (situacao='finalizada' and data_saida is not null and motivo_encerramento is null)
    or (situacao='encerrada' and data_saida is not null and motivo_encerramento is not null)),
 check((motivo_encerramento='outro' and descricao_outro_motivo is not null and btrim(descricao_outro_motivo)<>'')
    or (motivo_encerramento is distinct from 'outro' and descricao_outro_motivo is null))
);
create unique index matricula_ativa_aluno_ano_idx on public.matricula_escolar(aluno_id,ano_letivo_id) where situacao='ativa';

create table public.enturmacao (
 id bigint generated always as identity primary key,
 matricula_escolar_id bigint not null, turma_id bigint not null,
 escola_id bigint not null, ano_letivo_id bigint not null,
 data_inicio date not null, data_termino date,
 situacao text not null default 'ativa' check (situacao in ('ativa','encerrada')),
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 foreign key(matricula_escolar_id,escola_id,ano_letivo_id) references public.matricula_escolar(id,escola_id,ano_letivo_id) on delete restrict,
 foreign key(turma_id,escola_id,ano_letivo_id) references public.turma(id,escola_id,ano_letivo_id) on delete restrict,
 check(data_termino is null or data_termino >= data_inicio),
 check((situacao='ativa' and data_termino is null) or (situacao='encerrada' and data_termino is not null))
);
create unique index enturmacao_ativa_por_matricula_idx on public.enturmacao(matricula_escolar_id) where situacao='ativa';

create table public.componente_curricular (
 id bigint generated always as identity primary key,
 rede_ensino_id bigint not null references public.rede_ensino(id) on delete restrict,
 codigo text not null check(btrim(codigo)<>''), nome text not null check(btrim(nome)<>''), descricao text,
 tipo text not null check(tipo in ('obrigatorio','eletivo')),
 situacao text not null default 'ativo' check(situacao in ('ativo','inativo')),
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 unique(rede_ensino_id,codigo), unique(rede_ensino_id,nome), unique(id,rede_ensino_id)
);

create table public.turma_componente_curricular (
 id bigint generated always as identity primary key,
 turma_id bigint not null references public.turma(id) on delete restrict,
 componente_curricular_id bigint not null references public.componente_curricular(id) on delete restrict,
 carga_horaria numeric(6,2) not null check(carga_horaria>0),
 situacao text not null default 'planejado' check(situacao in ('planejado','ativo','encerrado')),
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 unique(turma_id,componente_curricular_id), unique(id,componente_curricular_id)
);

create table public.resultado_componente (
 id bigint generated always as identity primary key,
 matricula_escolar_id bigint not null references public.matricula_escolar(id) on delete restrict,
 componente_curricular_id bigint not null references public.componente_curricular(id) on delete restrict,
 resultado text not null check(resultado in ('aprovado','reprovado')),
 nota_final numeric(7,2) not null, nota_maxima numeric(7,2) not null default 10,
 frequencia_percentual numeric(5,2) not null check(frequencia_percentual between 0 and 100),
 fechado_em timestamptz not null, observacao text,
 criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now(),
 unique(matricula_escolar_id,componente_curricular_id),
 check(nota_maxima>0 and nota_final between 0 and nota_maxima)
);

create table public.resultado_anual (
 matricula_escolar_id bigint primary key references public.matricula_escolar(id) on delete restrict,
 resultado text not null check(resultado in ('aprovado','reprovado')),
 concluinte_etapa boolean not null default false, fechado_em timestamptz not null,
 observacao text, criado_em timestamptz not null default now(), atualizado_em timestamptz not null default now()
);

-- Impede combinações de escola/ano/rede incompatíveis nos registros novos e alterados.
create function ead_internal.validar_contexto_trajetoria() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_rede_escola bigint; v_rede_ano bigint; v_rede_componente bigint; v_ano smallint;
begin
 if tg_table_name='turma' or tg_table_name='matricula_escolar' then
  select rede_ensino_id into v_rede_escola from public.escola where id=new.escola_id for share;
  select rede_ensino_id into v_rede_ano from public.ano_letivo where id=new.ano_letivo_id for share;
  if v_rede_escola is distinct from v_rede_ano then raise exception 'Escola e ano letivo devem pertencer à mesma rede' using errcode='23514'; end if;
 elsif tg_table_name='turma_componente_curricular' then
  select e.rede_ensino_id into v_rede_escola from public.turma t join public.escola e on e.id=t.escola_id where t.id=new.turma_id for share of t,e;
  select rede_ensino_id into v_rede_componente from public.componente_curricular where id=new.componente_curricular_id for share;
  if v_rede_escola is distinct from v_rede_componente then raise exception 'Componente e turma devem pertencer à mesma rede' using errcode='23514'; end if;
 elsif tg_table_name='resultado_componente' then
  if not exists(select 1 from public.matricula_escolar m where m.id=new.matricula_escolar_id and m.situacao='finalizada' and m.data_saida is not null) then
   raise exception 'Resultado por componente exige matrícula finalizada normalmente' using errcode='23514';
  end if;
  if not exists(select 1 from public.enturmacao e join public.turma_componente_curricular tc on tc.turma_id=e.turma_id where e.matricula_escolar_id=new.matricula_escolar_id and tc.componente_curricular_id=new.componente_curricular_id) then
   raise exception 'Resultado exige componente cursado em uma turma da matrícula' using errcode='23514';
  end if;
 elsif tg_table_name='resultado_anual' then
  if not exists(select 1 from public.matricula_escolar m where m.id=new.matricula_escolar_id and m.situacao='finalizada' and m.data_saida is not null) then
   raise exception 'Resultado anual exige matrícula finalizada normalmente' using errcode='23514';
  end if;
  if new.concluinte_etapa and (new.resultado<>'aprovado' or not exists(select 1 from public.matricula_escolar m join public.enturmacao e on e.matricula_escolar_id=m.id join public.turma t on t.id=e.turma_id where m.id=new.matricula_escolar_id and t.ano_escolar=9)) then
   raise exception 'Conclusão da etapa exige aprovação e passagem pelo 9º ano' using errcode='23514';
  end if;
 end if;
 return new;
end $$;

create trigger turma_contexto_trg before insert or update of escola_id,ano_letivo_id on public.turma for each row execute function ead_internal.validar_contexto_trajetoria();
create trigger matricula_contexto_trg before insert or update of escola_id,ano_letivo_id on public.matricula_escolar for each row execute function ead_internal.validar_contexto_trajetoria();
create trigger turma_componente_contexto_trg before insert or update on public.turma_componente_curricular for each row execute function ead_internal.validar_contexto_trajetoria();
create trigger resultado_componente_cursado_trg before insert or update on public.resultado_componente for each row execute function ead_internal.validar_contexto_trajetoria();
create trigger resultado_anual_conclusao_trg before insert or update on public.resultado_anual for each row execute function ead_internal.validar_contexto_trajetoria();

do $$ declare t text; begin
 foreach t in array array['turma','matricula_escolar','enturmacao','componente_curricular','turma_componente_curricular','resultado_componente','resultado_anual'] loop
  execute format('create trigger %I_auditoria_trg before update on public.%I for each row execute function ead_internal.manter_auditoria()',t,t);
  execute format('alter table public.%I enable row level security',t);
 end loop;
end $$;

create index matricula_escolar_escola_ano_idx on public.matricula_escolar(escola_id,ano_letivo_id);
create index enturmacao_turma_idx on public.enturmacao(turma_id);
create index turma_componente_componente_idx on public.turma_componente_curricular(componente_curricular_id);

commit;


-- ===== 202611250005_protecao_contexto_academico.sql =====
-- EAD Estadual | migração 005: preserva contexto de rede após mudanças cadastrais.

begin;

create function ead_internal.proteger_rede_trajetoria() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='escola' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma t
            join public.ano_letivo a on a.id=t.ano_letivo_id
            where t.escola_id=old.id and a.rede_ensino_id<>new.rede_ensino_id
        ) or exists (
            select 1 from public.matricula_escolar m
            join public.ano_letivo a on a.id=m.ano_letivo_id
            where m.escola_id=old.id and a.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria turmas ou matrículas incompatíveis'
                using errcode='23514', constraint='trajetoria_escola_mesma_rede';
        end if;
    elsif tg_table_name='ano_letivo' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma t
            join public.escola e on e.id=t.escola_id
            where t.ano_letivo_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) or exists (
            select 1 from public.matricula_escolar m
            join public.escola e on e.id=m.escola_id
            where m.ano_letivo_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria turmas ou matrículas incompatíveis'
                using errcode='23514', constraint='trajetoria_ano_mesma_rede';
        end if;
    elsif tg_table_name='componente_curricular' and new.rede_ensino_id is distinct from old.rede_ensino_id then
        if exists (
            select 1 from public.turma_componente_curricular tc
            join public.turma t on t.id=tc.turma_id
            join public.escola e on e.id=t.escola_id
            where tc.componente_curricular_id=old.id and e.rede_ensino_id<>new.rede_ensino_id
        ) then
            raise exception 'Mudança da rede deixaria componente incompatível com turma'
                using errcode='23514', constraint='turma_componente_mesma_rede';
        end if;
    end if;
    return new;
end;
$$;

create trigger escola_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.escola
for each row execute function ead_internal.proteger_rede_trajetoria();

create trigger ano_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.ano_letivo
for each row execute function ead_internal.proteger_rede_trajetoria();

create trigger componente_proteger_rede_trajetoria_trg
before update of rede_ensino_id on public.componente_curricular
for each row execute function ead_internal.proteger_rede_trajetoria();

create function ead_internal.proteger_matricula_com_resultado() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if (new.situacao is distinct from old.situacao or new.data_saida is distinct from old.data_saida)
       and (new.situacao<>'finalizada' or new.data_saida is null)
       and (exists(select 1 from public.resultado_componente r where r.matricula_escolar_id=old.id)
            or exists(select 1 from public.resultado_anual r where r.matricula_escolar_id=old.id)) then
        raise exception 'Matrícula com resultado acadêmico não pode ser reaberta ou encerrada administrativamente'
            using errcode='23514', constraint='resultado_matricula_finalizada';
    end if;
    return new;
end;
$$;

create trigger matricula_proteger_resultado_trg
before update of situacao,data_saida on public.matricula_escolar
for each row execute function ead_internal.proteger_matricula_com_resultado();

commit;


-- ===== 202611250006_profissionais_docencia.sql =====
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


-- ===== 202611250007_remover_chave_composta_redundante.sql =====
-- EAD Estadual | migração 007: remove unicidade redundante do identificador.
-- A PK de vinculo_profissional.id já garante unicidade; nenhuma FK usa o par.

begin;

alter table public.vinculo_profissional
    drop constraint if exists vinculo_profissional_id_escola_id_key;

commit;


-- ===== 202611250008_ambiente_conteudo.sql =====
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


-- ===== 202611250009_projetos_escolares.sql =====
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


-- ===== 202611250010_integridade_projetos.sql =====
-- EAD Estadual | migração 010: coerência entre projeto, escola, ano, equipe e matrícula.
begin;

create function ead_internal.validar_projeto_escolar() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_rede_escola bigint; v_rede_ano bigint;
begin
    select rede_ensino_id into v_rede_escola from public.escola where id=new.escola_id for share;
    select rede_ensino_id into v_rede_ano from public.ano_letivo where id=new.ano_letivo_id for share;
    if v_rede_escola is distinct from v_rede_ano then
        raise exception 'Escola e ano letivo do projeto devem pertencer à mesma rede'
            using errcode='23514', constraint='projeto_escolar_rede_comum';
    end if;
    if exists (select 1 from public.calendario_escolar c
               where c.escola_id=new.escola_id and c.ano_letivo_id=new.ano_letivo_id
                 and c.situacao='ativo')
       and not exists (select 1 from public.calendario_escolar c
                       where c.escola_id=new.escola_id and c.ano_letivo_id=new.ano_letivo_id
                         and c.situacao='ativo' and new.data_inicio>=c.data_inicio
                         and new.data_termino<=c.data_fim) then
        raise exception 'Período do projeto deve caber no calendário ativo da escola'
            using errcode='23514', constraint='projeto_escolar_periodo_calendario';
    end if;
    if tg_op='UPDATE' then
        if exists(select 1 from public.participacao_projeto x
                  where x.projeto_escolar_id=old.id
                    and (x.data_entrada<new.data_inicio or x.data_entrada>new.data_termino
                         or x.data_saida>new.data_termino))
           or exists(select 1 from public.atuacao_projeto x
                     where x.projeto_escolar_id=old.id
                       and (x.data_inicio<new.data_inicio or x.data_inicio>new.data_termino
                            or x.data_termino>new.data_termino)) then
            raise exception 'Alteração de período deixaria vínculos do projeto fora das datas'
                using errcode='23514', constraint='projeto_escolar_periodo_historico';
        end if;
        if (new.escola_id,new.ano_letivo_id) is distinct from (old.escola_id,old.ano_letivo_id)
           and (exists(select 1 from public.participacao_projeto where projeto_escolar_id=old.id)
                or exists(select 1 from public.atuacao_projeto where projeto_escolar_id=old.id)
                or exists(select 1 from public.ambiente_aprendizagem where projeto_escolar_id=old.id)) then
            raise exception 'Contexto de projeto com vínculos históricos não pode ser alterado'
                using errcode='23514', constraint='projeto_escolar_contexto_historico';
        end if;
        if new.situacao='encerrado' and old.situacao<>'encerrado'
           and (exists(select 1 from public.participacao_projeto
                       where projeto_escolar_id=old.id and situacao='ativa')
                or exists(select 1 from public.atuacao_projeto
                          where projeto_escolar_id=old.id and data_termino is null)
                or exists(select 1 from public.ambiente_aprendizagem
                          where projeto_escolar_id=old.id and situacao='publicado')) then
            raise exception 'Encerre participantes e equipe e arquive o ambiente antes do projeto'
                using errcode='23514', constraint='projeto_escolar_encerramento_coerente';
        end if;
    end if;
    if new.situacao='ativo' and (tg_op='INSERT' or old.situacao<>'ativo') then
        perform pg_advisory_xact_lock(hashtextextended('lider-projeto:'||new.id::text,0));
        if current_date<new.data_inicio or current_date>new.data_termino
           or not exists(select 1 from public.atuacao_projeto a
                         where a.projeto_escolar_id=new.id
                           and a.funcao in ('responsavel','coordenador')
                           and a.data_inicio<=current_date
                           and (a.data_termino is null or a.data_termino>=current_date)) then
            raise exception 'Projeto ativo exige líder vigente no período do projeto'
                using errcode='23514', constraint='projeto_escolar_lider_vigente';
        end if;
    end if;
    return new;
end; $$;

create function ead_internal.validar_atuacao_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_projeto public.projeto_escolar%rowtype;
        v_vinculo public.vinculo_profissional%rowtype;
        v_profissional bigint;
begin
    select * into v_projeto from public.projeto_escolar where id=new.projeto_escolar_id for share;
    select * into v_vinculo from public.vinculo_profissional where id=new.vinculo_profissional_id for share;
    if v_projeto.escola_id is distinct from v_vinculo.escola_id
       or v_projeto.situacao='encerrado'
       or new.data_inicio<v_projeto.data_inicio or new.data_inicio>v_projeto.data_termino
       or (new.data_termino is not null and new.data_termino>v_projeto.data_termino)
       or new.data_inicio<v_vinculo.data_inicio
       or (v_vinculo.data_termino is not null and
           (new.data_termino is null or new.data_termino>v_vinculo.data_termino))
       or (new.data_termino is null and v_vinculo.situacao<>'ativo') then
        raise exception 'Equipe exige vínculo da escola e período compatível com projeto e vínculo'
            using errcode='23514', constraint='atuacao_projeto_contexto_periodo';
    end if;
    v_profissional:=v_vinculo.profissional_id;
    perform pg_advisory_xact_lock(hashtextextended(
        'atuacao-projeto:'||new.projeto_escolar_id||':'||v_profissional||':'||new.funcao,0));
    if exists(select 1 from public.atuacao_projeto a
              join public.vinculo_profissional v on v.id=a.vinculo_profissional_id
              where a.projeto_escolar_id=new.projeto_escolar_id and v.profissional_id=v_profissional
                and a.funcao=new.funcao and (tg_op<>'UPDATE' or a.id<>new.id)
                and daterange(a.data_inicio,coalesce(a.data_termino+1,'infinity'::date),'[)')
                    && daterange(new.data_inicio,coalesce(new.data_termino+1,'infinity'::date),'[)')) then
        raise exception 'Função do mesmo profissional não pode ter períodos sobrepostos no projeto'
            using errcode='23514', constraint='atuacao_projeto_sem_sobreposicao';
    end if;
    return new;
end; $$;

create function ead_internal.validar_participacao_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_projeto public.projeto_escolar%rowtype;
        v_matricula public.matricula_escolar%rowtype;
begin
    select * into v_projeto from public.projeto_escolar where id=new.projeto_escolar_id for share;
    select * into v_matricula from public.matricula_escolar where id=new.matricula_escolar_id for share;
    if v_projeto.escola_id is distinct from v_matricula.escola_id
       or v_projeto.ano_letivo_id is distinct from v_matricula.ano_letivo_id
       or v_projeto.situacao='encerrado'
       or new.data_entrada<v_projeto.data_inicio or new.data_entrada>v_projeto.data_termino
       or (new.data_saida is not null and new.data_saida>v_projeto.data_termino)
       or new.data_entrada<v_matricula.data_entrada
       or (v_matricula.data_saida is not null and
           (new.data_saida is null or new.data_saida>v_matricula.data_saida))
       or (new.situacao='ativa' and v_matricula.situacao<>'ativa') then
        raise exception 'Participação exige matrícula ativa da escola e ano do projeto, com período compatível'
            using errcode='23514', constraint='participacao_projeto_contexto_periodo';
    end if;
    if new.situacao='ativa' then
        perform pg_advisory_xact_lock(hashtextextended(
            'participacao-projeto:'||new.projeto_escolar_id||':'||v_matricula.aluno_id,0));
        if exists(select 1 from public.participacao_projeto p
                  join public.matricula_escolar m on m.id=p.matricula_escolar_id
                  where p.projeto_escolar_id=new.projeto_escolar_id and p.situacao='ativa'
                    and m.aluno_id=v_matricula.aluno_id
                    and (tg_op<>'UPDATE' or p.id<>new.id)) then
            raise exception 'Aluno já possui participação ativa neste projeto'
                using errcode='23514', constraint='participacao_projeto_aluno_ativo_unico';
        end if;
    end if;
    return new;
end; $$;

create trigger projeto_escolar_validar_trg before insert or update of
    escola_id,ano_letivo_id,data_inicio,data_termino,situacao on public.projeto_escolar
for each row execute function ead_internal.validar_projeto_escolar();
create trigger atuacao_projeto_validar_trg before insert or update of
    projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio,data_termino on public.atuacao_projeto
for each row execute function ead_internal.validar_atuacao_projeto();
create trigger participacao_projeto_validar_trg before insert or update of
    projeto_escolar_id,matricula_escolar_id,data_entrada,data_saida,situacao on public.participacao_projeto
for each row execute function ead_internal.validar_participacao_projeto();

-- A última liderança pode ser substituída na mesma transação.
create function ead_internal.exigir_lider_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_projeto_id bigint;
begin
    v_projeto_id:=old.projeto_escolar_id;
    if exists(select 1 from public.projeto_escolar p where p.id=v_projeto_id
              and p.situacao='ativo' and current_date between p.data_inicio and p.data_termino)
       and not exists(select 1 from public.atuacao_projeto a
                      where a.projeto_escolar_id=v_projeto_id
                        and a.funcao in ('responsavel','coordenador')
                        and a.data_inicio<=current_date
                        and (a.data_termino is null or a.data_termino>=current_date)) then
        raise exception 'Projeto ativo ficou sem liderança vigente'
            using errcode='23514', constraint='projeto_escolar_lider_vigente';
    end if;
    return null;
end; $$;
create constraint trigger atuacao_projeto_lider_diferido_trg
after update or delete on public.atuacao_projeto deferrable initially deferred
for each row execute function ead_internal.exigir_lider_projeto();

-- Mudanças nos registros pais não podem invalidar participações ou atuações.
create function ead_internal.proteger_pais_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='matricula_escolar' then
        if exists(select 1 from public.participacao_projeto pp
                  join public.projeto_escolar p on p.id=pp.projeto_escolar_id
                  where pp.matricula_escolar_id=old.id
                    and (p.escola_id<>new.escola_id or p.ano_letivo_id<>new.ano_letivo_id
                         or old.aluno_id<>new.aluno_id
                         or pp.data_entrada<new.data_entrada
                         or (new.data_saida is not null and
                             (pp.data_saida is null or pp.data_saida>new.data_saida))
                         or (pp.situacao='ativa' and new.situacao<>'ativa'))) then
            raise exception 'Alteração da matrícula invalidaria participação em projeto'
                using errcode='23514', constraint='participacao_projeto_matricula_historica';
        end if;
    elsif tg_table_name='vinculo_profissional' then
        if exists(select 1 from public.atuacao_projeto ap
                  join public.projeto_escolar p on p.id=ap.projeto_escolar_id
                  where ap.vinculo_profissional_id=old.id
                    and (p.escola_id<>new.escola_id
                         or old.profissional_id<>new.profissional_id
                         or ap.data_inicio<new.data_inicio
                         or (new.data_termino is not null and
                             (ap.data_termino is null or ap.data_termino>new.data_termino))
                         or (ap.data_termino is null and new.situacao<>'ativo'))) then
            raise exception 'Alteração do vínculo invalidaria atuação no projeto'
                using errcode='23514', constraint='atuacao_projeto_vinculo_historico';
        end if;
    elsif tg_table_name='escola' then
        if exists(select 1 from public.projeto_escolar p
                  join public.ano_letivo a on a.id=p.ano_letivo_id
                  where p.escola_id=old.id and a.rede_ensino_id<>new.rede_ensino_id) then
            raise exception 'Alteração da rede da escola invalidaria projetos'
                using errcode='23514', constraint='projeto_escolar_rede_comum';
        end if;
    elsif tg_table_name='ano_letivo' then
        if exists(select 1 from public.projeto_escolar p
                  join public.escola e on e.id=p.escola_id
                  where p.ano_letivo_id=old.id and e.rede_ensino_id<>new.rede_ensino_id) then
            raise exception 'Alteração da rede do ano letivo invalidaria projetos'
                using errcode='23514', constraint='projeto_escolar_rede_comum';
        end if;
    end if;
    return new;
end; $$;
create trigger matricula_escolar_proteger_projetos_trg before update of
    aluno_id,escola_id,ano_letivo_id,data_entrada,data_saida,situacao on public.matricula_escolar
for each row execute function ead_internal.proteger_pais_projeto();
create trigger vinculo_profissional_proteger_projetos_trg before update of
    profissional_id,escola_id,data_inicio,data_termino,situacao on public.vinculo_profissional
for each row execute function ead_internal.proteger_pais_projeto();
create trigger escola_proteger_projetos_trg before update of rede_ensino_id on public.escola
for each row execute function ead_internal.proteger_pais_projeto();
create trigger ano_letivo_proteger_projetos_trg before update of rede_ensino_id on public.ano_letivo
for each row execute function ead_internal.proteger_pais_projeto();

create function ead_internal.validar_ambiente_projeto() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_situacao text;
begin
    if new.projeto_escolar_id is not null and new.situacao='publicado' then
        select situacao into v_situacao from public.projeto_escolar
         where id=new.projeto_escolar_id for share;
        if v_situacao is distinct from 'ativo' then
            raise exception 'Ambiente de projeto só pode ser publicado com projeto ativo'
                using errcode='23514', constraint='ambiente_projeto_ativo';
        end if;
    end if;
    return new;
end; $$;
create trigger ambiente_validar_projeto_trg before insert or update of
    projeto_escolar_id,situacao on public.ambiente_aprendizagem
for each row execute function ead_internal.validar_ambiente_projeto();

commit;


-- ===== 202611250011_protecao_estado_projetos.sql =====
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


-- ===== 202611250012_remover_unicidade_contexto_projeto.sql =====
-- EAD Estadual | migração 012: remove índice redundante de contexto de projeto.
-- A PK (id) já garante a unicidade; nenhuma FK referencia o trio.
begin;

alter table public.projeto_escolar
    drop constraint projeto_escolar_id_contexto_unico;

commit;


-- ===== 202611260013_atividades_entregas_progresso.sql =====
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


-- ===== 202611260014_integridade_atividades.sql =====
-- EAD Estadual | migração 014: integridade transacional do
-- conteúdo, das entregas e do progresso.
begin;

create function ead_internal.validar_participacao_ambiente() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_amb public.ambiente_aprendizagem%rowtype;
        v_turma_id bigint; v_estado text;
begin
    if tg_op='UPDATE' then
        raise exception 'Origem da participação no ambiente é imutável'
            using errcode='23514', constraint='participacao_ambiente_imutavel';
    end if;
    select * into v_amb from public.ambiente_aprendizagem
     where id=new.ambiente_aprendizagem_id for share;
    if new.enturmacao_id is not null then
        select turma_id,situacao into v_turma_id,v_estado
          from public.enturmacao where id=new.enturmacao_id for share;
        if v_amb.turma_componente_curricular_id is null
           or v_estado is distinct from 'ativa'
           or not exists (select 1 from public.turma_componente_curricular tc
                           where tc.id=v_amb.turma_componente_curricular_id
                             and tc.turma_id=v_turma_id) then
            raise exception 'Enturmação ativa deve pertencer à turma do ambiente'
                using errcode='23514', constraint='participacao_ambiente_enturmacao_contexto';
        end if;
    else
        select projeto_escolar_id,situacao into v_turma_id,v_estado
          from public.participacao_projeto where id=new.participacao_projeto_id for share;
        if v_amb.projeto_escolar_id is distinct from v_turma_id
           or v_estado is distinct from 'ativa' then
            raise exception 'Participação ativa deve pertencer ao projeto do ambiente'
                using errcode='23514', constraint='participacao_ambiente_projeto_contexto';
        end if;
    end if;
    return new;
end; $$;

create function ead_internal.validar_atividade() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_amb_estado text; v_aula_estado text;
begin
    if tg_op='UPDATE' then
        if exists (select 1 from public.entrega where atividade_id=old.id) then
            if (new.ambiente_aprendizagem_id,new.aula_id,new.prazo_entrega,
                new.aceita_atraso,new.avaliativa,new.valor_maximo)
              is distinct from
                (old.ambiente_aprendizagem_id,old.aula_id,old.prazo_entrega,
                 old.aceita_atraso,old.avaliativa,old.valor_maximo) then
                raise exception 'Atividade com entregas não pode mudar contexto ou regra de avaliação'
                    using errcode='23514', constraint='atividade_regras_historicas';
            end if;
            if new.situacao='rascunho' then
                raise exception 'Atividade com entregas não pode voltar a rascunho'
                    using errcode='23514', constraint='atividade_com_entregas_nao_rascunho';
            end if;
        end if;
    end if;
    if new.situacao='publicada' then
        select situacao into v_amb_estado from public.ambiente_aprendizagem
         where id=new.ambiente_aprendizagem_id for share;
        if v_amb_estado is distinct from 'publicado' then
            raise exception 'Atividade publicada exige ambiente publicado'
                using errcode='23514', constraint='atividade_exige_ambiente_publicado';
        end if;
        if new.aula_id is not null then
            select situacao into v_aula_estado from public.aula
             where id=new.aula_id for share;
            if v_aula_estado is distinct from 'publicada' then
                raise exception 'Atividade ligada a aula exige aula publicada'
                    using errcode='23514', constraint='atividade_exige_aula_publicada';
            end if;
        end if;
    end if;
    return new;
end; $$;

create function ead_internal.validar_entrega() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_atividade public.atividade%rowtype;
        v_ambiente_id bigint;
        v_enturmacao_id bigint;
        v_projeto_participacao_id bigint;
        v_agora timestamptz;
begin
    select * into v_atividade from public.atividade
     where id=new.atividade_id for share;
    select ambiente_aprendizagem_id,enturmacao_id,participacao_projeto_id
      into v_ambiente_id,v_enturmacao_id,v_projeto_participacao_id
      from public.participacao_ambiente
     where id=new.participacao_ambiente_id for share;
    if v_atividade.ambiente_aprendizagem_id is distinct from v_ambiente_id then
        raise exception 'Atividade e participação devem compartilhar o ambiente'
            using errcode='23514', constraint='entrega_mesmo_ambiente';
    end if;
    v_agora:=clock_timestamp();
    if new.reaberta_ate is not null and new.reaberta_ate<=v_atividade.prazo_entrega then
        raise exception 'Reabertura deve terminar após o prazo original'
            using errcode='23514', constraint='entrega_reabertura_apos_prazo';
    end if;
    if tg_op='INSERT' then
        if v_atividade.situacao<>'publicada' then
            raise exception 'Só atividade publicada recebe entregas'
                using errcode='23514', constraint='entrega_atividade_publicada';
        end if;
        if v_enturmacao_id is not null then
            perform 1 from public.enturmacao
             where id=v_enturmacao_id and situacao='ativa' for share;
            if not found then
                raise exception 'Nova entrega exige enturmação ainda ativa'
                    using errcode='23514', constraint='entrega_enturmacao_ativa';
            end if;
        else
            perform 1 from public.participacao_projeto
             where id=v_projeto_participacao_id and situacao='ativa' for share;
            if not found then
                raise exception 'Nova entrega exige participação no projeto ainda ativa'
                    using errcode='23514', constraint='entrega_projeto_participacao_ativa';
            end if;
        end if;
        new.primeiro_envio_em:=v_agora;
        if v_agora>v_atividade.prazo_entrega and not v_atividade.aceita_atraso then
            raise exception 'Prazo de primeiro envio expirado'
                using errcode='23514', constraint='entrega_primeiro_envio_no_prazo';
        end if;
    else
        if (new.atividade_id,new.participacao_ambiente_id)
           is distinct from (old.atividade_id,old.participacao_ambiente_id)
           or new.primeiro_envio_em is distinct from old.primeiro_envio_em then
            raise exception 'Origem e primeiro envio da entrega são imutáveis'
                using errcode='23514', constraint='entrega_origem_envio_imutaveis';
        end if;
        if new.texto is distinct from old.texto
           and v_atividade.situacao<>'publicada' then
            raise exception 'Edição do texto exige atividade publicada'
                using errcode='23514', constraint='entrega_texto_atividade_publicada';
        end if;
        if new.texto is distinct from old.texto
           and v_agora>v_atividade.prazo_entrega
           and (new.reaberta_ate is null or new.reaberta_ate<v_agora) then
            raise exception 'Edição do texto após o prazo exige reabertura vigente'
                using errcode='23514', constraint='entrega_edicao_texto_no_prazo';
        end if;
    end if;
    if (new.nota is not null and
        (not v_atividade.avaliativa or new.nota>v_atividade.valor_maximo))
       or (new.situacao_correcao='corrigida' and v_atividade.avaliativa
           and new.nota is null) then
        raise exception 'Nota incompatível com a avaliação da atividade'
            using errcode='23514', constraint='entrega_nota_compativel';
    end if;
    return new;
end; $$;

create function ead_internal.validar_anexo_entrega() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_entrega public.entrega%rowtype;
        v_atividade public.atividade%rowtype;
        v_mesma_transacao boolean;
        v_id bigint;
        v_agora timestamptz;
begin
    if tg_op='UPDATE' then
        if new.entrega_id<>old.entrega_id then
            raise exception 'Anexo não pode mudar de entrega'
                using errcode='23514', constraint='anexo_entrega_imutavel';
        end if;
    end if;
    v_id:=case when tg_op='DELETE' then old.entrega_id else new.entrega_id end;
    -- Serializa alterações de anexos da mesma entrega, inclusive exclusões concorrentes.
    select * into v_entrega from public.entrega where id=v_id for no key update;
    select * into v_atividade from public.atividade
     where id=v_entrega.atividade_id for share;
    v_agora:=clock_timestamp();
    -- Apenas a entrega criada nesta transação pode receber seus anexos iniciais
    -- após o prazo quando a atividade aceita primeiro envio tardio.
    select (e.xmin::text=(txid_current() % 4294967296)::text
            and e.primeiro_envio_em>=transaction_timestamp()
            and v_atividade.aceita_atraso)
      into v_mesma_transacao from public.entrega e where e.id=v_id;
    if v_atividade.situacao<>'publicada'
       or (v_agora>v_atividade.prazo_entrega
           and not coalesce(v_mesma_transacao,false)
           and (v_entrega.reaberta_ate is null or v_entrega.reaberta_ate<v_agora)) then
        raise exception 'Alteração de anexo exige atividade publicada e prazo ou reabertura vigente'
            using errcode='23514', constraint='anexo_entrega_edicao_no_prazo';
    end if;
    if tg_op='DELETE' then return old; end if;
    if tg_op='UPDATE' and new.criado_em is distinct from old.criado_em then
        raise exception 'Criação do anexo é imutável'
            using errcode='23514', constraint='anexo_entrega_criacao_imutavel';
    end if;
    return new;
end; $$;

create function ead_internal.exigir_conteudo_entrega() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_id bigint;
        v_texto text;
begin
    if tg_table_name='anexo_entrega' then
        v_id:=old.entrega_id;
    else
        v_id:=new.id;
    end if;
    select texto into v_texto from public.entrega where id=v_id for share;
    if found and nullif(btrim(coalesce(v_texto,'')),'') is null
       and not exists(select 1 from public.anexo_entrega where entrega_id=v_id) then
        raise exception 'Entrega exige texto ou pelo menos um anexo'
            using errcode='23514', constraint='entrega_exige_conteudo';
    end if;
    return null;
end; $$;

create function ead_internal.validar_progresso_aula() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_ambiente_aula bigint;
        v_ambiente_participacao bigint;
begin
    select ambiente_aprendizagem_id into v_ambiente_aula from public.aula
     where id=new.aula_id for share;
    select ambiente_aprendizagem_id into v_ambiente_participacao
      from public.participacao_ambiente
     where id=new.participacao_ambiente_id for share;
    if v_ambiente_aula is distinct from v_ambiente_participacao then
        raise exception 'Progresso exige aula e participação do mesmo ambiente'
            using errcode='23514', constraint='progresso_aula_mesmo_ambiente';
    end if;
    return new;
end; $$;

create function ead_internal.proteger_pais_atividades() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='ambiente_aprendizagem' then
        if (new.turma_componente_curricular_id,new.projeto_escolar_id)
           is distinct from (old.turma_componente_curricular_id,old.projeto_escolar_id)
           and exists(select 1 from public.participacao_ambiente
                       where ambiente_aprendizagem_id=old.id) then
            raise exception 'Origem do ambiente com participantes é imutável'
                using errcode='23514', constraint='ambiente_participacao_origem_historica';
        end if;
        if old.situacao='publicado' and new.situacao<>'publicado'
           and exists(select 1 from public.atividade
                       where ambiente_aprendizagem_id=old.id and situacao='publicada') then
            raise exception 'Arquive as atividades antes de despublicar o ambiente'
                using errcode='23514', constraint='ambiente_atividade_publicada';
        end if;
    elsif tg_table_name='enturmacao' then
        if new.turma_id<>old.turma_id and exists (
            select 1 from public.participacao_ambiente
             where enturmacao_id=old.id) then
            raise exception 'Turma da enturmação com acesso a ambiente é imutável'
                using errcode='23514', constraint='enturmacao_ambiente_contexto';
        end if;
    elsif tg_table_name='participacao_projeto' then
        if new.projeto_escolar_id<>old.projeto_escolar_id and exists (
            select 1 from public.participacao_ambiente
             where participacao_projeto_id=old.id) then
            raise exception 'Projeto da participação com acesso a ambiente é imutável'
                using errcode='23514', constraint='participacao_projeto_ambiente_contexto';
        end if;
    elsif tg_table_name='aula' then
        if new.ambiente_aprendizagem_id<>old.ambiente_aprendizagem_id
           and exists(select 1 from public.progresso_aula where aula_id=old.id) then
            raise exception 'Ambiente da aula com progresso é imutável'
                using errcode='23514', constraint='aula_progresso_ambiente';
        end if;
        if old.situacao='publicada' and new.situacao<>'publicada'
           and exists(select 1 from public.atividade
                       where aula_id=old.id and situacao='publicada') then
            raise exception 'Arquive a atividade antes de despublicar a aula'
                using errcode='23514', constraint='aula_atividade_publicada';
        end if;
    end if;
    return new;
end; $$;

create trigger participacao_ambiente_validar_trg
before insert or update on public.participacao_ambiente
for each row execute function ead_internal.validar_participacao_ambiente();
create trigger atividade_validar_trg
before insert or update on public.atividade
for each row execute function ead_internal.validar_atividade();
create trigger entrega_validar_trg
before insert or update on public.entrega
for each row execute function ead_internal.validar_entrega();
create trigger anexo_entrega_validar_trg
before insert or update or delete on public.anexo_entrega
for each row execute function ead_internal.validar_anexo_entrega();
create constraint trigger entrega_conteudo_diferido_trg
after insert or update of texto on public.entrega
deferrable initially deferred
for each row execute function ead_internal.exigir_conteudo_entrega();
create constraint trigger anexo_entrega_conteudo_diferido_trg
after delete on public.anexo_entrega
deferrable initially deferred
for each row execute function ead_internal.exigir_conteudo_entrega();
create trigger progresso_aula_validar_trg
before insert or update of aula_id,participacao_ambiente_id on public.progresso_aula
for each row execute function ead_internal.validar_progresso_aula();

create trigger ambiente_proteger_atividades_trg before update of
    turma_componente_curricular_id,projeto_escolar_id,situacao
    on public.ambiente_aprendizagem
for each row execute function ead_internal.proteger_pais_atividades();
create trigger enturmacao_proteger_ambiente_trg before update of turma_id
    on public.enturmacao
for each row execute function ead_internal.proteger_pais_atividades();
create trigger participacao_projeto_proteger_ambiente_trg before update of projeto_escolar_id
    on public.participacao_projeto
for each row execute function ead_internal.proteger_pais_atividades();
create trigger aula_proteger_atividades_trg before update of ambiente_aprendizagem_id,situacao
    on public.aula
for each row execute function ead_internal.proteger_pais_atividades();

commit;


-- ===== 202611260015_enturmacao_sem_sobreposicao.sql =====
-- Complementa o índice único parcial de enturmação ativa da migração 004.
begin;

create function ead_internal.impedir_sobreposicao_enturmacao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    perform pg_advisory_xact_lock(hashtextextended(
        'enturmacao-periodo:'||new.matricula_escolar_id::text,0));
    if exists (
        select 1 from public.enturmacao e
        where e.matricula_escolar_id=new.matricula_escolar_id
          and e.id is distinct from new.id
          and daterange(e.data_inicio,e.data_termino,'[]')
              && daterange(new.data_inicio,new.data_termino,'[]')
    ) then
        raise exception 'Uma matrícula não pode ocupar turmas em períodos sobrepostos'
            using errcode='23514', constraint='enturmacao_periodos_sem_sobreposicao';
    end if;
    return new;
end; $$;

create trigger enturmacao_sem_sobreposicao
    before insert or update of matricula_escolar_id,data_inicio,data_termino
    on public.enturmacao
    for each row execute function ead_internal.impedir_sobreposicao_enturmacao();

commit;


-- ===== 202611260018_contas_papeis_permissoes.sql =====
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


-- ===== 202611260019_integridade_contas_papeis.sql =====
-- Depende da migração 018.
begin;

create function ead_internal.validar_conta_acesso() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_perfil_id bigint;
begin
    perform pg_advisory_xact_lock(hashtextextended(
        'perfil-conta:'||new.pessoa_id::text,0));
    if tg_op='UPDATE' and new.id is distinct from old.id then
        raise exception 'Identidade da conta não pode ser alterada'
            using errcode='23514', constraint='conta_acesso_id_imutavel';
    end if;
    if tg_op='UPDATE' and new.pessoa_id is distinct from old.pessoa_id then
        raise exception 'Titular da conta não pode ser alterado'
            using errcode='23514', constraint='conta_acesso_pessoa_imutavel';
    end if;
    select id into v_perfil_id from public.aluno
     where id=new.pessoa_id;
    if v_perfil_id is null then
        select id into v_perfil_id from public.profissional
         where id=new.pessoa_id;
    end if;
    if v_perfil_id is null then
        raise exception 'Conta exige perfil de aluno ou profissional'
            using errcode='23514', constraint='conta_acesso_perfil_elegivel';
    end if;
    return new;
end; $$;

create function ead_internal.proteger_perfil_com_conta() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    perform pg_advisory_xact_lock(hashtextextended(
        'perfil-conta:'||old.id::text,0));
    if exists (select 1 from public.conta_acesso where pessoa_id=old.id)
       and ((tg_table_name='aluno'
             and not exists(select 1 from public.profissional where id=old.id))
            or (tg_table_name='profissional'
                and not exists(select 1 from public.aluno where id=old.id))) then
        raise exception 'O último perfil de uma pessoa com conta não pode ser excluído'
            using errcode='23514', constraint='conta_acesso_perfil_persistente';
    end if;
    return old;
end; $$;

create function ead_internal.validar_papel() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_op='UPDATE' and
       (new.origem,new.rede_ensino_id,new.escola_criadora_id,new.escopo,new.publico)
       is distinct from
       (old.origem,old.rede_ensino_id,old.escola_criadora_id,old.escopo,old.publico)
       and (exists(select 1 from public.papel_permissao where papel_id=old.id)
            or exists(select 1 from public.atribuicao_papel where papel_id=old.id)) then
        raise exception 'Origem, escopo e público de papel utilizado são imutáveis'
            using errcode='23514', constraint='papel_contexto_imutavel';
    end if;
    return new;
end; $$;

create function ead_internal.validar_permissao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_op='UPDATE' and new.codigo is distinct from old.codigo then
        raise exception 'Código da permissão é imutável'
            using errcode='23514', constraint='permissao_codigo_imutavel';
    end if;
    if tg_op='UPDATE' and old.concessivel_escola and not new.concessivel_escola
       and exists (
           select 1 from public.papel_permissao pp
           join public.papel p on p.id=pp.papel_id
           where pp.permissao_id=old.id and p.origem='escola'
       ) then
        raise exception 'Permissão usada por papel escolar não pode perder concessão escolar'
            using errcode='23514', constraint='permissao_concessao_escolar_estavel';
    end if;
    return new;
end; $$;

create function ead_internal.validar_papel_permissao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_origem text; v_concessivel boolean;
begin
    select origem into v_origem from public.papel
     where id=new.papel_id for share;
    select concessivel_escola into v_concessivel from public.permissao
     where id=new.permissao_id for share;
    if v_origem='escola' and not v_concessivel then
        raise exception 'Papel escolar só recebe permissão concessível pela escola'
            using errcode='23514', constraint='papel_permissao_escola_autorizada';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(
        'papel-permissao:'||new.papel_id::text||':'||new.permissao_id::text,0));
    if exists (
        select 1 from public.papel_permissao pp
        where pp.papel_id=new.papel_id and pp.permissao_id=new.permissao_id
          and pp.id is distinct from new.id
          and daterange(pp.data_inicio,pp.data_termino,'[]')
              && daterange(new.data_inicio,new.data_termino,'[]')
    ) then
        raise exception 'Períodos da mesma permissão no papel não podem se sobrepor'
            using errcode='23514', constraint='papel_permissao_sem_sobreposicao';
    end if;
    return new;
end; $$;

create function ead_internal.validar_atribuicao_papel() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_papel public.papel%rowtype;
        v_conta public.conta_acesso%rowtype;
        v_escola_projeto bigint;
        v_rede_contexto bigint;
        v_contexto text;
begin
    if tg_op='UPDATE' and
       (new.conta_acesso_id,new.papel_id,new.escola_id,new.projeto_escolar_id,new.data_inicio)
       is distinct from
       (old.conta_acesso_id,old.papel_id,old.escola_id,old.projeto_escolar_id,old.data_inicio) then
        raise exception 'Titular, papel, contexto e início da atribuição são imutáveis'
            using errcode='23514', constraint='atribuicao_papel_origem_imutavel';
    end if;
    if tg_op='UPDATE' and old.situacao='encerrada' and new.situacao='ativa' then
        raise exception 'Atribuição encerrada não pode ser reativada'
            using errcode='23514', constraint='atribuicao_papel_sem_reativacao';
    end if;
    select * into v_papel from public.papel where id=new.papel_id for share;
    select * into v_conta from public.conta_acesso
     where id=new.conta_acesso_id for share;
    if v_papel.id is null or v_conta.id is null then
        return new; -- as FKs fornecerão o erro de referência
    end if;
    if v_papel.escopo='rede' and num_nonnulls(new.escola_id,new.projeto_escolar_id)<>0
       or v_papel.escopo='escola' and (new.escola_id is null or new.projeto_escolar_id is not null)
       or v_papel.escopo='projeto' and (new.projeto_escolar_id is null or new.escola_id is not null) then
        raise exception 'Contexto incompatível com escopo do papel'
            using errcode='23514', constraint='atribuicao_papel_escopo';
    end if;
    if new.projeto_escolar_id is not null then
        select escola_id into v_escola_projeto from public.projeto_escolar
         where id=new.projeto_escolar_id for share;
    end if;
    if coalesce(new.escola_id,v_escola_projeto) is not null then
        select rede_ensino_id into v_rede_contexto from public.escola
         where id=coalesce(new.escola_id,v_escola_projeto) for share;
    end if;
    if v_papel.origem='rede' and v_rede_contexto is not null
       and v_papel.rede_ensino_id is distinct from v_rede_contexto then
        raise exception 'Papel da rede não pode ser atribuído em outra rede'
            using errcode='23514', constraint='atribuicao_papel_mesma_rede';
    end if;
    if v_papel.origem='escola' and v_papel.escola_criadora_id
       is distinct from coalesce(new.escola_id,v_escola_projeto) then
        raise exception 'Papel escolar restrito à escola criadora'
            using errcode='23514', constraint='atribuicao_papel_escola_criadora';
    end if;
    if tg_op='INSERT' then
        if v_papel.situacao<>'ativo' or v_conta.situacao<>'ativa' then
            raise exception 'Papel e conta precisam estar ativos na concessão'
                using errcode='23514', constraint='atribuicao_papel_origem_ativa';
        end if;
        if v_papel.publico='aluno' then
            if not exists(select 1 from public.aluno
                          where id=v_conta.pessoa_id and situacao='ativo' for share) then
                raise exception 'Papel de aluno exige perfil estudantil ativo'
                    using errcode='23514', constraint='atribuicao_papel_perfil_aluno';
            end if;
            if v_papel.escopo='rede' then
                raise exception 'Papel de rede exige perfil profissional'
                    using errcode='23514', constraint='atribuicao_papel_rede_profissional';
            end if;
            if v_papel.escopo='escola' and not exists (
                select 1 from public.matricula_escolar m
                where m.aluno_id=v_conta.pessoa_id and m.escola_id=new.escola_id
                  and m.situacao='ativa' and m.data_entrada<=new.data_inicio
                for share
            ) then
                raise exception 'Papel escolar de aluno exige matrícula ativa na escola'
                    using errcode='23514', constraint='atribuicao_papel_matricula_ativa';
            end if;
            if v_papel.escopo='projeto' and not exists (
                select 1 from public.participacao_projeto pp
                join public.matricula_escolar m on m.id=pp.matricula_escolar_id
                where pp.projeto_escolar_id=new.projeto_escolar_id
                  and m.aluno_id=v_conta.pessoa_id and m.situacao='ativa'
                  and pp.situacao='ativa'
                  and pp.data_entrada<=new.data_inicio
                for share of pp,m
            ) then
                raise exception 'Papel de projeto de aluno exige participação ativa'
                    using errcode='23514', constraint='atribuicao_papel_participacao_projeto';
            end if;
        else
            if not exists(select 1 from public.profissional
                          where id=v_conta.pessoa_id and situacao='ativo' for share) then
                raise exception 'Papel profissional exige perfil profissional ativo'
                    using errcode='23514', constraint='atribuicao_papel_perfil_profissional';
            end if;
            if v_papel.escopo='escola' and not exists (
                select 1 from public.vinculo_profissional v
                where v.profissional_id=v_conta.pessoa_id and v.escola_id=new.escola_id
                  and v.situacao='ativo' and v.data_inicio<=new.data_inicio
                for share
            ) then
                raise exception 'Papel escolar profissional exige vínculo ativo'
                    using errcode='23514', constraint='atribuicao_papel_vinculo_ativo';
            end if;
            if v_papel.escopo='projeto' and not exists (
                select 1 from public.atuacao_projeto ap
                join public.vinculo_profissional v on v.id=ap.vinculo_profissional_id
                where ap.projeto_escolar_id=new.projeto_escolar_id
                  and v.profissional_id=v_conta.pessoa_id and v.situacao='ativo'
                  and ap.data_inicio<=new.data_inicio
                  and v.data_inicio<=new.data_inicio
                  and (ap.data_termino is null or ap.data_termino>=new.data_inicio)
                for share of ap,v
            ) then
                raise exception 'Papel de projeto profissional exige atuação vigente'
                    using errcode='23514', constraint='atribuicao_papel_atuacao_projeto';
            end if;
        end if;
    end if;
    v_contexto := case v_papel.escopo
        when 'rede' then 'rede'
        when 'escola' then 'escola:'||new.escola_id::text
        else 'projeto:'||new.projeto_escolar_id::text end;
    perform pg_advisory_xact_lock(hashtextextended(
        'atribuicao:'||new.conta_acesso_id::text||':'||new.papel_id::text||':'||v_contexto,0));
    if exists (
        select 1 from public.atribuicao_papel ap
        where ap.conta_acesso_id=new.conta_acesso_id and ap.papel_id=new.papel_id
          and ap.escola_id is not distinct from new.escola_id
          and ap.projeto_escolar_id is not distinct from new.projeto_escolar_id
          and ap.id is distinct from new.id
          and daterange(ap.data_inicio,ap.data_termino,'[]')
              && daterange(new.data_inicio,new.data_termino,'[]')
    ) then
        raise exception 'Atribuições iguais não podem ter períodos sobrepostos'
            using errcode='23514', constraint='atribuicao_papel_sem_sobreposicao';
    end if;
    return new;
end; $$;

-- A aplicação encerra atribuições dependentes antes de encerrar sua origem,
-- na mesma transação. O trigger impede que reste autorização órfã.
create function ead_internal.proteger_origem_atribuicao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_pessoa_id bigint;
        v_publico text;
        v_invalida bigint;
begin
    if tg_table_name='matricula_escolar' then
        v_pessoa_id:=old.aluno_id; v_publico:='aluno';
    elsif tg_table_name='participacao_projeto' then
        select aluno_id into v_pessoa_id from public.matricula_escolar
         where id=old.matricula_escolar_id;
        v_publico:='aluno';
    elsif tg_table_name='vinculo_profissional' then
        v_pessoa_id:=old.profissional_id; v_publico:='profissional';
    elsif tg_table_name='atuacao_projeto' then
        select profissional_id into v_pessoa_id from public.vinculo_profissional
         where id=old.vinculo_profissional_id;
        v_publico:='profissional';
    elsif tg_table_name in ('aluno','profissional') then
        v_pessoa_id:=old.id;
        v_publico:=tg_table_name;
    end if;
    select ap.id into v_invalida
      from public.atribuicao_papel ap
      join public.conta_acesso ca on ca.id=ap.conta_acesso_id
      join public.papel p on p.id=ap.papel_id
     where ca.pessoa_id=v_pessoa_id and p.publico=v_publico
       and ap.situacao='ativa'
       and (
           (v_publico='aluno' and not exists (
               select 1 from public.aluno a where a.id=v_pessoa_id and a.situacao='ativo'))
           or (v_publico='profissional' and not exists (
               select 1 from public.profissional f where f.id=v_pessoa_id and f.situacao='ativo'))
           or (p.escopo='escola' and v_publico='aluno' and not exists (
               select 1 from public.matricula_escolar m
               where m.aluno_id=v_pessoa_id and m.escola_id=ap.escola_id
                 and m.situacao='ativa'))
           or (p.escopo='escola' and v_publico='profissional' and not exists (
               select 1 from public.vinculo_profissional v
               where v.profissional_id=v_pessoa_id and v.escola_id=ap.escola_id
                 and v.situacao='ativo'))
           or (p.escopo='projeto' and v_publico='aluno' and not exists (
               select 1 from public.participacao_projeto pp
               join public.matricula_escolar m on m.id=pp.matricula_escolar_id
               where pp.projeto_escolar_id=ap.projeto_escolar_id
                 and m.aluno_id=v_pessoa_id and m.situacao='ativa'
                 and pp.situacao='ativa'))
           or (p.escopo='projeto' and v_publico='profissional' and not exists (
               select 1 from public.atuacao_projeto atp
               join public.vinculo_profissional v on v.id=atp.vinculo_profissional_id
               where atp.projeto_escolar_id=ap.projeto_escolar_id
                 and v.profissional_id=v_pessoa_id and v.situacao='ativo'
                 and (atp.data_termino is null or atp.data_termino>=current_date)))
       ) limit 1;
    if v_invalida is not null then
        raise exception 'Encerre a atribuição de papel dependente antes da origem'
            using errcode='23514', constraint='atribuicao_papel_origem_ativa';
    end if;
    if tg_op='DELETE' then return old; end if;
    return new;
end; $$;

create function ead_internal.proteger_rede_atribuicao() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if new.rede_ensino_id is distinct from old.rede_ensino_id
       and exists (
           select 1 from public.atribuicao_papel ap
           join public.papel p on p.id=ap.papel_id
           left join public.projeto_escolar pr on pr.id=ap.projeto_escolar_id
           where p.origem='rede' and p.rede_ensino_id<>new.rede_ensino_id
             and (ap.escola_id=old.id or pr.escola_id=old.id)
       ) then
        raise exception 'Mudança de rede deixaria atribuição de papel fora da rede criadora'
            using errcode='23514', constraint='atribuicao_papel_rede_historica';
    end if;
    return new;
end; $$;

create trigger conta_acesso_validar before insert or update on public.conta_acesso
    for each row execute function ead_internal.validar_conta_acesso();
create trigger aluno_proteger_conta before delete on public.aluno
    for each row execute function ead_internal.proteger_perfil_com_conta();
create trigger profissional_proteger_conta before delete on public.profissional
    for each row execute function ead_internal.proteger_perfil_com_conta();
create trigger papel_validar before insert or update on public.papel
    for each row execute function ead_internal.validar_papel();
create trigger permissao_validar before insert or update on public.permissao
    for each row execute function ead_internal.validar_permissao();
create trigger papel_permissao_validar before insert or update on public.papel_permissao
    for each row execute function ead_internal.validar_papel_permissao();
create trigger atribuicao_papel_validar before insert or update on public.atribuicao_papel
    for each row execute function ead_internal.validar_atribuicao_papel();
create trigger matricula_proteger_atribuicao after update of situacao on public.matricula_escolar
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger participacao_projeto_proteger_atribuicao
    after update of situacao,data_saida on public.participacao_projeto
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger vinculo_proteger_atribuicao after update of situacao on public.vinculo_profissional
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger atuacao_projeto_proteger_atribuicao after update of data_termino on public.atuacao_projeto
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger aluno_proteger_atribuicao after update of situacao on public.aluno
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger profissional_proteger_atribuicao after update of situacao on public.profissional
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger matricula_proteger_atribuicao_exclusao after delete on public.matricula_escolar
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger participacao_projeto_proteger_atribuicao_exclusao after delete on public.participacao_projeto
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger vinculo_proteger_atribuicao_exclusao after delete on public.vinculo_profissional
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger atuacao_projeto_proteger_atribuicao_exclusao after delete on public.atuacao_projeto
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger aluno_proteger_atribuicao_exclusao after delete on public.aluno
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger profissional_proteger_atribuicao_exclusao after delete on public.profissional
    for each row execute function ead_internal.proteger_origem_atribuicao();
create trigger escola_proteger_rede_atribuicao
    before update of rede_ensino_id on public.escola
    for each row execute function ead_internal.proteger_rede_atribuicao();

commit;


-- ===== 202611260021_frequencia_escolar.sql =====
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


-- ===== 202611260022_integridade_frequencia.sql =====
begin;

create function ead_internal.validar_aula_realizada() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_componente_ambiente bigint;
begin
    if new.aula_id is not null then
        select amb.turma_componente_curricular_id into v_componente_ambiente
          from public.aula a
          join public.ambiente_aprendizagem amb on amb.id=a.ambiente_aprendizagem_id
         where a.id=new.aula_id for share of a,amb;
        if v_componente_ambiente is distinct from new.turma_componente_curricular_id then
            raise exception 'Aula EAD deve pertencer ao componente da ocorrência'
                using errcode='23514', constraint='aula_realizada_mesmo_componente';
        end if;
    end if;
    if tg_op='UPDATE' and exists (
        select 1 from public.frequencia_aluno where aula_realizada_id=old.id
    ) and (new.turma_componente_curricular_id,new.aula_id,new.data_aula,
           new.hora_inicio,new.duracao_minutos,new.situacao)
       is distinct from
          (old.turma_componente_curricular_id,old.aula_id,old.data_aula,
           old.hora_inicio,old.duracao_minutos,old.situacao) then
        raise exception 'Ocorrência com frequência não pode mudar contexto ou peso'
            using errcode='23514', constraint='aula_realizada_com_frequencia_estavel';
    end if;
    return new;
end; $$;

create function ead_internal.validar_frequencia_aluno() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare v_aula public.aula_realizada%rowtype;
        v_enturmacao public.enturmacao%rowtype;
        v_turma bigint;
begin
    if tg_op='UPDATE' and
       (new.aula_realizada_id,new.enturmacao_id,new.registrada_em)
       is distinct from
       (old.aula_realizada_id,old.enturmacao_id,old.registrada_em) then
        raise exception 'Origem e primeiro registro da frequência são imutáveis'
            using errcode='23514', constraint='frequencia_aluno_origem_imutavel';
    end if;
    select * into v_aula from public.aula_realizada
     where id=new.aula_realizada_id for share;
    select * into v_enturmacao from public.enturmacao
     where id=new.enturmacao_id for share;
    if v_aula.id is null or v_enturmacao.id is null then
        return new; -- as FKs fornecerão o erro de referência
    end if;
    select turma_id into v_turma from public.turma_componente_curricular
     where id=v_aula.turma_componente_curricular_id for share;
    if v_aula.situacao<>'realizada' then
        raise exception 'Frequência exige ocorrência realizada'
            using errcode='23514', constraint='frequencia_aluno_aula_realizada';
    end if;
    if v_enturmacao.turma_id is distinct from v_turma
       or v_aula.data_aula<v_enturmacao.data_inicio
       or (v_enturmacao.data_termino is not null
           and v_aula.data_aula>v_enturmacao.data_termino) then
        raise exception 'Enturmação deve abranger a data da aula na mesma turma'
            using errcode='23514', constraint='frequencia_aluno_enturmacao_vigente';
    end if;
    if tg_op='UPDATE' then
        new.atualizada_em:=clock_timestamp();
    end if;
    return new;
end; $$;

create function ead_internal.proibir_edicao_alteracao_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    raise exception 'Histórico de frequência é imutável'
        using errcode='23514', constraint='alteracao_frequencia_imutavel';
end; $$;

create function ead_internal.proteger_pais_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_table_name='enturmacao' then
        if new.matricula_escolar_id is distinct from old.matricula_escolar_id
           or new.turma_id is distinct from old.turma_id then
            if exists(select 1 from public.frequencia_aluno
                      where enturmacao_id=old.id) then
                raise exception 'Enturmação com frequência não pode trocar matrícula ou turma'
                    using errcode='23514', constraint='frequencia_enturmacao_origem_estavel';
            end if;
        end if;
        if exists (
            select 1 from public.frequencia_aluno f
            join public.aula_realizada ar on ar.id=f.aula_realizada_id
            where f.enturmacao_id=old.id
              and (ar.data_aula<new.data_inicio
                   or (new.data_termino is not null
                       and ar.data_aula>new.data_termino))
        ) then
            raise exception 'Período da enturmação não pode excluir frequência registrada'
                using errcode='23514', constraint='frequencia_enturmacao_periodo_estavel';
        end if;
    elsif tg_table_name='aula' then
        if new.ambiente_aprendizagem_id is distinct from old.ambiente_aprendizagem_id
           and exists(select 1 from public.aula_realizada where aula_id=old.id) then
            raise exception 'Aula EAD ligada a ocorrência não pode mudar de ambiente'
                using errcode='23514', constraint='aula_frequencia_ambiente_estavel';
        end if;
    elsif tg_table_name='ambiente_aprendizagem' then
        if (new.turma_componente_curricular_id,new.projeto_escolar_id)
           is distinct from
           (old.turma_componente_curricular_id,old.projeto_escolar_id)
           and exists (
               select 1 from public.aula a
               join public.aula_realizada ar on ar.aula_id=a.id
               where a.ambiente_aprendizagem_id=old.id
           ) then
            raise exception 'Ambiente com ocorrência ligada não pode mudar de origem'
                using errcode='23514', constraint='ambiente_frequencia_origem_estavel';
        end if;
    elsif tg_table_name='turma_componente_curricular' then
        if (new.turma_id,new.componente_curricular_id)
           is distinct from (old.turma_id,old.componente_curricular_id)
           and exists(select 1 from public.aula_realizada
                      where turma_componente_curricular_id=old.id) then
            raise exception 'Componente da turma com ocorrência não pode mudar de origem'
                using errcode='23514', constraint='componente_frequencia_origem_estavel';
        end if;
    end if;
    return new;
end; $$;

create trigger aula_realizada_validar before insert or update on public.aula_realizada
    for each row execute function ead_internal.validar_aula_realizada();
create trigger frequencia_aluno_validar before insert or update on public.frequencia_aluno
    for each row execute function ead_internal.validar_frequencia_aluno();
create trigger alteracao_frequencia_imutavel before update or delete
    on public.alteracao_frequencia
    for each row execute function ead_internal.proibir_edicao_alteracao_frequencia();
create trigger enturmacao_proteger_frequencia
    before update of matricula_escolar_id,turma_id,data_inicio,data_termino
    on public.enturmacao for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger aula_proteger_frequencia
    before update of ambiente_aprendizagem_id on public.aula for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger ambiente_proteger_frequencia
    before update of turma_componente_curricular_id,projeto_escolar_id
    on public.ambiente_aprendizagem for each row
    execute function ead_internal.proteger_pais_frequencia();
create trigger componente_turma_proteger_frequencia
    before update of turma_id,componente_curricular_id
    on public.turma_componente_curricular for each row
    execute function ead_internal.proteger_pais_frequencia();

commit;


-- ===== 202611260023_registrar_frequencia.sql =====
begin;

insert into public.permissao(codigo,descricao,categoria,concessivel_escola)
values ('frequencia.registrar',
        'Lançar e corrigir a frequência escolar da própria rede ou escola',
        'frequencia',true);

create function ead_internal.exigir_rotina_frequencia() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
    if tg_op='DELETE' and tg_table_name='frequencia_aluno' then
        raise exception 'Frequência histórica não pode ser excluída'
            using errcode='23514', constraint='frequencia_aluno_sem_exclusao';
    end if;
    if current_setting('ead.frequencia_operacao',true) is distinct from 'controlada' then
        raise exception 'Use a rotina de registro de frequência'
            using errcode='23514', constraint='frequencia_operacao_controlada';
    end if;
    return new;
end; $$;

create trigger frequencia_aluno_operacao_controlada
    before insert or update or delete on public.frequencia_aluno
    for each row execute function ead_internal.exigir_rotina_frequencia();
create trigger alteracao_frequencia_operacao_controlada
    before insert on public.alteracao_frequencia
    for each row execute function ead_internal.exigir_rotina_frequencia();

create function public.registrar_frequencia(
    p_aula_realizada_id bigint,
    p_enturmacao_id bigint,
    p_situacao text,
    p_motivo text
) returns bigint
language plpgsql security definer set search_path=pg_catalog as $$
declare v_ator uuid;
        v_escola_id bigint;
        v_rede_id bigint;
        v_id bigint;
        v_anterior text;
begin
    v_ator:=auth.uid();
    if v_ator is null or not exists (
        select 1 from public.conta_acesso ca
        where ca.id=v_ator and ca.situacao='ativa'
    ) then
        raise exception 'Conta autenticada ativa é obrigatória'
            using errcode='42501';
    end if;
    if p_situacao is null or p_situacao not in ('presente','falta','falta_justificada')
       or nullif(btrim(p_motivo),'') is null then
        raise exception 'Situação válida e motivo não vazio são obrigatórios'
            using errcode='23514', constraint='frequencia_entrada_valida';
    end if;
    select t.escola_id,e.rede_ensino_id into v_escola_id,v_rede_id
      from public.aula_realizada ar
      join public.turma_componente_curricular tc
        on tc.id=ar.turma_componente_curricular_id
      join public.turma t on t.id=tc.turma_id
      join public.escola e on e.id=t.escola_id
     where ar.id=p_aula_realizada_id for share of ar,tc,t,e;
    if v_escola_id is null then
        raise exception 'Ocorrência escolar inexistente'
            using errcode='23503';
    end if;
    if not exists (
        select 1 from public.atribuicao_papel ap
        join public.papel p on p.id=ap.papel_id
        join public.papel_permissao pp on pp.papel_id=p.id
        join public.permissao pm on pm.id=pp.permissao_id
        join public.conta_acesso ca on ca.id=ap.conta_acesso_id
        where ap.conta_acesso_id=v_ator and ca.situacao='ativa'
          and ap.situacao='ativa' and ap.data_inicio<=current_date
          and p.situacao='ativo' and p.publico='profissional'
          and pp.data_inicio<=current_date
          and (pp.data_termino is null or pp.data_termino>=current_date)
          and pm.codigo='frequencia.registrar'
          and (p.origem='escola' or p.rede_ensino_id=v_rede_id)
          and ((p.escopo='rede' and ap.escola_id is null
                and ap.projeto_escolar_id is null)
               or (p.escopo='escola' and ap.escola_id=v_escola_id))
    ) then
        raise exception 'Conta sem permissão para registrar frequência nesta escola'
            using errcode='42501';
    end if;

    perform pg_advisory_xact_lock(hashtextextended(
        'frequencia:'||p_aula_realizada_id::text||':'||p_enturmacao_id::text,0));
    select id,situacao into v_id,v_anterior from public.frequencia_aluno
     where aula_realizada_id=p_aula_realizada_id
       and enturmacao_id=p_enturmacao_id for update;
    if v_id is not null and v_anterior=p_situacao then
        raise exception 'Estado de frequência já registrado; nenhuma correção necessária'
            using errcode='23514', constraint='frequencia_sem_transicao_duplicada';
    end if;
    perform set_config('ead.frequencia_operacao','controlada',true);
    if v_id is null then
        insert into public.frequencia_aluno(
            aula_realizada_id,enturmacao_id,situacao,justificada_em)
        values(p_aula_realizada_id,p_enturmacao_id,p_situacao,
               case when p_situacao='falta_justificada' then clock_timestamp() end)
        returning id into v_id;
    else
        update public.frequencia_aluno
           set situacao=p_situacao,
               justificada_em=case when p_situacao='falta_justificada'
                                   then clock_timestamp() end
         where id=v_id;
    end if;
    insert into public.alteracao_frequencia(
        frequencia_aluno_id,situacao_anterior,situacao_nova,motivo,conta_acesso_id)
    values(v_id,v_anterior,p_situacao,p_motivo,v_ator);
    perform set_config('ead.frequencia_operacao','',true);
    return v_id;
end; $$;

revoke all on function public.registrar_frequencia(bigint,bigint,text,text)
    from public,anon;
grant execute on function public.registrar_frequencia(bigint,bigint,text,text)
    to authenticated;

commit;


-- ===== 202611260024_resumo_frequencia.sql =====
begin;

create view ead_internal.resumo_frequencia_componente as
with aulas_elegiveis as (
    select e.matricula_escolar_id,
           tc.componente_curricular_id,
           ar.id as aula_realizada_id,
           ar.duracao_minutos,
           f.id as frequencia_aluno_id,
           f.situacao as situacao_frequencia
      from public.enturmacao e
      join public.turma_componente_curricular tc on tc.turma_id=e.turma_id
      join public.aula_realizada ar
        on ar.turma_componente_curricular_id=tc.id
       and ar.situacao='realizada'
       and ar.data_aula>=e.data_inicio
       and (e.data_termino is null or ar.data_aula<=e.data_termino)
      left join public.frequencia_aluno f
        on f.aula_realizada_id=ar.id and f.enturmacao_id=e.id
)
select matricula_escolar_id,
       componente_curricular_id,
       count(*) as aulas_realizadas_elegiveis,
       count(frequencia_aluno_id) as aulas_com_lancamento,
       sum(duracao_minutos) as minutos_elegiveis,
       coalesce(sum(duracao_minutos) filter (where frequencia_aluno_id is not null),0)
           as minutos_com_lancamento,
       coalesce(sum(duracao_minutos) filter
           (where situacao_frequencia in ('presente','falta_justificada')),0)
           as minutos_com_presenca,
       round(100.0 * count(frequencia_aluno_id) / nullif(count(*),0),2)
           as cobertura_aulas_percentual,
       round(100.0 * coalesce(sum(duracao_minutos) filter
           (where situacao_frequencia in ('presente','falta_justificada')),0)
           / nullif(sum(duracao_minutos) filter
               (where frequencia_aluno_id is not null),0),2)
           as frequencia_lancada_percentual
  from aulas_elegiveis
 group by matricula_escolar_id,componente_curricular_id;

comment on view ead_internal.resumo_frequencia_componente is
    'Percentual parcial ponderado por minutos e cobertura de aulas lançadas; não substitui resultado_componente.frequencia_percentual.';

commit;


-- ===== 202611260025_restringir_privilegios_cliente.sql =====
-- RLS não se aplica a TRUNCATE. Restringe o acesso SQL direto dos clientes.
-- As operações do cliente serão concedidas de forma específica com políticas.
begin;

revoke all privileges on all tables in schema public from anon,authenticated;
revoke all privileges on all sequences in schema public from anon,authenticated;

commit;


-- ===== 202611260026_restringir_privilegios_futuros.sql =====
-- Impede concessões automáticas a clientes em novas tabelas e sequências
-- criadas pelo papel postgres no esquema public. Preserva service_role.
begin;

alter default privileges for role postgres in schema public
  revoke all on tables from anon,authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon,authenticated;

commit;
