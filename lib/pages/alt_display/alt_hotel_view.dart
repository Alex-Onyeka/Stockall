import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/theme/main_theme.dart';

/// Customer-facing secondary display view for Hotel & Booking activities:
/// - `booking_form`: Creating or editing a booking
/// - `booking_details`: Viewing an existing booking
/// - `booking_payment`: Adding payment to a booking
/// - `booking_order`: Placing an order/sale/invoice for a booking
/// - `room_details`: Viewing room info & pictures
/// - `room_gallery`: Full-screen synced room picture viewer
class AltHotelView extends StatelessWidget {
  final Map<String, dynamic> payload;

  const AltHotelView({super.key, required this.payload});

  String get _mode => (payload['mode'] as String?) ?? 'booking_details';
  String get _currency => (payload['currency'] as String?) ?? '#';

  String _money(num? value) =>
      formatMoneyAlt(amount: (value ?? 0).toDouble(), currency: _currency);

  double _num(String key) => ((payload[key] as num?) ?? 0).toDouble();
  String _str(String key, [String fallback = '']) =>
      (payload[key] as String?)?.trim().isNotEmpty == true
          ? (payload[key] as String).trim()
          : fallback;

  @override
  Widget build(BuildContext context) {
    final lightModeColor = LightModeColor();
    return Container(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(backGroundImage),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          Container(color: const Color.fromARGB(201, 255, 255, 255)),
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromARGB(46, 0, 0, 0),
                    blurRadius: 10,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Scaffold(
                backgroundColor: Colors.white,
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(lightModeColor),
                    const Divider(height: 20),
                    Expanded(child: _body(lightModeColor)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(LightModeColor colors) {
    final title = switch (_mode) {
      'booking_form' =>
        payload['is_editing'] == true ? 'Edit Booking' : 'New Booking',
      'booking_payment' => 'Booking Payment',
      'booking_order' => _str('order_type_label', 'Booking Order'),
      'room_details' => 'Room Details',
      'room_gallery' => _str('room_name', 'Room Photos'),
      _ => 'Booking Details',
    };
    final subtitle = _str('room_name');
    final badge = _str('status_label');

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Image.asset(mainnLogo, height: 24),
        Column(
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (subtitle.isNotEmpty)
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.prColor300,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (badge.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colors.prColor300.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badge,
              style: TextStyle(
                color: colors.prColor300,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          )
        else
          Opacity(opacity: 0, child: Image.asset(mainnLogo, height: 24)),
      ],
    );
  }

  Widget _body(LightModeColor colors) {
    return switch (_mode) {
      'booking_form' => _bookingFormView(colors),
      'booking_payment' => _bookingPaymentView(colors),
      'booking_order' => _bookingOrderView(colors),
      'room_details' => _roomDetailsView(colors),
      'room_gallery' => _roomGalleryView(colors),
      _ => _bookingDetailsView(colors),
    };
  }

  Widget _bookingFormView(LightModeColor colors) {
    final roomImage = _str('room_image');
    final customer = _str('customer_name', 'Walk-in / Not selected');
    final startText = _str('start_text', 'Not selected');
    final endText = _str('end_text', 'Not selected');
    final bookingType = _str('booking_type_label', 'Full Time');
    final rateText = _str('rate_label', 'Default Rate');
    final payMethod = _str('payment_method');

    return Row(
      spacing: 20,
      children: [
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                if (roomImage.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 180,
                      width: double.infinity,
                      child: _netImage(roomImage),
                    ),
                  ),
                _infoTile('Guest / Customer', customer, Icons.person_outline),
                _infoTile('Booking Type', '$bookingType • $rateText', Icons.hotel_outlined),
                _infoTile('Check In', startText, Icons.login_rounded),
                _infoTile('Check Out', endText, Icons.logout_rounded),
                if (payMethod.isNotEmpty)
                  _infoTile('Payment Method', payMethod, Icons.payments_outlined),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: _summaryCard(
            colors,
            title: 'Booking Summary',
            rows: [
              ('Subtotal', _money(_num('subtotal')), null),
              if (_num('discount_amount') > 0)
                ('Discount', '- ${_money(_num('discount_amount'))}', Colors.red.shade700),
              ('Total', _money(_num('total')), colors.prColor300),
              if (_num('paying_now') > 0 || payload['is_editing'] == true)
                (
                  payload['is_editing'] == true ? 'Already Paid' : 'Paying Now',
                  _money(_num('paying_now')),
                  Colors.green.shade700,
                ),
              ('Balance', _money(_num('balance')), _num('balance') > 0 ? Colors.red.shade700 : Colors.green.shade700),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bookingDetailsView(LightModeColor colors) {
    final customer = _str('customer_name', 'Walk-in Guest');
    final dates = _str('dates_text');
    final bookingType = _str('booking_type_label');
    final paymentStatus = _str('payment_status_label');
    final orders = (payload['orders'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final extraServices =
        (payload['extra_services'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final services = (payload['services'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    return Row(
      spacing: 20,
      children: [
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _infoTile('Guest / Customer', customer, Icons.person_outline),
                if (dates.isNotEmpty)
                  _infoTile('Stay Period', dates, Icons.calendar_today_outlined),
                if (bookingType.isNotEmpty)
                  _infoTile('Stay Details', bookingType, Icons.hotel_outlined),
                if (orders.isNotEmpty) ...[
                  const Text(
                    'Orders',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  for (final o in orders)
                    _compactListRow(
                      (o['title'] as String?) ?? 'Order',
                      (o['subtitle'] as String?) ?? '',
                      _money(o['total'] as num?),
                    ),
                ],
                if (extraServices.isNotEmpty) ...[
                  const Text(
                    'Extra Services',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  for (final es in extraServices)
                    _compactListRow(
                      (es['title'] as String?) ?? 'Extra Service',
                      (es['subtitle'] as String?) ?? '',
                      _money(es['total'] as num?),
                    ),
                ],
                if (services.isNotEmpty) ...[
                  const Text(
                    'Room Service',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  for (final s in services)
                    _compactListRow(
                      (s['title'] as String?) ?? 'Room Service',
                      (s['subtitle'] as String?) ?? '',
                      '',
                    ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: _summaryCard(
            colors,
            title: paymentStatus.isNotEmpty ? 'Payment ($paymentStatus)' : 'Payment Summary',
            rows: [
              ('Room', _money(_num('room_amount')), null),
              if (_num('overstay_amount') > 0)
                ('Overstay Charge', _money(_num('overstay_amount')), null),
              if (_num('extra_services_amount') > 0)
                ('Extra Services', _money(_num('extra_services_amount')), null),
              ('Items / Orders', _money(_num('items_amount')), null),
              ('Total', _money(_num('total')), colors.prColor300),
              ('Paid', _money(_num('paid')), Colors.green.shade700),
              if (payload['is_cancelled'] != true)
                (
                  _num('balance') < 0 ? 'Overpaid By' : 'Balance',
                  _money(_num('balance').abs()),
                  _num('balance') > 0 ? Colors.red.shade700 : Colors.green.shade700,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bookingPaymentView(LightModeColor colors) {
    final customer = _str('customer_name', 'Walk-in Guest');
    final method = _str('payment_method', 'Cash');
    final balanceBefore = _num('balance_before');
    final payingNow = _num('paying_now');
    final remaining = (balanceBefore - payingNow).clamp(0, double.infinity);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 16,
          children: [
            _infoTile('Guest / Customer', customer, Icons.person_outline),
            _infoTile('Payment Method', method, Icons.payments_outlined),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.prColor300.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.prColor300.withValues(alpha: 0.2)),
              ),
              child: Column(
                spacing: 10,
                children: [
                  Text(
                    'Paying Now',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                  ),
                  Text(
                    _money(payingNow),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: colors.prColor300,
                    ),
                  ),
                  const Divider(),
                  _summaryLine('Current Balance', _money(balanceBefore), null),
                  _summaryLine(
                    'Remaining Balance',
                    _money(remaining),
                    remaining > 0 ? Colors.red.shade700 : Colors.green.shade700,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookingOrderView(LightModeColor colors) {
    final items = (payload['items'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final customer = _str('customer_name', 'Walk-in Guest');

    return Row(
      spacing: 20,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoTile('Guest / Customer', customer, Icons.person_outline),
              const SizedBox(height: 12),
              Expanded(
                child:
                    items.isEmpty
                        ? Center(
                          child: Text(
                            'Adding items to order...',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        )
                        : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final item = items[i];
                            final name = (item['name'] as String?) ?? '';
                            final qty = (item['qty'] as String?) ?? '1';
                            final unit = (item['unit'] as String?) ?? '';
                            final lineTotal = (item['total'] as num?) ?? 0;
                            return ListTile(
                              dense: true,
                              title: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text('$qty $unit'),
                              trailing: Text(
                                _money(lineTotal),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: colors.prColor300,
                                ),
                              ),
                            );
                          },
                        ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: _summaryCard(
            colors,
            title: 'Order Summary',
            rows: [
              ('Items', '${items.length}', null),
              ('Subtotal', _money(_num('subtotal')), null),
              if (_num('discount') > 0)
                ('Discount', '- ${_money(_num('discount'))}', Colors.red.shade700),
              if (_num('vat') > 0) ('VAT', _money(_num('vat')), null),
              ('Total', _money(_num('total')), colors.prColor300),
            ],
          ),
        ),
      ],
    );
  }

  Widget _roomDetailsView(LightModeColor colors) {
    final category = _str('category', 'Standard Room');
    final rate = _str('rate_text');
    final images = (payload['images'] as List?)?.cast<String>() ?? const [];
    final description = _str('description');

    return Row(
      spacing: 20,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              _infoTile('Category', category, Icons.category_outlined),
              if (rate.isNotEmpty)
                _infoTile('Rate', rate, Icons.payments_outlined),
              if (description.isNotEmpty)
                _infoTile('Details', description, Icons.info_outline),
            ],
          ),
        ),
        Expanded(
          flex: 5,
          child:
              images.isEmpty
                  ? Center(
                    child: Icon(
                      Icons.hotel_rounded,
                      size: 80,
                      color: Colors.grey.shade300,
                    ),
                  )
                  : ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _netImage(images.first),
                  ),
        ),
      ],
    );
  }

  Widget _roomGalleryView(LightModeColor colors) {
    final rawEntries = (payload['entries'] as List?)?.cast<Map<String, dynamic>>();
    final images = (payload['images'] as List?)?.cast<String>() ?? const [];
    final total = rawEntries?.length ?? images.length;
    final rawIndex = (payload['current_index'] as int?) ?? 0;
    if (total == 0) {
      return Center(
        child: Icon(Icons.image_not_supported_outlined, size: 64, color: Colors.grey.shade400),
      );
    }
    final index = rawIndex.clamp(0, total - 1);

    Widget buildEntryImage(int i, {BoxFit fit = BoxFit.cover}) {
      if (rawEntries != null) {
        final entry = rawEntries[i];
        final b64 = entry['bytes'] as String?;
        if (b64 != null && b64.isNotEmpty) {
          return Image.memory(
            base64Decode(b64),
            fit: fit,
            errorBuilder: (_, __, ___) => Center(
              child: Icon(Icons.image_not_supported_outlined, size: 48, color: Colors.grey.shade400),
            ),
          );
        }
        final url = (entry['url'] as String?) ?? '';
        return _netImage(url, fit: fit);
      }
      return _netImage(images[i], fit: fit);
    }

    return Column(
      spacing: 12,
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: buildEntryImage(index, fit: BoxFit.contain),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Photo ${index + 1} of $total',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            if (total > 1)
              SizedBox(
                height: 54,
                child: ListView.separated(
                  shrinkWrap: true,
                  scrollDirection: Axis.horizontal,
                  itemCount: total,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final selected = i == index;
                    return Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected ? colors.prColor300 : Colors.grey.shade300,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: buildEntryImage(i),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _netImage(String url, {BoxFit fit = BoxFit.cover}) {
    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      },
      errorBuilder: (_, __, ___) => Center(
        child: Icon(Icons.hotel_rounded, size: 48, color: Colors.grey.shade400),
      ),
    );
  }

  Widget _infoTile(String label, String value, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade700),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                Text(
                  value,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactListRow(String title, String subtitle, String trailing) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                if (subtitle.isNotEmpty)
                  Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ],
            ),
          ),
          if (trailing.isNotEmpty)
            Text(trailing, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _summaryCard(
    LightModeColor colors, {
    required String title,
    required List<(String, String, Color?)> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.prColor300.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.prColor300.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const Divider(),
          for (final r in rows) _summaryLine(r.$1, r.$2, r.$3),
        ],
      ),
    );
  }

  Widget _summaryLine(String label, String value, Color? color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color ?? Colors.black87,
          ),
        ),
      ],
    );
  }
}
