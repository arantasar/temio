-- migration: drop the abandoned founder-price list
-- purpose: 20261019120000_founder_price_signups.sql reached the hosted project,
--          but the list was dropped by decision (2026-10-18): the account itself
--          is the reservation. its file was then deleted from the repo, so the
--          histories disagreed and `supabase db push` refused to run. the file is
--          back, exactly as it ran, and this migration removes what it created.
-- affected: drops public.founder_price_signups with its policies, and the
--           pg_cron job founder-price-signups-retention.
-- special considerations:
--   * destructive, so it refuses to run on a table that holds rows. it was empty
--     on the hosted project on 2026-12-22 and no route has ever written to it
--     from master.
--   * the job goes first: left behind, it would fail daily.
--   * rollback: run the body of 20261019120000_founder_price_signups.sql again.

do $$
begin
  lock table public.founder_price_signups in access exclusive mode;
  if exists (select 1 from public.founder_price_signups) then
    raise exception 'founder_price_signups is not empty - look at its rows before dropping it';
  end if;
end;
$$;

select cron.unschedule(jobid) from cron.job where jobname = 'founder-price-signups-retention';

drop table public.founder_price_signups;
