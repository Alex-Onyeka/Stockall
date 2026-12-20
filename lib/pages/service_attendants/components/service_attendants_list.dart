import 'package:flutter/material.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/service_attendants/components/service_attendant_form_dialog.dart';
import 'package:stockall/pages/service_attendants/components/service_attendant_tile.dart';
import 'package:stockall/pages/service_attendants/service_attendant_details/service_attendant_details_page.dart';

Future<void> refreshServiceAttendants() =>
    returnServiceAttendantsProvider().getAttendants();

Future<void> addServiceAttendant(BuildContext context) =>
    showServiceAttendantFormDialog(context: context);

bool canCreateServiceAttendants() => authorization(
  authorized: Authorizations().createServiceAttendants,
);

// The attendants of the current department, those who are active first.
// The same list on mobile and desktop.
class ServiceAttendantsList extends StatelessWidget {
  final List<ServiceAttendant> attendants;

  const ServiceAttendantsList({super.key, required this.attendants});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    if (attendants.isEmpty) {
      return EmptyWidgetDisplay(
        title: 'No Service Attendants Yet',
        subText:
            'Add the people who carry out your services, then choose them on each service.',
        buttonText:
            canCreateServiceAttendants() ? 'Add Attendant' : 'Refresh List',
        svg: productIconSvg,
        theme: theme,
        height: 30,
        action:
            canCreateServiceAttendants()
                ? () => addServiceAttendant(context)
                : refreshServiceAttendants,
        altAction: refreshServiceAttendants,
        altActionText: 'Refresh List',
        altIcon: Icons.refresh_rounded,
      );
    }
    final sorted = [
      ...attendants.where((a) => a.isActive),
      ...attendants.where((a) => !a.isActive),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.0),
      child: RefreshIndicator(
        onRefresh: refreshServiceAttendants,
        backgroundColor: Colors.white,
        color: theme.lightModeColor.prColor300,
        displacement: 10,
        child: ListView.builder(
          // Room for the add button under the last one.
          padding: const EdgeInsets.only(top: 10, bottom: 90),
          itemCount: sorted.length,
          itemBuilder: (context, index) {
            final attendant = sorted[index];
            return ServiceAttendantTile(
              attendant: attendant,
              theme: theme,
              action: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) => ServiceAttendantDetailsPage(
                          attendantUuid: attendant.uuid,
                        ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
