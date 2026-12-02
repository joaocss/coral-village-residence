-- Testes de db/rag-peso-complementar.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(10);

-- Vetor unitario com cosseno exato `c` em relacao a pergunta (eixo 1).
create function pg_temp.vetor(c float) returns vector language sql as $$
  select (array[c, sqrt(1 - c * c)]::float[] || array_fill(0::float, array[1534]))::vector;
$$;
create function pg_temp.pergunta() returns vector language sql as $$ select pg_temp.vetor(1); $$;

insert into documentos (conteudo, fonte, documento, nivel_acesso, complementar, embedding) values
  ('base: car wash 8h as 17h', 'Regimento Interno · Art. 158º', 'regimento-interno.md', 'publico', false, pg_temp.vetor(0.62)),
  ('fato: car wash 8h as 20h', 'Quadro de horarios', 'areas-comuns-horarios.md', 'publico', true, pg_temp.vetor(0.58)),
  ('fato fraco', 'Fato fraco', 'fato-fraco.md', 'publico', true, pg_temp.vetor(0.20)),
  ('so morador', 'Base de Conhecimento', 'base-de-conhecimento.md', 'morador', true, pg_temp.vetor(0.50)),
  ('contrato sigiloso', 'Contrato X', 'contrato-x', 'contrato', false, pg_temp.vetor(0.90));

insert into ia_documentos (id, titulo, nivel_acesso) values
  (9101, 'Doc gestao', 'gestao'), (9102, 'Doc morador', 'morador'), (9103, 'Doc excluido', 'publico');
insert into ia_versoes (id, documento_id, numero, nome_arquivo, hash_arquivo, status) values
  (9201, 9101, 1, 'g.pdf', 'h1', 'ativo'), (9202, 9102, 1, 'm-v1.pdf', 'h2', 'substituido'),
  (9203, 9102, 2, 'm-v2.pdf', 'h3', 'ativo'), (9204, 9103, 1, 'x.pdf', 'h4', 'ativo');
update ia_documentos set id_versao_ativa = 9201 where id = 9101;
update ia_documentos set id_versao_ativa = 9203 where id = 9102;
update ia_documentos set id_versao_ativa = 9204, excluido_em = now() where id = 9103;
insert into ia_trechos (documento_id, versao_id, indice, conteudo, hash_conteudo, fonte, embedding) values
  (9101, 9201, 0, 'ia gestao', 'a', 'Doc gestao', pg_temp.vetor(0.70)),
  (9102, 9202, 0, 'ia morador versao velha', 'b', 'Doc morador', pg_temp.vetor(0.80)),
  (9102, 9203, 0, 'ia morador versao ativa', 'c', 'Doc morador', pg_temp.vetor(0.40)),
  (9103, 9204, 0, 'ia excluido', 'd', 'Doc excluido', pg_temp.vetor(0.85));

insert into manutencao_docs (id, tipo, titulo) overriding system value values (9301, 'outro', 'NFS-e teste');
insert into manutencao_doc_trechos (doc_id, titulo, conteudo, embedding) values
  (9301, 'NFS-e teste (outro)', 'nota fiscal manutencao', pg_temp.vetor(0.45));

create function pg_temp.conteudos(niveis text[]) returns text[] language sql as $$
  select array_agg(conteudo order by pontuacao desc)
    from buscar_trechos_chat(pg_temp.pergunta(), 20, 0.25, niveis, 0.08);
$$;

-- Complementar passa na frente do documento-base com similaridade parecida.
select is((pg_temp.conteudos(array['publico']))[1], 'fato: car wash 8h as 20h',
  'fato complementar vem antes do regimento');
select is(pg_temp.conteudos(array['publico']),
  array['fato: car wash 8h as 20h', 'base: car wash 8h as 17h'],
  'visitante ve so o acervo publico');

-- O bonus nao faz passar trecho abaixo do corte de similaridade.
select ok(not ('fato fraco' = any(pg_temp.conteudos(array['publico']))), 'bonus nao fura o corte');

-- Morador: acervo de morador e Base IA liberada, so na versao ativa.
select ok('so morador' = any(pg_temp.conteudos(array['publico','morador'])), 'morador ve o acervo de morador');
select ok('ia morador versao ativa' = any(pg_temp.conteudos(array['publico','morador'])), 'morador ve Base IA liberada');
select ok(not ('ia morador versao velha' = any(pg_temp.conteudos(array['publico','morador']))), 'versao substituida fica fora');
select ok(not ('ia gestao' = any(pg_temp.conteudos(array['publico','morador'])))
  and not ('nota fiscal manutencao' = any(pg_temp.conteudos(array['publico','morador']))),
  'morador nao ve Base IA nem manutencao da gestao');

-- Gestao: ve as bases da gestao, mas nao contratos nem documento excluido.
select ok('ia gestao' = any(pg_temp.conteudos(array['publico','morador','gestao']))
  and 'nota fiscal manutencao' = any(pg_temp.conteudos(array['publico','morador','gestao'])),
  'gestao ve Base IA e manutencao');
select ok(not ('contrato sigiloso' = any(pg_temp.conteudos(array['publico','morador','gestao'])))
  and not ('ia excluido' = any(pg_temp.conteudos(array['publico','morador','gestao']))),
  'contrato e documento excluido ficam fora');

-- So o Worker chama a busca.
set local role authenticated;
select throws_ok($$ select * from buscar_trechos_chat(array_fill(0, array[1536])::vector, 5, 0.0, array['gestao'], 0.08) $$,
  '42501', null, 'usuario logado nao chama buscar_trechos_chat direto');
reset role;

select * from finish();
rollback;
