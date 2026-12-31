-- Ovuráculo: estrutura inicial do banco.
-- Este arquivo só descreve tabelas e regras de acesso. Nenhum dado de saúde fica no repositório.

begin;

-- Um registro por dia, por pessoa.
create table public.registros (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  data            date not null,
  normal          boolean not null default false,  -- dia confirmado como "tudo normal"
  menstruacao     boolean not null default false,
  fluxo           text check (fluxo in ('escape', 'leve', 'medio', 'forte')),
  dor_menstruacao smallint check (dor_menstruacao between 0 and 4),  -- vazio = não informada
  exercicio       boolean not null default false,
  dor_exercicio   smallint check (dor_exercicio between 0 and 4),
  sexo            boolean not null default false,
  dor_sexo        smallint check (dor_sexo between 0 and 4),
  dor_pelvica     smallint check (dor_pelvica between 0 and 4),      -- fora das situações acima
  dor_cabeca      boolean not null default false,
  inchaco         boolean not null default false,
  dor_ovulacao    boolean not null default false,
  estresse        boolean not null default false,
  intestino       text not null default 'normal' check (intestino in ('preso', 'normal', 'solto')),
  dipirona        boolean not null default false,
  neosaldina      boolean not null default false,
  ponstan         boolean not null default false,
  obs             text not null default '',
  -- 'passado': dia de uma menstruação antiga, informada só por início e fim.
  -- Nele só a menstruação é conhecida; o resto é "não registrado", e não zero.
  origem          text not null default 'app' check (origem in ('app', 'passado')),
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now(),  -- hora da edição, definida pelo app
  recebido_em     timestamptz not null default now(),  -- hora em que o banco recebeu
  unique (user_id, data)
);

create index registros_recebido on public.registros (user_id, recebido_em);

-- Períodos de uso de anticoncepcional. Ainda sem tela: fica pronto para o futuro.
create table public.anticoncepcionais (
  id        uuid primary key default gen_random_uuid(),
  user_id   uuid not null default auth.uid() references auth.users (id) on delete cascade,
  tipo      text not null default '',
  inicio    date not null,
  fim       date check (fim >= inicio),  -- vazio = em uso
  criado_em timestamptz not null default now()
);

-- Em conflito entre aparelhos vale a edição mais recente: uma mais antiga que
-- chega atrasada é ignorada. A hora de recebimento diz a cada aparelho o que
-- ele ainda não buscou.
create function public.ao_receber_registro()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.atualizado_em < old.atualizado_em then
    return null;
  end if;
  new.recebido_em := clock_timestamp();
  return new;
end;
$$;

create trigger ao_receber
  before insert or update on public.registros
  for each row execute function public.ao_receber_registro();

-- Regras de acesso: cada pessoa só vê e altera o que é seu.
alter table public.registros enable row level security;
alter table public.anticoncepcionais enable row level security;

create policy "dono" on public.registros
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "dono" on public.anticoncepcionais
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Projetos novos do Supabase não liberam tabelas para a API automaticamente
-- (https://supabase.com/changelog/45329). Aqui liberamos de forma explícita, e
-- o visitante anônimo continua sem acesso a nenhuma tabela.
revoke all on table public.registros, public.anticoncepcionais from anon;
grant usage on schema public to authenticated;
grant select, insert, update, delete on table
  public.registros,
  public.anticoncepcionais
to authenticated;
revoke execute on function public.ao_receber_registro() from public;

notify pgrst, 'reload schema';

commit;
