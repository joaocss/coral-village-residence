-- Coral Village Residence — Nome do destinatário, como está na etiqueta da encomenda.
-- Rode DEPOIS de encomendas-privado.sql. Pode rodar mais de uma vez.
--
-- O nome fica guardado mesmo quando a pessoa não está em moradores, e serve para
-- sugerir a unidade quando chega outra encomenda para ela. Valem as políticas que a
-- tabela já tem: portaria e gestão gerenciam; o morador vê as da própria unidade.

alter table encomendas add column if not exists destinatario text;

alter table encomendas drop constraint if exists encomendas_destinatario_tamanho;
alter table encomendas add constraint encomendas_destinatario_tamanho
  check (char_length(destinatario) <= 120);

-- A API do Supabase só enxerga a coluna nova depois de recarregar o esquema.
notify pgrst, 'reload schema';
