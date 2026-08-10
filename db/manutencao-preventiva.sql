-- Coral Village Residence — Manutenções preventivas (quadro NBR).
-- Rode no SQL Editor do Supabase, DEPOIS de cadastro.sql / politicas.sql.
--
-- GENÉRICO x CUSTOMIZÁVEL: o SEED abaixo é o Quadro de Periodicidade das Inspeções
-- e Manutenções Preventivas (padrão NBR) — o MESMO para qualquer condomínio, então
-- basta rodar esta migration em outro tenant para ele já nascer completo. Cada
-- condomínio depois CUSTOMIZA: desativa o que não tem (elevador, gás, piscina…),
-- ajusta periodicidade/responsável, adiciona itens próprios e registra as execuções.
--
-- periodicidade_dias: diário=1, semanal=7, 15 dias=15, mensal=30, 3 meses=90,
-- 6 meses=180, 1 ano=365, 2 anos=730, 3 anos=1095.

-- Itens de manutenção do condomínio (nascem do quadro NBR; editáveis).
create table if not exists manutencao_itens (
  id                 bigint generated always as identity primary key,
  numero             int,                       -- nº do sistema no quadro NBR
  sistema            text not null,             -- ex.: "Elevadores de passageiros"
  acao               text not null,             -- o que fazer
  periodicidade_dias int  not null,             -- intervalo em dias
  periodicidade_rotulo text,                    -- ex.: "A cada 6 meses"
  responsavel        text,                      -- Equipe de manutenção / Empresa capacitada / Brigada
  norma              text,                      -- referência NBR
  ativo              boolean not null default true,
  responsavel_designado text,                   -- empresa/pessoa designada pelo condomínio
  ultima_execucao    date,
  proximo_vencimento date,                      -- calculado ao registrar execução
  observacao         text,
  criado_em          timestamptz not null default now()
);
create index if not exists manut_venc_idx on manutencao_itens (proximo_vencimento);
create index if not exists manut_ativo_idx on manutencao_itens (ativo);

-- Histórico de execuções (quem fez, quando, quanto custou, anexo).
create table if not exists manutencao_execucoes (
  id            bigint generated always as identity primary key,
  item_id       bigint not null references manutencao_itens(id) on delete cascade,
  feito_em      date not null,
  feito_por     text,                           -- empresa/pessoa que executou
  custo         numeric(12,2),
  observacao    text,
  anexo_caminho text,                           -- laudo/ART no Storage (futuro)
  lancou_financeiro boolean not null default false,
  criado_por    uuid,
  criado_em     timestamptz not null default now()
);
create index if not exists manut_exec_item_idx on manutencao_execucoes (item_id);

-- Config: quem gerencia (o síndico controla). Default: gestão + supervisor.
create table if not exists manutencao_config (
  id            int primary key default 1,
  papeis_gestao text[] not null default array['sindico','subsindico','superadmin','supervisor','gestao'],
  atualizado_em timestamptz not null default now()
);
insert into manutencao_config (id) values (1) on conflict (id) do nothing;

-- RLS: quem gerencia lê/escreve (papéis vindos da config; superadmin sempre).
alter table manutencao_itens     enable row level security;
alter table manutencao_execucoes enable row level security;
alter table manutencao_config    enable row level security;

drop policy if exists manut_itens_gestao on manutencao_itens;
create policy manut_itens_gestao on manutencao_itens for all to authenticated
  using (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)))
  with check (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)));

drop policy if exists manut_exec_gestao on manutencao_execucoes;
create policy manut_exec_gestao on manutencao_execucoes for all to authenticated
  using (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)))
  with check (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)));

drop policy if exists manut_cfg_gestao on manutencao_config;
create policy manut_cfg_gestao on manutencao_config for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'))
  with check (meu_papel() in ('sindico','subsindico','superadmin'));

-- ====================================================================
-- SEED — Quadro de Periodicidade das Inspeções e Manutenções Preventivas (NBR)
-- Só insere se a tabela estiver vazia (idempotente para re-runs).
-- ====================================================================
insert into manutencao_itens (numero, sistema, acao, periodicidade_dias, periodicidade_rotulo, responsavel, norma)
select * from (values
  (1,'Alvenaria estrutural','Inspeção visual dos elementos estruturais para identificar fissuras ou desprendimentos do revestimento argamassado, com mapeamento para diagnóstico e reparo.',365,'A cada 1 ano','Empresa capacitada','NBR 15575/5674'),
  (2,'Ancoragem (ganchos da cobertura)','Inspeção periódica de cada dispositivo de ancoragem conforme instruções do fabricante; registrar data da próxima inspeção; etiquetar dispositivo reprovado.',365,'A cada 1 ano','Empresa capacitada','NBR 16325'),
  (3,'Antena coletiva','Verificar a fixação da antena sobre a base de concreto e a integridade dos elementos de fixação (porcas e parafusos), substituindo quando houver oxidação.',180,'A cada 6 meses','Equipe de manutenção','NBR 5674'),
  (4,'Ar-condicionados','Ligar o sistema por 1 hora quando estiver sem uso; verificar vazamentos ou condensação em excesso.',7,'Semanal','Equipe de manutenção',NULL),
  (4,'Ar-condicionados','Realizar limpeza dos componentes e filtros, mesmo em período de não utilização.',30,'A cada 30 dias','Equipe de manutenção',NULL),
  (5,'Automação de portões','Verificar funcionamento do motor (ruídos, alinhamento de engrenagens, tempo/resposta), integridade das roldanas e da pista de curso.',30,'A cada 30 dias','Empresa capacitada','NBR 5674'),
  (6,'Bomba de combate a incêndio','Acionar a bomba de incêndio pelo dreno da tubulação ou botoeira ao lado do hidrante (observar orientações da seguradora/projeto).',30,'A cada 30 dias','Empresa capacitada','NBR 12214'),
  (6,'Bomba de combate a incêndio','Manutenção preventiva das bombas: selos de vedação, vibração e reaperto de componentes.',180,'A cada 6 meses','Empresa capacitada','NBR 12214'),
  (7,'Bomba de recalque do reservatório','Utilizar e limpar as bombas em sistema de rodízio (chave de alternância) quando o quadro não fizer a reversão automática.',15,'A cada 15 dias','Equipe de manutenção','NBR 12214'),
  (7,'Bomba de recalque do reservatório','Manutenção preventiva das bombas: selos, vibração e reaperto; evitar que a bomba submersa fique em contato com o fundo.',180,'A cada 6 meses','Empresa capacitada','NBR 12214'),
  (8,'Boia dos reservatórios','Verificar o funcionamento da boia (se é acionada à medida que o nível de água diminui).',15,'A cada 15 dias','Equipe de manutenção',NULL),
  (9,'Brinquedos da área infantil','Verificar integridade (superfícies cortantes, lascas, parafusos soltos, encaixes folgados, rachaduras, partes metálicas oxidadas).',30,'A cada 30 dias','Equipe/Empresa capacitada',NULL),
  (9,'Brinquedos da área infantil','Vistoria de responsabilidade técnica (NBR 16071-7). Partes metálicas oxidadas fixadas e pintadas anualmente; verificar partes enterradas.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 16071-7'),
  (10,'Cerca elétrica e alarme','Verificar sensores de feixe infravermelho e cercas elétricas; solicitar reparos se houver avarias.',7,'Semanal','Equipe de manutenção',NULL),
  (10,'Cerca elétrica e alarme','Inspeção do perímetro: verificar fios soltos e se o alarme funciona quando um fio de aço recebe contato.',180,'A cada 6 meses','Empresa capacitada',NULL),
  (11,'Circuito fechado de TV (CFTV)','Verificar funcionamento e posicionamento das câmeras.',7,'Semanal','Equipe de manutenção',NULL),
  (11,'Circuito fechado de TV (CFTV)','Limpeza das lentes, conexão dos cabos, qualidade das gravações e conexões no DVR; fornecer relatório de check-up.',180,'A cada 6 meses','Empresa capacitada',NULL),
  (12,'Churrasqueira','Limpeza geral: remoção de carvão antigo, fuligem das paredes e limpeza da gaveta de areia.',7,'Semanal','Equipe/Empresa capacitada',NULL),
  (12,'Churrasqueira','Verificar revestimentos e tijolos refratários; providenciar reparos necessários.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 15575'),
  (13,'Cobertura (lajes)','Verificar integridade da proteção mecânica (fissuras, rasgos, desprendimento do reboco) e varrer; em chuvas fortes, inspeção semanal.',30,'A cada 1 mês','Equipe/Empresa capacitada',NULL),
  (13,'Cobertura (lajes)','Verificar integridade estrutural; não permitir acúmulo de água suja, limo, musgos ou plantas na laje.',90,'A cada 3 meses','Equipe/Empresa capacitada',NULL),
  (13,'Cobertura (lajes)','Verificar calafetação e fixação de rufos, calhas, antenas, esquadrias, esticadores; reconstituir rejuntamentos e juntas de dilatação.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 9575'),
  (14,'Equipamentos de lazer e esportivos','Manutenção preventiva nos equipamentos da academia e mobiliário do espaço mulher.',90,'A cada 3 meses','Equipe/Empresa capacitada',NULL),
  (14,'Equipamentos de lazer e esportivos','Verificar oxidação das partes metálicas (equipamentos esportivos), repintar, regular, apertar, folgas, travamento; verificar nivelamento do piso.',180,'A cada 6 meses','Equipe de manutenção',NULL),
  (14,'Equipamentos de lazer e esportivos','Vistoria de responsabilidade técnica conforme NBR 16071-7.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 16071'),
  (14,'Equipamentos de lazer e esportivos','Revisar a grama do campo e recompor áreas onde a vegetação não cresce; recompor a areia da quadra de areia.',365,'A cada 1 ano','Equipe/Empresa capacitada',NULL),
  (14,'Equipamentos de lazer e esportivos','Revisar e/ou esticar as telas de proteção e o alambrado.',730,'A cada 2 anos','Equipe/Empresa capacitada',NULL),
  (15,'Elevadores de passageiros','Inspeção mensal do equipamento com relatório técnico dos itens inspecionados e fornecimento da ART do responsável técnico.',30,'A cada 30 dias','Empresa capacitada','NBR 16858'),
  (16,'Esquadrias de alumínio','Abrir e fechar janelas (ventilação e funcionamento do sistema de correr), verificando sujeira nos trilhos.',15,'A cada 15 dias','Equipe de manutenção','NBR 17170'),
  (16,'Esquadrias de alumínio','Limpeza geral das esquadrias e componentes, com aplicação de produto protetor contra spray marinho (maresia).',90,'A cada 3 meses','Equipe de manutenção','NBR 10821'),
  (16,'Esquadrias de alumínio','Identificar pontos de oxidação e proceder aos reparos necessários.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 17170'),
  (16,'Esquadrias de alumínio','Verificar vedação e fixação dos vidros e falhas na vedação/fixação nos caixilhos; reconstruir a integridade.',365,'A cada 1 ano','Empresa capacitada','NBR 7199'),
  (16,'Esquadrias de alumínio','Verificar nas janelas Maxim-ar a necessidade de regular o freio (regulagem por pessoa especializada).',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 10821'),
  (17,'Esquadrias de madeira','Verificar existência de fungos, mofos, bolores e focos de insetos e tratar; em caso de inchamento por umidade, reparar ou substituir.',90,'A cada 3 meses','Equipe/Empresa capacitada','NBR 7190'),
  (17,'Esquadrias de madeira','Verificar folga nas dobradiças, fechaduras e maçanetas; reaperto e lubrificação com produto indicado pelo fabricante.',365,'A cada 1 ano','Equipe de manutenção','NBR 10821-5'),
  (17,'Esquadrias de madeira','Esquadrias pintadas: repintar usando a tinta especificada no manual.',1095,'A cada 3 anos','Equipe/Empresa capacitada','NBR 15930'),
  (18,'Esquadrias metálicas/ferro','Verificar fixação e pontos de oxidação, fragilidade em soldas e desgaste da pintura; restaurar com fundo protetor.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 8800'),
  (18,'Esquadrias metálicas/ferro','Inspeção das condições de fixação e solidez de guarda-corpo, corrimão e barras; restaurar quando necessário.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 8800'),
  (19,'Extintores de incêndio','A brigada verifica a integridade física do extintor, se o lacre está intacto e se o manômetro indica a faixa verde.',30,'A cada 1 mês','Brigada/Equipe de manutenção',NULL),
  (19,'Extintores de incêndio','Empresa certificada pelo INMETRO realiza inspeção técnica e manutenção a cada 12 meses (CO2 pode ter frequência de 6 meses).',365,'A cada 1 ano','Empresa capacitada','NBR 12962'),
  (20,'Fachadas','Verificar o estado de conservação das juntas (frisos), mastique, fissuras na textura e mudança de tonalidade da textura.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 5674'),
  (20,'Fachadas','Verificar fissuras, rachaduras e desgastes; mapear anomalias; lavar a textura, tratar as fissuras e repintar.',1095,'A cada 3 anos','Empresa capacitada','NBR 5674'),
  (21,'Forro de gesso','Inspecionar forros quanto a fissuras em juntas de placas ou manchas de umidade (infiltrações); identificar causas e reparar.',365,'A cada 1 ano','Equipe de manutenção','NBR 14715'),
  (22,'Iluminação de emergência','Verificar o funcionamento (passagem do estado de vigília para aceso de forma automática); falha → substituir imediatamente.',15,'A cada 15 dias','Brigada/Equipe de manutenção','NBR 10898'),
  (23,'Instalações de água fria','Verificar vazamentos/defeitos em tubulações, válvulas, registros e esguichos, ou aumento repentino de consumo sem justificativa.',30,'A cada 30 dias','Equipe de manutenção',NULL),
  (23,'Instalações de água fria','Abrir e fechar completamente os registros dos subsolos e da cobertura (barrilete) para evitar emperramentos.',90,'A cada 3 meses','Equipe de manutenção',NULL),
  (23,'Instalações de água fria','Verificar mecanismos internos da caixa acoplada das bacias sanitárias; limpar os aeradores das torneiras.',180,'A cada 6 meses','Equipe de manutenção','NBR 5626'),
  (23,'Instalações de água fria','Limpar filtros e revisar as válvulas redutoras de pressão conforme orientações do fabricante.',180,'A cada 6 meses','Equipe de manutenção','NBR 5674'),
  (23,'Instalações de água fria','Verificar e, se necessário, substituir os vedantes (courinhos) das torneiras, misturadores e registros de pressão.',365,'A cada 1 ano','Equipe de manutenção','NBR 5674'),
  (24,'Instalações de combate a incêndio','Verificar a estanqueidade do sistema.',30,'A cada 30 dias','Equipe de manutenção','NBR 17240'),
  (24,'Instalações de combate a incêndio','Verificar o estado de conservação geral das caixas, esguichos, registros, adaptadores, chaves de engate e vidro do acionador.',30,'A cada 30 dias','Equipe de manutenção','NBR 12962/17240'),
  (24,'Instalações de combate a incêndio','Inspecionar e atestar que toda mangueira no abrigo está em prontidão para combate a incêndio.',90,'A cada 3 meses','Brigada/Equipe de manutenção','NBR 12779'),
  (24,'Instalações de combate a incêndio','Abrir e fechar completamente os registros, evitando emperramentos e mantendo-os em condições de manobra.',90,'A cada 3 meses','Brigada/Equipe de manutenção',NULL),
  (24,'Instalações de combate a incêndio','Efetuar manutenção nas bombas de incêndio.',180,'A cada 6 meses','Empresa capacitada','NBR 5674'),
  (25,'Instalações de drenagem pluvial','Verificar e limpar os ralos e grelhas das águas pluviais no pavimento; na cobertura, limpar o entorno dos ralos (proteção tipo abacaxi/calhas).',30,'A cada 30 dias','Equipe de manutenção',NULL),
  (26,'Instalações elétricas','Verificar e substituir as lâmpadas queimadas, mantendo as características das originais.',7,'Semanal','Equipe de manutenção','NBR 5410'),
  (26,'Instalações elétricas','Verificar oxidação das partes metálicas e integridade de suportes, bases e fixadores das luminárias externas.',30,'A cada 30 dias','Equipe de manutenção','NBR 5410'),
  (26,'Instalações elétricas','Testar o disjuntor tipo DR (apertar o botão de teste); se a energia não for interrompida, trocar o DR.',90,'A cada 3 meses','Equipe/Empresa capacitada','NBR 5410'),
  (26,'Instalações elétricas','Rever o isolamento de fios, conexões, interruptores, disjuntores e tomadas externas; verificar a estanqueidade das luminárias.',90,'A cada 3 meses','Empresa capacitada','NBR 5410'),
  (26,'Instalações elétricas','Verificar o funcionamento da luz piloto de sinalização aérea (Lei 13.133/2015 — o não funcionamento pode acarretar multa).',180,'A cada 6 meses','Empresa capacitada','NBR 5410'),
  (26,'Instalações elétricas','Reapertar as conexões do quadro de distribuição e rever o isolamento das emendas de fios; providenciar correções.',365,'A cada 1 ano','Empresa capacitada','NBR 5410'),
  (26,'Instalações elétricas','Verificar o estado dos contatos elétricos; substituir peças com desgaste (tomadas, interruptores, ponto de luz).',365,'A cada 1 ano','Empresa capacitada','NBR 5410'),
  (26,'Instalações elétricas','Realizar inspeção termográfica dos sistemas elétricos (sobrecargas, distribuição de calor, temperatura dos componentes).',365,'A cada 1 ano','Empresa capacitada','NBR 5410'),
  (27,'Instalações de gás','Verificar possível vazamento, a integridade das instalações e se as ventilações permanentes estão livres e desobstruídas.',30,'A cada 30 dias','Equipe de manutenção','NBR 15526'),
  (27,'Instalações de gás','Checkup do sistema de gás (funcionamento, limpeza, regulagem e estanqueidade) conforme fabricantes/ABNT/Bombeiros, com laudo e ART.',365,'A cada 1 ano','Empresa capacitada','NBR 15526'),
  (27,'Instalações de gás','Verificar a validade das mangueiras de gás de todas as unidades autônomas; substituir quando obsoletas.',365,'A cada 1 ano','Empresa capacitada','NBR 15526'),
  (28,'Instalações hidrossanitárias (esgoto)','Inspecionar o nível de resíduos sólidos nas caixas de gordura.',90,'A cada 3 meses','Equipe de manutenção','NBR 5626'),
  (28,'Instalações hidrossanitárias (esgoto)','Efetuar a limpeza geral das caixas de esgoto e de gordura de forma preventiva.',180,'A cada 6 meses','Empresa capacitada',NULL),
  (29,'Instalações de interfonia','Verificar o funcionamento de todos os pontos do condomínio (sem ruídos) e gerar relatório de conexão.',365,'A cada 1 ano','Empresa capacitada','NBR 5674'),
  (30,'Instalações telefônicas','Vistoria completa no sistema instalado e realização das manutenções.',180,'A cada 6 meses','Empresa especializada','NBR 5674'),
  (31,'Jardim','Regar preferencialmente no início da manhã ou no fim da tarde, inclusive as folhas.',1,'Diário','Equipe de manutenção',NULL),
  (31,'Jardim','Manutenção, controle de pragas, corte de raízes, poda de plantas e grama, remoção de plantas mortas e reposição de terra quando aplicável.',30,'A cada 30 dias','Equipe/Empresa capacitada',NULL),
  (32,'Pavimento em paralelepípedo','Verificar a integridade do rejunte argamassado e reconstituir os pontos danificados, com reassentamento das pedras quando necessário.',365,'A cada 1 ano','Equipe/Empresa capacitada',NULL),
  (33,'Pintura externa/interna','Repintar paredes e tetos das áreas secas, mediante lixamento e retoque de massa quando aplicável.',1095,'A cada 3 anos','Equipe/Empresa capacitada','NBR 15575'),
  (34,'Piscinas','Passar a peneira na água e aspirar as sujeiras depositadas no fundo.',1,'Diária','Equipe de manutenção','NBR 10339'),
  (34,'Piscinas','Lavar o filtro.',7,'Semanal','Equipe/Empresa capacitada','NBR 10339'),
  (34,'Piscinas','Verificar vazamentos e ruídos nas bombas.',7,'Semanal','Empresa capacitada','NBR 10339'),
  (34,'Piscinas','Efetuar retrolavagem e remoção de eventuais eflorescências.',7,'Semanal','Equipe/Empresa capacitada','NBR 10339'),
  (34,'Piscinas','Controlar o PH da água.',7,'Semanal','Equipe/Empresa capacitada','NBR 10339'),
  (34,'Piscinas','Verificar a estanqueidade das luminárias submersas.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 10339'),
  (34,'Piscinas','Vistoriar a integridade do rejunte entre as pastilhas e, quando necessário, revisar a aplicação.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 10339'),
  (35,'Piso cimentado (concreto)','Verificar a integridade das juntas de dilatação e se existem fissuras no meio da placa; refazer a junta ou reparar quando necessário.',180,'A cada 6 meses','Equipe/Empresa capacitada',NULL),
  (36,'Porta corta-fogo','Aplicar óleo lubrificante nas dobradiças e maçanetas para garantir o perfeito funcionamento.',90,'A cada 3 meses','Equipe de manutenção',NULL),
  (36,'Porta corta-fogo','Lubrificar todas as partes móveis, verificar a legibilidade dos identificadores e a pressão da dobradiça (fechamento automático).',180,'A cada 6 meses','Equipe/Empresa capacitada',NULL),
  (37,'Pergolado em madeira','Verificar existência de fungos, mofos, bolores e focos de insetos e tratar com produtos específicos.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 7190'),
  (37,'Pergolado em madeira','Realizar lixamento, aplicação de tintas e vernizes e verificação da base quanto ao contato permanente com umidade.',365,'A cada 1 ano','Equipe/Empresa capacitada','NBR 7190'),
  (38,'Revestimentos cerâmicos','Verificar a integridade e reconstituir os rejuntamentos dos pisos, paredes, peitoris e soleiras quando necessário.',365,'A cada 1 ano','Empresa capacitada','NBR 15575'),
  (38,'Revestimentos cerâmicos','Revisar o piso e substituir peças soltas, trincadas ou quebradas sempre que necessário.',180,'A cada 6 meses','Equipe/Empresa capacitada','NBR 15575'),
  (39,'Revestimentos em pedra natural','Verificar a integridade e reconstituir, onde necessário, os rejuntamentos internos e externos (juntas de dilatação preenchidas com mastique, nunca com argamassa).',365,'A cada 1 ano','Equipe/Empresa capacitada',NULL),
  (40,'Reservatórios inferior e superior','Verificar o nível, o funcionamento das torneiras de boia e a média do consumo no hidrômetro.',7,'Semanal','Equipe de manutenção','NBR 5626/10156'),
  (40,'Reservatórios inferior e superior','Verificar a funcionalidade do extravasor (ladrão), evitando entupimentos por incrustações ou sujeiras.',180,'A cada 6 meses','Equipe de manutenção','NBR 5626/10156'),
  (40,'Reservatórios inferior e superior','Limpar os reservatórios e fornecer atestado de potabilidade (isolar as tubulações da válvula redutora durante a limpeza).',180,'A cada 6 meses','Empresa capacitada','NBR 5626/10156'),
  (41,'Sistema de irrigação','Verificar o funcionamento dos dispositivos de irrigação quanto a vazamentos ou obstrução.',7,'Semanal','Equipe de manutenção',NULL),
  (42,'SPDA (descargas atmosféricas)','Verificar o status dos dispositivos de proteção contra surtos (DPS); acionar manualmente quando necessário para garantir a proteção.',30,'A cada 30 dias','Empresa capacitada','NBR 5419'),
  (42,'SPDA (descargas atmosféricas)','Inspecionar e apontar visualmente eventuais pontos deteriorados no sistema para reconstituição.',180,'A cada 6 meses','Empresa capacitada','NBR 5419'),
  (42,'SPDA (descargas atmosféricas)','Teste operacional em todos os detectores, com inspeção da continuidade dos cabos e conectores até o aterramento; revisar/trocar componentes.',365,'A cada 1 ano','Empresa capacitada','NBR 5419'),
  (42,'SPDA (descargas atmosféricas)','Inspeções completas conforme NBR 5419; fornecer laudo de aterramento com medição de ohms.',365,'A cada 1 ano','Empresa capacitada','NBR 5419')
) as v(numero, sistema, acao, periodicidade_dias, periodicidade_rotulo, responsavel, norma)
where not exists (select 1 from manutencao_itens);
