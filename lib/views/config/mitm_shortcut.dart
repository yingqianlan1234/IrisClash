import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class MitmShortcut extends StatelessWidget {
  const MitmShortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.onPressed,
    this.subtitle,
  });

  final Widget icon;
  final String title;
  final String? subtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.md,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            Text(title, textAlign: TextAlign.center),
            if (subtitle case final text?)
              Text(
                text,
                textAlign: TextAlign.center,
                style: AppTextStyle.footnote.of(context),
              ),
          ],
        ),
      ),
    );
  }
}
