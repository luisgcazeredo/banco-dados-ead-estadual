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
