# Hotel management (rooms and bookings), from Alex's voice notes

## Setting and navigation
- New General Settings toggle "Manage Hotel" (like Manage Productions / Manage Services).
- On: a "Rooms" entry in the left navigation (with Items, Storage, Sales, Customers…).
- Dashboard (desktop and mobile), when on: the Expenses card becomes "Rooms" (number of rooms); the Invoices card becomes "Room Bookings". Same swap in Quick Actions (as Production replaces Items when Manage Production is on). Off: unchanged.

## Rooms page (like All Items, but its own page, no switching)
- Tabs: All Rooms, Booked, Available, Unavailable (more later).
- Search with GeneralTextFieldOnly (no barcode scanner).
- Refresh button top right; popup menu with Categories filter.
- Room categories are their own table (room_categories), separate from item categories (e.g. Top Floor, Left Wing, Category A).
- "Select" mode: mass delete and duplicate (no transfer).
- A new RoomTile designed from the room's own fields.

## Room details page (like the Service details page, slightly different)
- Availability toggle (styled like "Manage this item"): Available / Unavailable. Unavailable is not the same as Booked.
- Making a room unavailable can be for a date range (e.g. Mon 5th to Fri 17th) with a reason ("Undergoing construction").
- "Calendar" button opens a dialog with a month calendar starting at the current month, with previous/next month:
  - booked days: green, white date text;
  - available days: white;
  - unavailable days: grey.
  - Tapping/hovering a day shows: Available; or Unavailable + reason; or Booked + customer, booking dates (start–end), price.
- "Book Room" button (see Bookings).
- View History: not now (Alex will decide later).

## Add / edit room page (like Add Services, same simplicity)
- Name (required).
- Prices: a price list like products' (ProductPricesClass pattern). Each entry has a unit (hourly, daily, weekly or monthly) and a price, each optional; weekly/monthly can be discounted, e.g. day 10,000, week 65,000. Staff can also add custom named prices (e.g. a promo) with a name and a price. See "Pricing" below.
- No cost price, no units, no expiry date, no low-quantity limit.
- "Allow Stockall to manage room availability" toggle, with a short description: when on, a room is automatically Booked during a valid booking and can't be booked then, and Available again when the booking period ends. When off, staff set Booked/Available themselves.
- "Allow custom price" toggle.
- Availability chip (available or not when created).
- Discount.
- Categories (multiple, room categories) and departments (multiple), like items.

## Room status
- Booked, Available or Unavailable, managed automatically: Booked whenever the current time is inside a booking; Available when no booking covers now; Unavailable when staff set it (manually or for a date range). A booking months ahead doesn't make the room unavailable today.

## Bookings (from the room details page, not the Sales page)
- "Create Booking" opens a dialog with Start and End (like the Sales page's date Range picker).
- Start: a calendar showing booked/unavailable days; picking a day defaults the time to 12:00 PM, and the time can be changed (e.g. 4:00 PM for short time).
- End: can't be before Start; picking the same day lets you pick an hour after the start (short time); later days for full days/weeks.
- Customer: selected the same way as adding a customer to a sale.
- Payment method.
- Booking type: Short-time or Full-time (see "Pricing").
- Amount: calculated automatically from the room's prices and the duration (e.g. 3 hours × hourly price); custom amount if custom price is allowed.
- Payment status: paid in full, part payment (enter amount), or not paid.
- New table booking_records (rooms are like items; bookings are like documents).
- Every payment on a booking creates a Receipt, the same way invoice payments create receipts, so it counts in the day's revenue. The Receipt structure is extended to support a booking/room instead of items.

## Pricing (Alex's answers)
- Fixed conversions: 24 hours = 1 day, 7 days = 1 week, 4 weeks = 1 month.
- Short-time booking: charges the exact hours at the hourly rate (26 hours = 26 × hourly).
- Full-time booking: rounds up to whole days (26 hours = 2 days).
- Default rate: the largest unit the booking's length reaches. The remainder is charged at that unit's equivalent (10 days = weekly rate, plus the extra 3 days at weekly ÷ 7). If that unit has no price, fall back to the next smaller unit that has one.
- Staff can switch the rate used for a booking to any priced unit or a custom named price.
- The room's discount and the "Allow custom price" setting stay.
- Defaults chosen for cases the answers don't cover (easy to change later):
  - a partial hour counts as a full hour;
  - Short-time with no hourly price uses the default-rate rule on the exact hours;
  - when no unit up to the booking's length has a price, the smallest larger priced unit is used, pro-rated;
  - a custom named price is a flat amount for the whole booking;
  - the room's discount (a percentage) is applied to the calculated amount; a custom amount replaces the total and gets no discount;
  - amounts are rounded to 2 decimal places.

## Cancelling a booking (Alex's answers)
- Cancelling a booking that has payments asks whether to refund.
- If yes: Full refund, or Partial refund (enter an amount, not more than what was paid).
- The existing payment receipts are kept. The refund is recorded as a refund receipt (negative amounts, linked to the booking), so the day's revenue goes down on the day of the refund.

## Plans and permissions (Alex's answers)
- Manage Hotel is available from the Basic plan upwards (not Free). Finer per-plan limits inside hotel come later.
- No new permission strings yet. The Manage Hotel toggle is gated like the Services toggle (Manage Shop permission and not a store keeper); everything else is open for now.