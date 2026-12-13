import 'package:flutter/material.dart';
import 'package:stockall/main.dart';

class PurchaseTrackingNumberWidget extends StatefulWidget {
  const PurchaseTrackingNumberWidget({super.key});

  @override
  State<PurchaseTrackingNumberWidget> createState() =>
      _PurchaseTrackingNumberWidgetState();
}

class _PurchaseTrackingNumberWidgetState
    extends State<PurchaseTrackingNumberWidget> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: returnPurchaseActionProvider().trackingNumber ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = returnPurchaseActionProvider(
      context: context,
    );
    final currentVal = provider.trackingNumber ?? '';
    if (_controller.text != currentVal &&
        _controller.text.trim() != currentVal) {
      _controller.text = currentVal;
    }
    final theme = returnTheme(context);
    final prColor = theme.lightModeColor.prColor300;

    return SizedBox(
      height: 38,
      child: TextField(
        controller: _controller,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
        onChanged: (value) {
          returnPurchaseActionProvider().setTrackingNumber(
            value,
          );
        },
        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xFFFAFAFB),
          hintText: 'Tracking Number (Optional)',
          hintStyle: TextStyle(
            fontSize: 11.5,
            color: Colors.grey.shade500,
          ),
          prefixIcon: Icon(
            Icons.tag_rounded,
            size: 15,
            color:
                currentVal.isNotEmpty
                    ? prColor
                    : Colors.grey.shade500,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 34,
            minHeight: 34,
          ),
          suffixIcon:
              currentVal.isNotEmpty
                  ? InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      _controller.clear();
                      returnPurchaseActionProvider()
                          .setTrackingNumber(null);
                    },
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: Colors.grey.shade600,
                    ),
                  )
                  : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color:
                  currentVal.isNotEmpty
                      ? prColor.withValues(alpha: 0.45)
                      : Colors.grey.shade300,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: prColor, width: 1.2),
          ),
        ),
      ),
    );
  }
}
