// OWNER: Member 5. The card look shared by the notebook, goals and sleep pages: contracts/visual_style.md and
// design/screens/04.png, 05.png. Presentation only.
import 'package:flutter/material.dart';
import '../../shared/theme.dart';

/// The title of a card (15, bold).
const TextStyle kCardTitleStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);

/// White card without shadow or border: title over one secondary line, at least 64 high. [trailing] sits at the end
/// side, so the text keeps its place at the start side.
class NotebookCard extends StatelessWidget {
  const NotebookCard({super.key, required this.title, this.subtitle, this.trailing, this.onTap, this.color});

  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 6, top: 8, bottom: 8),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  DefaultTextStyle.merge(
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: scheme.onSurface),
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant), child: subtitle!),
                  ],
                ]),
              ),
              if (trailing != null) trailing!,
            ]),
          ),
        ),
      ),
    );
  }
}

/// A white, borderless input with the button radius.
InputDecoration notebookInput(BuildContext context, {required String hint, Widget? prefixIcon, Widget? suffixIcon}) {
  final theme = Theme.of(context);
  return InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: theme.brightness == Brightness.light ? Colors.white : theme.colorScheme.surfaceContainerHighest,
    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(kButtonRadius)), borderSide: BorderSide.none),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
  );
}
