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
