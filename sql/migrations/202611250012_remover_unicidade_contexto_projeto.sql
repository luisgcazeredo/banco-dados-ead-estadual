-- EAD Estadual | migração 012: remove índice redundante de contexto de projeto.
-- A PK (id) já garante a unicidade; nenhuma FK referencia o trio.
begin;

alter table public.projeto_escolar
    drop constraint projeto_escolar_id_contexto_unico;

commit;
