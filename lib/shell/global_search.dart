import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shell/garment_picker.dart' show Avatar;
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The most results the search panel lists.
const int searchLimit = 8;

/// The customers to list for [query]: matches, or the 3 most recent when empty.
List<Customer> searchResults(CustomerLibrary library, String query) {
  if (query.trim().isEmpty) return library.customers.take(3).toList();
  return library.search(query).take(searchLimit).toList();
}

/// The dropdown under the top-bar search field.
class SearchPanel extends StatelessWidget {
  const SearchPanel({
    super.key,
    required this.query,
    required this.results,
    required this.highlighted,
    required this.onPick,
    required this.onHover,
    this.pickMode = false,
  });

  final String query;
  final List<Customer> results;
  final int highlighted;
  final ValueChanged<Customer> onPick;
  final ValueChanged<int> onHover;

  /// "Pick a customer" for a new garment, instead of just opening one.
  final bool pickMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: VesteeraDarkPalette.textTertiary,
    );
    final heading = query.trim().isEmpty
        ? (pickMode ? 'Pick a customer · most recent' : 'Most recent')
        : (pickMode ? 'Pick a customer' : 'Customers');
    return Material(
      color: VesteeraDarkPalette.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: const BorderSide(color: VesteeraDarkPalette.controlBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        key: const ValueKey('search-panel'),
        constraints: const BoxConstraints(maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Text(heading, style: muted),
            ),
            if (results.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: Text(
                  query.trim().isEmpty
                      ? 'No customers yet'
                      : 'No customer matches "${query.trim()}"',
                  key: const ValueKey('search-empty'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: VesteeraDarkPalette.textSecondary,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 6),
                  children: [
                    for (var i = 0; i < results.length; i++)
                      _ResultRow(
                        key: ValueKey('search-result-${results[i].id}'),
                        customer: results[i],
                        highlighted: i == highlighted,
                        onTap: () => onPick(results[i]),
                        onHover: () => onHover(i),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.customer,
    required this.highlighted,
    required this.onTap,
    required this.onHover,
  });

  final Customer customer;
  final bool highlighted;
  final VoidCallback onTap;
  final VoidCallback onHover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: InkWell(
        onTap: onTap,
        canRequestFocus: false,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: highlighted ? VesteeraDarkPalette.raised : null,
          child: Row(
            children: [
              Avatar(customer.initials, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name.isEmpty ? 'Untitled' : customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      customer.phone.isEmpty
                          ? 'No phone number'
                          : customer.phone,
                      maxLines: 1,
                      style: StudioText.num(
                        11.5,
                        color: VesteeraDarkPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                customer.garmentSummary,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: VesteeraDarkPalette.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
