import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';

/// Barre du bas : total + bouton principal.
class TotalBar extends StatelessWidget {
  final String caption;
  final int? total;
  final String buttonLabel;
  final VoidCallback onPressed;
  const TotalBar({
    super.key,
    required this.caption,
    required this.total,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    caption,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
                Text(
                  total == null ? tr(context, 'onQuote') : formatPrice(total!),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}

void needSelection(BuildContext context) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, 'nothingSelected'))));
