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
