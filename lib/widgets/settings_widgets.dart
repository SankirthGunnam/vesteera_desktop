import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Page title + one-line subtitle used at the top of studio sections.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: Space.xs),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// A "setting row": label and helper text on the left, the control on the
/// right, a hairline under it.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.label,
    this.helper,
    required this.control,
    this.last = false,
  });

  final String label;
  final String? helper;
  final Widget control;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.md),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
                if (helper != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    helper!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Space.lg),
          Flexible(
            flex: 5,
            child: Align(alignment: Alignment.centerRight, child: control),
          ),
        ],
      ),
    );
  }
}

/// A calm paragraph of explanation.
class Explainer extends StatelessWidget {
  const Explainer(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.md),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.5,
          color: colors.textTertiary,
        ),
      ),
    );
  }
}
