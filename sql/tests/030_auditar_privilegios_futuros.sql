-- Resultado esperado após 026: apenas a linha de service_role para tabelas.
select case d.defaclobjtype
         when 'r' then 'tables'
         when 'S' then 'sequences'
         when 'f' then 'functions'
       end as object_type,
       a.grantee::regrole as role,
       string_agg(a.privilege_type,', ' order by a.privilege_type) as privileges
from pg_default_acl d
cross join lateral aclexplode(d.defaclacl) a
where d.defaclrole='postgres'::regrole
  and d.defaclnamespace='public'::regnamespace
  and a.grantee in
      ('anon'::regrole,'authenticated'::regrole,'service_role'::regrole)
group by 1,2
order by 1,2;
