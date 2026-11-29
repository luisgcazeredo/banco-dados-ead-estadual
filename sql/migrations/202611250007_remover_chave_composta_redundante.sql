-- EAD Estadual | migração 007: remove unicidade redundante do identificador.
-- A PK de vinculo_profissional.id já garante unicidade; nenhuma FK usa o par.

begin;

alter table public.vinculo_profissional
    drop constraint if exists vinculo_profissional_id_escola_id_key;

commit;
