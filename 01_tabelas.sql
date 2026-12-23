create type funcao as enum ('diretor_geral','diretor_pedagogico','admin_tecnico','secretaria','coord_turno','coord_classe','professor');
create table perfis(id uuid primary key references auth.users on delete cascade, nome text not null, utilizador text not null unique, ativo boolean not null default true, trocar_senha boolean not null default true);
create table funcoes(perfil_id uuid references perfis on delete cascade, funcao funcao not null, primary key(perfil_id,funcao));
create table turmas(id int generated always as identity primary key, nome text not null unique);
create table disciplinas(id int generated always as identity primary key, nome text not null unique);
create table alunos(id uuid primary key default gen_random_uuid(), nome text not null, numero text unique);
create table matriculas(aluno_id uuid references alunos, turma_id int not null references turmas, ano text not null, estado text not null default 'ativa' check(estado in('ativa','transferido','desistencia')), primary key(aluno_id,ano));
create table atribuicoes(id int generated always as identity primary key, perfil_id uuid not null references perfis, disciplina_id int not null references disciplinas, turma_id int not null references turmas, ano text not null, fim date);
create unique index atribuicao_ativa on atribuicoes(disciplina_id,turma_id,ano) where fim is null;
create table pautas(id int generated always as identity primary key, disciplina_id int not null references disciplinas, turma_id int not null references turmas, ano text not null, trimestre int not null check(trimestre between 1 and 3), estado text not null default 'em_preenchimento' check(estado in('em_preenchimento','publicada','em_retificacao')), unique(disciplina_id,turma_id,ano,trimestre));
create table notas(pauta_id int references pautas, aluno_id uuid references alunos, avaliacoes numeric[] not null default '{}' check(0<=all(avaliacoes) and 20>=all(avaliacoes)), prova numeric check(prova between 0 and 20), faltas int check(faltas>=0), primary key(pauta_id,aluno_id));
create table auditoria(id bigint generated always as identity primary key, quando timestamptz not null default now(), autor uuid, tabela text, operacao text, antes jsonb, depois jsonb, motivo text);

-- MAC<5 sobe para 5; componente em falta = 5; prova não sobe; média nunca abaixo de 5
create view resultados with (security_invoker=true) as
select pauta_id, aluno_id, faltas, round(mac) mac, round(pp) prova, greatest(5,round((mac+pp)/2)) media
from (select n.*, greatest(5,coalesce((select avg(v) from unnest(n.avaliacoes) v),5)) mac, coalesce(n.prova,5) pp from notas n) x;

insert into turmas(nome) values('7.ª A'),('7.ª B'),('8.ª A'),('8.ª B'),('9.ª A'),('9.ª B');
insert into disciplinas(nome) values('Língua Portuguesa'),('Matemática'),('Física'),('Química'),('Biologia'),('Geografia'),('História'),('Língua Inglesa'),('Educação Moral e Cívica'),('Educação Visual e Plástica'),('Educação Laboral'),('Educação Física'),('Informática'),('Empreendedorismo');
