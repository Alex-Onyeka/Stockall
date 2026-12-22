import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customers_list/customer_list.dart';
import 'package:stockall/pages/sales/make_sales/page2/components/customer_selection_widget.dart';
import 'package:stockall/providers/theme_provider.dart';

// The customer on a booking: a saved customer (uuid set, so Account can
// be used) or a temporary one (name only).
class BookingCustomer {
  final String? uuid;
  final String name;
  final String? phone;
  final String? idNumber;
  final String? additionalInfo;

  const BookingCustomer({
    this.uuid,
    required this.name,
    this.phone,
    this.idNumber,
    this.additionalInfo,
  });

  bool get isSaved => uuid != null;
}

// Picks a customer the same way as adding one to a sale (choose a saved
// customer, or type a temporary one), but returns it instead of writing
// to the cart. Null when nothing was picked.
Future<BookingCustomer?> showBookingCustomerPicker({
  required BuildContext context,
}) async {
  final theme = returnTheme(context, listen: false);
  BookingCustomer? picked;
  var openList = false;
  await showDialog(
    context: context,
    builder: (chooserContext) {
      return Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Select Customer',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b1.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      mouseCursor: SystemMouseCursors.click,
                      onPressed: () => Navigator.of(chooserContext).pop(),
                      icon: const Icon(Icons.clear, size: 20),
                    ),
                  ],
                ),
                Text(
                  'Choose a saved customer, or type a name for a temporary customer. Paying from a customer account needs a saved customer.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 20),
                MainButtonP(
                  themeProvider: theme,
                  text: 'Select Customer',
                  action: () {
                    openList = true;
                    Navigator.of(chooserContext).pop();
                  },
                ),
                const SizedBox(height: 10),
                MainButtonTransparent(
                  themeProvider: theme,
                  constraints: const BoxConstraints(),
                  text: 'Temporary Customer',
                  // Closes itself and this chooser, as on a sale.
                  action:
                      () => showDialog(
                        context: chooserContext,
                        builder:
                            (_) => CreateTemporaryCustomerWidget(
                              onSelectedDetails:
                                  (temp) =>
                                      picked = BookingCustomer(
                                        name: temp.name,
                                        phone: temp.phone,
                                        idNumber: temp.idNumber,
                                        additionalInfo:
                                            temp.additionalInfo,
                                      ),
                            ),
                      ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (openList && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => CustomerList(
              isSales: true,
              onSelected:
                  (customer) =>
                      picked = BookingCustomer(
                        uuid: customer.uuid,
                        name: customer.name,
                        phone:
                            customer.phone.trim().isEmpty
                                ? null
                                : customer.phone.trim(),
                        idNumber:
                            (customer.idNumber?.trim().isEmpty ?? true)
                                ? null
                                : customer.idNumber!.trim(),
                      ),
            ),
      ),
    );
  }
  return picked;
}

// The customer field on the booking form: shows the pick, opens the
// picker, and can be cleared.
class BookingCustomerField extends StatelessWidget {
  final ThemeProvider theme;
  final BookingCustomer? customer;
  final ValueChanged<BookingCustomer?> onChanged;
  final String title;

  const BookingCustomerField({
    super.key,
    required this.theme,
    required this.customer,
    required this.onChanged,
    this.title = 'Customer (Optional)',
  });

  @override
  Widget build(BuildContext context) {
    final current = customer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Text(title, style: theme.mobileTexts.b3.textStyleBold),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: () async {
            final picked = await showBookingCustomerPicker(context: context);
            if (picked != null) onChanged(picked);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              border: Border.all(
                color:
                    current != null
                        ? theme.lightModeColor.prColor300
                        : Colors.grey,
                width: current != null ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: Colors.grey.shade700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        current?.name ?? 'Select Customer',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: current != null ? FontWeight.bold : null,
                          color: current != null ? null : Colors.grey.shade500,
                        ),
                      ),
                      if (current != null &&
                          (!current.isSaved ||
                              (current.phone?.trim().isNotEmpty ?? false) ||
                              (current.idNumber?.trim().isNotEmpty ?? false) ||
                              (current.additionalInfo?.trim().isNotEmpty ??
                                  false)))
                        Text(
                          [
                            if (!current.isSaved) 'Temporary customer',
                            if (current.phone?.trim().isNotEmpty ?? false)
                              current.phone!.trim(),
                            if (current.idNumber?.trim().isNotEmpty ?? false)
                              'ID: ${current.idNumber!.trim()}',
                            if (current.additionalInfo?.trim().isNotEmpty ??
                                false)
                              current.additionalInfo!.trim(),
                          ].join(' • '),
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ),
                if (current != null)
                  IconButton(
                    tooltip: 'Remove Customer',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => onChanged(null),
                    icon: const Icon(Icons.clear, size: 18),
                  )
                else
                  const Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
