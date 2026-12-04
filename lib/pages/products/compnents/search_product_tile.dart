import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

class SearchProductTile extends StatelessWidget {
  final TempProductClass product;
  final Function() action;
  const SearchProductTile({
    super.key,
    required this.product,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return ListTile(
      minVerticalPadding: 0,
      contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 10),
      leading:
          returnShopProvider(
                context: context,
              ).isUseItemImagesEnabled()
              ? ItemImageWidget(
                itemUuid: product.uuid,
                imageUrl: product.imageUrl,
                allImageUrls: product.effectiveImageUrls,
                itemName: product.name,
                width: 42,
                height: 42,
                borderRadius: 5,
              )
              : null,
      title: Row(
        spacing: 10,
        children: [
          Text(
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
            product.name,
          ),
          Text(
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
            formatMoneyMid(
              amount: product.getPrimaryPrice().priceValue,
              context: context,
            ),
          ),
        ],
      ),
      onTap: action,
      subtitle: Text(
        [
          if (product.color != null) product.color,
          if (product.sizeType != null) product.sizeType,
          if (product.size != null) product.size,
        ].join('  |  '),
        style: TextStyle(
          color: theme.lightModeColor.secColor200,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),

        // 'N${formatLargeNumberDouble(product.sellingPrice)}',
      ),
      trailing: Icon(
        size: 16,
        color: Colors.grey.shade400,
        Icons.arrow_forward_ios_rounded,
      ),
    );
  }
}
