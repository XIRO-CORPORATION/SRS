create function ativo() returns boolean language sql stable security definer set search_path=public as
$$select exists(select 1 from perfis where id=auth.uid() and ativo and not trocar_senha)$$;
create function tem(variadic f funcao[]) returns boolean language sql stable security definer set search_path=public as
$$select ativo() and exists(select 1 from funcoes where perfil_id=auth.uid() and funcao=any(f))$$;
create function leciona(d int,t int,a text) returns boolean language sql stable security definer set search_path=public as
$$select ativo() and exists(select 1 from atribuicoes where perfil_id=auth.uid() and disciplina_id=d and turma_id=t and ano=a and fim is null)$$;
create function gestor() returns boolean language sql stable security definer set search_path=public as
$$select tem('diretor_geral','diretor_pedagogico','secretaria')$$;

do $$declare t text; begin
 foreach t in array array['perfis','funcoes','turmas','disciplinas','alunos','matriculas','atribuicoes','pautas','notas','auditoria'] loop
  execute format('alter table %I enable row level security',t);
  execute format('revoke all on %I from anon, authenticated',t);
  execute format('grant select on %I to authenticated',t);
  execute format('grant all on %I to service_role',t);
 end loop;
end$$;
revoke all on resultados from anon, authenticated;
grant select on resultados to authenticated, service_role;
grant insert,update on turmas,disciplinas,alunos,matriculas,atribuicoes,pautas,notas to authenticated;

create policy ler on perfis for select using(id=auth.uid() or gestor() or tem('admin_tecnico'));
create policy ler on funcoes for select using(perfil_id=auth.uid() or gestor() or tem('admin_tecnico'));
create policy ler on turmas for select using(ativo());
create policy ler on disciplinas for select using(ativo());
create policy gerir on turmas for all using(gestor()) with check(gestor());
create policy gerir on disciplinas for all using(gestor()) with check(gestor());
create policy gerir on alunos for all using(gestor()) with check(gestor());
create policy gerir on matriculas for all using(gestor()) with check(gestor());
create policy gerir on atribuicoes for all using(gestor()) with check(gestor());
create policy minhas on atribuicoes for select using(perfil_id=auth.uid() and ativo());
create policy professor on matriculas for select using(exists(select 1 from atribuicoes a where a.perfil_id=auth.uid() and a.fim is null and a.turma_id=matriculas.turma_id and a.ano=matriculas.ano and ativo()));
create policy professor on alunos for select using(exists(select 1 from matriculas m where m.aluno_id=alunos.id));

create policy ler on pautas for select using(gestor() or leciona(disciplina_id,turma_id,ano) or (estado='publicada' and ativo()));
create policy criar on pautas for insert with check(leciona(disciplina_id,turma_id,ano) and estado='em_preenchimento');
create policy editar on pautas for update using(leciona(disciplina_id,turma_id,ano) and estado<>'publicada')
 with check(leciona(disciplina_id,turma_id,ano) and estado in('em_preenchimento','em_retificacao','publicada'));

create function posso_editar(p int, al uuid) returns boolean language sql stable security definer set search_path=public as
$$select exists(select 1 from pautas q join matriculas m on m.turma_id=q.turma_id and m.ano=q.ano and m.aluno_id=al
 where q.id=p and q.estado<>'publicada' and leciona(q.disciplina_id,q.turma_id,q.ano))$$;
create policy ler on notas for select using(exists(select 1 from pautas q where q.id=pauta_id));
create policy criar on notas for insert with check(posso_editar(pauta_id,aluno_id));
create policy editar on notas for update using(posso_editar(pauta_id,aluno_id)) with check(posso_editar(pauta_id,aluno_id));

create policy ler on auditoria for select using(tem('diretor_geral','diretor_pedagogico'));
create function auditar() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into auditoria(autor,tabela,operacao,antes,depois) values(auth.uid(),tg_table_name,tg_op,
 case when tg_op<>'INSERT' then to_jsonb(old) end, case when tg_op<>'DELETE' then to_jsonb(new) end); return null; end$$;
create trigger a after insert or update or delete on notas for each row execute function auditar();
create trigger a after insert or update or delete on pautas for each row execute function auditar();
create trigger a after insert or update or delete on atribuicoes for each row execute function auditar();
create trigger a after insert or update or delete on funcoes for each row execute function auditar();
create trigger a after insert or update or delete on matriculas for each row execute function auditar();

create function retificar(p int, m text) returns void language plpgsql security definer set search_path=public as $$
begin
 if not coalesce(tem('diretor_geral','diretor_pedagogico'),false) then raise exception 'Sem autorização'; end if;
 if coalesce(trim(m),'')='' then raise exception 'Indique o motivo'; end if;
 update pautas set estado='em_retificacao' where id=p and estado='publicada';
 if not found then raise exception 'Pauta não publicada'; end if;
 insert into auditoria(autor,tabela,operacao,motivo,depois) values(auth.uid(),'pautas','RETIFICACAO',m,jsonb_build_object('pauta',p));
end$$;
revoke execute on function retificar(int,text) from public, anon;
grant execute on function retificar(int,text) to authenticated;
