-- migration: access until 28 february 2027 for accounts created before payments (payments-start-march)
-- purpose: payments are delayed by a month and start on 1 march 2027, so the
--          last day of full access for an account created before them moves
--          from 2027-01-31 to 2027-02-28, inclusive.
-- affected: replaces public.start_trial_entitlement() in place (same
--           signature; the trigger on_auth_user_created_start_trial, the
--           owner and the revoked execute stay) and updates trial rows in
--           public.account_entitlements dated before 2027-02-28.
-- special considerations:
--   * the procedure is the one 20261018160000_trial_until_launch.sql describes:
--     a new migration changes the constant and moves every trial row dated
--     before it, including a january sign-up, which carries its own month.
--   * the repository is public. rows are picked by source and date, never by
--     account. owner rows are untouched, and trial rows already dated after
--     the constant are not moved back.
--   * the function stays security invoker with an empty search_path and still
--     catches nothing - a failed insert fails the sign-up.
--   * from a sign-up on 2027-02-01 on, "+1 month" always falls after
--     2027-02-28, so the constant stops applying by itself.
--   * ships with src/lib/pricing.ts (`PAYMENTS_START_ON` = the constant + 1
--     day). push it before the merge: /cennik promises access until this day.
--   * rollback: restore the function body from
--     20261018160000_trial_until_launch.sql. moved dates are not moved back: a
--     longer access takes nothing away.

create or replace function public.start_trial_entitlement()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- the later of the sign-up day in Warsaw plus one month (17.10 -> 17.11,
  -- 31.01 -> the last day of february) and 2027-02-28, the last day before
  -- payments start. from a sign-up on 2027-02-01 on, the month always ends
  -- later, so the constant stops applying by itself. inclusive, like every
  -- date in this product.
  insert into public.account_entitlements (user_id, plan, access_until, source)
  values (
    new.id,
    'basic',
    greatest(
      ((coalesce(new.created_at, now()) at time zone 'Europe/Warsaw')::date + interval '1 month')::date,
      date '2027-02-28'
    ),
    'trial'
  );
  return new;
end;
$$;

comment on function public.start_trial_entitlement is 'plan state: after insert on auth.users, gives the new account its trial row in account_entitlements, access until the later of the sign-up day in Warsaw + 1 month and 2027-02-28 (the last day before payments). security invoker - runs as supabase_auth_admin under gotrue.';

-- updated_at follows through account_entitlements_set_updated_at.
update public.account_entitlements
  set access_until = date '2027-02-28'
  where source = 'trial' and access_until < date '2027-02-28';
