-- Lembrete diário por notificação.
-- O banco confere a cada minuto se é hora de lembrar alguém e, se for, chama a
-- função "lembrete" (supabase/functions/lembrete), que envia a notificação.
-- Não depende do arquivo dos links.

begin;

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

-- Um aparelho que pediu para ser lembrado.
create table public.lembretes (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Endereço do aparelho no serviço de notificações. Só os serviços dos
  -- navegadores valem, para a função nunca chamar outro endereço.
  endpoint      text not null check (endpoint ~
    '^https://([a-z0-9-]+\.)*(push\.apple\.com|fcm\.googleapis\.com|push\.services\.mozilla\.com|notify\.windows\.com)/'),
  p256dh        text not null,
  auth          text not null,
  hora          time not null,
  fuso          text not null,
  teste         boolean not null default false,  -- pediu uma notificação de teste
  ultimo_dia    date,                            -- último dia em que lembrou
  enviado_em    timestamptz,
  erro          text,                            -- por que o último envio falhou
  criado_em     timestamptz not null default now(),
  unique (user_id, endpoint)
);

-- Chaves do envio. A função cria as dela na primeira vez; ninguém precisa
-- copiar nada, e só ela consegue ler esta tabela.
create table public.lembrete_config (
  unico    boolean primary key default true check (unico),
  segredo  text not null default gen_random_uuid()::text || gen_random_uuid()::text,
  url      text,
  publica  text,
  privada  jsonb
);
insert into public.lembrete_config default values;

alter table public.lembretes enable row level security;
alter table public.lembrete_config enable row level security;

create policy "dono" on public.lembretes
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on table public.lembretes, public.lembrete_config from anon, authenticated;
grant select, insert, update, delete on table public.lembretes to authenticated, service_role;
grant select, update on table public.lembrete_config to service_role;
grant usage on schema public to service_role;

-- Recusa fuso que não existe (um só inválido pararia todos) e, quando o horário
-- muda, deixa lembrar de novo no mesmo dia.
create function public.ao_mudar_lembrete()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  perform now() at time zone new.fuso;
  if tg_op = 'UPDATE' and new.hora <> old.hora then
    new.ultimo_dia := null;
  end if;
  return new;
end;
$$;

create trigger ao_mudar
  before insert or update on public.lembretes
  for each row execute function public.ao_mudar_lembrete();

-- É hora de lembrar? Do horário escolhido até 3 horas depois, uma vez por dia,
-- e só se o dia ainda não tem anotação. O app registra o dia sozinho quando é
-- aberto, com a hora 00:00: isso só conta se foi nas 4 horas antes do lembrete.
create function public.hora_de_lembrar(l public.lembretes, agora timestamptz)
returns boolean
language sql
stable
set search_path = ''
as $$
  select l.ultimo_dia is distinct from d.hoje
    and d.local >= d.hoje + l.hora
    and d.local < d.hoje + l.hora + interval '3 hours'
    and not exists (
      select from public.registros r
      where r.user_id = l.user_id
        and r.data = d.hoje
        and ((r.atualizado_em at time zone l.fuso) <> d.hoje::timestamp
          or (r.recebido_em at time zone l.fuso) >= d.hoje + l.hora - interval '4 hours'))
  from (select agora at time zone l.fuso as local,
               (agora at time zone l.fuso)::date as hoje) d;
$$;

-- Entrega à função os lembretes da vez e já os marca, para não repetir.
create function public.lembretes_da_vez(agora timestamptz default now())
returns table (id uuid, endpoint text, p256dh text, auth text, teste boolean)
language sql
security definer
set search_path = ''
as $$
  with vez as (
    select l.id, l.teste from public.lembretes l
    where l.teste or public.hora_de_lembrar(l, agora)
    for update skip locked
  )
  update public.lembretes l
  set teste = false,
      ultimo_dia = case when vez.teste then l.ultimo_dia
                        else (agora at time zone l.fuso)::date end
  from vez
  where l.id = vez.id
  returning l.id, l.endpoint, l.p256dh, l.auth, vez.teste;
$$;

-- Roda a cada minuto. Só chama a função quando há o que enviar.
create function public.disparar_lembretes()
returns void
language plpgsql
set search_path = ''
as $$
declare
  c public.lembrete_config;
begin
  if not exists (
    select from public.lembretes l
    where l.teste or public.hora_de_lembrar(l, now())
  ) then
    return;
  end if;
  select * into c from public.lembrete_config;
  if c.url is null then
    return;
  end if;
  perform net.http_post(
    url := c.url || '/functions/v1/lembrete',
    body := '{"acao": "enviar"}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-segredo', c.segredo),
    timeout_milliseconds := 20000
  );
end;
$$;

revoke execute on function public.ao_mudar_lembrete() from public, anon, authenticated;
revoke execute on function public.hora_de_lembrar(public.lembretes, timestamptz) from public, anon, authenticated;
revoke execute on function public.lembretes_da_vez(timestamptz) from public, anon, authenticated;
revoke execute on function public.disparar_lembretes() from public, anon, authenticated;
grant execute on function public.lembretes_da_vez(timestamptz) to service_role;

select cron.schedule('lembretes', '* * * * *', 'select public.disparar_lembretes()');
-- O histórico do agendador cresce para sempre se ninguém limpar.
select cron.schedule('limpar-historico', '17 4 * * *',
  $$delete from cron.job_run_details where end_time < now() - interval '3 days'$$);

notify pgrst, 'reload schema';

commit;
