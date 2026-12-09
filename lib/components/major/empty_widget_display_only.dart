import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:stockall/providers/theme_provider.dart';

class EmptyWidgetDisplayOnly extends StatelessWidget {
  final String title;
  final String subText;
  final String? svg;
  final IconData? icon;
  final ThemeProvider theme;
  final double height;
  final Function()? altAction;
  final String? altActionText;
  final IconData? altIcon;

  const EmptyWidgetDisplayOnly({
    super.key,
    required this.title,
    required this.subText,
    this.svg,
    this.icon,
    required this.theme,
    required this.height,
    this.altAction,
    this.altActionText,
    this.altIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 300),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Visibility(
                    visible: icon != null,
                    child: Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.grey.shade300,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Visibility(
                            visible: svg != null,
                            child: SvgPicture.asset(
                              svg ?? '',
                              height: height,
                            ),
                          ),
                          Visibility(
                            visible: icon != null,
                            child: Icon(
                              icon,
                              size: height,
                              color:
                                  theme
                                      .lightModeColor
                                      .prColor300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 15),
                  Text(
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    title,
                  ),
                  SizedBox(height: 5),
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b2
                                    .fontSize,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                          subText,
                        ),
                      ),
                    ],
                  ),
                  Visibility(
                    visible: altAction != null,
                    child: Column(
                      children: [
                        SizedBox(height: 10),
                        InkWell(
                          mouseCursor:
                              SystemMouseCursors.click,
                          onTap: () {
                            altAction!();
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 15,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 5,
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    overflow:
                                        TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color:
                                          theme
                                              .lightModeColor
                                              .secColor200,
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b2
                                              .fontSize,
                                    ),
                                    altActionText ?? '',
                                  ),
                                ),
                                Icon(
                                  color:
                                      theme
                                          .lightModeColor
                                          .secColor200,
                                  size: 18,
                                  altIcon ?? Icons.refresh,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
