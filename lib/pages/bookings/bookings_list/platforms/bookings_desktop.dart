import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/components/bookings_page_state.dart';

// Laid out like the Rooms page on desktop: a left gap where the side
// drawer sits, and the page in a white card.
class BookingsDesktop extends StatefulWidget {
  const BookingsDesktop({super.key});

  @override
  State<BookingsDesktop> createState() => _BookingsDesktopState();
}

class _BookingsDesktopState extends State<BookingsDesktop>
    with BookingsPageState<BookingsDesktop> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final width = screenWidth(context);
    return Scaffold(
      body: Row(
        spacing: 15,
        children: [
          Container(
            width:
                width < tabletScreenSmall
                    ? 50
                    : width < tabletScreen + 100
                    ? 100
                    : 230,
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 15),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: const [
                  BoxShadow(color: Color.fromARGB(39, 4, 1, 41), blurRadius: 10),
                ],
              ),
              child: Scaffold(
                appBar: appBar(
                  context: context,
                  title: 'Bookings',
                  backAction: () => Navigator.of(context).pop(),
                  widget: refreshButton(),
                ),
                body: bookingsBody(theme),
              ),
            ),
          ),
          const SizedBox(width: 0),
        ],
      ),
    );
  }
}
