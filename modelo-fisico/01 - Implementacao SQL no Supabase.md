# Modelo físico do banco EAD no Supabase

As 23 migrações deste documento foram aplicadas a um projeto acadêmico Supabase com PostgreSQL. Elas criam as relações, restrições, índices, funções, gatilhos, visão e controles de acesso descritos nos modelos conceitual e lógico. O SQL integral aparece ao lado do registro de execução e também pode ser aberto como arquivo `.sql` no repositório. As capturas mostram consultas e resultados obtidos no SQL Editor em 25 e 26 de novembro de 2026, com os ensaios de autorização concluídos depois.

O estado consolidado tem 39 tabelas e 330 colunas físicas no esquema `public`. As contagens menores encontradas nas primeiras seções correspondem ao estágio do banco após cada migração; não são o total final. O [dicionário](../dicionario/01%20-%20Glossario%20e%20Convencoes.md) explica cada coluna. As imagens de teste usam dados fictícios que foram revertidos, exceto a conta criada separadamente no Supabase Auth para os ensaios A4 a A10.

## 1. Primeiras relações: rede, escola e calendário

As migrações 001 e 002 implementam `rede_ensino`, `escola`, `ano_letivo`, `calendario_escolar` e `evento_calendario`. O calendário pertence a uma escola e admite versões históricas; apenas uma versão pode ficar ativa para a escola no mesmo ano. As colunas estão descritas na [parte correspondente do dicionário](../dicionario/02%20-%20Rede%20Escola%20e%20Calendario.md).

## 2. Decisões de implementação

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Tabelas no esquema `public` com RLS ativada e sem políticas nesta etapa | Criar esquema de API próprio | O esquema público é inspecionado diretamente no painel e mantém a integração padrão do Supabase. Sem políticas, clientes anônimos e autenticados não conseguem ler ou alterar essas linhas. As permissões serão definidas na etapa de segurança. |
| Identificadores `bigint generated always as identity` | UUID para todas as relações | Corresponde ao modelo lógico, separa o identificador técnico dos códigos administrativos e facilita FKs internas. A conta de acesso usa UUID por exigência do Supabase Auth. |
| Uma linha por versão do calendário e índice único parcial para a versão ativa | Sobrescrever o calendário anterior | Preserva o histórico e impede que a mesma escola tenha duas versões ativas no mesmo ano. |
| Trigger para verificar a rede comum de escola e ano letivo | Acrescentar `rede_ensino_id` ao calendário e usar FKs compostas | Evita uma coluna redundante e preserva as 47 colunas previstas neste bloco. O trigger também protege alterações posteriores na escola e no ano letivo. |
| Trigger genérico para `atualizado_em` e proteção de `criado_em` | Depender da aplicação para preencher auditoria | O banco pode receber alterações por rotinas e SQL direto; a regra permanece correta independentemente da origem. |

## 3. Resultado observado no banco

As duas migrações foram executadas no SQL Editor sem erro. A consulta de
inspeção retornou cinco tabelas, 47 colunas, chave primária em todas elas e
`relrowsecurity = true` para cada uma. Os nove cenários físicos passaram;
os dados sintéticos foram revertidos e a consulta final retornou zero redes
de teste persistidas.

| Tabela | Colunas | PK | RLS |
| :--- | ---: | :---: | :---: |
| `rede_ensino` | 7 | Sim | Sim |
| `escola` | 13 | Sim | Sim |
| `ano_letivo` | 7 | Sim | Sim |
| `calendario_escolar` | 10 | Sim | Sim |
| `evento_calendario` | 10 | Sim | Sim |

## 4. Evidências visuais

![Execução da primeira migração no SQL Editor](../evidencias/supabase-001-execucao-sql.jpg)

*Figura 1. Primeira migração executada com sucesso no Supabase.*

![Consulta de estrutura e resultado das cinco tabelas](../evidencias/supabase-001-verificacao-estrutura.jpg)

*Figura 2. Consulta de catálogo: colunas, PK e RLS das cinco relações.*

![Execução das funções e triggers de integridade](../evidencias/supabase-002-integridade-auditoria.jpg)

*Figura 3. Segunda migração executada com sucesso.*

![Resultado dos nove testes físicos](../evidencias/supabase-001-testes-rede-calendario.jpg)

*Figura 4. Nove cenários aprovados e nenhum dado sintético mantido.*

## 5. Migração 001: tabelas, constraints e índices

**Arquivo executável:** [202611250001_rede_calendario.sql](../sql/migrations/202611250001_rede_calendario.sql).

~~~sql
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
~~~

## 6. Migração 002: integridade e auditoria

**Arquivo executável:** [202611250002_integridade_rede_calendario.sql](../sql/migrations/202611250002_integridade_rede_calendario.sql).

~~~sql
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
~~~

## 7. Consulta de inspeção executada

**Arquivo executável:** [000_inspecionar_rede_calendario.sql](../sql/tests/000_inspecionar_rede_calendario.sql).

~~~sql
select
    c.relname as tabela,
    count(distinct a.attnum) as colunas,
    c.relrowsecurity as rls_ativa,
    exists (
        select 1 from pg_constraint p
        where p.conrelid = c.oid and p.contype = 'p'
    ) as tem_pk
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
join pg_attribute a on a.attrelid = c.oid
    and a.attnum > 0 and not a.attisdropped
where n.nspname = 'public'
  and c.relkind = 'r'
  and c.relname in (
      'rede_ensino', 'escola', 'ano_letivo',
      'calendario_escolar', 'evento_calendario'
  )
group by c.oid, c.relname, c.relrowsecurity
order by c.relname;
~~~

## 8. Casos de teste

1. Calendário com escola e ano da mesma rede é aceito.
2. Calendário de redes diferentes é rejeitado na inserção.
3. Troca do ano para outra rede é rejeitada.
4. Troca da rede da escola que quebraria o calendário é rejeitada.
5. Troca da rede do ano que quebraria o calendário é rejeitada.
6. Segunda versão ativa para a mesma escola e ano é rejeitada.
7. Evento `dia_letivo` com indicador falso é rejeitado.
8. Feriado com indicador letivo verdadeiro é rejeitado.
9. Atualização preserva `criado_em` e renova `atualizado_em`.

O teste abre uma transação, executa inserções sintéticas, verifica as rejeições
e faz `ROLLBACK` antes da consulta final.

## 9. Script de testes executado

**Arquivo executável:** [001_rede_calendario.sql](../sql/tests/001_rede_calendario.sql).

~~~sql
-- Testes físicos do bloco rede, escola e calendário.
-- Executar após as migrações 001 e 002. ROLLBACK remove os dados sintéticos.

begin;

do $$
declare
    v_rede_a bigint;
    v_rede_b bigint;
    v_escola bigint;
    v_ano_a bigint;
    v_ano_b bigint;
    v_calendario bigint;
    v_evento bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
    v_restricao text;
begin
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Teste físico rede A', 'TESTE_A_' || txid_current(), 'SP')
    returning id into v_rede_a;

    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Teste físico rede B', 'TESTE_B_' || txid_current(), 'RJ')
    returning id into v_rede_b;

    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values
        (v_rede_a, 'TESTE_' || txid_current(), 'Teste físico escola',
         'Rua de teste', 'Centro', 'Cidade de teste', '01001000')
    returning id into v_escola;

    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede_a, 2026, 'ativo') returning id into v_ano_a;

    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede_b, 2027, 'planejado') returning id into v_ano_b;

    -- 1: calendário com escola e ano da mesma rede é aceito.
    insert into public.calendario_escolar
        (escola_id, ano_letivo_id, data_inicio, data_fim, situacao)
    values
        (v_escola, v_ano_a, date '2026-02-01', date '2026-12-15', 'ativo')
    returning id into v_calendario;

    -- 2: outra rede é rejeitada na inserção.
    begin
        insert into public.calendario_escolar
            (escola_id, ano_letivo_id, data_inicio, data_fim, situacao)
        values
            (v_escola, v_ano_b, date '2027-02-01', date '2027-12-15', 'rascunho');
        raise exception 'Falha: calendário aceitou redes diferentes';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 3: outra rede é rejeitada na alteração do calendário.
    begin
        update public.calendario_escolar
           set ano_letivo_id = v_ano_b where id = v_calendario;
        raise exception 'Falha: calendário mudou para ano de outra rede';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 4: a escola não pode mudar de rede deixando calendário incompatível.
    begin
        update public.escola set rede_ensino_id = v_rede_b where id = v_escola;
        raise exception 'Falha: escola mudou de rede com calendário existente';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 5: o ano não pode mudar de rede deixando calendário incompatível.
    begin
        update public.ano_letivo set rede_ensino_id = v_rede_b where id = v_ano_a;
        raise exception 'Falha: ano mudou de rede com calendário existente';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_mesma_rede' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 6: no máximo uma versão ativa para a mesma escola e ano.
    begin
        insert into public.calendario_escolar
            (escola_id, ano_letivo_id, data_inicio, data_fim, versao, situacao)
        values
            (v_escola, v_ano_a, date '2026-02-01', date '2026-12-15', 2, 'ativo');
        raise exception 'Falha: duas versões ativas foram aceitas';
    exception when unique_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'calendario_escolar_um_ativo_por_ano_idx' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 7 e 8: tipo de evento e indicador letivo precisam ser coerentes.
    begin
        insert into public.evento_calendario
            (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
        values
            (v_calendario, 'Dia letivo inválido', 'dia_letivo', now(), now(), false);
        raise exception 'Falha: dia letivo falso foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'evento_calendario_tipo_dia_coerentes' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.evento_calendario
            (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
        values
            (v_calendario, 'Feriado inválido', 'feriado', now(), now(), true);
        raise exception 'Falha: feriado letivo foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'evento_calendario_tipo_dia_coerentes' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- 9: alteração mantém a data de criação e renova a data de atualização.
    insert into public.evento_calendario
        (calendario_escolar_id, titulo, tipo, inicio_em, fim_em, dia_letivo)
    values
        (v_calendario, 'Reunião de teste', 'reuniao', now(), now(), false)
    returning id, criado_em, atualizado_em into v_evento, v_criado, v_atualizado;

    update public.evento_calendario
       set titulo = 'Reunião atualizada',
           criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_evento;

    if not exists (
        select 1 from public.evento_calendario
         where id = v_evento
           and criado_em = v_criado
           and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria de atualização inconsistente';
    end if;
end;
$$;

rollback;

select '9/9 cenários aprovados' as resultado,
       (select count(*) from public.rede_ensino
         where nome like 'Teste físico rede %') as redes_de_teste_persistidas;
~~~

## 10. Registro de aplicação

Os arquivos SQL foram aplicados pelo SQL Editor do Supabase. Essa forma de
execução não preenche, por si só, o histórico de migrations do Supabase CLI;
os arquivos preservam a ordem e o conteúdo reproduzível. Nas cinco tabelas,
a RLS está ligada e não há políticas de acesso de cliente definidas por este
bloco, mantendo esse acesso fechado.

## 11. Segundo bloco: pessoas, perfis e responsáveis

As relações de pessoa e perfis somam 33 atributos em cinco tabelas. A chave compartilhada permite
que uma pessoa acumule perfis de aluno, profissional e responsável sem
duplicar dados pessoais. O CPF é opcional e único quando informado. As regras
da relação de responsabilidade preservam parentesco, período, responsabilidade
legal e contato prioritário. Dados de teste são fictícios; nenhum documento
real foi usado.

| Relação | Colunas | PK | RLS |
| :--- | ---: | :---: | :---: |
| `pessoa` | 8 | Sim | Sim |
| `aluno` | 5 | Sim | Sim |
| `profissional` | 5 | Sim | Sim |
| `responsavel` | 4 | Sim | Sim |
| `responsabilidade_aluno` | 11 | Sim | Sim |

As 33 colunas foram confirmadas no catálogo PostgreSQL. Os dez testes físicos
passaram e a consulta pós-`ROLLBACK` encontrou zero pessoas fictícias
persistidas.

## 12. Migração 003: pessoas, perfis e responsáveis

**Arquivo executável:** [202611250003_pessoas_perfis.sql](../sql/migrations/202611250003_pessoas_perfis.sql).

~~~sql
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
~~~

## 13. Testes físicos do segundo bloco

**Arquivo executável:** [002_pessoas_perfis.sql](../sql/tests/002_pessoas_perfis.sql).

~~~sql
-- Testes físicos para pessoa, perfis e responsabilidade pelo aluno.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_pessoa bigint;
    v_aluno bigint;
    v_responsavel_a bigint;
    v_responsavel_b bigint;
    v_responsabilidade bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
    v_restricao text;
begin
    -- Uma pessoa pode acumular perfil profissional e de responsável.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Pessoa fictícia A', date '1980-01-01') returning id into v_pessoa;
    insert into public.profissional (id, registro_funcional)
    values (v_pessoa, 'REG-' || txid_current());
    insert into public.responsavel (id) values (v_pessoa);

    -- CPF é opcional, único quando informado e aceita o formato definido.
    insert into public.pessoa (nome_completo, data_nascimento, cpf)
    values ('Aluno fictício', date '2012-05-10', '00000000001') returning id into v_aluno;
    insert into public.aluno (id, codigo_aluno)
    values (v_aluno, 'ALU-' || txid_current());

    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Responsável fictício B', date '1982-02-02') returning id into v_responsavel_b;
    insert into public.responsavel (id) values (v_responsavel_b);

    -- O vínculo permite autor legal, contato prioritário e período.
    insert into public.responsabilidade_aluno
        (aluno_id, responsavel_id, parentesco, responsavel_legal,
         contato_principal, data_inicio)
    values
        (v_aluno, v_pessoa, 'mae', true, true, date '2026-01-01')
    returning id into v_responsabilidade;

    -- Parentesco outro exige texto; outros parentescos não aceitam descrição.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_responsavel_b, 'outro', date '2026-01-01');
        raise exception 'Falha: parentesco outro sem descrição foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_outro_descrito' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    insert into public.responsabilidade_aluno
        (aluno_id, responsavel_id, parentesco, descricao_outro_parentesco, data_inicio)
    values (v_aluno, v_responsavel_b, 'outro', 'Pessoa tutora', date '2026-01-01');

    -- Uma relação vigente não pode ser duplicada para o mesmo par.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_pessoa, 'mae', date '2026-01-01');
        raise exception 'Falha: responsabilidade vigente duplicada foi aceita';
    exception when unique_violation then
        -- Índice único parcial pode não fornecer constraint_name ao diagnóstico.
    end;

    -- Não se pode definir dois contatos principais vigentes para o mesmo aluno.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, contato_principal, data_inicio)
        values (v_aluno, v_responsavel_b, 'tutor', true, date '2026-01-01');
        raise exception 'Falha: segundo contato principal vigente foi aceito';
    exception when unique_violation then
        -- Índice único parcial pode não fornecer constraint_name ao diagnóstico.
    end;

    -- Datas inválidas, auto-vínculo e CPF duplicado são rejeitados.
    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio, data_termino)
        values (v_aluno, v_responsavel_b, 'pai', date '2026-02-01', date '2026-01-31');
        raise exception 'Falha: período invertido foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_periodo_valido' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.responsabilidade_aluno
            (aluno_id, responsavel_id, parentesco, data_inicio)
        values (v_aluno, v_aluno, 'tutor', date '2026-01-01');
        raise exception 'Falha: auto-vínculo foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'responsabilidade_aluno_pessoas_distintas' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.pessoa (nome_completo, data_nascimento, cpf)
        values ('CPF duplicado fictício', date '1985-03-03', '00000000001');
        raise exception 'Falha: CPF duplicado foi aceito';
    exception when unique_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'pessoa_cpf_unico_idx' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    begin
        insert into public.pessoa (nome_completo, data_nascimento, cpf)
        values ('CPF malformado fictício', date '1985-03-03', '123');
        raise exception 'Falha: CPF malformado foi aceito';
    exception when check_violation then
        get stacked diagnostics v_restricao = constraint_name;
        if v_restricao <> 'pessoa_cpf_formato' then
            raise exception 'Restrição inesperada: %', v_restricao;
        end if;
    end;

    -- Alteração do vínculo atualiza auditoria e preserva criação.
    select criado_em, atualizado_em into v_criado, v_atualizado
      from public.responsabilidade_aluno where id = v_responsabilidade;
    update public.responsabilidade_aluno
       set responsavel_legal = false,
           criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_responsabilidade;
    if not exists (
        select 1 from public.responsabilidade_aluno
         where id = v_responsabilidade
           and criado_em = v_criado
           and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria de responsabilidade inconsistente';
    end if;
end;
$$;

rollback;

select '10/10 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictícia%')
       as pessoas_ficticias_persistidas;
~~~

## 14. Consulta de inspeção do segundo bloco

**Arquivo executável:** [003_inspecionar_pessoas_perfis.sql](../sql/tests/003_inspecionar_pessoas_perfis.sql).

~~~sql
select
    c.relname as tabela,
    count(distinct a.attnum) as colunas,
    c.relrowsecurity as rls_ativa,
    exists (
        select 1 from pg_constraint p
        where p.conrelid = c.oid and p.contype = 'p'
    ) as tem_pk
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
join pg_attribute a on a.attrelid = c.oid
    and a.attnum > 0 and not a.attisdropped
where n.nspname = 'public'
  and c.relkind = 'r'
  and c.relname in (
      'pessoa', 'aluno', 'profissional', 'responsavel', 'responsabilidade_aluno'
  )
group by c.oid, c.relname, c.relrowsecurity
order by c.relname;
~~~

![Consulta das cinco tabelas de pessoas e perfis](../evidencias/supabase-002-verificacao-pessoas.jpg)

*Figura 5. Cinco relações, quantidade de colunas, PK e RLS no Supabase.*

## 15. Terceiro bloco: trajetória acadêmica e resultados

As migrações da trajetória acadêmica implementam sete relações e 65 atributos: turmas, matrículas anuais,
enturmações, componentes curriculares, componentes por turma, resultados por
componente e resultado anual. A inspeção no catálogo confirmou as sete tabelas,
65 colunas, PK e RLS ativa. As 15 validações passaram; dados de teste são
revertidos pela transação e a verificação final encontrou zero pessoas
fictícias persistidas.

| Relação | Colunas | PK | RLS |
| :--- | ---: | :---: | :---: |
| `turma` | 9 | Sim | Sim |
| `matricula_escolar` | 12 | Sim | Sim |
| `enturmacao` | 10 | Sim | Sim |
| `componente_curricular` | 9 | Sim | Sim |
| `turma_componente_curricular` | 7 | Sim | Sim |
| `resultado_componente` | 11 | Sim | Sim |
| `resultado_anual` | 7 | Sim | Sim |

As regras deixam as turmas associadas à escola e ao ano letivo; cada matrícula
identifica o aluno naquele contexto, e `enturmacao` registra a turma ocupada
ao longo do período. O resultado por matéria e o resultado anual são
independentes. Conclusão da etapa exige aprovação no 9º ano.

## 16. Decisões e alternativas do terceiro bloco

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Separar matrícula escolar anual de enturmação | Colocar `turma_id` diretamente em matrícula | A matrícula registra o vínculo anual com a escola; enturmação mantém histórico de mudança de turma sem criar outra matrícula ou apagar a turma anterior. FKs compostas garantem a mesma escola e o mesmo ano. |
| Duas colunas técnicas de escola e ano em `enturmacao` | Conferir a coincidência entre matrícula e turma apenas por trigger | As FKs compostas exigem os mesmos valores nos dois caminhos e protegem alterações posteriores. São duas colunas físicas além dos 328 atributos do modelo lógico, onde o contexto é derivado. |
| Associar componente curricular à turma | Criar uma disciplina diferente para cada turma | O componente é cadastrado uma vez por rede e pode aparecer em várias turmas. A associação por turma deixa pronto o ponto de vínculo de um ou mais professores, preservando as diferentes atribuições entre turmas. |
| Armazenar resultados por componente e resultado anual | Guardar só uma situação final na matrícula | O modelo precisa expressar aprovação/reprovação por matéria e também no ano. A relação anual com PK/FK compartilhada limita a um fechamento por matrícula. |
| Índices únicos parciais para matrícula e enturmação ativas | Excluir ou sobrescrever os vínculos anteriores | Mantém a história acadêmica e impede dois vínculos ativos simultâneos nos contextos definidos. |
| CHECKs e triggers para encerramento, rede e curso | Confiar só na interface da aplicação | As regras também valem quando os registros são escritos por SQL ou outras rotinas. Os triggers preservam a integridade sem acrescentar colunas redundantes ao modelo lógico. |
| RLS ligada sem políticas nesta fase | Abrir acesso durante a montagem | O acesso via clientes continua fechado até a etapa de segurança e definição dos perfis. As consultas de administração e teste foram executadas no SQL Editor. |

## 17. Fechamento dos resultados acadêmicos

A regra do modelo lógico exige fechamento normal da matrícula antes do
resultado. Os triggers dos resultados exigem matrícula `finalizada` com data de
saída. Transferência, abandono ou cancelamento continuam como `encerrada` e
não recebem resultado anual.

Mudar a rede da escola, do ano ou do componente poderia deixar vínculos
existentes inconsistentes; reabrir a matrícula poderia deixar resultados sem
fechamento válido. A migração 005 bloqueia essas alterações. O teste também
confirma que a aprovação no 8º ano não marca conclusão da etapa.

## 18. Evidências visuais do terceiro bloco

![Execução das tabelas de trajetória acadêmica](../evidencias/supabase-003-execucao-trajetoria.png)

*Figura 6. Migração das sete relações executada no SQL Editor.*

![Execução das proteções de integridade acadêmica](../evidencias/supabase-003-integridade-trajetoria.png)

*Figura 7. Triggers que preservam rede, fechamento e histórico.*

![Resultado dos testes transacionais](../evidencias/supabase-003-testes-trajetoria.png)

*Figura 8. Quinze cenários aprovados; zero pessoa fictícia persistida.*

![Inspeção das sete relações no catálogo PostgreSQL](../evidencias/supabase-003-verificacao-trajetoria.png)

*Figura 9. Sete tabelas confirmadas com colunas, PK e RLS ativa.*

## 19. Migração 004: trajetória acadêmica

**Arquivo executável:** [202611250004_trajetoria_academica.sql](../sql/migrations/202611250004_trajetoria_academica.sql).

~~~sql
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
~~~

## 20. Migração 005: proteção do contexto e fechamento

**Arquivo executável:** [202611250005_protecao_contexto_academico.sql](../sql/migrations/202611250005_protecao_contexto_academico.sql).

~~~sql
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
~~~

## 21. Testes físicos do terceiro bloco

**Arquivo executável:** [004_trajetoria_academica.sql](../sql/tests/004_trajetoria_academica.sql).

~~~sql
-- Testes físicos para turmas, matrículas, componentes e resultados.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_rede bigint;
    v_outra_rede bigint;
    v_escola bigint;
    v_outra_escola bigint;
    v_ano bigint;
    v_ano_outra_rede bigint;
    v_pessoa bigint;
    v_aluno bigint;
    v_matricula bigint;
    v_turma bigint;
    v_turma_8 bigint;
    v_componente bigint;
    v_componente_outra_rede bigint;
    v_turma_componente bigint;
    v_enturmacao bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
begin
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Rede fictícia trajetória', 'T' || left(txid_current()::text, 6), 'SP')
    returning id into v_rede;
    insert into public.rede_ensino (nome, sigla, unidade_federativa)
    values ('Outra rede fictícia trajetória', 'O' || left(txid_current()::text, 6), 'RJ')
    returning id into v_outra_rede;

    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values (v_rede, 'T' || txid_current()::text, 'Escola fictícia', 'Rua Teste', 'Centro', 'Teste', '01001000')
    returning id into v_escola;
    insert into public.escola
        (rede_ensino_id, codigo_inep, nome, logradouro, bairro, municipio, cep)
    values (v_outra_rede, 'O' || txid_current()::text, 'Outra escola fictícia', 'Rua Teste', 'Centro', 'Teste', '20010000')
    returning id into v_outra_escola;
    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_rede, 2098, 'ativo') returning id into v_ano;
    insert into public.ano_letivo (rede_ensino_id, ano, situacao)
    values (v_outra_rede, 2098, 'ativo') returning id into v_ano_outra_rede;

    -- A escola e o ano devem pertencer à mesma rede.
    begin
        insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
        values (v_escola, v_ano_outra_rede, 'Turma incompatível', 9, 'manha');
        raise exception 'Falha: turma com escola e ano de redes distintas foi aceita';
    exception when check_violation then null;
    end;

    insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
    values (v_escola, v_ano, '9º A', 9, 'manha') returning id into v_turma;
    insert into public.turma (escola_id, ano_letivo_id, nome, ano_escolar, turno)
    values (v_escola, v_ano, '8º A', 8, 'tarde') returning id into v_turma_8;
    insert into public.componente_curricular (rede_ensino_id, codigo, nome, tipo)
    values (v_rede, 'MAT-' || txid_current()::text, 'Matemática fictícia', 'obrigatorio') returning id into v_componente;
    insert into public.componente_curricular (rede_ensino_id, codigo, nome, tipo)
    values (v_outra_rede, 'MAT-X-' || txid_current()::text, 'Matemática de outra rede', 'obrigatorio') returning id into v_componente_outra_rede;

    -- Componente de outra rede não pode ser ofertado na turma.
    begin
        insert into public.turma_componente_curricular (turma_id, componente_curricular_id, carga_horaria)
        values (v_turma, v_componente_outra_rede, 100);
        raise exception 'Falha: componente de outra rede foi associado à turma';
    exception when check_violation then null;
    end;
    insert into public.turma_componente_curricular (turma_id, componente_curricular_id, carga_horaria, situacao)
    values (v_turma, v_componente, 120, 'ativo') returning id into v_turma_componente;

    -- Mudanças cadastrais posteriores não podem quebrar a rede do histórico.
    begin
        update public.escola set rede_ensino_id=v_outra_rede where id=v_escola;
        raise exception 'Falha: escola com turma vinculada mudou de rede';
    exception when check_violation then null;
    end;
    begin
        update public.ano_letivo set rede_ensino_id=v_outra_rede where id=v_ano;
        raise exception 'Falha: ano com turma vinculada mudou de rede';
    exception when check_violation then null;
    end;
    begin
        update public.componente_curricular set rede_ensino_id=v_outra_rede where id=v_componente;
        raise exception 'Falha: componente vinculado mudou de rede';
    exception when check_violation then null;
    end;

    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Aluno fictício trajetória', date '2012-01-01') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
    values (v_aluno, v_escola, v_ano, 'MAT-' || txid_current()::text, date '2098-02-01')
    returning id into v_matricula;

    -- Índice parcial mantém uma única matrícula ativa do aluno no ano.
    begin
        insert into public.matricula_escolar
            (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
        values (v_aluno, v_escola, v_ano, 'DUP-' || txid_current()::text, date '2098-02-01');
        raise exception 'Falha: matrícula ativa duplicada foi aceita';
    exception when unique_violation then null;
    end;

    insert into public.enturmacao (matricula_escolar_id, turma_id, escola_id, ano_letivo_id, data_inicio)
    values (v_matricula, v_turma, v_escola, v_ano, date '2098-02-01') returning id into v_enturmacao;

    -- Resultado só pode ser lançado após fechamento normal da matrícula.
    begin
        insert into public.resultado_componente
            (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
             frequencia_percentual, fechado_em)
        values (v_matricula, v_componente, 'aprovado', 8.5, 95, now());
        raise exception 'Falha: resultado de matrícula ativa foi aceito';
    exception when check_violation then null;
    end;

    -- A enturmação encerra junto com a matrícula, mantendo o histórico.
    update public.enturmacao set situacao = 'encerrada', data_termino = date '2098-12-15'
    where id = v_enturmacao;
    update public.matricula_escolar
       set situacao = 'finalizada', data_saida = date '2098-12-15'
     where id = v_matricula;

    -- Mesmo finalizada, a matrícula não recebe resultado de componente não cursado.
    begin
        insert into public.resultado_componente
            (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
             frequencia_percentual, fechado_em)
        values (v_matricula, v_componente_outra_rede, 'aprovado', 8.5, 95, now());
        raise exception 'Falha: resultado de componente não cursado foi aceito';
    exception when check_violation then null;
    end;

    insert into public.resultado_componente
        (matricula_escolar_id, componente_curricular_id, resultado, nota_final,
         frequencia_percentual, fechado_em)
    values (v_matricula, v_componente, 'aprovado', 8.5, 95, now());

    -- Conclusão da etapa exige aprovação e passagem pelo 9º ano.
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
        values (v_matricula, 'reprovado', true, now());
        raise exception 'Falha: conclusão da etapa com reprovação foi aceita';
    exception when check_violation then null;
    end;
    insert into public.resultado_anual
        (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
    values (v_matricula, 'aprovado', true, now());

    -- Matrícula com resultados não pode ser reaberta.
    begin
        update public.matricula_escolar
           set situacao='ativa', data_saida=null
         where id=v_matricula;
        raise exception 'Falha: matrícula com resultados foi reaberta';
    exception when check_violation then null;
    end;

    -- Aprovação no 8º ano não conclui o Ensino Fundamental II.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Aluno fictício do oitavo ano', date '2013-02-02') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-8-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada)
    values (v_aluno, v_escola, v_ano, 'MAT-8-' || txid_current()::text, date '2098-02-01')
    returning id into v_matricula;
    insert into public.enturmacao
        (matricula_escolar_id, turma_id, escola_id, ano_letivo_id, data_inicio)
    values (v_matricula, v_turma_8, v_escola, v_ano, date '2098-02-01') returning id into v_enturmacao;
    update public.enturmacao set situacao='encerrada', data_termino=date '2098-12-15'
    where id=v_enturmacao;
    update public.matricula_escolar set situacao='finalizada', data_saida=date '2098-12-15'
    where id=v_matricula;
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, concluinte_etapa, fechado_em)
        values (v_matricula, 'aprovado', true, now());
        raise exception 'Falha: conclusão foi aceita sem passagem pelo 9º ano';
    exception when check_violation then null;
    end;

    -- Encerramento administrativo/transferência não recebe resultado anual.
    insert into public.pessoa (nome_completo, data_nascimento)
    values ('Outro aluno fictício', date '2013-01-01') returning id into v_pessoa;
    insert into public.aluno (id, codigo_aluno) values (v_pessoa, 'AL-X-' || txid_current()::text)
    returning id into v_aluno;
    insert into public.matricula_escolar
        (aluno_id, escola_id, ano_letivo_id, numero_matricula, data_entrada, data_saida,
         situacao, motivo_encerramento)
    values (v_aluno, v_escola, v_ano, 'MAT-X-' || txid_current()::text, date '2098-02-01',
            date '2098-06-30', 'encerrada', 'transferencia') returning id into v_matricula;
    begin
        insert into public.resultado_anual
            (matricula_escolar_id, resultado, fechado_em)
        values (v_matricula, 'reprovado', now());
        raise exception 'Falha: matrícula encerrada recebeu resultado anual';
    exception when check_violation then null;
    end;

    -- Auditoria mantém criação original e atualiza alteração.
    select criado_em, atualizado_em into v_criado, v_atualizado
      from public.turma_componente_curricular where id = v_turma_componente;
    update public.turma_componente_curricular
       set carga_horaria = 121, criado_em = timestamptz '2000-01-01 00:00:00+00'
     where id = v_turma_componente;
    if not exists (
        select 1 from public.turma_componente_curricular
         where id = v_turma_componente and criado_em = v_criado and atualizado_em > v_atualizado
    ) then
        raise exception 'Falha: auditoria da associação curricular inconsistente';
    end if;
end;
$$;

rollback;

select '15/15 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictício%')
       as pessoas_ficticias_persistidas;
~~~

## 22. Consulta de inspeção do terceiro bloco

**Arquivo executável:** [005_inspecionar_trajetoria.sql](../sql/tests/005_inspecionar_trajetoria.sql).

~~~sql
-- Inspeção de estrutura executada após as migrações 004 e 005.
select c.relname as tabela,
       (select count(*) from pg_attribute a where a.attrelid=c.oid and a.attnum>0 and not a.attisdropped) as colunas,
       c.relrowsecurity as rls_ativa,
       exists(select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as tem_pk
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r'
  and c.relname in ('turma','matricula_escolar','enturmacao','componente_curricular','turma_componente_curricular','resultado_componente','resultado_anual')
order by c.relname;
~~~

## 23. Quarto bloco: vínculos profissionais e atuação docente

As duas relações de docência somam 19 atributos. `vinculo_profissional` registra
a relação temporal entre um profissional e uma escola; `atuacao_docente`
liga esse vínculo a um componente curricular de uma turma, com função e
período. A inspeção no PostgreSQL confirmou as duas tabelas, PK, RLS e os
triggers de validação e auditoria. Os 12 cenários passaram; a consulta após
`ROLLBACK` encontrou zero pessoas fictícias persistidas.

| Relação | Colunas | PK | RLS | Triggers |
| :--- | ---: | :---: | :---: | ---: |
| `atuacao_docente` | 8 | Sim | Sim | 2 |
| `vinculo_profissional` | 11 | Sim | Sim | 2 |

## 24. Decisões e alternativas do quarto bloco

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Separar vínculo com escola da atuação em componente da turma | Relacionar professor diretamente à turma | Mantém a história do contrato/vínculo escolar separada de cada atribuição. Um profissional pode atuar em várias turmas e escolas por períodos diferentes. |
| Permitir titular, tutor, auxiliar e substituto com períodos | Guardar um professor fixo no componente curricular | A escolha preserva as funções e substituições temporais descritas no modelo lógico. |
| Bloquear sobreposição de titulares por componente com trigger e bloqueio transacional por chave | Adicionar extensão e restrição temporal GIST | O trigger valida as datas inclusivas e serializa gravações do mesmo componente sem depender de uma extensão de índices; outros papéis podem coexistir. |
| Unicidade parcial de número de vínculo informado | Tornar o número sempre obrigatório | Há vínculos sem identificador funcional padronizado; quando informado, o código não se repete na mesma escola. |
| Verificar escola e período no banco | Confiar só no cadastro pela aplicação | A validação também cobre SQL direto: a escola do contrato deve corresponder à turma e a atuação deve caber no período do vínculo. |

## 25. Remoção de unicidade redundante

A migração 006 incluiu uma chave UNIQUE composta por `id` e `escola_id`.
Como `id` já é chave primária e nenhuma FK utiliza o par, a restrição criava
um índice redundante. A migração 007 a remove sem alterar os dados ou as FKs.

## 26. Evidências visuais do quarto bloco

![Execução das relações e validações docentes](../evidencias/supabase-004-execucao-docencia.png)

*Figura 10. Migração de vínculos e atuações aplicada no Supabase.*

![Remoção da chave composta redundante](../evidencias/supabase-004-correcao-chave.png)

*Figura 11. Correção da chave redundante na migração 007.*

![Resultado dos testes de atuação docente](../evidencias/supabase-004-testes-docencia.png)

*Figura 12. Doze cenários aprovados; zero pessoa fictícia persistida.*

![Inspeção das duas relações docentes](../evidencias/supabase-004-verificacao-docencia.png)

*Figura 13. Colunas, PK, RLS e triggers conferidos no catálogo.*

## 27. Migração 006: vínculos profissionais e atuação docente

**Arquivo executável:** [202611250006_profissionais_docencia.sql](../sql/migrations/202611250006_profissionais_docencia.sql).

~~~sql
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
~~~

## 28. Migração 007: remoção da chave redundante

**Arquivo executável:** [202611250007_remover_chave_composta_redundante.sql](../sql/migrations/202611250007_remover_chave_composta_redundante.sql).

~~~sql
-- EAD Estadual | migração 007: remove unicidade redundante do identificador.
-- A PK de vinculo_profissional.id já garante unicidade; nenhuma FK usa o par.

begin;

alter table public.vinculo_profissional
    drop constraint if exists vinculo_profissional_id_escola_id_key;

commit;
~~~

## 29. Testes físicos do quarto bloco

**Arquivo executável:** [007_profissionais_docencia.sql](../sql/tests/007_profissionais_docencia.sql).

~~~sql
-- Testes físicos para vínculos profissionais e atuações docentes.
-- Dados inteiramente fictícios; executados em transação e removidos ao final.

begin;

do $$
declare
    v_rede bigint;
    v_escola bigint;
    v_outra_escola bigint;
    v_ano bigint;
    v_turma bigint;
    v_outra_turma bigint;
    v_componente bigint;
    v_tc bigint;
    v_outra_tc bigint;
    v_pessoa_a bigint;
    v_pessoa_b bigint;
    v_prof_a bigint;
    v_prof_b bigint;
    v_vinculo_a bigint;
    v_vinculo_b bigint;
    v_vinculo_encerrado bigint;
    v_atuacao bigint;
    v_criado timestamptz;
    v_atualizado timestamptz;
begin
    insert into public.rede_ensino (nome,sigla,unidade_federativa)
    values ('Rede fictícia docência','D'||left(txid_current()::text,6),'SP') returning id into v_rede;
    insert into public.escola (rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values (v_rede,'D'||txid_current()::text,'Escola fictícia docência','Rua Teste','Centro','Teste','01001000')
    returning id into v_escola;
    insert into public.escola (rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values (v_rede,'X'||txid_current()::text,'Outra escola fictícia docência','Rua Teste','Centro','Teste','01002000')
    returning id into v_outra_escola;
    insert into public.ano_letivo (rede_ensino_id,ano,situacao)
    values (v_rede,2097,'ativo') returning id into v_ano;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_escola,v_ano,'9º Docência',9,'manha') returning id into v_turma;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_outra_escola,v_ano,'9º Outra',9,'tarde') returning id into v_outra_turma;
    insert into public.componente_curricular (rede_ensino_id,codigo,nome,tipo)
    values (v_rede,'DOC-'||txid_current()::text,'Componente fictício docência','obrigatorio')
    returning id into v_componente;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_turma,v_componente,100) returning id into v_tc;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_outra_turma,v_componente,100) returning id into v_outra_tc;

    insert into public.pessoa (nome_completo,data_nascimento)
    values ('Professor fictício docência A',date '1980-01-01') returning id into v_pessoa_a;
    insert into public.profissional (id,registro_funcional)
    values (v_pessoa_a,'DOC-A-'||txid_current()::text) returning id into v_prof_a;
    insert into public.pessoa (nome_completo,data_nascimento)
    values ('Professor fictício docência B',date '1981-01-01') returning id into v_pessoa_b;
    insert into public.profissional (id,registro_funcional)
    values (v_pessoa_b,'DOC-B-'||txid_current()::text) returning id into v_prof_b;

    -- O tipo livre exige descrição; demais tipos não a aceitam.
    begin
        insert into public.vinculo_profissional
            (profissional_id,escola_id,tipo,data_inicio)
        values (v_prof_a,v_escola,'outro',date '2097-01-01');
        raise exception 'Falha: vínculo de tipo outro sem descrição foi aceito';
    exception when check_violation then null;
    end;

    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
    values (v_prof_a,v_escola,'VINC-'||txid_current()::text,'efetivo',date '2097-01-01')
    returning id into v_vinculo_a;
    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
    values (v_prof_b,v_escola,'VINC-B-'||txid_current()::text,'temporario',date '2097-01-01')
    returning id into v_vinculo_b;
    insert into public.vinculo_profissional
        (profissional_id,escola_id,numero_vinculo,tipo,descricao_outro_tipo,
         data_inicio,data_termino,situacao)
    values (v_prof_b,v_escola,'VINC-FIM-'||txid_current()::text,'outro','Contrato de teste',
            date '2097-01-01',date '2097-06-30','encerrado')
    returning id into v_vinculo_encerrado;

    -- O número de vínculo, quando informado, é único dentro da escola.
    begin
        insert into public.vinculo_profissional
            (profissional_id,escola_id,numero_vinculo,tipo,data_inicio)
        values (v_prof_b,v_escola,'VINC-'||txid_current()::text,'efetivo',date '2097-01-01');
        raise exception 'Falha: número de vínculo repetido na escola foi aceito';
    exception when unique_violation then null;
    end;

    -- Vínculo de uma escola não pode atuar em componente de outra.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_a,v_outra_tc,'titular',date '2097-02-01');
        raise exception 'Falha: atuação em outra escola foi aceita';
    exception when check_violation then null;
    end;

    -- Atuação precisa caber dentro do período do vínculo encerrado.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_encerrado,v_tc,'substituto',date '2097-06-01');
        raise exception 'Falha: atuação aberta fora do período do vínculo foi aceita';
    exception when check_violation then null;
    end;

    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio,data_termino)
    values (v_vinculo_a,v_tc,'titular',date '2097-02-01',date '2097-06-30')
    returning id into v_atuacao;

    -- Titulares não podem ter períodos sobrepostos, mesmo em dias de fronteira.
    begin
        insert into public.atuacao_docente
            (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
        values (v_vinculo_b,v_tc,'titular',date '2097-06-30');
        raise exception 'Falha: período sobreposto de titular foi aceito';
    exception when check_violation then null;
    end;

    -- Atuação de titular em período posterior e tutoria simultânea são válidas.
    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio)
    values (v_vinculo_b,v_tc,'titular',date '2097-07-01');
    insert into public.atuacao_docente
        (vinculo_profissional_id,turma_componente_curricular_id,funcao,data_inicio,data_termino)
    values (v_vinculo_a,v_tc,'tutor',date '2097-04-01',date '2097-05-01');

    -- Reduzir o vínculo abaixo do período docente ou trocar o profissional não apaga histórico.
    begin
        update public.vinculo_profissional
           set situacao='encerrado',data_termino=date '2097-06-29'
         where id=v_vinculo_a;
        raise exception 'Falha: vínculo incompatível com atuação existente foi aceito';
    exception when check_violation then null;
    end;
    begin
        update public.vinculo_profissional set profissional_id=v_prof_b where id=v_vinculo_a;
        raise exception 'Falha: profissional de vínculo histórico foi substituído';
    exception when check_violation then null;
    end;

    -- Auditoria mantém a criação original e renova a última alteração.
    select criado_em,atualizado_em into v_criado,v_atualizado
      from public.atuacao_docente where id=v_atuacao;
    update public.atuacao_docente
       set funcao='auxiliar',criado_em=timestamptz '2000-01-01 00:00:00+00'
     where id=v_atuacao;
    if not exists (
        select 1 from public.atuacao_docente
         where id=v_atuacao and criado_em=v_criado and atualizado_em>v_atualizado
    ) then
        raise exception 'Falha: auditoria da atuação docente inconsistente';
    end if;
end;
$$;

rollback;

select '12/12 cenários aprovados' as resultado,
       (select count(*) from public.pessoa where nome_completo like '%fictício docência%')
       as pessoas_ficticias_persistidas;
~~~

## 30. Consulta de inspeção do quarto bloco

**Arquivo executável:** [008_inspecionar_docencia.sql](../sql/tests/008_inspecionar_docencia.sql).

~~~sql
-- Inspeção de estrutura executada após as migrações 006 e 007.
select c.relname as tabela,
       (select count(*) from pg_attribute a where a.attrelid=c.oid and a.attnum>0 and not a.attisdropped) as colunas,
       c.relrowsecurity as rls_ativa,
       exists(select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as tem_pk,
       (select count(*) from pg_trigger t where t.tgrelid=c.oid and not t.tgisinternal) as qtd_triggers
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r'
  and c.relname in ('vinculo_profissional','atuacao_docente')
order by c.relname;
~~~

## 31. Quinto bloco: ambiente de aprendizagem e conteúdo pedagógico

O conteúdo pedagógico usa quatro relações: `ambiente_aprendizagem`, `modulo`,
`aula` e `material`. As colunas somam 35 atributos. O ambiente usa uma origem
exclusiva; nesta fase, o caminho de componente curricular tem FK ativa, e o
caminho de projeto aguarda a tabela `projeto_escolar`, que pertence ao bloco
posterior de projetos. Módulos são opcionais, aulas permanecem vinculadas ao
ambiente e materiais exigem um destino válido como arquivo ou link.

| Relação | Colunas | PK | RLS |
| :--- | ---: | :---: | :---: |
| `ambiente_aprendizagem` | 6 | Sim | Sim |
| `modulo` | 8 | Sim | Sim |
| `aula` | 10 | Sim | Sim |
| `material` | 11 | Sim | Sim |

As regras de publicação são conferidas no banco: conteúdo só pode ser
publicado com seus ancestrais publicados. A primeira data de publicação da aula
é preservada após arquivamento. A inspeção confirmou quatro relações, 35
atributos, PK e RLS ativa; os 11 cenários passaram e o `ROLLBACK` deixou zero
ambientes fictícios persistidos.

## 32. Decisões e alternativas do quinto bloco

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Duas FKs de origem com `CHECK` de origem exclusiva | Referência genérica com tipo e ID, ou duplicar tabelas por origem | Mantém FKs reais para cada origem e evita duplicar as estruturas pedagógicas. A FK de projeto será acrescentada quando existir a tabela referenciada. |
| Módulo opcional e aula sempre pertencente ao ambiente | Obrigar módulos ou ligar aula somente ao módulo | Permite aulas diretas em uma matéria e organização em módulos quando o professor desejar. A FK composta impede módulo de outro ambiente. |
| Guardar a primeira publicação da aula em `publicada_em` | Substituir a data em toda republicação ou apagar ao arquivar | Preserva o primeiro instante histórico sem acrescentar uma tabela de versões ao projeto. |
| Tabela única de materiais com tipo e destino mutuamente exclusivo | Tabelas separadas para arquivo e link | Os metadados são compartilhados; o `CHECK` garante que arquivo tenha nome e chave de armazenamento ou que link tenha URL, sem destinos conflitantes. |
| Triggers para publicação hierárquica e auditoria | Confiar exclusivamente na aplicação | SQL direto e outras rotinas também obedecem à regra; o acesso de cliente segue fechado enquanto a RLS não tiver políticas. |

## 33. Condições do ensaio de conteúdo

O ensaio cria duas turmas e suas associações na própria transação, sem depender
de registros prévios. Ele confere a origem exclusiva dos ambientes, a rejeição
de `NULL` nos destinos e a preservação de `publicada_em`. Os registros
fictícios são revertidos ao final.

## 34. Evidências visuais do quinto bloco

![Consulta pós-migração da estrutura de ambiente e conteúdo](../evidencias/supabase-005-execucao-conteudo-final.png)

*Figura 14. Consulta de confirmação pós-migração: quatro relações, 35 colunas no total e RLS ativa nas quatro.*

![Testes transacionais do conteúdo pedagógico](../evidencias/supabase-005-testes-conteudo-final.png)

*Figura 15. Onze verificações aprovadas; transação revertida e nenhum dado fictício persistido.*

![Inspeção das relações no catálogo PostgreSQL](../evidencias/supabase-005-verificacao-conteudo-final.png)

*Figura 16. Quatro relações com quantidade de colunas, chave primária e RLS confirmadas no catálogo.*

## 35. Migração 008: ambiente de aprendizagem e conteúdo

**Arquivo executável:** [202611250008_ambiente_conteudo.sql](../sql/migrations/202611250008_ambiente_conteudo.sql).

~~~sql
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
~~~

## 36. Testes físicos do quinto bloco

**Arquivo executável:** [009_ambiente_conteudo.sql](../sql/tests/009_ambiente_conteudo.sql).

~~~sql
-- Testes físicos para ambiente de aprendizagem, módulos, aulas e materiais.
-- Dados inteiramente fictícios; todos os inserts e updates são revertidos.

begin;

do $$
declare
    v_rede bigint;
    v_escola bigint;
    v_ano bigint;
    v_turma bigint;
    v_outra_turma bigint;
    v_componente bigint;
    v_tc bigint;
    v_outro_tc bigint;
    v_ambiente bigint;
    v_outro_ambiente bigint;
    v_modulo bigint;
    v_aula bigint;
    v_publicada_em timestamptz;
    v_arquivo bigint;
    v_material bigint;
begin
    insert into public.rede_ensino (nome,sigla,unidade_federativa)
    values ('Rede fictícia conteúdo','C'||left(txid_current()::text,6),'SP') returning id into v_rede;
    insert into public.escola (rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values (v_rede,'C'||txid_current()::text,'Escola fictícia conteúdo','Rua Teste','Centro','Teste','01001000')
    returning id into v_escola;
    insert into public.ano_letivo (rede_ensino_id,ano,situacao)
    values (v_rede,2098,'ativo') returning id into v_ano;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_escola,v_ano,'7º Conteúdo',7,'manha') returning id into v_turma;
    insert into public.turma (escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values (v_escola,v_ano,'8º Conteúdo',8,'tarde') returning id into v_outra_turma;
    insert into public.componente_curricular (rede_ensino_id,codigo,nome,tipo)
    values (v_rede,'CON-'||txid_current()::text,'Componente fictício conteúdo','obrigatorio')
    returning id into v_componente;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_turma,v_componente,100) returning id into v_tc;
    insert into public.turma_componente_curricular (turma_id,componente_curricular_id,carga_horaria)
    values (v_outra_turma,v_componente,100) returning id into v_outro_tc;

    insert into public.ambiente_aprendizagem (turma_componente_curricular_id,situacao)
    values (v_tc,'publicado') returning id into v_ambiente;
    insert into public.ambiente_aprendizagem (turma_componente_curricular_id,situacao)
    values (v_outro_tc,'rascunho') returning id into v_outro_ambiente;

    begin
        insert into public.ambiente_aprendizagem (turma_componente_curricular_id,situacao)
        values (v_tc,'publicado');
        raise exception 'Falha: ambiente duplicado para o mesmo componente foi aceito';
    exception when unique_violation then null;
    end;

    -- A origem deve ser exatamente uma: nem zero, nem duas.
    begin
        insert into public.ambiente_aprendizagem default values;
        raise exception 'Falha: ambiente sem origem foi aceito';
    exception when check_violation then null;
    end;
    begin
        insert into public.ambiente_aprendizagem (turma_componente_curricular_id,projeto_escolar_id)
        values (v_outro_tc,999999999);
        raise exception 'Falha: ambiente com duas origens foi aceito';
    exception when check_violation then null;
    end;

    -- Módulo e aula aceitam sequência positiva; aulas podem ser diretas no ambiente.
    insert into public.modulo (ambiente_aprendizagem_id,titulo,ordem,situacao)
    values (v_ambiente,'Módulo fictício',1,'publicado') returning id into v_modulo;
    insert into public.aula (ambiente_aprendizagem_id,titulo,ordem,situacao)
    values (v_ambiente,'Aula direta fictícia',1,'publicada') returning id into v_aula;
    select publicada_em into v_publicada_em from public.aula where id=v_aula;
    if v_publicada_em is null then raise exception 'Falha: publicação não registrou instante'; end if;
    update public.aula set situacao='arquivada',publicada_em=null where id=v_aula;
    if not exists(select 1 from public.aula where id=v_aula and publicada_em=v_publicada_em)
    then raise exception 'Falha: primeira publicação não foi preservada'; end if;

    -- A FK composta impede associação a módulo de outro ambiente.
    begin
        insert into public.aula (ambiente_aprendizagem_id,modulo_id,titulo,ordem)
        values (v_outro_ambiente,v_modulo,'Aula em ambiente divergente',1);
        raise exception 'Falha: aula foi associada ao módulo de outro ambiente';
    exception when foreign_key_violation then null;
    end;
    -- Não se publica aula em ambiente rascunho.
    begin
        insert into public.aula (ambiente_aprendizagem_id,titulo,ordem,situacao)
        values (v_outro_ambiente,'Aula sem ambiente publicado',1,'publicada');
        raise exception 'Falha: publicação sem ambiente publicado foi aceita';
    exception when check_violation then null;
    end;

    -- Links exigem URL; NULL não pode passar pelo CHECK.
    begin
        insert into public.material (aula_id,titulo,tipo,url_externa,ordem)
        values (v_aula,'Link sem destino','link',null,1);
        raise exception 'Falha: link sem URL foi aceito';
    exception when check_violation then null;
    end;
    begin
        insert into public.material (aula_id,titulo,tipo,nome_arquivo,caminho_armazenamento,ordem)
        values (v_aula,'Arquivo sem chave','arquivo','arquivo.pdf',null,1);
        raise exception 'Falha: arquivo sem chave foi aceito';
    exception when check_violation then null;
    end;
    insert into public.material (aula_id,titulo,tipo,nome_arquivo,caminho_armazenamento,ordem,situacao)
    values (v_aula,'Arquivo fictício','arquivo','arquivo.pdf','teste/arquivo.pdf',1,'rascunho')
    returning id into v_material;

    -- A publicação do material requer publicação de toda a cadeia de conteúdo.
    begin
        update public.material set situacao='publicado' where id=v_material;
        raise exception 'Falha: material foi publicado com aula arquivada';
    exception when check_violation then null;
    end;
end;
$$;

rollback;

select '11/11 verificações aprovadas; transação revertida' as resultado,
       (select count(*) from public.ambiente_aprendizagem e
         join public.turma_componente_curricular tc on tc.id=e.turma_componente_curricular_id
         join public.turma t on t.id=tc.turma_id
        where t.nome in ('7º Conteúdo','8º Conteúdo')) as ambientes_ficticios_persistidos;
~~~

## 37. Consulta de inspeção do quinto bloco

**Arquivo executável:** [010_inspecionar_conteudo.sql](../sql/tests/010_inspecionar_conteudo.sql).

~~~sql
-- Inspeção do bloco de conteúdo aplicada no Supabase.
select c.relname as tabela,
       (select count(*) from pg_attribute a where a.attrelid=c.oid and a.attnum>0 and not a.attisdropped) as colunas,
       c.relrowsecurity as rls_ativa,
       exists(select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as tem_pk,
       (select count(*) from pg_trigger t where t.tgrelid=c.oid and not t.tgisinternal) as qtd_triggers
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r'
  and c.relname in ('ambiente_aprendizagem','modulo','aula','material')
order by c.relname;
~~~

## 38. Sexto bloco: projetos escolares e participação

Foram criadas três relações: `projeto_escolar` (10 colunas),
`participacao_projeto` (8) e `atuacao_projeto` (8). A participação aponta
para a matrícula escolar, portanto alunos de anos diferentes podem integrar
o mesmo projeto. A atuação aponta para o vínculo profissional com a escola;
um profissional pode exercer função no projeto sem criar uma segunda conta.
A migração 009 também concluiu a FK de `ambiente_aprendizagem` para projeto.

| Relação | Colunas | PK | RLS |
| :--- | ---: | :---: | :---: |
| `projeto_escolar` | 10 | Sim | Sim |
| `participacao_projeto` | 8 | Sim | Sim |
| `atuacao_projeto` | 8 | Sim | Sim |

As migrações 009, 010, 011 e 012 foram aplicadas no SQL Editor sem erro.
Os testes transacionais passaram e retornaram zero projetos fictícios
persistidos após `ROLLBACK`.

## 39. Decisões e alternativas do sexto bloco

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Participação ligada à matrícula escolar | Ligar diretamente à pessoa ou à turma regular | A matrícula determina escola e ano de cada estudante, enquanto o projeto aceita participantes de turmas e anos diferentes. |
| Atuação ligada ao vínculo profissional | Criar conta separada ou ligar apenas à pessoa | O vínculo comprova a escola e seu período; a mesma conta pode acumular atribuições. |
| Função da equipe por período | Uma função fixa no projeto | Registra entrada e saída e permite mudança de liderança sem apagar o histórico. |
| Projeto com escola e ano letivo próprios | Derivar ambos de uma turma | Projetos não precisam corresponder a uma única turma. A validação confere que escola e ano pertencem à mesma rede. |
| Integridade por FKs, restrições e triggers | Validar somente na aplicação | Impede inconsistências também no SQL direto. As FKs conservam a referência, e triggers conferem escola, período, liderança e estados entre tabelas. |
| RLS ativa sem políticas de cliente neste estágio | Abrir acesso genérico | Mantém o acesso de clientes bloqueado até a matriz de permissões da etapa de segurança. |

## 40. Integridade dos projetos escolares

As três relações de projeto somam 26 colunas, com PK e RLS ativa em cada uma.
O ensaio inclui estudantes de anos escolares distintos no mesmo projeto.

Um projeto ativo não pode voltar a planejado com ambiente publicado, nem ter
seu período reduzido de modo que o dia corrente fique fora dele enquanto
permanece ativo. A migração 011 rejeita essas duas situações por trigger.
Os dados fictícios usados para conferir a regra foram revertidos.

A PK de `id` já determina `escola_id` e `ano_letivo_id`. Como nenhuma FK
dependia da unicidade composta dos três campos, a migração 012 remove esse
índice redundante.
   A PK e a unicidade do nome do projeto foram preservadas.

Os arquivos numerados preservam a ordem real de aplicação. A consulta final
de catálogo confirma os três triggers de `projeto_escolar`: auditoria,
integridade e proteção de estado.

## 41. Evidências visuais do sexto bloco

![Testes finais de projetos escolares](../evidencias/supabase-006-testes-projetos-final.png)

*Figura 17. Testes após a correção: execução aprovada e nenhum projeto fictício persistido.*

![Inspeção final das tabelas de projetos](../evidencias/supabase-006-verificacao-projetos-final.png)

*Figura 18. Consulta de catálogo após as três primeiras migrações, com colunas, PK, RLS e triggers.*

![Correção do índice redundante de projetos](../evidencias/supabase-006-correcao-indice-projetos.png)

*Figura 19. Migração 012 aplicada sem erro; remove somente a unicidade composta redundante.*

![Verificação do índice removido e das chaves preservadas](../evidencias/supabase-006-verificacao-indice-projetos.png)

*Figura 20. PK e unicidade do nome preservadas; índice redundante ausente.*

## 42. Migração 009: projetos, participantes e equipe

**Arquivo executável:** [202611250009_projetos_escolares.sql](../sql/migrations/202611250009_projetos_escolares.sql).

~~~sql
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
~~~

## 43. Migração 010: integridade entre projetos e demais relações

**Arquivo executável:** [202611250010_integridade_projetos.sql](../sql/migrations/202611250010_integridade_projetos.sql).

~~~sql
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
~~~

## 44. Migração 011: proteção do estado do projeto

**Arquivo executável:** [202611250011_protecao_estado_projetos.sql](../sql/migrations/202611250011_protecao_estado_projetos.sql).

~~~sql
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
~~~

## 45. Testes físicos do sexto bloco

**Arquivo executável:** [011_projetos_escolares.sql](../sql/tests/011_projetos_escolares.sql).

~~~sql
-- Testes físicos do bloco de projetos; nenhum dado fictício permanece.
begin;
do $$
declare
    r bigint; r2 bigint; e bigint; e2 bigint; a bigint; a2 bigint;
    p bigint; v bigint; v2 bigint; pr bigint; ap bigint; env bigint;
    al bigint; al2 bigint; al3 bigint; m bigint; m2 bigint; m3 bigint;
    t6 bigint; t9 bigint; pp bigint;
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia projetos','P'||left(txid_current()::text,6),'SP') returning id into r;
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Outra rede fictícia projetos','Q'||left(txid_current()::text,6),'SP') returning id into r2;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'P'||txid_current()::text,'Escola fictícia projetos','Rua Teste','Centro','Teste','01001000') returning id into e;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'Q'||txid_current()::text,'Outra escola fictícia projetos','Rua Teste','Centro','Teste','01002000') returning id into e2;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r,2026,'ativo') returning id into a;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r2,2026,'ativo') returning id into a2;
    begin
        insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
        values(e,a2,'Rede errada',date '2026-01-01',date '2026-12-31');
        raise exception 'Falha: redes incompatíveis aceitas';
    exception when check_violation then null; end;

    insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
    values(e,a,'Projeto fictício',date '2026-01-01',date '2026-12-31') returning id into pr;
    begin
        update public.projeto_escolar set situacao='ativo' where id=pr;
        raise exception 'Falha: projeto sem líder ativado';
    exception when check_violation then null; end;

    insert into public.pessoa(nome_completo,data_nascimento)
    values('Docente fictício projeto',date '1980-01-01') returning id into p;
    insert into public.profissional(id,registro_funcional)
    values(p,'PROJ-'||txid_current()::text);
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(p,e,'efetivo',date '2026-01-01') returning id into v;
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(p,e2,'efetivo',date '2026-01-01') returning id into v2;
    begin
        insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
        values(pr,v2,'responsavel',date '2026-01-01');
        raise exception 'Falha: líder de outra escola aceito';
    exception when check_violation then null; end;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(pr,v,'responsavel',date '2026-01-01') returning id into ap;
    update public.projeto_escolar set situacao='ativo' where id=pr;
    insert into public.ambiente_aprendizagem(projeto_escolar_id,situacao)
    values(pr,'publicado') returning id into env;
    begin
        update public.projeto_escolar set situacao='planejado' where id=pr;
        raise exception 'Falha: projeto com ambiente publicado voltou a planejado';
    exception when check_violation then null; end;
    begin
        update public.projeto_escolar set data_termino=current_date-1 where id=pr;
        raise exception 'Falha: período de projeto ativo excluiu a data corrente';
    exception when check_violation then null; end;
    update public.ambiente_aprendizagem set situacao='arquivado' where id=env;
    begin
        insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
        values(pr,v,'responsavel',date '2026-06-01');
        raise exception 'Falha: função sobreposta aceita';
    exception when check_violation then null; end;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(pr,v,'colaborador',date '2026-06-01');

    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 6º',date '2013-01-01') returning id into al;
    insert into public.aluno(id,codigo_aluno) values(al,'PROJ-A-'||txid_current()::text);
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 9º',date '2010-01-01') returning id into al2;
    insert into public.aluno(id,codigo_aluno) values(al2,'PROJ-B-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al,e,a,'PROJ-A-'||txid_current()::text,date '2026-01-01') returning id into m;
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al2,e2,a,'PROJ-B-'||txid_current()::text,date '2026-01-01') returning id into m2;
    begin
        insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
        values(pr,m2,date '2026-03-01');
        raise exception 'Falha: matrícula de outra escola aceita';
    exception when check_violation then null; end;
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(pr,m,date '2026-03-01') returning id into pp;
    -- O projeto aceita estudantes de anos escolares distintos na mesma escola.
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício projeto 9º na escola',date '2010-02-01') returning id into al3;
    insert into public.aluno(id,codigo_aluno) values(al3,'PROJ-C-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(al3,e,a,'PROJ-C-'||txid_current()::text,date '2026-01-01') returning id into m3;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno,situacao)
    values(e,a,'Projeto teste 6º',6,'manha','ativa') returning id into t6;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno,situacao)
    values(e,a,'Projeto teste 9º',9,'manha','ativa') returning id into t9;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(m,t6,e,a,date '2026-01-01');
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(m3,t9,e,a,date '2026-01-01');
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(pr,m3,date '2026-03-01');
    if (select count(distinct t.ano_escolar) from public.participacao_projeto x
        join public.enturmacao en on en.matricula_escolar_id=x.matricula_escolar_id
        join public.turma t on t.id=en.turma_id
        where x.projeto_escolar_id=pr)<>2 then
        raise exception 'Falha: participantes de séries diferentes não foram confirmados';
    end if;
    begin
        insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
        values(pr,m,date '2026-04-01');
        raise exception 'Falha: participação repetida aceita';
    exception when check_violation or unique_violation then null; end;
    begin
        update public.matricula_escolar set situacao='encerrada',data_saida=date '2026-08-01',
            motivo_encerramento='transferencia' where id=m;
        raise exception 'Falha: matrícula encerrou com participação ativa';
    exception when check_violation then null; end;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com participante ativo';
    exception when check_violation then null; end;
    begin
        delete from public.atuacao_projeto where id=ap;
        set constraints atuacao_projeto_lider_diferido_trg immediate;
        raise exception 'Falha: projeto ativo ficou sem líder';
    exception when check_violation then null; end;
    update public.participacao_projeto set situacao='encerrada',data_saida=date '2026-11-25' where id=pp;
    update public.participacao_projeto set situacao='encerrada',data_saida=date '2026-11-25'
     where projeto_escolar_id=pr and matricula_escolar_id=m3;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com atuação profissional aberta';
    exception when check_violation then null; end;
    update public.atuacao_projeto set data_termino=date '2026-11-25'
     where projeto_escolar_id=pr and data_termino is null;
    update public.ambiente_aprendizagem set situacao='publicado' where id=env;
    begin
        update public.projeto_escolar set situacao='encerrado' where id=pr;
        raise exception 'Falha: projeto encerrou com ambiente publicado';
    exception when check_violation then null; end;
    update public.ambiente_aprendizagem set situacao='arquivado' where id=env;
    update public.projeto_escolar set situacao='encerrado' where id=pr;
end; $$;
rollback;
select 'Cenários de projeto aprovados; transação revertida' as resultado,
       (select count(*) from public.projeto_escolar where nome='Projeto fictício') as projetos_ficticios_persistidos;
~~~

## 46. Consulta de inspeção do sexto bloco

**Arquivo executável:** [012_inspecionar_projetos.sql](../sql/tests/012_inspecionar_projetos.sql).

~~~sql
-- Inspeção pós-migrações 009, 010 e 011 executável no SQL Editor do Supabase.
select
    c.relname as tabela,
    (select count(*) from information_schema.columns i
      where i.table_schema='public' and i.table_name=c.relname) as colunas,
    exists (select 1 from pg_constraint p where p.conrelid=c.oid and p.contype='p') as pk,
    c.relrowsecurity as rls,
    (select count(*) from pg_trigger t
      where t.tgrelid=c.oid and not t.tgisinternal) as triggers
from pg_class c
join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public'
  and c.relname in ('projeto_escolar','participacao_projeto','atuacao_projeto')
order by c.relname;
~~~

## 47. Migração 012: remoção do índice redundante

**Arquivo executável:** [202611250012_remover_unicidade_contexto_projeto.sql](../sql/migrations/202611250012_remover_unicidade_contexto_projeto.sql).

~~~sql
-- EAD Estadual | migração 012: remove índice redundante de contexto de projeto.
-- A PK (id) já garante a unicidade; nenhuma FK referencia o trio.
begin;

alter table public.projeto_escolar
    drop constraint projeto_escolar_id_contexto_unico;

commit;
~~~

## 48. Conferência do índice de projeto

**Arquivo executável:** [013_inspecionar_indice_projetos.sql](../sql/tests/013_inspecionar_indice_projetos.sql).

~~~sql
-- Confirma que a migração 012 removeu apenas a unicidade redundante.
select
    exists (select 1 from pg_constraint
            where conrelid='public.projeto_escolar'::regclass
              and conname='projeto_escolar_pkey') as pk_preservada,
    exists (select 1 from pg_constraint
            where conrelid='public.projeto_escolar'::regclass
              and conname='projeto_escolar_nome_unico') as nome_unico_preservado,
    exists (select 1 from pg_constraint
            where conrelid='public.projeto_escolar'::regclass
              and conname='projeto_escolar_id_contexto_unico') as indice_redundante_presente;
~~~

## 49. Sétimo bloco: atividades, entregas e progresso

As migrações 013 e 014 criaram cinco tabelas e 43 colunas. A inspeção no
PostgreSQL confirmou a quantidade de colunas prevista em cada relação, PK e
RLS ativas. O projeto passou a 31 tabelas e 268 colunas no esquema `public`.
As sete funções do bloco estão presentes. O roteiro de 24 cenários terminou
sem erro com `ROLLBACK`; a consulta posterior retornou zero redes fictícias
persistidas.

| Relação | Colunas | PK | RLS | Triggers do usuário |
| :--- | ---: | :---: | :---: | ---: |
| `participacao_ambiente` | 5 | Sim | Sim | 1 |
| `atividade` | 12 | Sim | Sim | 2 |
| `entrega` | 11 | Sim | Sim | 3 |
| `anexo_entrega` | 7 | Sim | Sim | 2 |
| `progresso_aula` | 8 | Sim | Sim | 2 |

## 50. Decisões e alternativas do sétimo bloco

| Escolha | Alternativa considerada | Justificativa |
| :--- | :--- | :--- |
| Uma ponte `participacao_ambiente` com origem exclusiva | Repetir duas FKs opcionais em entrega e progresso | A ponte reúne os dois caminhos de aluno e evita duplicação das regras nas tabelas de eventos. |
| Atividade vinculada ao ambiente e opcionalmente à aula | Exigir aula para toda atividade | O professor pode criar uma tarefa geral da matéria ou do projeto. A FK composta impede associar aula de outro ambiente. |
| Uma entrega por atividade e aluno, com anexos em relação 1:N | Uma linha por tentativa ou lista de arquivos em uma coluna | Registra uma resposta por aluno e atividade e mantém os metadados de cada arquivo em 1FN. |
| Conteúdo obrigatório ao fim da transação | Exigir texto no primeiro `INSERT` | Permite resposta somente por arquivo, criando a entrega e depois o anexo na mesma transação. |
| Primeiro envio tardio condicionado à atividade; edições posteriores por reabertura | Liberar edição ilimitada após o prazo | Preserva o prazo e admite exceção individual documentada. |
| Progresso separado da frequência escolar | Usar conclusão da aula EAD como presença oficial | Leitura de conteúdo não comprova frequência em aula realizada. |

## 51. Validação de atividades e entregas

As regras impedem o retorno ao rascunho de uma atividade com entregas, a
inclusão tardia de anexo por uma atualização que não é o primeiro envio e um
percentual incoerente com a situação do progresso. As funções tratam
`INSERT`, `UPDATE` e `DELETE` antes de consultar as imagens da linha. O ensaio confere o nome
da restrição esperada nos casos rejeitados, para não contar uma falha diferente
como sucesso. O resultado da execução foi sucesso sem linhas retornadas; o
`ROLLBACK` removeu os registros fictícios. A consulta posterior retornou
`dados_teste_persistidos = 0`.

## 52. Migração 013: participação, atividades, entregas e progresso

**Arquivo executável:** [202611260013_atividades_entregas_progresso.sql](../sql/migrations/202611260013_atividades_entregas_progresso.sql).

~~~sql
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
~~~

## 53. Migração 014: regras de integridade

**Arquivo executável:** [202611260014_integridade_atividades.sql](../sql/migrations/202611260014_integridade_atividades.sql).

~~~sql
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
~~~

## 54. Testes transacionais do sétimo bloco

**Arquivo executável:** [014_atividades_entregas.sql](../sql/tests/014_atividades_entregas.sql).

~~~sql
-- Testes do bloco 013/014. Executar somente após as migrações.
-- Todas as linhas fictícias são revertidas ao final da transação.
begin;
do $$
declare
    r bigint; e bigint; ano bigint; t bigint; t2 bigint; cc bigint;
    tc bigint; tc2 bigint; amb bigint; amb2 bigint; aluno_id bigint;
    mat bigint; ent bigint; pa bigint; aula_id bigint; aula2 bigint;
    atv bigint; atv_tardia bigint; atv_proj bigint;
    entrega_id bigint; entrega_anexo bigint;
    anexo_id bigint; v_constr text; v_casos integer:=0;
    prof bigint; vinc bigint; proj bigint; pp bigint; amb_proj bigint; pa_proj bigint;
    v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
    v_fim date:=make_date(extract(year from current_date)::integer,12,31);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia atividades','A'||left(txid_current()::text,6),'SP') returning id into r;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(r,'A'||txid_current()::text,'Escola fictícia atividades','Rua Teste','Centro','Teste','01001000') returning id into e;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(r,extract(year from current_date)::integer,'ativo') returning id into ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(e,ano,'7º Atividades',7,'manha') returning id into t;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(e,ano,'8º Atividades',8,'tarde') returning id into t2;
    insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
    values(r,'ATV-'||txid_current()::text,'Componente fictício atividades','obrigatorio') returning id into cc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(t,cc,100) returning id into tc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(t2,cc,100) returning id into tc2;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(tc,'publicado') returning id into amb;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(tc2,'publicado') returning id into amb2;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(amb,'Aula fictícia',1,'publicada') returning id into aula_id;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(amb2,'Outra aula fictícia',1,'publicada') returning id into aula2;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício atividades',date '2013-01-01') returning id into aluno_id;
    insert into public.aluno(id,codigo_aluno)
    values(aluno_id,'ATV-'||txid_current()::text);
    insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(aluno_id,e,ano,'ATV-'||txid_current()::text,v_inicio) returning id into mat;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(mat,t,e,ano,v_inicio) returning id into ent;

    insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
    values(amb,ent) returning id into pa;
    v_casos:=v_casos+1;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
        values(amb2,ent);
        raise exception 'Falha: enturmação entrou em ambiente de outra turma';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_enturmacao_contexto' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Responsável fictício projeto',date '1980-01-01') returning id into prof;
    insert into public.profissional(id,registro_funcional)
    values(prof,'ATV-P-'||txid_current()::text);
    insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
    values(prof,e,'efetivo',v_inicio) returning id into vinc;
    insert into public.projeto_escolar(escola_id,ano_letivo_id,nome,data_inicio,data_termino)
    values(e,ano,'Projeto fictício atividades',v_inicio,v_fim) returning id into proj;
    insert into public.atuacao_projeto(projeto_escolar_id,vinculo_profissional_id,funcao,data_inicio)
    values(proj,vinc,'responsavel',v_inicio);
    update public.projeto_escolar set situacao='ativo' where id=proj;
    insert into public.participacao_projeto(projeto_escolar_id,matricula_escolar_id,data_entrada)
    values(proj,mat,v_inicio) returning id into pp;
    insert into public.ambiente_aprendizagem(projeto_escolar_id,situacao)
    values(proj,'publicado') returning id into amb_proj;
    insert into public.participacao_ambiente(ambiente_aprendizagem_id,participacao_projeto_id)
    values(amb_proj,pp) returning id into pa_proj;
    v_casos:=v_casos+1;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,participacao_projeto_id)
        values(amb,pp);
        raise exception 'Falha: participação de projeto entrou em ambiente regular';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_projeto_contexto' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        insert into public.participacao_ambiente(ambiente_aprendizagem_id,enturmacao_id)
        values(amb,ent);
        raise exception 'Falha: participação regular duplicada';
    exception when unique_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'participacao_ambiente_enturmacao_unica' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        insert into public.atividade(ambiente_aprendizagem_id,aula_id,titulo,prazo_entrega,situacao)
        values(amb,aula2,'Aula incompatível',now()+interval '1 day','publicada');
        raise exception 'Falha: atividade vinculada à aula de outro ambiente';
    exception when foreign_key_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_aula_mesmo_ambiente_fk' then raise; end if;
        v_casos:=v_casos+1;
    end;

    insert into public.atividade(ambiente_aprendizagem_id,aula_id,titulo,prazo_entrega,
                                 avaliativa,valor_maximo,situacao)
    values(amb,aula_id,'Atividade fictícia',now()+interval '1 day',true,10,'publicada')
    returning id into atv;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv,pa,'Resposta fictícia') returning id into entrega_id;
    v_casos:=v_casos+1;
    begin
        insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
        values(atv,pa,'Outra resposta');
        raise exception 'Falha: entrega duplicada aceita';
    exception when unique_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_unica_por_atividade_participacao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.atividade set situacao='rascunho' where id=atv;
        raise exception 'Falha: atividade com entrega voltou a rascunho';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_com_entregas_nao_rascunho' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.atividade set prazo_entrega=now()+interval '2 days' where id=atv;
        raise exception 'Falha: prazo mudou após entrega';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'atividade_regras_historicas' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.aula set situacao='arquivada' where id=aula_id;
        raise exception 'Falha: aula arquivada com atividade publicada';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'aula_atividade_publicada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.ambiente_aprendizagem set situacao='arquivado' where id=amb;
        raise exception 'Falha: ambiente arquivado com atividade publicada';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'ambiente_atividade_publicada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.entrega set nota=11 where id=entrega_id;
        raise exception 'Falha: nota acima do máximo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_nota_compativel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    update public.entrega set nota=8.5,situacao_correcao='corrigida' where id=entrega_id;
    v_casos:=v_casos+1;
    begin
        update public.entrega set primeiro_envio_em=now()+interval '1 hour' where id=entrega_id;
        raise exception 'Falha: primeiro envio alterado';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_origem_envio_imutaveis' then raise; end if;
        v_casos:=v_casos+1;
    end;

    insert into public.atividade(ambiente_aprendizagem_id,titulo,prazo_entrega,situacao)
    values(amb_proj,'Atividade fictícia projeto',now()+interval '1 day','publicada')
    returning id into atv_proj;
    begin
        insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
        values(atv_proj,pa_proj,null);
        set constraints entrega_conteudo_diferido_trg immediate;
        raise exception 'Falha: entrega sem texto nem anexo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_exige_conteudo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv_proj,pa_proj,'Resposta fictícia do projeto');
    v_casos:=v_casos+1;

    insert into public.atividade(ambiente_aprendizagem_id,titulo,prazo_entrega,
                                 aceita_atraso,situacao)
    values(amb,'Arquivo tardio fictício',now()-interval '1 day',true,'publicada')
    returning id into atv_tardia;
    insert into public.entrega(atividade_id,participacao_ambiente_id,texto)
    values(atv_tardia,pa,null) returning id into entrega_anexo;
    insert into public.anexo_entrega(entrega_id,nome_arquivo,tipo_mime,tamanho_bytes,caminho_armazenamento)
    values(entrega_anexo,'foto.jpg','image/jpeg',100,'ficticio/foto.jpg') returning id into anexo_id;
    v_casos:=v_casos+1;
    set constraints entrega_conteudo_diferido_trg immediate;
    set constraints entrega_conteudo_diferido_trg deferred;
    begin
        delete from public.anexo_entrega where id=anexo_id;
        set constraints anexo_entrega_conteudo_diferido_trg immediate;
        raise exception 'Falha: último anexo removido da entrega sem texto';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_exige_conteudo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.entrega set texto='Edição sem reabertura' where id=entrega_anexo;
        raise exception 'Falha: edição após prazo aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'entrega_edicao_texto_no_prazo' then raise; end if;
        v_casos:=v_casos+1;
    end;
    update public.entrega set reaberta_ate=now()+interval '1 day' where id=entrega_anexo;
    update public.entrega set texto='Edição reaberta' where id=entrega_anexo;
    v_casos:=v_casos+1;
    begin
        insert into public.progresso_aula(aula_id,participacao_ambiente_id,situacao,percentual)
        values(aula_id,pa,'concluida',null);
        raise exception 'Falha: conclusão sem datas/percentual aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'progresso_aula_datas_coerentes' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.progresso_aula(aula_id,participacao_ambiente_id,
                                      situacao,percentual,iniciada_em,concluida_em)
    values(aula_id,pa,'concluida',100,now()-interval '1 hour',now());
    v_casos:=v_casos+1;
    begin
        insert into public.progresso_aula(aula_id,participacao_ambiente_id)
        values(aula2,pa);
        raise exception 'Falha: progresso em outro ambiente aceito';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'progresso_aula_mesmo_ambiente' then raise; end if;
        v_casos:=v_casos+1;
    end;
    if v_casos<>24 then
        raise exception 'Contagem inesperada de cenários: %',v_casos;
    end if;
    raise notice '% cenários de atividades preparados',v_casos;
end; $$;
rollback;
select '' as margem,
       '24/24 cenários de atividades aprovados; transação revertida' as resultado;
~~~

## 55. Inspeção das cinco tabelas

**Arquivo executável:** [015_inspecionar_atividades.sql](../sql/tests/015_inspecionar_atividades.sql).

~~~sql
-- Inspeção somente leitura das cinco tabelas do bloco 013.
with alvo(nome) as (
    values ('participacao_ambiente'),('atividade'),('entrega'),
           ('anexo_entrega'),('progresso_aula')
)
select a.nome,
       (select count(*) from information_schema.columns c
         where c.table_schema='public' and c.table_name=a.nome) as colunas,
       exists(select 1 from pg_constraint k
               where k.conrelid=t.oid and k.contype='p') as pk,
       coalesce(t.relrowsecurity,false) as rls,
       (select count(*) from pg_trigger g
         where g.tgrelid=t.oid and not g.tgisinternal) as triggers_usuario
  from alvo a
  left join pg_class t on t.oid=to_regclass('public.'||a.nome)
 order by a.nome;
~~~

## 56. Totais e persistência dos dados fictícios

**Arquivo executável:** [016_resumo_atividades.sql](../sql/tests/016_resumo_atividades.sql).

~~~sql
-- Totais do projeto e prova de que o ROLLBACK removeu os dados fictícios.
select
 (select count(*) from information_schema.tables
   where table_schema='public' and table_type='BASE TABLE') as tabelas_publicas,
 (select count(*) from information_schema.columns c
   join information_schema.tables t
     on t.table_schema=c.table_schema and t.table_name=c.table_name
   where c.table_schema='public' and t.table_type='BASE TABLE') as colunas_publicas,
 (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='ead_internal' and p.proname in (
     'validar_participacao_ambiente','validar_atividade','validar_entrega',
     'validar_anexo_entrega','exigir_conteudo_entrega','validar_progresso_aula',
     'proteger_pais_atividades')) as funcoes_bloco,
 (select count(*) from public.rede_ensino
   where nome='Rede fictícia atividades') as dados_teste_persistidos;
~~~

## 57. Enturmação histórica e autorização

A migração 015 protege períodos de enturmação contra sobreposição para a
mesma matrícula. A regra fecha uma lacuna do índice parcial de enturmação
ativa: dois períodos encerrados também poderiam se cruzar. A alternativa de
uma restrição de exclusão exigiria a extensão `btree_gist`; foi mantido um
trigger com trava transacional, coerente com as demais regras do projeto.
Um ensaio inicial de três cenários e o roteiro ampliado de **seis cenários**
passaram com `ROLLBACK`.

As migrações 018 e 019 criaram as cinco relações de conta, papel, permissão,
permissão do papel e atribuição do papel. A inspeção no PostgreSQL confirmou
**5 tabelas, 39 colunas e RLS ativa nas cinco**; a migração de integridade
acrescentou **8 funções e 20 triggers**. O papel da rede possui
`rede_ensino_id`: a rede proprietária é explícita, evitando conceder uma
função central em escolas de outra rede. A alternativa de presumir uma rede
única no banco não corresponde ao modelo multi escola e multi rede.

O ensaio transacional de **13 casos** passou e foi revertido. Ele não criou
usuário no Supabase Auth; a verificação integrada com uma conta real ainda é
necessária para confirmar o fluxo completo de RLS e autorização.

## 58. Migração 015: períodos sem sobreposição

**Arquivo executável:** [202611260015_enturmacao_sem_sobreposicao.sql](../sql/migrations/202611260015_enturmacao_sem_sobreposicao.sql).

~~~sql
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
~~~

## 58A. Ensaio temporal de seis cenários

**Arquivo executável:** [025_testes_enturmacao_temporal.sql](../sql/tests/025_testes_enturmacao_temporal.sql).

~~~sql
-- Executar depois da migração 015; tudo será revertido.
begin;
do $$
declare v_rede bigint; v_escola bigint; v_ano bigint; v_aluno bigint;
        v_matricula bigint; v_turma_a bigint; v_turma_b bigint;
        v_primeira bigint; v_segunda bigint; v_casos integer:=0; v_constr text;
        v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
        v_fim date:=make_date(extract(year from current_date)::integer,12,31);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia enturmação','ET'||txid_current()::text,'SP')
    returning id into v_rede;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(v_rede,'E'||txid_current()::text,'Escola fictícia enturmação',
           'Rua Teste','Centro','Teste','01001000') returning id into v_escola;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(v_rede,extract(year from current_date)::integer,'ativo')
    returning id into v_ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º A Temporal',7,'manha') returning id into v_turma_a;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º B Temporal',7,'tarde') returning id into v_turma_b;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício temporal',date '2012-01-01') returning id into v_aluno;
    insert into public.aluno(id,codigo_aluno)
    values(v_aluno,'ET'||txid_current()::text);
    insert into public.matricula_escolar(
        aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(v_aluno,v_escola,v_ano,'ET'||txid_current()::text,v_inicio)
    returning id into v_matricula;

    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,data_termino,situacao)
    values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio,v_inicio+89,'encerrada')
    returning id into v_primeira;
    v_casos:=v_casos+1;
    begin
        insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
            ano_letivo_id,data_inicio,data_termino,situacao)
        values(v_matricula,v_turma_b,v_escola,v_ano,v_inicio+89,v_inicio+150,'encerrada');
        raise exception 'Falha: interseção na data final foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,data_termino,situacao)
    values(v_matricula,v_turma_b,v_escola,v_ano,v_inicio+90,v_inicio+180,'encerrada')
    returning id into v_segunda;
    v_casos:=v_casos+1;
    begin
        insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
            ano_letivo_id,data_inicio,data_termino,situacao)
        values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio+160,v_inicio+220,'encerrada');
        raise exception 'Falha: sobreposição histórica foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,
        ano_letivo_id,data_inicio,situacao)
    values(v_matricula,v_turma_a,v_escola,v_ano,v_inicio+181,'ativa');
    v_casos:=v_casos+1;
    begin
        update public.enturmacao set data_termino=v_inicio+90 where id=v_primeira;
        raise exception 'Falha: ampliação retroativa sobreposta foi aceita';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'enturmacao_periodos_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    if v_casos<>6 then raise exception 'Cobertura incompleta: %/6',v_casos; end if;
    raise notice '%/6 verificações temporais aprovadas',v_casos;
end; $$;
rollback;
select '' as margem,
       '6/6 verificações temporais aprovadas; transação revertida' as resultado;
~~~

## 59. Migração 018: contas, papéis e permissões

**Arquivo executável:** [202611260018_contas_papeis_permissoes.sql](../sql/migrations/202611260018_contas_papeis_permissoes.sql).

~~~sql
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
~~~

## 60. Migração 019: integridade das atribuições

**Arquivo executável:** [202611260019_integridade_contas_papeis.sql](../sql/migrations/202611260019_integridade_contas_papeis.sql).

~~~sql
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
~~~

## 61. Ensaio transacional de autorização

**Arquivo executável:** [020_testes_contas_papeis.sql](../sql/tests/020_testes_contas_papeis.sql).

~~~sql
-- Executar após 018 e 019. Todos os dados fictícios são revertidos.
-- Não cria usuários do Supabase Auth. Atribuições com conta real exigem ensaio separado.
begin;
do $$
declare
    v_rede bigint; v_outra_rede bigint; v_escola bigint;
    v_papel_rede bigint; v_papel_escola bigint;
    v_permitida bigint; v_restrita bigint; v_pessoa bigint; v_casos integer:=0;
    v_erro text;
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia acesso','AC'||txid_current()::text,'SP') returning id into v_rede;
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Outra rede fictícia acesso','AD'||txid_current()::text,'SP')
    returning id into v_outra_rede;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(v_rede,'A'||txid_current()::text,'Escola fictícia acesso','Rua Teste','Centro','Teste','01001000')
    returning id into v_escola;

    insert into public.papel(nome,origem,rede_ensino_id,escopo,publico)
    values('Gestor central fictício','rede',v_rede,'rede','profissional') returning id into v_papel_rede;
    v_casos:=v_casos+1;
    insert into public.papel(nome,origem,rede_ensino_id,escopo,publico)
    values('Gestor central fictício','rede',v_outra_rede,'rede','profissional');
    v_casos:=v_casos+1;
    begin
        insert into public.papel(nome,origem,escopo,publico)
        values('Sem rede','rede','rede','profissional');
        raise exception 'Falha: papel central sem rede foi aceito';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'papel_origem_escopo_check' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.papel(nome,origem,escola_criadora_id,escopo,publico)
    values('Líder local fictício','escola',v_escola,'escola','profissional')
    returning id into v_papel_escola;
    v_casos:=v_casos+1;

    begin
        insert into public.papel(nome,origem,escola_criadora_id,escopo,publico)
        values('Papel proibido','escola',v_escola,'rede','profissional');
        raise exception 'Falha: papel escolar recebeu escopo de rede';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'papel_origem_escopo_check' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        insert into public.papel(nome,origem,escola_criadora_id,escopo,publico)
        values('líder local fictício','escola',v_escola,'escola','profissional');
        raise exception 'Falha: nome escolar duplicado foi aceito';
    exception when unique_violation then v_casos:=v_casos+1;
    end;

    insert into public.permissao(codigo,descricao,categoria,concessivel_escola)
    values('teste.acesso_local_'||txid_current()::text,'Permissão fictícia local','teste',true)
    returning id into v_permitida;
    insert into public.permissao(codigo,descricao,categoria)
    values('teste.acesso_central_'||txid_current()::text,'Permissão fictícia central','teste')
    returning id into v_restrita;

    begin
        insert into public.papel_permissao(papel_id,permissao_id,data_inicio)
        values(v_papel_escola,v_restrita,date '2026-01-01');
        raise exception 'Falha: permissão central foi concedida à escola';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'papel_permissao_escola_autorizada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.papel_permissao(papel_id,permissao_id,data_inicio,data_termino)
    values(v_papel_escola,v_permitida,date '2026-01-01',date '2026-06-30');
    v_casos:=v_casos+1;
    begin
        insert into public.papel_permissao(papel_id,permissao_id,data_inicio)
        values(v_papel_escola,v_permitida,date '2026-06-30');
        raise exception 'Falha: período sobreposto foi aceito';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'papel_permissao_sem_sobreposicao' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.papel_permissao(papel_id,permissao_id,data_inicio)
    values(v_papel_escola,v_permitida,date '2026-07-01');
    v_casos:=v_casos+1;
    begin
        update public.permissao set concessivel_escola=false where id=v_permitida;
        raise exception 'Falha: permissão escolar usada foi reclassificada';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'permissao_concessao_escolar_estavel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    begin
        update public.papel set escopo='projeto' where id=v_papel_escola;
        raise exception 'Falha: contexto de papel usado foi alterado';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'papel_contexto_imutavel' then raise; end if;
        v_casos:=v_casos+1;
    end;

    insert into public.pessoa(nome_completo,data_nascimento)
    values('Responsável fictício sem perfil acadêmico',date '1980-01-01')
    returning id into v_pessoa;
    insert into public.responsavel(id) values(v_pessoa);
    begin
        insert into public.conta_acesso(id,pessoa_id)
        values('00000000-0000-0000-0000-000000000001'::uuid,v_pessoa);
        raise exception 'Falha: responsável isolado recebeu conta';
    exception when check_violation then
        get stacked diagnostics v_erro=constraint_name;
        if v_erro<>'conta_acesso_perfil_elegivel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    if v_casos<>13 then raise exception 'Cobertura incompleta: %/13',v_casos; end if;
    raise notice '%/13 verificações aprovadas; transação será revertida',v_casos;
end; $$;
rollback;
select '' as margem,
       '13/13 verificações de catálogo aprovadas; transação revertida' as resultado;
~~~

## 62. Frequência escolar e resumo operacional

As migrações 021 a 024 criaram `aula_realizada`, `frequencia_aluno` e
`alteracao_frequencia`, suas validações, a função controlada
`registrar_frequencia` e a visão interna
`resumo_frequencia_componente`. A inspeção confirmou **39 tabelas públicas
no projeto**, **23 colunas** nessas três relações, RLS nas três, **9 triggers**
de frequência e **1 visão**. O ensaio de **10 casos** passou com `ROLLBACK`;
a consulta posterior encontrou zero frequências fictícias persistidas.

O registro de falta justificada exige data de justificativa e conta como
presença no percentual parcial. A cobertura de aulas lançadas é informada
separadamente; sem lançamento, o percentual é `NULL`, e todas as faltas
lançadas produzem **0%**. O resumo é operacional e não altera o resultado
anual já fechado. Uma atividade EAD concluída não equivale à presença em
aula realizada.

A função pública pode ser executada por `authenticated`, mas exige conta
ativa e permissão vigente no escopo da escola ou rede. O perfil `anon`
não tem `EXECUTE`. Na auditoria inicial, antes do ensaio da seção 80, havia
**zero usuários Auth** e **zero papéis atribuídos**. Naquela etapa, as regras
estruturais e os cálculos foram testados no PostgreSQL sem conta de ensaio.
As políticas completas de acesso do cliente ainda precisam de ensaio próprio.
Os testes de integridade usam dados fictícios e uma flag interna apenas na
transação administrativa revertida.

## 63. Migração 021: relações de frequência

**Arquivo executável:** [202611260021_frequencia_escolar.sql](../sql/migrations/202611260021_frequencia_escolar.sql).

~~~sql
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
~~~

## 64. Migração 022: integridade da frequência

**Arquivo executável:** [202611260022_integridade_frequencia.sql](../sql/migrations/202611260022_integridade_frequencia.sql).

~~~sql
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
~~~

## 65. Migração 023: registro controlado

**Arquivo executável:** [202611260023_registrar_frequencia.sql](../sql/migrations/202611260023_registrar_frequencia.sql).

~~~sql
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
~~~

## 66. Migração 024: resumo operacional

**Arquivo executável:** [202611260024_resumo_frequencia.sql](../sql/migrations/202611260024_resumo_frequencia.sql).

~~~sql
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
~~~

## 67. Ensaio transacional de frequência

**Arquivo executável:** [026_testes_frequencia_estrutural.sql](../sql/tests/026_testes_frequencia_estrutural.sql).

~~~sql
-- Integridade e cálculo sem usuário Auth de teste.
-- A flag interna só é usada neste ensaio administrativo, dentro do ROLLBACK.
begin;
do $$
declare v_rede bigint; v_escola bigint; v_ano bigint; v_turma bigint;
        v_turma_outra bigint; v_componente bigint; v_tc bigint; v_tc_outra bigint;
        v_amb bigint; v_amb_outro bigint; v_aula bigint; v_aula_outra bigint;
        v_aluno bigint; v_matricula bigint; v_enturmacao bigint;
        v_ar bigint; v_ar_sem_lancamento bigint; v_ar_prevista bigint;
        v_casos integer:=0; v_constr text; v_cobertura numeric; v_percentual numeric;
        v_inicio date:=make_date(extract(year from current_date)::integer,1,1);
begin
    insert into public.rede_ensino(nome,sigla,unidade_federativa)
    values('Rede fictícia frequência','FR'||txid_current()::text,'SP')
    returning id into v_rede;
    insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
    values(v_rede,'F'||txid_current()::text,'Escola fictícia frequência',
           'Rua Teste','Centro','Teste','01001000') returning id into v_escola;
    insert into public.ano_letivo(rede_ensino_id,ano,situacao)
    values(v_rede,extract(year from current_date)::integer,'ativo')
    returning id into v_ano;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'7º Frequência',7,'manha') returning id into v_turma;
    insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
    values(v_escola,v_ano,'8º Frequência',8,'tarde') returning id into v_turma_outra;
    insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
    values(v_rede,'FR'||txid_current()::text,'Matemática fictícia frequência','obrigatorio')
    returning id into v_componente;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(v_turma,v_componente,100) returning id into v_tc;
    insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
    values(v_turma_outra,v_componente,100) returning id into v_tc_outra;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(v_tc,'publicado') returning id into v_amb;
    insert into public.ambiente_aprendizagem(turma_componente_curricular_id,situacao)
    values(v_tc_outra,'publicado') returning id into v_amb_outro;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(v_amb,'Aula fictícia frequência',1,'publicada') returning id into v_aula;
    insert into public.aula(ambiente_aprendizagem_id,titulo,ordem,situacao)
    values(v_amb_outro,'Aula de outra turma',1,'publicada') returning id into v_aula_outra;
    insert into public.pessoa(nome_completo,data_nascimento)
    values('Aluno fictício frequência',date '2012-01-01') returning id into v_aluno;
    insert into public.aluno(id,codigo_aluno) values(v_aluno,'FR'||txid_current()::text);
    insert into public.matricula_escolar(
        aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
    values(v_aluno,v_escola,v_ano,'FR'||txid_current()::text,v_inicio)
    returning id into v_matricula;
    insert into public.enturmacao(
        matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
    values(v_matricula,v_turma,v_escola,v_ano,v_inicio)
    returning id into v_enturmacao;

    insert into public.aula_realizada(turma_componente_curricular_id,aula_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_aula,v_inicio+30,time '08:00',50,'realizada')
    returning id into v_ar;
    v_casos:=v_casos+1;
    begin
        insert into public.aula_realizada(turma_componente_curricular_id,aula_id,
            data_aula,hora_inicio,duracao_minutos,situacao)
        values(v_tc,v_aula_outra,v_inicio+30,time '09:00',50,'realizada');
        raise exception 'Falha: conteúdo de outra turma aceito';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'aula_realizada_mesmo_componente' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.aula_realizada(turma_componente_curricular_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_inicio+31,time '08:00',100,'realizada')
    returning id into v_ar_sem_lancamento;
    v_casos:=v_casos+1;
    insert into public.aula_realizada(turma_componente_curricular_id,
        data_aula,hora_inicio,duracao_minutos,situacao)
    values(v_tc,v_inicio+32,time '08:00',50,'prevista')
    returning id into v_ar_prevista;
    v_casos:=v_casos+1;

    select cobertura_aulas_percentual,frequencia_lancada_percentual
      into v_cobertura,v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_cobertura<>0 or v_percentual is not null then
        raise exception 'Falha: ausência de lançamentos deve ter cobertura 0 e frequência NULL';
    end if;
    v_casos:=v_casos+1;
    perform set_config('ead.frequencia_operacao','controlada',true);
    begin
        insert into public.frequencia_aluno(aula_realizada_id,enturmacao_id,situacao)
        values(v_ar_prevista,v_enturmacao,'presente');
        raise exception 'Falha: ocorrência prevista recebeu presença';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'frequencia_aluno_aula_realizada' then raise; end if;
        v_casos:=v_casos+1;
    end;
    insert into public.frequencia_aluno(aula_realizada_id,enturmacao_id,situacao)
    values(v_ar,v_enturmacao,'falta');
    v_casos:=v_casos+1;
    select cobertura_aulas_percentual,frequencia_lancada_percentual
      into v_cobertura,v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_cobertura<>50 or v_percentual<>0 then
        raise exception 'Falha: uma falta em duas aulas deve gerar cobertura 50%% e frequência 0%%';
    end if;
    v_casos:=v_casos+1;
    update public.frequencia_aluno
       set situacao='falta_justificada',justificada_em=clock_timestamp()
     where aula_realizada_id=v_ar and enturmacao_id=v_enturmacao;
    select frequencia_lancada_percentual into v_percentual
      from ead_internal.resumo_frequencia_componente
     where matricula_escolar_id=v_matricula
       and componente_curricular_id=v_componente;
    if v_percentual<>100 then
        raise exception 'Falha: falta justificada deve contar como presença';
    end if;
    v_casos:=v_casos+1;
    begin
        update public.enturmacao set data_inicio=v_inicio+31
         where id=v_enturmacao;
        raise exception 'Falha: período passou a excluir a frequência existente';
    exception when check_violation then
        get stacked diagnostics v_constr=constraint_name;
        if v_constr<>'frequencia_enturmacao_periodo_estavel' then raise; end if;
        v_casos:=v_casos+1;
    end;
    perform set_config('ead.frequencia_operacao','',true);
    if v_casos<>10 then raise exception 'Cobertura incompleta: %/10',v_casos; end if;
    raise notice '%/10 verificações de estrutura e cálculo aprovadas',v_casos;
end; $$;
rollback;
select '' as margem,
       '10/10 verificações de estrutura e cálculo aprovadas; transação revertida' as resultado;
~~~

## 68. Inspeção final do esquema

**Arquivo executável:** [027_inspecionar_frequencia.sql](../sql/tests/027_inspecionar_frequencia.sql).

~~~sql
-- Consulta de inspeção executada após as migrações do bloco de frequência.
select
  (select count(*) from information_schema.tables
    where table_schema='public' and table_type='BASE TABLE') as tabelas_publicas,
  (select count(*) from information_schema.columns
    where table_schema='public' and table_name in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia')) as colunas_frequencia,
  (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia')
      and c.relrowsecurity) as tabelas_frequencia_com_rls,
  (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and not t.tgisinternal
      and t.tgname in
      ('aula_realizada_validar','frequencia_aluno_validar',
       'alteracao_frequencia_imutavel','enturmacao_proteger_frequencia',
       'aula_proteger_frequencia','ambiente_proteger_frequencia',
       'componente_turma_proteger_frequencia',
       'frequencia_aluno_operacao_controlada',
       'alteracao_frequencia_operacao_controlada')) as gatilhos_frequencia,
  (select count(*) from pg_views where schemaname='ead_internal'
    and viewname='resumo_frequencia_componente') as visoes_frequencia,
  (select count(*) from public.frequencia_aluno) as frequencias_persistidas;
~~~

## 69. Auditoria de execução da rotina

**Arquivo executável:** [028_auditar_acesso_frequencia.sql](../sql/tests/028_auditar_acesso_frequencia.sql).

~~~sql
-- Consulta de auditoria sem dados pessoais.
select
  has_function_privilege('anon',
    'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
    as anon_pode_executar,
  has_function_privilege('authenticated',
    'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
    as autenticado_pode_executar,
  (select count(*) from auth.users) as usuarios_auth_existentes,
  (select count(*) from public.atribuicao_papel) as papeis_atribuidos,
  (select count(*) from public.permissao
    where codigo='frequencia.registrar') as permissao_frequencia;
~~~

## 70. Privilégios SQL de cliente

A documentação do Supabase esclarece que RLS e privilégios SQL são camadas
separadas. A auditoria do projeto revelou `TRUNCATE` concedido a `anon`
e `authenticated` em **39/39 tabelas**, apesar de ambos terem zero
concessões de `SELECT` e `INSERT`. Como `TRUNCATE` não é filtrado por
RLS, a migração 025 revogou os privilégios diretos nas tabelas e sequências
`public`. A auditoria posterior retornou **0/39** para `TRUNCATE` nos
dois perfis. A função `registrar_frequencia` continuou executável por
`authenticated` e negada a `anon`. O papel administrativo
`service_role` não foi incluído na revogação.

A inspeção de `pg_default_acl` encontrou as mesmas quatro concessões
automáticas para tabelas futuras criadas por `postgres`. A migração 026
retirou o padrão de `anon` e `authenticated` para tabelas e sequências.
Nova inspeção mostrou somente `service_role` entre os três perfis
consultados. Isso evita que a próxima tabela recupere `TRUNCATE`.

As futuras políticas RLS deverão vir acompanhadas somente das concessões
específicas necessárias por operação. No estado atual, não existe leitura
direta de tabelas pelos clientes. Essa escolha mantém a base fechada enquanto
o ensaio integrado de autorização é preparado. [Fonte: documentação oficial
do Supabase sobre RLS](https://supabase.com/docs/guides/database/postgres/row-level-security).

## 71. Migração 025: revogação dos privilégios diretos

**Arquivo executável:** [202611260025_restringir_privilegios_cliente.sql](../sql/migrations/202611260025_restringir_privilegios_cliente.sql).

~~~sql
-- RLS não se aplica a TRUNCATE. Restringe o acesso SQL direto dos clientes.
-- As operações do cliente serão concedidas de forma específica com políticas.
begin;

revoke all privileges on all tables in schema public from anon,authenticated;
revoke all privileges on all sequences in schema public from anon,authenticated;

commit;
~~~

## 72. Conferência dos privilégios de cliente

**Arquivo executável:** [029_auditar_privilegios_cliente.sql](../sql/tests/029_auditar_privilegios_cliente.sql).

~~~sql
-- Antes da correção: ambos os perfis possuíam TRUNCATE nas 39 tabelas.
-- Depois da correção: as quatro primeiras contagens são zero.
select
  count(*) filter(where has_table_privilege('anon',c.oid,'TRUNCATE'))
    as anon_truncate,
  count(*) filter(where has_table_privilege('authenticated',c.oid,'TRUNCATE'))
    as autenticado_truncate,
  count(*) filter(where has_table_privilege('anon',c.oid,'SELECT'))
    as anon_select,
  count(*) filter(where has_table_privilege('authenticated',c.oid,'SELECT'))
    as autenticado_select,
  count(*) as tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';
~~~

## 73. Migração 026: concessões padrão futuras

**Arquivo executável:** [202611260026_restringir_privilegios_futuros.sql](../sql/migrations/202611260026_restringir_privilegios_futuros.sql).

~~~sql
-- Impede concessões automáticas a clientes em novas tabelas e sequências
-- criadas pelo papel postgres no esquema public. Preserva service_role.
begin;

alter default privileges for role postgres in schema public
  revoke all on tables from anon,authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon,authenticated;

commit;
~~~

## 74. Auditoria das concessões padrão

**Arquivo executável:** [030_auditar_privilegios_futuros.sql](../sql/tests/030_auditar_privilegios_futuros.sql).

~~~sql
-- Resultado esperado após 026: apenas a linha de service_role para tabelas.
select case d.defaclobjtype
         when 'r' then 'tables'
         when 'S' then 'sequences'
         when 'f' then 'functions'
       end as object_type,
       a.grantee::regrole as role,
       string_agg(a.privilege_type,', ' order by a.privilege_type) as privileges
from pg_default_acl d
cross join lateral aclexplode(d.defaclacl) a
where d.defaclrole='postgres'::regrole
  and d.defaclnamespace='public'::regnamespace
  and a.grantee in
      ('anon'::regrole,'authenticated'::regrole,'service_role'::regrole)
group by 1,2
order by 1,2;
~~~

## 75. Evidências visuais do esquema final

![Figura 26: Atividades e entregas: 24/24 cenários aprovados; transação revertida.](../evidencias/supabase-008-testes-atividades.png)

*Figura 26. Atividades e entregas: 24/24 cenários aprovados; transação revertida.*

![Figura 27: Enturmação temporal: 6/6 cenários aprovados; transação revertida.](../evidencias/supabase-008-testes-enturmacao.png)

*Figura 27. Enturmação temporal: 6/6 cenários aprovados; transação revertida.*

![Figura 28: Contas e papéis: 13/13 verificações aprovadas; transação revertida.](../evidencias/supabase-008-testes-contas.png)

*Figura 28. Contas e papéis: 13/13 verificações aprovadas; transação revertida.*

![Figura 29: Frequência: 10/10 verificações de estrutura e cálculo; transação revertida.](../evidencias/supabase-008-testes-frequencia.png)

*Figura 29. Frequência: 10/10 verificações de estrutura e cálculo; transação revertida.*

![Figura 30: Bloco de contas: cinco tabelas, 39 colunas e RLS nas cinco.](../evidencias/supabase-008-inspecao-contas.png)

*Figura 30. Bloco de contas: cinco tabelas, 39 colunas e RLS nas cinco.*

![Figura 31: Bloco de frequência: três tabelas, 23 colunas e RLS nas três.](../evidencias/supabase-008-inspecao-frequencia.png)

*Figura 31. Bloco de frequência: três tabelas, 23 colunas e RLS nas três.*

![Figura 32: Esquema público: 39 tabelas e 330 colunas.](../evidencias/supabase-008-resumo-esquema.png)

*Figura 32. Esquema público: 39 tabelas e 330 colunas.*

![Figura 33: RLS ativa nas 39 tabelas públicas.](../evidencias/supabase-008-auditoria-rls.png)

*Figura 33. RLS ativa nas 39 tabelas públicas.*

![Figura 34: Nenhuma tabela com TRUNCATE concedido aos perfis de cliente.](../evidencias/supabase-008-auditoria-truncate.png)

*Figura 34. Nenhuma tabela com TRUNCATE concedido aos perfis de cliente.*

![Figura 35: Concessões padrão a novos objetos: zero para os perfis de cliente.](../evidencias/supabase-008-auditoria-privilegios-futuros.png)

*Figura 35. Concessões padrão a novos objetos: zero para os perfis de cliente.*

![Figura 36: Auditoria inicial da rotina de frequência, antes da criação do usuário fictício de ensaio.](../evidencias/supabase-008-auditoria-funcao.png)

*Figura 36. Auditoria inicial da rotina de frequência, antes da criação do usuário fictício de ensaio.*

![Figura 37: Dados fictícios dos ensaios não persistiram.](../evidencias/supabase-008-rollback.png)

*Figura 37. Dados fictícios dos ensaios não persistiram.*

![Figura 38: Assinatura das 330 colunas físicas, conferida com as migrações versionadas.](../evidencias/supabase-008-assinatura-colunas.png)

*Figura 38. Assinatura das 330 colunas físicas, conferida com as migrações versionadas.*

![Figura 39: Catálogo remoto: 101 gatilhos públicos, dos quais 29 de auditoria.](../evidencias/supabase-009-auditoria-gatilhos.png)

*Figura 39. Catálogo remoto: 101 gatilhos públicos, dos quais 29 de auditoria.*

![Figura 40: Catálogo remoto: 37 funções internas e uma função pública do projeto.](../evidencias/supabase-009-auditoria-funcoes.png)

*Figura 40. Catálogo remoto: 37 funções internas e uma função pública do projeto.*

![Figura 41: Catálogo remoto: uma visão interna.](../evidencias/supabase-009-auditoria-visao.png)

*Figura 41. Catálogo remoto: uma visão interna.*

## 76. SQL das consultas usadas nas capturas

**Arquivo executável:** [031_consultas_evidencias_finais.sql](../sql/tests/031_consultas_evidencias_finais.sql).

~~~sql
-- Consultas somente de leitura usadas nas capturas finais do SQL Editor.
-- Cada SELECT foi executado isoladamente para manter SQL e resultado legíveis.

-- Figura: supabase-008-resumo-esquema.png
select '' as margem,
       count(distinct c.table_name)||' tabelas / '||count(*)||' colunas' as resultado
from information_schema.columns c
join information_schema.tables t using(table_schema,table_name)
where c.table_schema='public' and t.table_type='BASE TABLE';

-- Figura: supabase-008-auditoria-rls.png
select '' as margem,
       count(*) filter(where c.relrowsecurity) as tabelas_com_rls,
       count(*) as total_de_tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';

-- Figura: supabase-008-inspecao-contas.png
select '' as margem,
       count(distinct table_name) as tabelas,
       count(*) as colunas,
       (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
         where n.nspname='public' and c.relrowsecurity and c.relname in
         ('conta_acesso','papel','permissao','papel_permissao','atribuicao_papel')) as rls
from information_schema.columns
where table_schema='public' and table_name in
      ('conta_acesso','papel','permissao','papel_permissao','atribuicao_papel');

-- Figura: supabase-008-inspecao-frequencia.png
select '' as margem,
       count(distinct table_name) as tabelas,
       count(*) as colunas,
       (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
         where n.nspname='public' and c.relrowsecurity and c.relname in
         ('aula_realizada','frequencia_aluno','alteracao_frequencia')) as rls
from information_schema.columns
where table_schema='public' and table_name in
      ('aula_realizada','frequencia_aluno','alteracao_frequencia');

-- Figura: supabase-008-auditoria-truncate.png
select '' as margem,
       count(*) filter(where has_table_privilege('anon',c.oid,'TRUNCATE'))
         as anon_truncate,
       count(*) filter(where has_table_privilege('authenticated',c.oid,'TRUNCATE'))
         as autenticado_truncate,
       count(*) as tabelas
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r';

-- Figura: supabase-008-auditoria-privilegios-futuros.png
select '' as margem,
       count(*) filter(where a.grantee='anon'::regrole) as novos_anon,
       count(*) filter(where a.grantee='authenticated'::regrole) as novos_autenticados,
       count(*) filter(where a.grantee='service_role'::regrole) as novos_servico
from pg_default_acl d cross join lateral aclexplode(d.defaclacl) a
where d.defaclrole='postgres'::regrole
  and d.defaclnamespace='public'::regnamespace
  and d.defaclobjtype='r';

-- Figura: supabase-008-auditoria-funcao.png
select '' as margem,
       has_function_privilege('anon',
         'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
         as anon_executa,
       has_function_privilege('authenticated',
         'public.registrar_frequencia(bigint,bigint,text,text)','EXECUTE')
         as autenticado_executa,
       (select count(*) from auth.users) as usuarios_auth;

-- Figura: supabase-008-rollback.png
select '' as margem,
       (select count(*) from public.rede_ensino where nome like 'Rede fictícia%')
         as redes_teste,
       (select count(*) from public.frequencia_aluno) as frequencias_teste,
       (select count(*) from public.atribuicao_papel) as atribuicoes_teste;

-- Figura: supabase-008-assinatura-colunas.png
-- Assinatura ordenada dos nomes e tipos físicos das colunas públicas.
select '' as margem,
       md5(string_agg(c.table_name||'.'||c.column_name||'='||c.udt_name,
                      ',' order by c.table_name,c.column_name)) as assinatura_colunas
from information_schema.columns c
join information_schema.tables t using(table_schema,table_name)
where c.table_schema='public' and t.table_type='BASE TABLE';
~~~

## 77. Auditoria dos objetos programáveis

**Arquivo executável:** [032_auditar_catalogo_objetos.sql](../sql/tests/032_auditar_catalogo_objetos.sql).

~~~sql
-- Catálogo remoto de objetos programáveis. Consulta somente de leitura.
-- Execute cada SELECT separadamente no SQL Editor para evidência legível.

select '' as margem,
       count(*) as gatilhos_public,
       count(*) filter (where t.tgname like '%_auditoria_trg') as auditoria
from pg_trigger t
join pg_class c on c.oid=t.tgrelid
join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and not t.tgisinternal;

select '' as margem,
       count(*) filter (where n.nspname='ead_internal') as funcoes_internas,
       count(*) filter (where n.nspname='public'
         and p.proname='registrar_frequencia') as funcao_publica
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='ead_internal'
   or (n.nspname='public' and p.proname='registrar_frequencia');

select '' as margem,
       count(*) as visoes_internas
from pg_views
where schemaname='ead_internal';
~~~

## 78. Bloqueio de acesso direto e chamada sem conta Auth

Antes do ensaio integrado, uma consulta ao catálogo encontrou **zero usuários Auth**, **zero políticas no esquema público**, **39 tabelas com RLS ativa** e permissão `EXECUTE` para `authenticated` na função de frequência. A consulta está em [034_auditar_estado_auth_rls.sql](../sql/tests/034_auditar_estado_auth_rls.sql).

O [script 033](../sql/tests/033_ensaiar_bloqueio_clientes.sql) foi executado em duas partes no SQL Editor. A1 e A2 mudaram o papel da transação para `anon` e `authenticated`, respectivamente, e tentaram ler `frequencia_aluno`. Ambas as leituras receberam `insufficient_privilege`; cada transação foi revertida. A3, sob o papel `authenticated` sem uma conta Auth correspondente, chamou `registrar_frequencia` e recebeu `42501`. A permissão de execução da função havia sido conferida na consulta de catálogo, portanto a rejeição observada é da validação da conta ativa.

~~~sql
begin;
set local role anon;
do $$ begin
  perform 1 from public.frequencia_aluno limit 1;
  raise exception 'Falha: anon leu a tabela';
exception when insufficient_privilege then raise notice 'A1 aprovado'; end $$;
rollback;

begin;
set local role authenticated;
do $$ begin
  perform 1 from public.frequencia_aluno limit 1;
  raise exception 'Falha: authenticated leu a tabela';
exception when insufficient_privilege then raise notice 'A2 aprovado'; end $$;
rollback;
select 'A1 e A2: leitura direta negada' as resultado;
~~~

![A1 e A2: leitura direta negada aos perfis de cliente](../evidencias/supabase-010-rls-bloqueio-clientes.png)

~~~sql
begin;
set local role authenticated;
do $$
begin
  perform public.registrar_frequencia(0,0,'falta','Ensaio sem conta Auth');
  raise exception 'Falha: rotina aceitou sessão sem conta';
exception when insufficient_privilege then
  raise notice 'A3 aprovado: conta Auth ativa obrigatória';
end $$;
rollback;
select 'A3: chamada sem conta Auth rejeitada com 42501' as resultado;
~~~

![A3: rotina rejeitou chamada sem conta Auth ativa](../evidencias/supabase-010-auth-negado-sem-conta.png)

Esses três casos demonstram as negativas iniciais de acesso. Eles não comprovam a autenticação de um usuário real nem a concorrência de duas sessões. A4 a A10 seguem para o ensaio integrado.

## 79. Bloqueio concorrente em duas conexões

O [script 035](../sql/tests/035_ensaiar_bloqueio_concorrente.sql) reproduz a expressão `hashtextextended` e o bloqueio `pg_advisory_xact_lock` usados por `registrar_frequencia`. A sessão A manteve a chave `frequencia:999999:999999` durante 30 segundos em uma transação. Enquanto ela estava ativa, a sessão B, em outra conexão do SQL Editor, executou:

~~~sql
begin;
select pg_advisory_xact_lock(
  hashtextextended('frequencia:999999:999999', 0));
select pg_sleep(30);
commit;
select 'C1: bloqueio liberado' as resultado;
~~~

![Sessão A: transação concluída e bloqueio liberado](../evidencias/supabase-011-bloqueio-liberado.png)

~~~sql
select not pg_try_advisory_xact_lock(
         hashtextextended('frequencia:999999:999999', 0))
         as mesma_chave_bloqueada,
       pg_try_advisory_xact_lock(
         hashtextextended('frequencia:999999:999998', 0))
         as chave_distinta_livre;
~~~

![Sessão B: mesma chave ocupada e chave distinta livre](../evidencias/supabase-011-bloqueio-concorrente.png)

O resultado observado foi `true` para as duas colunas: a mesma chave estava ocupada, e a chave diferente permaneceu livre. A transação A terminou com `COMMIT`, liberando o bloqueio. Nenhuma tabela foi modificada. O teste verifica o mecanismo de exclusão por chave, **não** a concorrência completa de duas chamadas autenticadas a `registrar_frequencia`; essa verificação permanece pendente.

## 80. Autorização de frequência com conta fictícia Auth

O [script 036](../sql/tests/036_ensaiar_auth_frequencia.sql) foi executado no SQL Editor do Supabase. A conta fictícia já existia em `auth.users`; o script criou rede, escolas, estudantes, profissional, papel, aulas e matrículas em uma transação. Com `SET LOCAL ROLE authenticated` e `request.jwt.claim.sub`, verificou A4-A10: negação sem papel, registro autorizado na escola A, negação na escola B, correção para falta justificada com histórico, rejeição da repetição, rejeição de situação inválida e negação após bloqueio da conta. A validação interna encontrou uma frequência com situação `falta_justificada` e dois eventos de alteração. O script encerrou com `ROLLBACK`.

O SQL Editor simula o papel e o claim para testar a lógica dentro do PostgreSQL. A existência do usuário em `auth.users` foi verificada pelo script, mas esta execução **não** constitui login com JWT real pela API. Esse login e a disputa de duas chamadas completas em conexões independentes não foram testados.

Código executado:

~~~sql
-- A4-A10: lógica de autorização com usuário real em auth.users.
-- Executado no SQL Editor em 28/11/2026; o estado posterior foi conferido pela consulta 037.
-- O SQL Editor simula o papel authenticated e o claim sub; não valida JWT pela API.
-- Toda a massa acadêmica fictícia e seus lançamentos são revertidos.
begin;

do $$
declare
  v_rede bigint; v_escola_a bigint; v_escola_b bigint; v_ano bigint;
  v_turma_a bigint; v_turma_b bigint; v_comp bigint; v_tc_a bigint; v_tc_b bigint;
  v_aluno_a bigint; v_aluno_b bigint; v_mat_a bigint; v_mat_b bigint;
  v_ent_a bigint; v_ent_b bigint; v_aula_a bigint; v_aula_b bigint;
  v_prof bigint; v_papel bigint; v_perm bigint;
  v_inicio date := make_date(extract(year from current_date)::integer,1,1);
  v_prefixo text := 'AT' || txid_current()::text;
begin
  if not exists (select 1 from auth.users
                 where id='8f5857e4-dc01-4791-9433-258552c6a609'::uuid) then
    raise exception 'Conta fictícia Auth não encontrada';
  end if;
  insert into public.rede_ensino(nome,sigla,unidade_federativa)
  values('Rede fictícia Auth frequência',v_prefixo,'SP') returning id into v_rede;
  insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
  values(v_rede,v_prefixo||'A','Escola fictícia A','Rua Teste','Centro','Teste','01001000')
  returning id into v_escola_a;
  insert into public.escola(rede_ensino_id,codigo_inep,nome,logradouro,bairro,municipio,cep)
  values(v_rede,v_prefixo||'B','Escola fictícia B','Rua Teste','Centro','Teste','01001000')
  returning id into v_escola_b;
  insert into public.ano_letivo(rede_ensino_id,ano,situacao)
  values(v_rede,extract(year from current_date)::integer,'ativo') returning id into v_ano;
  insert into public.componente_curricular(rede_ensino_id,codigo,nome,tipo)
  values(v_rede,v_prefixo,'Matemática fictícia Auth','obrigatorio') returning id into v_comp;
  insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
  values(v_escola_a,v_ano,'7º Auth A',7,'manha') returning id into v_turma_a;
  insert into public.turma(escola_id,ano_letivo_id,nome,ano_escolar,turno)
  values(v_escola_b,v_ano,'7º Auth B',7,'manha') returning id into v_turma_b;
  insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
  values(v_turma_a,v_comp,100) returning id into v_tc_a;
  insert into public.turma_componente_curricular(turma_id,componente_curricular_id,carga_horaria)
  values(v_turma_b,v_comp,100) returning id into v_tc_b;
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Aluno fictício Auth A',date '2012-01-01') returning id into v_aluno_a;
  insert into public.aluno(id,codigo_aluno) values(v_aluno_a,v_prefixo||'A');
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Aluno fictício Auth B',date '2012-01-01') returning id into v_aluno_b;
  insert into public.aluno(id,codigo_aluno) values(v_aluno_b,v_prefixo||'B');
  insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
  values(v_aluno_a,v_escola_a,v_ano,v_prefixo||'A',v_inicio) returning id into v_mat_a;
  insert into public.matricula_escolar(aluno_id,escola_id,ano_letivo_id,numero_matricula,data_entrada)
  values(v_aluno_b,v_escola_b,v_ano,v_prefixo||'B',v_inicio) returning id into v_mat_b;
  insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
  values(v_mat_a,v_turma_a,v_escola_a,v_ano,v_inicio) returning id into v_ent_a;
  insert into public.enturmacao(matricula_escolar_id,turma_id,escola_id,ano_letivo_id,data_inicio)
  values(v_mat_b,v_turma_b,v_escola_b,v_ano,v_inicio) returning id into v_ent_b;
  insert into public.aula_realizada(turma_componente_curricular_id,data_aula,hora_inicio,duracao_minutos,situacao)
  values(v_tc_a,current_date,time '08:00',50,'realizada') returning id into v_aula_a;
  insert into public.aula_realizada(turma_componente_curricular_id,data_aula,hora_inicio,duracao_minutos,situacao)
  values(v_tc_b,current_date,time '08:00',50,'realizada') returning id into v_aula_b;
  insert into public.pessoa(nome_completo,data_nascimento)
  values('Profissional fictício Auth',date '1980-01-01') returning id into v_prof;
  insert into public.profissional(id,registro_funcional) values(v_prof,v_prefixo);
  insert into public.vinculo_profissional(profissional_id,escola_id,tipo,data_inicio)
  values(v_prof,v_escola_a,'efetivo',v_inicio);
  insert into public.conta_acesso(id,pessoa_id)
  values('8f5857e4-dc01-4791-9433-258552c6a609'::uuid,v_prof);
  insert into public.papel(nome,origem,escola_criadora_id,escopo,publico)
  values('Responsável por frequência fictício','escola',v_escola_a,'escola','profissional')
  returning id into v_papel;
  select id into v_perm from public.permissao where codigo='frequencia.registrar';
  if v_perm is null then raise exception 'Permissão de frequência ausente'; end if;
  insert into public.papel_permissao(papel_id,permissao_id,data_inicio)
  values(v_papel,v_perm,v_inicio);
  perform set_config('ead.test.aula_a',v_aula_a::text,true);
  perform set_config('ead.test.aula_b',v_aula_b::text,true);
  perform set_config('ead.test.ent_a',v_ent_a::text,true);
  perform set_config('ead.test.ent_b',v_ent_b::text,true);
  perform set_config('ead.test.papel',v_papel::text,true);
  perform set_config('ead.test.escola_a',v_escola_a::text,true);
end $$;

select set_config('request.jwt.claim.sub','8f5857e4-dc01-4791-9433-258552c6a609',true);
set local role authenticated;
do $$
begin
  if auth.uid() is distinct from '8f5857e4-dc01-4791-9433-258552c6a609'::uuid then
    raise exception 'Claim de ensaio não foi aplicado';
  end if;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'falta','A4 sem papel');
    raise exception 'A4: ausência de papel aceita';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

insert into public.atribuicao_papel(conta_acesso_id,papel_id,escola_id,data_inicio)
values('8f5857e4-dc01-4791-9433-258552c6a609'::uuid,
       current_setting('ead.test.papel')::bigint,
       current_setting('ead.test.escola_a')::bigint,
       make_date(extract(year from current_date)::integer,1,1));

set local role authenticated;
do $$
declare v_id bigint; v_constr text;
begin
  v_id:=public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
    current_setting('ead.test.ent_a')::bigint,'falta','A5 registro inicial');
  if v_id is null then raise exception 'A5: ID não retornado'; end if;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_b')::bigint,
      current_setting('ead.test.ent_b')::bigint,'falta','A6 outra escola');
    raise exception 'A6: outra escola aceita';
  exception when insufficient_privilege then null;
  end;
  perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
    current_setting('ead.test.ent_a')::bigint,'falta_justificada','A7 justificativa aceita');
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'falta_justificada','A8 sem mudança');
    raise exception 'A8: repetição aceita';
  exception when check_violation then
    get stacked diagnostics v_constr=constraint_name;
    if v_constr<>'frequencia_sem_transicao_duplicada' then raise; end if;
  end;
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'invalida','A10 situação inválida');
    raise exception 'A10: situação inválida aceita';
  exception when check_violation then
    get stacked diagnostics v_constr=constraint_name;
    if v_constr<>'frequencia_entrada_valida' then raise; end if;
  end;
end $$;
reset role;

do $$
declare v_qtd_f integer; v_qtd_h integer; v_estado text;
begin
  select count(*),min(situacao) into v_qtd_f,v_estado
    from public.frequencia_aluno
   where aula_realizada_id=current_setting('ead.test.aula_a')::bigint;
  select count(*) into v_qtd_h from public.alteracao_frequencia af
    join public.frequencia_aluno f on f.id=af.frequencia_aluno_id
   where f.aula_realizada_id=current_setting('ead.test.aula_a')::bigint;
  if v_qtd_f<>1 or v_qtd_h<>2 or v_estado<>'falta_justificada' then
    raise exception 'A5-A8: estado ou histórico incoerente: %, %, %',v_qtd_f,v_qtd_h,v_estado;
  end if;
end $$;
update public.conta_acesso set situacao='bloqueada'
 where id='8f5857e4-dc01-4791-9433-258552c6a609'::uuid;
set local role authenticated;
do $$
begin
  begin
    perform public.registrar_frequencia(current_setting('ead.test.aula_a')::bigint,
      current_setting('ead.test.ent_a')::bigint,'presente','A9 conta bloqueada');
    raise exception 'A9: conta bloqueada aceita';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
rollback;
select 'A4-A10: 7 casos aprovados; dados acadêmicos revertidos' as resultado;
~~~

![Sete casos de autorização aprovados e transação revertida](../evidencias/supabase-012-auth-a4-a10.png)

*Figura 42. Resultado do ensaio A4-A10 no SQL Editor.*

A [consulta de conferência 037](../sql/tests/037_conferir_rollback_auth.sql), executada após o ensaio em outra consulta, encontrou zero redes, pessoas e contas acadêmicas fictícias. A conta criada separadamente em `auth.users` permaneceu, como esperado; o `ROLLBACK` do SQL Editor não a remove.

Código da conferência:

~~~sql
-- Conferência posterior ao ROLLBACK do ensaio 036.
-- A conta em auth.users foi criada pela interface e permanece até limpeza separada.
select
  (select count(*) from public.rede_ensino
    where nome = 'Rede fictícia Auth frequência') as redes_ficticias,
  (select count(*) from public.pessoa
    where nome_completo in ('Aluno fictício Auth A', 'Aluno fictício Auth B',
                            'Profissional fictício Auth')) as pessoas_ficticias,
  (select count(*) from public.conta_acesso
    where id = '8f5857e4-dc01-4791-9433-258552c6a609'::uuid) as contas_academicas,
  (select count(*) from auth.users
    where id = '8f5857e4-dc01-4791-9433-258552c6a609'::uuid) as usuarios_auth;
~~~

![Consulta posterior confirmou ausência de dados acadêmicos fictícios](../evidencias/supabase-013-auth-rollback-conferido.png)

*Figura 43. Conferência do rollback: `0`, `0`, `0` e `1` para rede, pessoas, conta acadêmica e usuário Auth, respectivamente.*
