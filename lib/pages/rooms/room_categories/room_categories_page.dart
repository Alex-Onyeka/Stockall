import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/rooms/room_categories/platforms/room_categories_desktop.dart';
import 'package:stockall/pages/rooms/room_categories/platforms/room_categories_mobile.dart';

// Create, rename and delete room categories.
class RoomCategoriesPage extends StatelessWidget {
  const RoomCategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return const RoomCategoriesMobile();
        }
        return const RoomCategoriesDesktop();
      },
    );
  }
}
