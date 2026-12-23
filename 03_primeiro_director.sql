-- 1) Em Authentication > Users > Add user: email director@srs.local, uma senha forte, "Auto Confirm User".
-- 2) Corra este ficheiro.
with u as (insert into perfis(id,nome,utilizador,trocar_senha)
 select id,'Director Geral','director',false from auth.users where email='director@srs.local' returning id)
insert into funcoes select id,'diretor_geral' from u;
