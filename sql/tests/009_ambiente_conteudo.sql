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
