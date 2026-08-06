# Plano de Resposta a Incidentes de Segurança com Dados Pessoais

**Coral Village Residence** · Versão 1.0 · agosto de 2026
Base legal: art. 48 da LGPD e Resolução CD/ANPD nº 15/2024 (comunicação de incidente)

> Documento interno da governança. Define o que fazer diante de um incidente de
> segurança que possa acarretar risco ou dano aos titulares (vazamento, acesso
> indevido, perda ou alteração indevida de dados pessoais).

## 1. O que é um incidente

Qualquer evento, confirmado ou suspeito, que comprometa a confidencialidade,
integridade ou disponibilidade de dados pessoais. Exemplos: exposição de credenciais,
acesso não autorizado ao banco/painel, vazamento de imagens/biometria, envio de dados
ao destinatário errado, ransomware, perda de dispositivo com acesso ao sistema.

## 2. Papéis

| Papel | Responsabilidade no incidente |
|---|---|
| **Encarregado (DPO)** | Coordena a resposta, decide sobre comunicação à ANPD e aos titulares |
| **Responsável técnico** (subsíndico/TI) | Contém, investiga e corrige tecnicamente |
| **Síndico/administradora** | Apoia decisão, comunicação e registro |

## 3. Fluxo de resposta (0–72h)

1. **Detectar e registrar** (imediato): anotar data/hora, quem detectou, o que se sabe.
2. **Conter** (imediato): revogar credenciais/sessões comprometidas, isolar o recurso
   afetado, **rotacionar segredos** (chaves de API, senha do banco), bloquear acessos.
3. **Avaliar** (até 24h): quais dados, quantos titulares, se há dado sensível
   (imagem/biometria), qual o risco de dano.
4. **Corrigir**: eliminar a causa raiz, aplicar patch/config, restaurar de backup íntegro.
5. **Comunicar** (prazo razoável, ref. 3 dias úteis da Res. 15/2024, quando houver risco
   relevante): notificar a **ANPD** e os **titulares** afetados, informando a natureza
   dos dados, os riscos, as medidas tomadas e o canal do Encarregado.
6. **Registrar e aprender**: documentar o incidente (seção 5), revisar o RIPD e os
   controles, atualizar este plano.

## 4. Conteúdo mínimo da comunicação ao titular/ANPD

- Natureza e categoria dos dados afetados;
- Titulares envolvidos (número aproximado);
- Medidas técnicas de proteção adotadas antes e depois;
- Riscos relacionados e medidas de mitigação;
- Data do incidente e da ciência;
- Contato do Encarregado.

## 5. Registro de incidentes (log)

| Data | Descrição | Dados afetados | Titulares | Contenção | Comunicado (ANPD/titular) | Status |
|---|---|---|---|---|---|---|
| — | — | — | — | — | — | — |

## 6. Contatos e ações rápidas de contenção

- **Rotacionar chave OpenAI / segredos do Worker**: painel Cloudflare (Workers → Settings → Variables/Secrets) e provedor de origem da chave.
- **Rotacionar senha do banco / chaves Supabase**: painel Supabase (Project Settings → Database / API).
- **Encerrar sessões**: invalidar tokens no Supabase Auth.
- **Encarregado (DPO)**: ver `tenant.py → encarregado` e `email_privacidade`.
- **ANPD**: canais oficiais em gov.br/anpd.

> Nota: a pendência **C1** (rotação dos segredos que apareceram em prints) deve ser
> tratada preventivamente, independentemente de incidente confirmado.
