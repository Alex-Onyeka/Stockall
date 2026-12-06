import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/room_categories/components/room_categories_state.dart';

class RoomCategoriesMobile extends StatefulWidget {
  const RoomCategoriesMobile({super.key});

  @override
  State<RoomCategoriesMobile> createState() => _RoomCategoriesMobileState();
}

class _RoomCategoriesMobileState extends State<RoomCategoriesMobile>
    with RoomCategoriesState<RoomCategoriesMobile> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Room Categories',
        backAction: () => Navigator.of(context).pop(),
        widget: addCategoryButton(theme),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 20, 15, 20),
          child: categoriesBody(theme),
        ),
      ),
    );
  }
}
