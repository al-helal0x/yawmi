// OWNER: Member 4. Version-proof "dropdown": a tappable field that opens a bottom sheet with the options.
import 'package:flutter/material.dart';

import '../../shared/theme.dart';

class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelOf,
    this.icon,
    this.labelAbove = false,
  });

  final String label;
  final T? value;
  final List<T> options;
  final ValueChanged<T> onChanged;
  final String Function(T)? labelOf;
  final IconData? icon;

  /// The label above a white box, with no icons (screen 07).
  final bool labelAbove;

  String _text(T v) => labelOf != null ? labelOf!(v) : v.toString();

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<_Box<T>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final o in options)
                ListTile(
                  title: Text(_text(o)),
                  trailing: o == value ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(ctx).pop(_Box<T>(o)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked.value); // boxed so a nullable option ("none") can be told apart from dismissing
  }

  Widget _boxed(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(kButtonRadius);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 4),
      Material(
        color: theme.brightness == Brightness.light ? Colors.white : theme.colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: theme.colorScheme.outlineVariant)),
        child: InkWell(
          borderRadius: radius,
          onTap: () => _open(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(value == null ? '—' : _text(value as T), style: const TextStyle(fontSize: 15)),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (labelAbove) return _boxed(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          prefixIcon: icon == null ? null : Icon(icon),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(value == null ? '—' : _text(value as T)),
      ),
    );
  }
}

class _Box<T> {
  const _Box(this.value);
  final T value;
}
