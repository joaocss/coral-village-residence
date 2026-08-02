-- Coral Village Residence — Seed das 192 unidades.
-- Rode DEPOIS de cadastro.sql. Idempotente (não duplica se rodar de novo).
--
-- Regra: 3 blocos (Bali/Capri/Maldivas) x 8 andares (0=térreo a 7) x 8 aptos.
-- Térreo = 001..008, 1º andar = 101..108, ... 7º andar = 701..708.

insert into unidades (bloco_num, bloco_nome, andar, numero)
select b.num, b.nome, a.andar, lpad((a.andar * 100 + ap.apto)::text, 3, '0')
from (values (1, 'Bali'), (2, 'Capri'), (3, 'Maldivas')) as b(num, nome)
cross join generate_series(0, 7) as a(andar)
cross join generate_series(1, 8) as ap(apto)
on conflict (bloco_num, numero) do nothing;

-- Conferência: deve retornar 192.
-- select count(*) from unidades;
