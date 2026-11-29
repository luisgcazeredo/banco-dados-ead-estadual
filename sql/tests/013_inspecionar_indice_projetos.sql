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
