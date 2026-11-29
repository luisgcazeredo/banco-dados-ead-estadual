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
