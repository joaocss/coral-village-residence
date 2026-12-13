-- Coral Village Residence: ciclo 2 do banco, parte 1: o que so acrescenta.
-- Rode DEPOIS de db/melhorias-ciclo-1.sql e ANTES de publicar o painel novo. Pode rodar
-- mais de uma vez. O painel antigo continua funcionando com isto aplicado.
--
-- Nao apaga nem altera registro existente. Nada muda para os moradores ate a gestao marcar
-- "Nao mora aqui (alugou)" em algum proprietario. A parte 2 e db/ciclo-2-depois.sql.
--
-- Se um dia rodar de novo um arquivo mais antigo (melhorias-ciclo-1, seguranca-lote4,
-- visitas-portaria, visitas-recorrentes, eventos-convidados), rode este em seguida: ele refaz
-- funcoes e politicas daqueles.

-- Confere tudo de que depende antes de mexer em qualquer coisa.
do $$
declare
  falta record;
begin
  for falta in
    select * from (values
      ('tabela',  'veiculos',                 '', 'db/veiculos.sql'),
      ('tabela',  'financeiro_lancamentos',   '', 'db/financeiro-dashboards.sql'),
      ('tabela',  'visitantes_recorrentes',   '', 'db/visitas-recorrentes.sql'),
      ('tabela',  'convidados',               '', 'db/eventos-convidados.sql'),
      ('coluna',  'moradores',  'foto_url',       'db/morador-foto.sql'),
      ('coluna',  'encomendas', 'destinatario',   'db/encomendas-destinatario.sql'),
      ('funcao',  'sessao_mfa_ok()',          '', 'db/seguranca-mfa.sql'),
      ('coluna',  'reservas',   'avisos_enviados', 'db/melhorias-ciclo-1.sql'),
      ('funcao',  'auditar_mudanca()',        '', 'db/melhorias-ciclo-1.sql'),
      ('funcao',  'reservas_ocupadas(bigint, date, date)', '', 'db/melhorias-ciclo-1.sql')
    ) t(especie, nome, coluna, arquivo)
  loop
    if (falta.especie = 'funcao' and to_regprocedure('public.' || falta.nome) is null)
       or (falta.especie <> 'funcao' and to_regclass('public.' || falta.nome) is null)
       or (falta.especie = 'coluna' and not exists (
             select 1 from information_schema.columns where table_schema = 'public'
                and table_name = falta.nome and column_name = falta.coluna)) then
      raise exception 'Rode antes % (não achei %). Nada foi alterado.',
        falta.arquivo, falta.nome || case when falta.coluna <> '' then '.' || falta.coluna else '' end;
    end if;
  end loop;
end $$;

-- 1. Lista de moradores para quem nao precisa do cadastro inteiro: sem CPF e sem e-mail.
-- O telefone so aparece para a portaria (interfone) e para os gestores.
create or replace function moradores_lista(p_unidade bigint default null)
returns table (id bigint, nome text, tipo text, unidade_id bigint, identificador text, tem_email boolean, telefone text)
language sql stable security definer set search_path = public as $$
  select m.id, m.nome, m.tipo, m.unidade_id, u.identificador, coalesce(m.email, '') like '%@%',
         case when (select meu_papel()) in ('portaria','supervisor','sindico','subsindico','superadmin') then m.telefone end
    from moradores m left join unidades u on u.id = m.unidade_id
   where (select meu_papel()) in ('portaria','juridico','administradora','supervisor','sindico','subsindico','superadmin')
     and (p_unidade is null or m.unidade_id = p_unidade)
   order by m.id;
$$;
revoke execute on function moradores_lista(bigint) from public, anon;
grant execute on function moradores_lista(bigint) to authenticated;

-- Os gatilhos das visitas conferem o morador com o acesso de quem registra. Sem esta
-- funcao, a portaria pararia de registrar entrada quando perder a leitura do cadastro.
create or replace function morador_da_unidade(p_morador bigint, p_unidade bigint)
returns boolean language sql stable security definer set search_path = public as $$
  select evento_da_equipe() and exists (select 1 from moradores where id = p_morador and unidade_id = p_unidade);
$$;
revoke execute on function morador_da_unidade(bigint, bigint) from public, anon;
grant execute on function morador_da_unidade(bigint, bigint) to authenticated;

-- Mesmas funcoes de visitas-portaria.sql e visitas-recorrentes.sql; so muda essa conferencia.
create or replace function visitas_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  pessoa record;
  aut record;
  nome_login text;
begin
  if current_user <> 'authenticated' then
    return new;
  end if;
  select nome into nome_login from perfis where id = auth.uid();
  new.liberado_por_nome := btrim(regexp_replace(new.liberado_por_nome, '\s+', ' ', 'g'));

  if tg_op = 'INSERT' then
    new.registrado_por := auth.uid();
    new.registrado_por_nome := nome_login;
    new.criado_em := now();
    new.avisado_em := null;
    new.saida_registrada_por := null;
    new.saida_registrada_por_nome := null;
    if new.registro_tardio then
      if new.entrada_em is null or new.entrada_em > now() or new.entrada_em < now() - interval '48 hours' then
        raise exception 'O registro tardio aceita entradas das últimas 48 horas.';
      end if;
      if new.saida_em is not null then
        if new.saida_em > now() then
          raise exception 'A saída não pode estar no futuro.';
        end if;
        new.saida_registrada_por := auth.uid();
        new.saida_registrada_por_nome := nome_login;
      end if;
    else
      new.entrada_em := now();
      new.saida_em := null;
    end if;

    if new.liberacao_meio = 'pre_autorizacao' and new.autorizacao_id is null then
      raise exception 'Escolha a autorização do morador ou informe outro meio de liberação.';
    end if;
  else
    -- Autoria nao se reescreve, nem pela gestao.
    new.registrado_por := old.registrado_por;
    new.registrado_por_nome := old.registrado_por_nome;
    new.criado_em := old.criado_em;
    new.avisado_em := old.avisado_em;
    new.saida_registrada_por := old.saida_registrada_por;
    new.saida_registrada_por_nome := old.saida_registrada_por_nome;

    if coalesce(meu_papel(), '') not in ('sindico','subsindico','superadmin') then
      if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['saida_em','observacao']) then
        raise exception 'A portaria só registra a saída. Para corrigir a visita, fale com o síndico.';
      end if;
      if old.saida_em is not null and new.saida_em is distinct from old.saida_em then
        raise exception 'A saída desta visita já foi registrada.';
      end if;
      if old.saida_em is null and new.saida_em is not null then
        new.saida_em := now();
      end if;
    end if;

    if new.saida_em is null then
      new.saida_registrada_por := null;
      new.saida_registrada_por_nome := null;
    elsif new.saida_em is distinct from old.saida_em then
      new.saida_registrada_por := auth.uid();
      new.saida_registrada_por_nome := nome_login;
    end if;
  end if;

  if new.liberado_por_morador_id is not null
     and (tg_op = 'INSERT' or new.liberado_por_morador_id is distinct from old.liberado_por_morador_id
          or new.unidade_id is distinct from old.unidade_id)
     and not morador_da_unidade(new.liberado_por_morador_id, new.unidade_id) then
    raise exception 'O morador que liberou não é desta unidade.';
  end if;

  if new.autorizacao_id is not null
     and (tg_op = 'INSERT' or new.autorizacao_id is distinct from old.autorizacao_id) then
    select * into aut from visitantes where id = new.autorizacao_id;
    if not found or aut.status <> 'autorizado' then
      raise exception 'Esta autorização não está mais válida.';
    end if;
    if aut.unidade_id is distinct from new.unidade_id then
      raise exception 'A autorização é de outra unidade.';
    end if;
    if aut.tipo = 'entrega' then
      raise exception 'Entregador não entra com autorização do morador (Regimento, art. 13).';
    end if;
    if (new.entrada_em at time zone 'America/Maceio')::date
         not between coalesce(aut.validade_inicio, '-infinity'::date) and coalesce(aut.validade_fim, 'infinity'::date) then
      raise exception 'A autorização está fora da validade.';
    end if;
    -- Quem liberou e quem autorizou no portal, nao o que foi digitado no balcao.
    if char_length(btrim(coalesce(aut.criado_por_nome, ''))) between 2 and 120 then
      new.liberado_por_nome := btrim(aut.criado_por_nome);
    end if;
  end if;

  -- So reavalia quando o que importa mudou: registrar a saida nunca pode travar.
  if new.tipo in ('prestador','entrega')
     and (tg_op = 'INSERT' or new.tipo is distinct from old.tipo or new.pessoa_id is distinct from old.pessoa_id) then
    select nome, documento_tipo, documento_numero, menor into pessoa
      from pessoas_visitantes where id = new.pessoa_id;
    if pessoa.menor or pessoa.documento_tipo is null or pessoa.documento_numero is null
       or pessoa.nome !~ '\S\s+\S' then
      raise exception 'Prestador e entregador precisam de nome completo e documento (Regimento, art. 11).';
    end if;
  end if;
  if new.tipo = 'entrega'
     and (new.liberacao_meio <> 'administracao' or char_length(btrim(coalesce(new.observacao, ''))) < 5) then
    raise exception 'Entregador só entra com autorização do síndico ou da administração e justificativa (Regimento, art. 13).';
  end if;
  return new;
end $$;

create or replace function visitantes_recorrentes_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  pessoa record;
  nome_login text;
begin
  new.autorizado_por_nome := btrim(regexp_replace(new.autorizado_por_nome, '\s+', ' ', 'g'));
  new.atualizado_em := now();
  if current_user <> 'authenticated' then
    return new;
  end if;
  -- Antes da RLS, para a recusa sair com a mensagem certa.
  if coalesce(meu_papel(), '') not in ('portaria','supervisor','sindico','subsindico','superadmin') then
    raise exception 'Sem permissão para cadastrar recorrente.' using errcode = '42501';
  end if;
  select nome into nome_login from perfis where id = auth.uid();

  if tg_op = 'INSERT' then
    new.criado_por := auth.uid();
    new.criado_por_nome := nome_login;
    new.criado_em := now();
    new.encerrado_em := null;
    new.encerrado_por := null;
    new.encerrado_por_nome := null;
  else
    if old.encerrado_em is not null then
      raise exception 'Este recorrente já foi encerrado. Cadastre de novo se a pessoa voltar a vir.';
    end if;
    -- Encerrar nao reescreve mais nada.
    if new.encerrado_em is not null then
      new := old;
      new.encerrado_em := now();
      new.encerrado_por := auth.uid();
      new.encerrado_por_nome := nome_login;
      new.atualizado_em := now();
      return new;
    end if;
    new.pessoa_id := old.pessoa_id;
    new.unidade_id := old.unidade_id;
    new.criado_por := old.criado_por;
    new.criado_por_nome := old.criado_por_nome;
    new.criado_em := old.criado_em;
    new.encerrado_por := null;
    new.encerrado_por_nome := null;
  end if;

  if (tg_op = 'INSERT' or new.valido_ate is distinct from old.valido_ate)
     and (new.valido_ate < hoje or new.valido_ate > hoje + 90) then
    raise exception 'A validade do recorrente vai de hoje a no máximo 90 dias.';
  end if;

  if new.autorizado_por_morador_id is not null
     and (tg_op = 'INSERT' or new.autorizado_por_morador_id is distinct from old.autorizado_por_morador_id)
     and not morador_da_unidade(new.autorizado_por_morador_id, new.unidade_id) then
    raise exception 'O morador que autorizou não é desta unidade.';
  end if;

  select nome, documento_tipo, documento_numero, menor, foto_caminho into pessoa
    from pessoas_visitantes where id = new.pessoa_id;
  if pessoa.menor or pessoa.foto_caminho is null then
    raise exception 'Recorrente precisa de foto no cadastro. Menor de idade e quem recusou a foto entram pelo registro comum.';
  end if;
  if new.tipo = 'prestador'
     and (pessoa.documento_tipo is null or pessoa.documento_numero is null or pessoa.nome !~ '\S\s+\S') then
    raise exception 'Prestador precisa de nome completo e documento (Regimento, art. 11).';
  end if;
  return new;
end $$;

create or replace function visitas_recorrente()
returns trigger language plpgsql set search_path = public as $$
declare
  r visitantes_recorrentes;
  dia date;
begin
  if current_user <> 'authenticated' then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    new.recorrente_id := old.recorrente_id;
    return new;
  end if;
  if new.recorrente_id is null then
    if new.liberacao_meio = 'recorrente' then
      raise exception 'Escolha o cadastro de recorrente ou informe outro meio de liberação.';
    end if;
    return new;
  end if;

  select * into r from visitantes_recorrentes where id = new.recorrente_id;
  if not found or r.encerrado_em is not null then
    raise exception 'Este cadastro de recorrente foi encerrado. Registre a entrada pelo formulário.';
  end if;
  if r.pessoa_id <> new.pessoa_id then
    raise exception 'O cadastro de recorrente é de outra pessoa.';
  end if;
  dia := (case when new.registro_tardio and new.entrada_em is not null then new.entrada_em else now() end
          at time zone 'America/Maceio')::date;
  if dia > r.valido_ate then
    raise exception 'O cadastro de recorrente venceu em %. Confirme com o morador e renove.', to_char(r.valido_ate, 'DD/MM/YYYY');
  end if;
  if dia < (r.criado_em at time zone 'America/Maceio')::date then
    raise exception 'Esta entrada é anterior ao cadastro de recorrente. Registre pelo formulário.';
  end if;
  if not exists (select 1 from pessoas_visitantes p where p.id = r.pessoa_id and p.foto_caminho is not null) then
    raise exception 'Este recorrente está sem foto. Registre pelo formulário e tire a foto.';
  end if;

  new.unidade_id := r.unidade_id;
  new.tipo := r.tipo;
  new.liberado_por_nome := r.autorizado_por_nome;
  -- So mantem o vinculo se o morador continua na unidade.
  new.liberado_por_morador_id := case when morador_da_unidade(r.autorizado_por_morador_id, r.unidade_id)
                                  then r.autorizado_por_morador_id end;
  new.liberacao_meio := 'recorrente';
  new.autorizacao_id := null;
  return new;
end $$;

-- 2. Proprietario que aluga: o uso das areas e servicos e do locatario (Regimento, arts. 44,
-- 138 e 221).
alter table moradores add column if not exists nao_reside boolean not null default false;

-- 'dono_fora'         -> proprietario marcado como "nao mora aqui" na unidade do login
-- 'residente_alugado' -> quem mora na unidade desse proprietario
-- 'comum'             -> todo o resto, inclusive login sem cadastro ligado e outro
--                        proprietario da mesma unidade que nao esteja marcado
create or replace function minha_situacao()
returns text language sql stable security definer set search_path = public as $$
  select case
    when bool_or(user_id = auth.uid() and tipo = 'proprietario' and nao_reside) then 'dono_fora'
    when bool_or(tipo = 'proprietario' and nao_reside) and bool_or(user_id = auth.uid())
     and not bool_or(coalesce(user_id = auth.uid(), false) and tipo = 'proprietario') then 'residente_alugado'
    else 'comum' end
  from moradores where unidade_id = minha_unidade();
$$;

-- A unidade em que o login mora: e a que vale para encomenda, visita, reserva, evento e veiculo.
create or replace function minha_moradia()
returns bigint language sql stable security definer set search_path = public as $$
  select minha_unidade() where minha_situacao() <> 'dono_fora';
$$;

-- So vale na unidade marcada como alugada: em todas as outras nada muda. Quem mora com o
-- inquilino e nao tem data propria segue a data do contrato da unidade.
create or replace function morando_desde()
returns date language sql stable security definer set search_path = public as $$
  select coalesce(max(contrato_inicio) filter (where user_id = auth.uid()), max(contrato_inicio)) from moradores
   where unidade_id = minha_unidade() and tipo = 'inquilino'
     and minha_situacao() = 'residente_alugado';
$$;

-- Chamado: quem alugou ve so o que abriu, e quem mora nao ve o que o proprietario abriu.
create or replace function chamado_visivel(p_aberto_por uuid, p_criado_em timestamptz)
returns boolean language sql stable security definer set search_path = public as $$
  select case minha_situacao()
    when 'comum' then true
    when 'dono_fora' then coalesce(p_aberto_por = auth.uid(), false)
    else coalesce(p_aberto_por = auth.uid(), false)
      or ((p_criado_em at time zone 'America/Maceio')::date >= coalesce(morando_desde(), '-infinity'::date) and not exists (
            select 1 from moradores where unidade_id = minha_unidade() and tipo = 'proprietario'
               and nao_reside and user_id = p_aberto_por)) end;
$$;

revoke execute on function minha_situacao(), minha_moradia(), morando_desde(),
  chamado_visivel(uuid, timestamptz) from public, anon;
grant execute on function minha_situacao(), minha_moradia(), morando_desde(),
  chamado_visivel(uuid, timestamptz) to authenticated;

-- O (select ...) faz o banco calcular a funcao uma vez por consulta, e nao por linha.
drop policy if exists encomendas_morador_ler on encomendas;
create policy encomendas_morador_ler on encomendas for select to authenticated
  using (unidade_id = (select minha_moradia())
         and (recebida_em at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date)));
drop policy if exists storage_encomendas_propria on storage.objects;
create policy storage_encomendas_propria on storage.objects for select to authenticated
  using (bucket_id = 'encomendas' and (storage.foldername(name))[1] = (select minha_moradia())::text
         and (created_at at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date)));

-- O que a propria pessoa criou ela sempre ve, mesmo antes do inicio do contrato.
drop policy if exists visitantes_morador_ler on visitantes;
create policy visitantes_morador_ler on visitantes for select to authenticated
  using (unidade_id = (select minha_moradia()) and (criado_por = auth.uid()
         or (criado_em at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date))));
drop policy if exists visitantes_morador_criar on visitantes;
create policy visitantes_morador_criar on visitantes for insert to authenticated
  with check (unidade_id = (select minha_moradia()) or meu_papel() in ('portaria','supervisor','sindico','subsindico'));
drop policy if exists visitantes_morador_upd on visitantes;
create policy visitantes_morador_upd on visitantes for update to authenticated
  using (unidade_id = (select minha_moradia())) with check (unidade_id = (select minha_moradia()));

drop policy if exists reservas_ler_propria on reservas;
create policy reservas_ler_propria on reservas for select to authenticated
  using (unidade_id = (select minha_moradia()) and (solicitado_por = auth.uid()
         or (criado_em at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date))));
drop policy if exists reservas_inserir on reservas;
create policy reservas_inserir on reservas for insert to authenticated
  with check (unidade_id = (select minha_moradia()) or meu_papel() in ('portaria','supervisor','sindico','subsindico'));
drop policy if exists reservas_atualizar_propria on reservas;
create policy reservas_atualizar_propria on reservas for update to authenticated
  using (unidade_id = (select minha_moradia()))
  with check (unidade_id = (select minha_moradia()) and status in ('solicitada','cancelada'));

drop policy if exists veiculos_morador on veiculos;
create policy veiculos_morador on veiculos for all to authenticated
  using (unidade_id = (select minha_moradia())) with check (unidade_id = (select minha_moradia()));

-- A lista de convidados segue esta politica.
drop policy if exists eventos_ler on eventos;
create policy eventos_ler on eventos for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin')
         or (meu_papel() = 'morador' and unidade_id = (select minha_moradia()) and fim > now() - interval '30 days'
             and (criado_por = auth.uid()
               or (criado_em at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date)))));

drop policy if exists cobrancas_morador_ler on cobrancas;
create policy cobrancas_morador_ler on cobrancas for select to authenticated
  using (unidade_id = (select minha_unidade()) and (select minha_situacao()) <> 'residente_alugado');

drop policy if exists advertencias_propria on advertencias;
create policy advertencias_propria on advertencias for select to authenticated
  using (unidade_id = (select minha_unidade()) and data_ocorrencia >= (select coalesce(morando_desde(), '-infinity'::date)));

drop policy if exists chamados_morador_ler on chamados;
create policy chamados_morador_ler on chamados for select to authenticated
  using (unidade_id = (select minha_unidade()) and chamado_visivel(aberto_por, criado_em));
drop policy if exists chamados_morador_upd on chamados;
create policy chamados_morador_upd on chamados for update to authenticated
  using (unidade_id = (select minha_unidade()) and chamado_visivel(aberto_por, criado_em))
  with check (unidade_id = (select minha_unidade()) and status in ('aberto','cancelado'));

-- Quem alugou ve o proprio cadastro e o do inquilino; quem mora nao ve o do proprietario.
-- moradores_propria_ler era uma copia de moradores_propria.
drop policy if exists moradores_propria_ler on moradores;
drop policy if exists moradores_propria on moradores;
create policy moradores_propria on moradores for select to authenticated
  using (unidade_id = (select minha_unidade()) and case (select minha_situacao())
           when 'dono_fora' then user_id is not distinct from auth.uid() or tipo = 'inquilino'
           when 'residente_alugado' then tipo <> 'proprietario'
           else true end);
drop policy if exists moradores_familia_inserir on moradores;
create policy moradores_familia_inserir on moradores for insert to authenticated
  with check (unidade_id = (select minha_unidade()) and tipo <> 'proprietario'
              and (tipo = 'inquilino' or (select minha_situacao()) <> 'dono_fora'));
drop policy if exists moradores_familia_editar on moradores;
create policy moradores_familia_editar on moradores for update to authenticated
  using (unidade_id = (select minha_unidade()) and tipo <> 'proprietario'
         and (tipo = 'inquilino' or (select minha_situacao()) <> 'dono_fora'))
  with check (unidade_id = (select minha_unidade()) and tipo <> 'proprietario'
              and (tipo = 'inquilino' or (select minha_situacao()) <> 'dono_fora'));
drop policy if exists moradores_familia_excluir on moradores;
create policy moradores_familia_excluir on moradores for delete to authenticated
  using (unidade_id = (select minha_unidade()) and tipo <> 'proprietario'
         and (tipo = 'inquilino' or (select minha_situacao()) <> 'dono_fora'));

-- A foto do cadastro segue a linha do cadastro.
drop policy if exists storage_moradores_fotos_propria on storage.objects;
create policy storage_moradores_fotos_propria on storage.objects for select to authenticated
  using (bucket_id = 'moradores-fotos' and (storage.foldername(name))[1] = (select minha_unidade())::text
         and ((select minha_situacao()) = 'comum' or exists (select 1 from moradores m where m.foto_url = objects.name)));

-- Mesma funcao de seguranca-lote4.sql, com a marca de quem nao mora e a protecao do que
-- define a situacao do inquilino: sem ela, ele mudaria a data do contrato ou apagaria o
-- proprio cadastro para voltar a ver o que e do proprietario e do inquilino anterior.
create or replace function moradores_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op <> 'DELETE' then
    new.nao_reside := coalesce(new.nao_reside, false) and new.tipo = 'proprietario';
    if new.nao_reside is distinct from coalesce(old.nao_reside, false)
       and sessao_sem_gestao(array['supervisor','sindico','subsindico']) then
      raise exception 'Só a gestão marca quem não mora na unidade.';
    end if;
  end if;
  if not (current_user = 'authenticated' and meu_papel() = 'morador') then
    return coalesce(new, old);
  end if;

  if tg_op = 'INSERT' then
    if new.user_id is not null then
      raise exception 'O vínculo com login é feito pela gestão.';
    end if;
    if new.biometria_id is not null then
      raise exception 'A biometria é cadastrada pela gestão.';
    end if;
    return new;
  end if;

  if old.user_id is not null and old.user_id <> auth.uid() then
    raise exception 'Este cadastro tem login próprio; só a pessoa ou a gestão pode alterá-lo.';
  end if;
  if tg_op = 'UPDATE' and new.user_id is distinct from old.user_id then
    raise exception 'O vínculo com login é feito pela gestão.';
  end if;
  if tg_op = 'UPDATE' and new.biometria_id is distinct from old.biometria_id then
    raise exception 'A biometria é cadastrada pela gestão.';
  end if;
  if old.user_id = auth.uid() and minha_situacao() = 'residente_alugado'
     and (tg_op = 'DELETE' or (new.tipo, new.contrato_inicio) is distinct from (old.tipo, old.contrato_inicio)) then
    raise exception 'Em unidade alugada, só a gestão exclui este cadastro ou muda o tipo e o início do contrato.';
  end if;
  return coalesce(new, old);
end $$;

-- Mesmas funcoes de visitas-portaria.sql, visitas-recorrentes.sql, eventos-convidados.sql e
-- melhorias-ciclo-1.sql, com a moradia no lugar da unidade do login.
create or replace function visitas_da_minha_unidade(p_dias int default 30)
returns table (id bigint, entrada_em timestamptz, saida_em timestamptz, tipo text, nome text,
               liberado_por_nome text, liberacao_meio text, acompanhantes int)
language sql stable security definer set search_path = public as $$
  select v.id, v.entrada_em, v.saida_em, v.tipo, p.nome,
         v.liberado_por_nome, v.liberacao_meio, v.acompanhantes
    from visitas v join pessoas_visitantes p on p.id = v.pessoa_id
   where meu_papel() = 'morador'
     and v.unidade_id = minha_moradia()
     and v.entrada_em >= now() - make_interval(days => least(greatest(coalesce(p_dias, 30), 1), 90))
     and (v.entrada_em at time zone 'America/Maceio')::date >= (select coalesce(morando_desde(), '-infinity'::date))
   order by v.entrada_em desc
   limit 200;
$$;

create or replace function recorrentes_da_minha_unidade()
returns table (id bigint, nome text, tipo text, valido_ate date, autorizado_por_nome text, criado_em timestamptz)
language sql stable security definer set search_path = public as $$
  select r.id, p.nome, r.tipo, r.valido_ate, r.autorizado_por_nome, r.criado_em
    from visitantes_recorrentes r join pessoas_visitantes p on p.id = r.pessoa_id
   where meu_papel() = 'morador'
     and r.unidade_id = minha_moradia()
     and r.encerrado_em is null
     and r.valido_ate >= (now() at time zone 'America/Maceio')::date
   order by p.nome
   limit 200;
$$;

create or replace function reservas_ocupadas(p_area bigint, p_de date, p_ate date)
returns table (data date, hora_inicio time, hora_fim time)
language sql stable security definer set search_path = public as $$
  select r.data, r.hora_inicio, r.hora_fim
    from reservas r
   where perfil_ativo() and not (meu_papel() = 'morador' and minha_situacao() = 'dono_fora')
     and r.area_id = p_area and r.status = 'confirmada'
     and r.data between p_de and p_ate
   order by r.data, r.hora_inicio nulls first
   limit 500;
$$;

create or replace function evento_salvar(
  p_id bigint, p_titulo text, p_area_id bigint, p_reserva_id bigint,
  p_inicio timestamptz, p_fim timestamptz, p_nomes text[],
  p_unidade_id bigint default null, p_responsavel text default null, p_originais text[] default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  equipe boolean := evento_da_equipe();
  autor text := (select nome from perfis where id = auth.uid());
  ev eventos;
  area areas_comuns;
  res reservas;
  uni bigint;
  teto int := 100;
  total int;
begin
  if equipe then
    uni := p_unidade_id;
  elsif meu_papel() = 'morador' then
    uni := minha_moradia();
    if uni is null and minha_unidade() is not null then
      raise exception 'Com a unidade alugada, só quem mora nela cadastra evento (Regimento, arts. 44, 138 e 221).' using errcode = '42501';
    end if;
  else
    raise exception 'Sem permissão para cadastrar evento.' using errcode = '42501';
  end if;
  if uni is null or not exists (select 1 from unidades where id = uni) then
    raise exception 'Escolha a unidade do evento.';
  end if;
  -- Um por vez na unidade: sem isso, dois envios juntos passariam do limite.
  perform pg_advisory_xact_lock(hashtext('eventos'), uni::int);

  if p_id is not null then
    select * into ev from eventos where id = p_id for update;
    if not found or ev.unidade_id <> uni then
      raise exception 'Evento não encontrado.' using errcode = '42501';
    end if;
    if ev.cancelado_em is not null or ev.encerrado_em is not null or ev.fim < now() then
      raise exception 'Este evento já terminou ou foi cancelado.';
    end if;
  elsif not equipe and (select count(*) from eventos where unidade_id = uni and cancelado_em is null
                         and encerrado_em is null and fim > now()) >= 10 then
    raise exception 'A unidade já tem 10 eventos marcados. Cancele algum antes de criar outro.';
  end if;

  if char_length(evento_texto(p_titulo)) not between 2 and 80 then
    raise exception 'Dê um nome ao evento (até 80 letras).';
  end if;
  if equipe and char_length(evento_texto(p_responsavel)) not between 2 and 120 then
    raise exception 'Informe o morador que pediu o evento.';
  end if;
  if p_inicio is null or p_fim is null or p_fim <= p_inicio or p_fim > p_inicio + interval '16 hours' then
    raise exception 'Confira o horário: o evento termina depois do início e dura no máximo 16 horas.';
  end if;
  if p_fim < now() or (p_id is null and (p_inicio at time zone 'America/Maceio')::date < hoje) then
    raise exception 'A data do evento já passou.';
  end if;
  if (p_inicio at time zone 'America/Maceio')::date > hoje + 90 then
    raise exception 'O evento pode ser marcado com até 90 dias de antecedência.';
  end if;

  if p_reserva_id is not null then
    select * into res from reservas where id = p_reserva_id;
    if not found or res.unidade_id is distinct from uni then
      raise exception 'A reserva não é desta unidade.' using errcode = '42501';
    end if;
    if res.status not in ('solicitada','confirmada') then
      raise exception 'Esta reserva foi recusada ou cancelada.';
    end if;
    if res.data <> (p_inicio at time zone 'America/Maceio')::date then
      raise exception 'A data do evento é diferente da data da reserva (%).', to_char(res.data, 'DD/MM/YYYY');
    end if;
  end if;
  if coalesce(res.area_id, p_area_id) is not null then
    select * into area from areas_comuns where id = coalesce(res.area_id, p_area_id) and ativo is not false;
    if not found then
      raise exception 'Área não encontrada.';
    end if;
    if area.max_convidados = 0 then
      raise exception '%: esta área não recebe evento com convidados.', area.nome;
    end if;
    teto := coalesce(area.max_convidados, teto);
  end if;

  -- Dois eventos da unidade na mesma area e hora somariam duas listas e passariam do limite.
  if area.id is not null and exists (select 1 from eventos e where e.unidade_id = uni and e.area_id = area.id
       and e.id is distinct from p_id and e.cancelado_em is null and e.encerrado_em is null
       and (e.inicio, e.fim) overlaps (p_inicio, p_fim)) then
    raise exception 'A unidade já tem um evento nesta área e horário. Altere a lista dele.';
  end if;
  -- Com a festa em andamento, trocar o local mudaria o limite de quem ja entrou.
  if p_id is not null and (area.id is distinct from ev.area_id or p_reserva_id is distinct from ev.reserva_id or p_inicio <> ev.inicio)
     and exists (select 1 from convidados where evento_id = p_id and chegou_em is not null) then
    raise exception 'Já chegaram convidados: o local, a data e o início não mudam mais. A lista e o término, sim.';
  end if;

  if p_id is null then
    insert into eventos (unidade_id, titulo, area_id, local_nome, reserva_id, inicio, fim, limite,
                         responsavel_nome, criado_por, criado_por_nome)
    values (uni, evento_texto(p_titulo), area.id, coalesce(area.nome, 'Apartamento'), p_reserva_id, p_inicio, p_fim, teto,
            case when equipe then evento_texto(p_responsavel) else left(coalesce(nullif(evento_texto(autor), ''), 'Morador'), 120) end,
            auth.uid(), autor)
    returning * into ev;
  else
    update eventos set titulo = evento_texto(p_titulo), area_id = area.id, local_nome = coalesce(area.nome, 'Apartamento'),
           reserva_id = p_reserva_id, inicio = p_inicio, fim = p_fim, limite = teto,
           responsavel_nome = case when equipe then evento_texto(p_responsavel) else responsavel_nome end
     where id = p_id returning * into ev;
  end if;

  if p_nomes is null or cardinality(p_nomes) > 500 then
    raise exception 'Confira a lista de convidados: ela não foi enviada ou tem nomes demais.';
  end if;
  if exists (select 1 from unnest(p_nomes) n where char_length(evento_texto(n)) not between 2 and 120) then
    raise exception 'Cada convidado precisa de um nome de 2 a 120 letras.';
  end if;
  -- Quem ja chegou ou foi liberado na portaria fica, mesmo que saia da lista enviada. p_originais
  -- e a lista que a tela mostrava: nome incluido por outra pessoa nesse meio-tempo tambem fica.
  delete from convidados c where c.evento_id = ev.id and c.chegou_em is null and c.liberado_por_nome is null
     and not exists (select 1 from unnest(p_nomes) n where evento_chave(n) = c.nome_chave)
     and (p_originais is null or exists (select 1 from unnest(p_originais) o where evento_chave(o) = c.nome_chave));
  insert into convidados (evento_id, nome, nome_chave)
    select distinct on (evento_chave(n)) ev.id, evento_texto(n), evento_chave(n)
      from unnest(p_nomes) with ordinality t(n, i) order by evento_chave(n), i
  on conflict (evento_id, nome_chave) do nothing;

  select count(*) into total from convidados where evento_id = ev.id;
  if total > teto then
    raise exception 'A lista tem % nomes e o limite para % é de % convidados.', total, ev.local_nome, teto;
  end if;
  perform evento_auditar(case when p_id is null then 'registrar' else 'atualizar' end, ev.id,
                         'Evento nº ' || ev.id || ' com ' || total || ' convidados');
  return ev.id;
end $$;

create or replace function evento_cancelar(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
declare ev eventos;
begin
  select * into ev from eventos where id = p_id for update;
  if not found or not (evento_da_equipe() or (coalesce(meu_papel(), '') = 'morador' and coalesce(ev.unidade_id = minha_moradia(), false))) then
    raise exception 'Evento não encontrado.' using errcode = '42501';
  end if;
  if ev.cancelado_em is not null then return; end if;
  if ev.encerrado_em is not null or ev.fim < now() then
    raise exception 'Este evento já terminou.';
  end if;
  if exists (select 1 from convidados where evento_id = p_id and chegou_em is not null) then
    raise exception 'Já chegaram convidados. Peça à portaria para encerrar o evento.';
  end if;
  update eventos set cancelado_em = now() where id = p_id;
  perform evento_auditar('cancelar', p_id, 'Evento nº ' || p_id || ' cancelado');
end $$;

-- 3. Multa: defesa, entrega, recurso e decisao (Regimento, arts. 270 e 271).
create table if not exists feriados (
  data date primary key,
  nome text not null
);
alter table feriados enable row level security;
drop policy if exists feriados_ler on feriados;
create policy feriados_ler on feriados for select to authenticated using (perfil_ativo());
grant select on feriados to authenticated, service_role;

-- Nacionais (com a Paixao de Cristo e o 20/11 da Lei 14.759/2023), 08/07 de Sergipe, 17/03
-- e, de Aracaju, 24/06 e Corpus Christi (Lei municipal 3.805/2009, calendario do TRE-SE) e 08/12
-- (so a imprensa confirma). Na duvida o prazo fica maior. Ponto facultativo conta como dia util.
insert into feriados (data, nome)
select make_date(ano, mes, dia), nome
  from generate_series(2026, 2028) ano, (values
    (1, 1, 'Confraternização Universal'), (3, 17, 'Aniversário de Aracaju'), (4, 21, 'Tiradentes'),
    (5, 1, 'Dia do Trabalho'), (6, 24, 'São João'), (7, 8, 'Emancipação de Sergipe'),
    (9, 7, 'Independência do Brasil'), (10, 12, 'Nossa Senhora Aparecida'), (11, 2, 'Finados'),
    (11, 15, 'Proclamação da República'), (11, 20, 'Consciência Negra'), (12, 8, 'Nossa Senhora da Conceição'),
    (12, 25, 'Natal')) f(mes, dia, nome)
union all values (date '2026-04-03', 'Paixão de Cristo'), ('2027-03-26', 'Paixão de Cristo'), ('2028-04-14', 'Paixão de Cristo'),
  ('2026-06-04', 'Corpus Christi'), ('2027-05-27', 'Corpus Christi'), ('2028-06-15', 'Corpus Christi')
on conflict (data) do nothing;

-- O dia de partida nao conta. Sabado nao e dia util.
create or replace function somar_dias_uteis(d date, n int)
returns date language plpgsql stable strict security definer set search_path = public as $$
begin
  if n not between 0 and 366 then
    raise exception 'Informe de 0 a 366 dias úteis.';
  end if;
  while n > 0 loop
    d := d + 1;
    if extract(isodow from d) < 6 and not exists (select 1 from feriados where data = d) then
      n := n - 1;
    end if;
  end loop;
  return d;
end $$;
revoke execute on function somar_dias_uteis(date, int) from public, anon;
grant execute on function somar_dias_uteis(date, int) to authenticated;

-- So o superadmin muda: a cota e o limite do proprio sindico na multa.
create table if not exists condominio_config (
  chave text primary key,
  valor numeric not null
);
alter table condominio_config enable row level security;
drop policy if exists condominio_config_ler on condominio_config;
create policy condominio_config_ler on condominio_config for select to authenticated using (perfil_ativo());
drop policy if exists zz_superadmin_tudo on condominio_config;
create policy zz_superadmin_tudo on condominio_config for all to authenticated
  using (meu_papel() = 'superadmin') with check (meu_papel() = 'superadmin');
grant select, insert, update, delete on condominio_config to authenticated, service_role;
insert into condominio_config (chave, valor) values ('cota', 395.00) on conflict (chave) do nothing;

alter table advertencias
  add column if not exists defesa_ate date,
  add column if not exists defesa_texto text,
  add column if not exists defesa_em timestamptz,
  add column if not exists defesa_resposta text,
  add column if not exists recurso_ate date,
  add column if not exists recurso_texto text,
  add column if not exists recurso_em timestamptz,
  add column if not exists recurso_papel_em date,
  add column if not exists parecer_ate date,
  add column if not exists decisao text check (decisao in ('mantida','reduzida','convertida','cancelada')),
  add column if not exists decisao_texto text,
  add column if not exists decisao_em timestamptz,
  add column if not exists decisao_por uuid,
  add column if not exists valor_original numeric(10,2),
  add column if not exists entrega_em date,
  add column if not exists entrega_meio text,
  add column if not exists entrega_testemunhas text,
  add column if not exists excecao_ata text;
alter table advertencia_provas add column if not exists visivel_morador boolean not null default false;

create or replace function advertencias_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  -- O que vale e o recurso assinado; enquanto ele nao chega, conta o envio pelo portal.
  recebido date := coalesce(new.recurso_papel_em, (new.recurso_em at time zone 'America/Maceio')::date);
  recebido_antes date;
  decidiu boolean;
  cota numeric;
  teto numeric;
begin
  if tg_op = 'UPDATE' then
    recebido_antes := coalesce(old.recurso_papel_em, (old.recurso_em at time zone 'America/Maceio')::date);
  end if;
  decidiu := new.decisao is distinct from old.decisao;

  if current_user = 'authenticated'
     and (new.defesa_texto, new.defesa_em, new.recurso_texto, new.recurso_em)
         is distinct from (old.defesa_texto, old.defesa_em, old.recurso_texto, old.recurso_em) then
    raise exception 'A defesa e o recurso são escritos pelo morador, no portal.';
  end if;

  if not decidiu then
    new.decisao_em := old.decisao_em;
    new.decisao_por := old.decisao_por;
    new.valor_original := old.valor_original;
  elsif new.decisao is null then
    new.decisao_em := null;
    new.decisao_por := null;
  else
    new.decisao_em := now();
    new.decisao_por := coalesce(auth.uid(), new.decisao_por);
    new.valor_original := old.valor_original;
    if new.decisao = 'cancelada' and char_length(btrim(coalesce(new.decisao_texto, ''))) < 5 then
      raise exception 'Informe o motivo do cancelamento.';
    end if;
    if new.decisao in ('reduzida','convertida') then
      if old.tipo is distinct from 'multa' then
        raise exception 'Só uma multa pode ser reduzida ou virar advertência.';
      end if;
      new.valor_original := coalesce(old.valor_original, old.valor);
    end if;
    if new.decisao = 'reduzida' and coalesce(new.valor > 0 and new.valor < old.valor, false) is false then
      raise exception 'Informe o novo valor da multa, menor que o atual.';
    end if;
    if new.decisao = 'convertida' then
      new.tipo := 'advertencia';
      new.valor := null;
    end if;
    if new.decisao in ('cancelada','convertida') or recebido is not null then
      new.status := 'encerrada';
    end if;
  end if;

  -- O Conselho tem 10 dias corridos para o parecer (art. 271, III).
  if recebido is distinct from recebido_antes then
    if new.parecer_ate is not distinct from old.parecer_ate then
      new.parecer_ate := recebido + 10;
    end if;
    -- A decisao sobre a defesa sai do caminho para caber a do recurso; o texto dela fica guardado.
    if recebido_antes is null and not decidiu and new.decisao in ('mantida','reduzida')
       and (new.decisao_em at time zone 'America/Maceio')::date <= recebido then
      new.defesa_resposta := coalesce(new.decisao_texto, new.defesa_resposta);
      new.decisao := null;
      new.decisao_texto := null;
      new.decisao_em := null;
      new.decisao_por := null;
    end if;
    if new.decisao is null then
      new.status := case when recebido is null then 'aberta' else 'recorrida' end;
    end if;
  end if;

  -- So confere o valor quando ele muda: multa antiga fora da faixa continua editavel.
  if new.tipo = 'multa' and new.valor is not null
     and (tg_op = 'INSERT' or (new.tipo, new.valor, new.excecao_ata) is distinct from (old.tipo, old.valor, old.excecao_ata)) then
    select valor into cota from condominio_config where chave = 'cota';
    teto := cota * case when btrim(coalesce(new.excecao_ata, '')) <> '' then 10 else 4 end;
    if (new.valor < cota * 0.5 and new.decisao is distinct from 'reduzida')
       or new.valor > teto then
      raise exception 'A multa vai de % a % (Regimento, art. 270, III). Acima disso, até % e só com a ata da assembleia.',
        auditoria_valor('valor', (cota * 0.5)::text), auditoria_valor('valor', (cota * 4)::text), auditoria_valor('valor', (cota * 10)::text);
    end if;
  end if;

  -- O Worker so marca notificado_em; quem entrega em maos informa entrega_em.
  if new.entrega_em is not null and new.notificado_em is null then
    new.notificado_em := now();
  end if;
  -- A defesa pode chegar com a ficha ja aberta na tela da gestao: aqui ninguem passa por cima dela.
  if new.tipo = 'multa' and new.notificado_em is not null and old.notificado_em is null
     and new.decisao is null and new.defesa_em is not null and btrim(coalesce(new.defesa_resposta, '')) = '' then
    raise exception 'O morador enviou uma defesa. Leia e responda antes de aplicar a multa.';
  end if;
  if new.tipo = 'multa' then
    if new.notificado_em is distinct from old.notificado_em and new.entrega_em is null then
      new.entrega_em := (new.notificado_em at time zone 'America/Maceio')::date;
    end if;
    if new.entrega_em is distinct from old.entrega_em and new.recurso_ate is not distinct from old.recurso_ate then
      new.recurso_ate := somar_dias_uteis(new.entrega_em, 5);
    end if;
  end if;
  return new;
end $$;

drop trigger if exists advertencias_regras on advertencias;
create trigger advertencias_regras before insert or update on advertencias
  for each row execute function advertencias_regras();

-- Antes da notificacao grava a defesa; depois dela, o recurso. Uma vez cada.
create or replace function advertencia_manifestar(p_id bigint, p_texto text)
returns text language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  texto text := btrim(coalesce(p_texto, ''));
  adv advertencias;
begin
  select * into adv from advertencias
   where id = p_id and meu_papel() = 'morador' and unidade_id = minha_unidade()
     and data_ocorrencia >= coalesce(morando_desde(), '-infinity'::date)
     and (notificado_em is not null or defesa_ate is not null)
     for update;
  if not found then
    raise exception 'Registro não encontrado.' using errcode = '42501';
  end if;
  if char_length(texto) not between 10 and 5000 then
    raise exception 'Escreva de 10 a 5.000 letras.';
  end if;

  if adv.notificado_em is null then
    if adv.defesa_em is not null then
      raise exception 'A defesa já foi enviada.';
    end if;
    if adv.decisao is not null or adv.defesa_ate < hoje then
      raise exception 'O prazo da defesa já terminou.';
    end if;
    update advertencias set defesa_texto = texto, defesa_em = now() where id = p_id;
    return 'defesa';
  end if;

  if adv.recurso_em is not null then
    raise exception 'O recurso já foi enviado.';
  end if;
  if adv.decisao in ('cancelada','convertida') or (adv.decisao is not null and adv.recurso_papel_em is not null) then
    raise exception 'Este registro já foi decidido.';
  end if;
  if adv.recurso_ate is null or adv.recurso_ate < hoje then
    raise exception 'O prazo do recurso já terminou.';
  end if;
  update advertencias set recurso_texto = texto, recurso_em = now() where id = p_id;
  return 'recurso';
end $$;
revoke execute on function advertencia_manifestar(bigint, text) from public, anon;
grant execute on function advertencia_manifestar(bigint, text) to authenticated;

-- A prova so aparece ao morador quando a gestao marca e a defesa foi aberta ou a multa saiu.
-- A consulta a advertencias passa pela politica dela (unidade e tempo de moradia), e a do
-- arquivo passa pela da prova.
drop policy if exists provas_morador_ler on advertencia_provas;
create policy provas_morador_ler on advertencia_provas for select to authenticated
  using (visivel_morador and exists (
    select 1 from advertencias a where a.id = advertencia_provas.advertencia_id
       and a.unidade_id = (select minha_unidade()) and (a.notificado_em is not null or a.defesa_ate is not null)));
drop policy if exists storage_provas_morador_ler on storage.objects;
create policy storage_provas_morador_ler on storage.objects for select to authenticated
  using (bucket_id = 'provas' and exists (
    select 1 from advertencia_provas p where p.caminho = objects.name and p.visivel_morador));

-- Mesmas funcoes de melhorias-ciclo-1.sql, com os campos novos. O texto da defesa, do recurso
-- e da decisao nao vai para a auditoria: aparece so que mudou.
create or replace function auditoria_valor(campo text, valor text)
returns text language sql stable set search_path = public as $$
  select coalesce(case
    when campo in ('vencimento','data_ocorrencia','defesa_ate','entrega_em','recurso_ate','recurso_papel_em','parecer_ate')
      then to_char(valor::date, 'DD/MM/YYYY')
    when campo = 'visivel_morador' then case when valor::boolean then 'sim' else 'não' end
    when campo in ('valor','valor_original') then 'R$ ' || translate(to_char(valor::numeric, 'FM99,999,990.00'), ',.', '.,')
    when campo = 'unidade_id' then (select identificador from unidades where id = valor::bigint)
    when campo = 'tipo' then replace(valor, 'advertencia', 'advertência')
    else valor end, 'vazio');
$$;

create or replace function auditar_mudanca()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  rotulos constant jsonb := '{"unidade_id":"unidade","morador_id":"morador","titulo":"título","descricao":"descrição",
    "data_ocorrencia":"data da ocorrência","status":"situação","vencimento":"vencimento","competencia":"competência",
    "linha_digitavel":"linha digitável","pix_copia_cola":"PIX","pago_em":"data do pagamento","id_externo":"número no banco",
    "retirada_em":"hora da retirada","retirado_por":"quem retirou","recebida_em":"hora da chegada","recebido_por":"quem recebeu",
    "destinatario":"destinatário","codigo_rastreio":"código de rastreio","foto_caminho":"foto","caminho":"arquivo",
    "registrado_por":"quem registrou","criado_por":"quem criou","criado_em":"data do registro",
    "advertencia_id":"número da advertência","decisao":"decisão","decisao_texto":"texto da decisão","valor_original":"valor original",
    "defesa_ate":"prazo da defesa","defesa_texto":"defesa","defesa_resposta":"resposta à defesa","recurso_ate":"prazo do recurso",
    "recurso_texto":"recurso","recurso_papel_em":"recurso em papel","parecer_ate":"prazo do parecer","entrega_em":"entrega",
    "entrega_meio":"meio da entrega","entrega_testemunhas":"testemunhas da entrega","excecao_ata":"ata da assembleia",
    "visivel_morador":"visível ao morador"}';
  -- Os unicos campos que aparecem com o antes e o depois.
  com_valor text[] := array['valor','status','unidade_id','vencimento','data_ocorrencia','decisao','defesa_ate','entrega_em',
    'recurso_ate','recurso_papel_em','parecer_ate','visivel_morador'];
  antes jsonb := to_jsonb(old);
  depois jsonb;
  multa advertencias;
  entidade_nome text;
  entidade_num bigint := old.id;
  unidade bigint;
  rotulo text;
  valores text;
  outros text;
  acao_nome text := 'atualizar';
begin
  if tg_table_name = 'advertencia_provas' then
    select * into multa from advertencias where id = old.advertencia_id;
    -- A multa foi excluida e levou a prova junto: a linha da multa basta.
    if not found then
      return null;
    end if;
    entidade_nome := 'advertencia';
    entidade_num := old.advertencia_id;
    unidade := multa.unidade_id;
    rotulo := 'Prova nº ' || old.id || ' da ' || case multa.tipo when 'multa' then 'multa' else 'advertência' end
      || ' nº ' || old.advertencia_id;
  else
    unidade := (antes ->> 'unidade_id')::bigint;
    entidade_nome := case tg_table_name when 'advertencias' then 'advertencia'
                       when 'cobrancas' then 'cobranca' else 'encomenda' end;
    rotulo := case when entidade_nome = 'cobranca' then 'Cobrança'
                   when entidade_nome = 'encomenda' then 'Encomenda'
                   when antes ->> 'tipo' = 'multa' then 'Multa' else 'Advertência' end || ' nº ' || old.id;
    if entidade_nome = 'advertencia' then
      com_valor := com_valor || 'tipo'::text;
    end if;
  end if;
  rotulo := rotulo || ', ' || coalesce((select identificador from unidades where id = unidade), 'sem unidade');

  if tg_op = 'DELETE' then
    select string_agg(coalesce(rotulos ->> k, k) || ' ' || auditoria_valor(k, antes ->> k), ', ' order by k desc)
      into valores from unnest(array['valor','status']) k where antes ->> k is not null;
    insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
    values ('excluir', entidade_nome, entidade_num,
            rotulo || ', excluída' || coalesce(': ' || valores, ''), 'fora do painel');
    return null;
  end if;

  depois := to_jsonb(new);
  -- Morador ou unidade excluidos so esvaziam a referencia: nao e acao sobre este registro.
  if depois ->> 'morador_id' is null
     and not exists (select 1 from moradores where id = (antes ->> 'morador_id')::bigint) then
    antes := antes || '{"morador_id":null}';
  end if;
  if depois ->> 'unidade_id' is null
     and not exists (select 1 from unidades where id = (antes ->> 'unidade_id')::bigint) then
    antes := antes || '{"unidade_id":null}';
  end if;
  -- Ficam de fora os carimbos automaticos: o campo que eles acompanham ja aparece.
  select string_agg(coalesce(rotulos ->> k, k) || ' de ' || auditoria_valor(k, antes ->> k)
                      || ' para ' || auditoria_valor(k, depois ->> k), '; ' order by k desc) filter (where k = any (com_valor)),
         string_agg(coalesce(rotulos ->> k, k), ', ' order by k) filter (where k <> all (com_valor))
    into valores, outros
    from jsonb_object_keys(depois) k
   where depois -> k is distinct from antes -> k and k <> all (array['notificado_em','lembrete_em','defesa_em','recurso_em','decisao_em','decisao_por']);
  if valores is null and outros is null then
    return null;
  end if;

  if antes ->> 'status' is distinct from depois ->> 'status' then
    acao_nome := case when depois ->> 'status' in ('paga','retirada') then 'baixar'
                      when depois ->> 'status' = 'cancelada' then 'cancelar' else 'atualizar' end;
  end if;
  if depois ->> 'decisao' = 'cancelada' and antes ->> 'decisao' is distinct from 'cancelada' then
    acao_nome := 'cancelar';
  end if;
  insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
  values (acao_nome, entidade_nome, entidade_num,
          rotulo || ': ' || concat_ws('; ', valores, 'mudou ' || outros), 'fora do painel');
  return null;
end $$;
-- A mensagem do limite da multa usa a mesma escrita de valor.
grant execute on function auditoria_valor(text, text) to authenticated;

-- 4. Encomenda: um lembrete por encomenda, e a baixa diz quem retirou.
alter table encomendas add column if not exists lembrete_em timestamptz;

create or replace function encomendas_regras()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.status = 'retirada' and old.status is distinct from 'retirada'
     and btrim(coalesce(new.retirado_por, '')) = '' then
    raise exception 'Informe o nome de quem retirou a encomenda.';
  end if;
  return new;
end $$;
drop trigger if exists encomendas_regras on encomendas;
create trigger encomendas_regras before insert or update on encomendas
  for each row execute function encomendas_regras();

-- 6. Saldo e receita de cada mes. As despesas continuam em financeiro_lancamentos.
create table if not exists financeiro_resumos (
  mes            date primary key,
  saldo          numeric(14,2),
  saldo_em       date,
  receita        numeric(14,2),
  observacao     text check (char_length(observacao) <= 1000),
  publicado      boolean not null default false,
  atualizado_em  timestamptz not null default now(),
  atualizado_por uuid
);
alter table financeiro_resumos enable row level security;
drop policy if exists financeiro_resumos_gerir on financeiro_resumos;
create policy financeiro_resumos_gerir on financeiro_resumos for all to authenticated
  using (meu_papel() in ('sindico','subsindico','administradora','superadmin'))
  with check (meu_papel() in ('sindico','subsindico','administradora','superadmin'));
drop policy if exists financeiro_resumos_ler on financeiro_resumos;
create policy financeiro_resumos_ler on financeiro_resumos for select to authenticated
  using (publicado and perfil_ativo());
grant select, insert, update, delete on financeiro_resumos to authenticated, service_role;

create or replace function financeiro_resumos_regras()
returns trigger language plpgsql set search_path = public as $$
begin
  new.mes := date_trunc('month', new.mes)::date;
  new.atualizado_em := now();
  new.atualizado_por := auth.uid();
  return new;
end $$;
drop trigger if exists financeiro_resumos_regras on financeiro_resumos;
create trigger financeiro_resumos_regras before insert or update on financeiro_resumos
  for each row execute function financeiro_resumos_regras();

-- 7. O morador encerra o recorrente da unidade onde mora.
create or replace function recorrente_encerrar_morador(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from visitantes_recorrentes
                  where id = p_id and meu_papel() = 'morador' and unidade_id = minha_moradia()) then
    raise exception 'Recorrente não encontrado.' using errcode = '42501';
  end if;
  update visitantes_recorrentes
     set encerrado_em = now(), encerrado_por = auth.uid(),
         encerrado_por_nome = (select nome from perfis where id = auth.uid())
   where id = p_id and encerrado_em is null;
end $$;
revoke execute on function recorrente_encerrar_morador(bigint) from public, anon;
grant execute on function recorrente_encerrar_morador(bigint) to authenticated;

-- 8. Resposta da IA sinalizada. So o Worker grava e apaga (depois de 90 dias).
create table if not exists ia_sinalizacoes (
  id         bigint generated always as identity primary key,
  usuario_id uuid,
  pergunta   text check (char_length(pergunta) <= 4000),
  resposta   text check (char_length(resposta) <= 20000),
  motivo     text check (char_length(motivo) <= 1000),
  criado_em  timestamptz not null default now()
);
alter table ia_sinalizacoes enable row level security;
drop policy if exists ia_sinalizacoes_ler on ia_sinalizacoes;
create policy ia_sinalizacoes_ler on ia_sinalizacoes for select to authenticated
  using (meu_papel() in ('sindico','superadmin'));
grant select on ia_sinalizacoes to authenticated;
grant select, insert, delete on ia_sinalizacoes to service_role;

-- Pedido de exclusao da conta: um em aberto por login.
create table if not exists pedidos_exclusao (
  id            bigint generated always as identity primary key,
  usuario_id    uuid not null,
  nome          text,
  email         text,
  unidade_id    bigint references unidades(id) on delete set null,
  motivo        text check (char_length(motivo) <= 1000),
  status        text not null default 'aberto' check (status in ('aberto','atendido','recusado')),
  criado_em     timestamptz not null default now(),
  resolvido_em  timestamptz,
  resolvido_por uuid
);
create unique index if not exists pedidos_exclusao_aberto_idx on pedidos_exclusao (usuario_id) where status = 'aberto';
alter table pedidos_exclusao enable row level security;
drop policy if exists pedidos_exclusao_ler on pedidos_exclusao;
create policy pedidos_exclusao_ler on pedidos_exclusao for select to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin') or (usuario_id = auth.uid() and perfil_ativo()));
drop policy if exists pedidos_exclusao_resolver on pedidos_exclusao;
create policy pedidos_exclusao_resolver on pedidos_exclusao for update to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin')) with check (meu_papel() in ('sindico','subsindico','superadmin'));
grant select, update on pedidos_exclusao to authenticated;
grant select, insert, update, delete on pedidos_exclusao to service_role;

create or replace function pedidos_exclusao_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  novo text := new.status;
begin
  if current_user = 'authenticated' then
    new := old;
    new.status := novo;
  end if;
  if new.status is distinct from old.status then
    new.resolvido_em := case when new.status <> 'aberto' then now() end;
    new.resolvido_por := case when new.status <> 'aberto' then coalesce(auth.uid(), new.resolvido_por) end;
  end if;
  return new;
end $$;
drop trigger if exists pedidos_exclusao_regras on pedidos_exclusao;
create trigger pedidos_exclusao_regras before update on pedidos_exclusao
  for each row execute function pedidos_exclusao_regras();

-- Repetir o pedido devolve o que ja esta aberto.
create or replace function pedir_exclusao(p_motivo text default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  pedido bigint;
begin
  if not perfil_ativo() then
    raise exception 'Entre no portal para pedir a exclusão da conta.' using errcode = '42501';
  end if;
  insert into pedidos_exclusao (usuario_id, nome, email, unidade_id, motivo)
    select id, nome, email, unidade_id, left(nullif(btrim(p_motivo), ''), 1000) from perfis where id = auth.uid()
  on conflict (usuario_id) where status = 'aberto' do nothing
  returning id into pedido;
  return coalesce(pedido, (select id from pedidos_exclusao where usuario_id = auth.uid() and status = 'aberto'));
end $$;
revoke execute on function pedir_exclusao(text) from public, anon;
grant execute on function pedir_exclusao(text) to authenticated;

-- A marca so vale para o login ligado ao cadastro. Com o mesmo e-mail e a mesma unidade, liga
-- sozinho, pela mesma regra do botao de vincular logins.
create or replace function moradores_ligar_dono_fora()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  achados uuid[];
begin
  select array_agg(p.id) into achados from perfis p
   where p.papel = 'morador' and p.unidade_id = new.unidade_id
     and lower(btrim(p.email)) = lower(btrim(new.email))
     and not exists (select 1 from moradores m where m.user_id = p.id);
  if cardinality(achados) = 1 then
    new.user_id := achados[1];
  end if;
  return new;
end $$;
drop trigger if exists moradores_ligar_dono_fora on moradores;
create trigger moradores_ligar_dono_fora before insert or update on moradores
  for each row when (new.nao_reside and new.user_id is null and new.tipo = 'proprietario')
  execute function moradores_ligar_dono_fora();

-- Quem deixa de morar perde tambem as liberacoes que ja tinha feito: sem isso, o visitante dele
-- continuaria entrando no apartamento do inquilino. Vale ao marcar e ao ligar o login depois.
create or replace function moradores_deixou_de_residir()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  n_autorizacoes int;
  n_eventos int;
  n_reservas int;
  n_recorrentes int;
begin
  if tg_op = 'UPDATE' then
    if old.nao_reside and new.user_id is not distinct from old.user_id then
      return null;
    end if;
  end if;
  update visitantes set status = 'cancelado'
   where criado_por = new.user_id and unidade_id = new.unidade_id and status = 'autorizado';
  get diagnostics n_autorizacoes = row_count;
  -- Festa com convidado la dentro segue ate o fim, como em evento_cancelar.
  update eventos e set cancelado_em = now()
   where e.criado_por = new.user_id and e.unidade_id = new.unidade_id
     and e.cancelado_em is null and e.encerrado_em is null and e.fim > now()
     and not exists (select 1 from convidados c where c.evento_id = e.id and c.chegou_em is not null);
  get diagnostics n_eventos = row_count;
  -- A de hoje fica: a festa pode estar acontecendo.
  update reservas set status = 'cancelada'
   where solicitado_por = new.user_id and unidade_id = new.unidade_id
     and status in ('solicitada','confirmada') and data > hoje;
  get diagnostics n_reservas = row_count;
  update visitantes_recorrentes
     set encerrado_em = now(), encerrado_por = auth.uid(),
         encerrado_por_nome = coalesce((select nome from perfis where id = auth.uid()), 'rotina do portal')
   where autorizado_por_morador_id = new.id and encerrado_em is null;
  get diagnostics n_recorrentes = row_count;
  if n_autorizacoes + n_eventos + n_reservas + n_recorrentes > 0 then
    insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
    values ('cancelar', 'morador', new.id, 'Proprietário deixou de morar, '
      || coalesce((select identificador from unidades where id = new.unidade_id), 'unidade')
      || ': autorizações canceladas: ' || n_autorizacoes || ', festas canceladas: ' || n_eventos
      || ', reservas canceladas: ' || n_reservas || ', recorrentes encerrados: ' || n_recorrentes, 'rotina do portal');
  end if;
  return null;
end $$;
drop trigger if exists moradores_deixou_de_residir on moradores;
create trigger moradores_deixou_de_residir after insert or update on moradores
  for each row when (new.nao_reside) execute function moradores_deixou_de_residir();

-- Documento e consentimento de um nao aparecem para o outro na unidade alugada.
drop policy if exists docs_morador_propria on documentos_morador;
create policy docs_morador_propria on documentos_morador for select to authenticated
  using (unidade_id = (select minha_unidade()) and ((select minha_situacao()) = 'comum'
         or exists (select 1 from moradores m where m.id = documentos_morador.morador_id and m.user_id = auth.uid())));
drop policy if exists consent_morador_ler on consentimentos;
create policy consent_morador_ler on consentimentos for select to authenticated
  using (unidade_id = (select minha_unidade()) and ((select minha_situacao()) = 'comum'
         or exists (select 1 from moradores m where m.id = consentimentos.morador_id and m.user_id = auth.uid())));

-- Funcoes de gatilho nao sao chamadas pela API.
revoke execute on function moradores_ligar_dono_fora(), moradores_deixou_de_residir(), advertencias_regras(), encomendas_regras(), financeiro_resumos_regras(),
  pedidos_exclusao_regras() from public, anon, authenticated;

-- A API do Supabase passa a enxergar as colunas e funcoes novas na hora.
notify pgrst, 'reload schema';

-- colunas_novas deve dar 21; tabelas_novas, 5; funcoes_novas, 11; gatilhos_novos, 6; feriados, 45;
-- marcados_nao_reside, 0 na primeira vez. multas_fora_da_faixa sao antigas e continuam como estao.
-- inquilinos_sem_login_ligado: enquanto o cadastro nao estiver ligado, o login segue como comum.
select 'ENTROU TUDO' as resultado,
       (select count(*) from information_schema.columns where table_schema = 'public' and (table_name, column_name) in (
         ('moradores','nao_reside'), ('encomendas','lembrete_em'), ('advertencia_provas','visivel_morador'))
         or (table_schema = 'public' and table_name = 'advertencias' and column_name in ('defesa_ate','defesa_texto','defesa_em',
           'defesa_resposta','recurso_ate','recurso_texto','recurso_em','recurso_papel_em','parecer_ate','decisao','decisao_texto',
           'decisao_em','decisao_por','valor_original','entrega_em','entrega_meio','entrega_testemunhas','excecao_ata'))) as colunas_novas,
       (select count(*) from pg_tables where schemaname = 'public' and rowsecurity and tablename in (
         'feriados','condominio_config','financeiro_resumos','ia_sinalizacoes','pedidos_exclusao')) as tabelas_novas,
       (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname in ('moradores_lista','morador_da_unidade',
         'minha_situacao','minha_moradia','morando_desde','chamado_visivel','somar_dias_uteis',
         'advertencia_manifestar','recorrente_encerrar_morador','pedir_exclusao','advertencias_regras')) as funcoes_novas,
       (select count(*) from pg_trigger where not tgisinternal and tgname in ('advertencias_regras','encomendas_regras',
         'financeiro_resumos_regras','pedidos_exclusao_regras','moradores_deixou_de_residir','moradores_ligar_dono_fora')) as gatilhos_novos,
       (select count(*) from feriados where data between '2026-01-01' and '2028-12-31') as feriados,
       (select count(*) from moradores where nao_reside) as marcados_nao_reside,
       (select count(*) from advertencias, condominio_config c where c.chave = 'cota' and tipo = 'multa' and decisao is null
         and advertencias.valor not between c.valor * 0.5 and c.valor * 4) as multas_fora_da_faixa,
       (select count(*) from moradores where tipo = 'inquilino' and user_id is null) as inquilinos_sem_login_ligado;
