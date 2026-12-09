import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/room_categories/components/room_categories_state.dart';

// A centred card, like other desktop dialogs-as-pages.
class RoomCategoriesDesktop extends StatefulWidget {
  const RoomCategoriesDesktop({super.key});

  @override
  State<RoomCategoriesDesktop> createState() =>
      _RoomCategoriesDesktopState();
}

class _RoomCategoriesDesktopState extends State<RoomCategoriesDesktop>
    with RoomCategoriesState<RoomCategoriesDesktop> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 700),
          margin: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: const [
              BoxShadow(color: Color.fromARGB(39, 4, 1, 41), blurRadius: 10),
            ],
          ),
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: appBar(
              context: context,
              title: 'Room Categories',
              backAction: () => Navigator.of(context).pop(),
              widget: addCategoryButton(theme),
            ),
            body: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: categoriesBody(theme),
            ),
          ),
        ),
      ),
    );
  }
}
