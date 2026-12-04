-- Sales, invoices and orders made from a room booking (Booking Details'
-- New Order). receipts.booking_uuid already exists (hotel_management);
-- it is now also set on sales (sale_type_index 1) made from a booking,
-- while booking payments and refunds stay sale_type_index 4 and 5.
-- The app only sends booking_uuid on records made from a booking.
alter table public.invoices add column if not exists booking_uuid text;
alter table public.orders   add column if not exists booking_uuid text;
create index if not exists invoices_booking_uuid_idx on public.invoices (booking_uuid);
create index if not exists orders_booking_uuid_idx   on public.orders (booking_uuid);
