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
