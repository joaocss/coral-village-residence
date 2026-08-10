-- Coral Village Residence — Prazo de aviso customizável por manutenção e por licença.
-- Rode no SQL Editor DEPOIS de manutencao-preventiva.sql e contratos-licencas.sql.
--
-- Substitui o alerta fixo de 7 dias: cada manutenção preventiva e cada licença passa
-- a ter o próprio prazo de antecedência do aviso por e-mail (o cron diário usa este valor).
-- Defaults sensatos: manutenção 7 dias; licença 30 dias (renovação costuma exigir mais prazo).

alter table manutencao_itens add column if not exists alerta_dias int not null default 7;
alter table licencas        add column if not exists alerta_dias int not null default 30;

-- (Opcional) ajuste manualmente os que quiser, ex.:
-- update licencas set alerta_dias = 60 where nome ilike '%AVCB%';
-- update manutencao_itens set alerta_dias = 15 where sistema ilike '%elevador%';
