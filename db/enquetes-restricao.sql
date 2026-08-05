-- Coral Village Residence — Enquetes: só MORADOR vota; resultado só síndico/administradora.
-- Rode DEPOIS de comunidade.sql. Voto secreto: o morador vê a enquete e vota, mas
-- não vê a apuração; síndico/subsíndico e administradora veem os resultados.

-- Voto: apenas papel 'morador', e sempre o próprio voto.
drop policy if exists votos_inserir on enquete_votos;
create policy votos_inserir on enquete_votos for insert to authenticated
  with check (meu_papel() = 'morador' and usuario_id = auth.uid());

-- Leitura dos votos (apuração): síndico/subsíndico/administradora veem tudo;
-- o morador vê só o PRÓPRIO voto (para saber que já votou), não a contagem.
drop policy if exists votos_ler on enquete_votos;
create policy votos_ler on enquete_votos for select to authenticated
  using (meu_papel() in ('sindico','subsindico','administradora') or usuario_id = auth.uid());
