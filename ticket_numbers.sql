-- Jolly Phone: permanent per-day ticket numbers, stamped at insert.
-- Run once in Supabase SQL Editor. Safe to re-run.

alter table calls add column if not exists ticket_no int;

create or replace function assign_ticket_no() returns trigger as $$
declare tz text;
begin
  -- Only real orders get a number (array with items, or non-empty string form).
  if new.agent_type = 'order' and (
       (jsonb_typeof(new.raw->'order_items') = 'array'
          and jsonb_array_length(new.raw->'order_items') > 0)
    or (jsonb_typeof(new.raw->'order_items') = 'string'
          and length(trim(new.raw->>'order_items')) > 0)
  ) then
    select coalesce(c.timezone, 'America/Los_Angeles') into tz
      from clients c where c.id = new.client_id;

    -- Next number for THIS restaurant's local day. max()+1, so deletes never reuse.
    select coalesce(max(t.ticket_no), 0) + 1 into new.ticket_no
      from calls t
      where t.client_id = new.client_id
        and t.ticket_no is not null
        and (t.created_at at time zone tz)::date = (now() at time zone tz)::date;
  end if;
  return new;
end $$ language plpgsql;

drop trigger if exists trg_ticket_no on calls;
create trigger trg_ticket_no before insert on calls
  for each row execute function assign_ticket_no();
