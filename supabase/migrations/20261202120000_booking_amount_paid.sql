-- Hotel management: amount paid on a booking.
-- A cached total of the booking's payment receipts (sale_type_index 4)
-- minus its refund receipts (5). Receipts are the source of truth: the
-- app recomputes this from the server's receipts when Booking Details
-- opens online and after a receipts sync.
alter table public.booking_records
  add column if not exists amount_paid double precision not null default 0;
