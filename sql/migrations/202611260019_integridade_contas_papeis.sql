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
