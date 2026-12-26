// OWNER: Member 4. The neutral notice about the location / time zone (list and /settings/location).
import 'package:flutter/material.dart';

import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import 'settings_groups.dart';

class LocationNotice extends StatelessWidget {
  const LocationNotice({super.key, required this.settings});
  final UserSettings? settings;

  @override
  Widget build(BuildContext context) {
    final lines = locationNotices(settings, now: DateTime.now());
    if (lines.isEmpty) return const SizedBox.shrink();
    // screen 07: a soft amber strip
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: kWarn.withAlpha(48), borderRadius: BorderRadius.circular(kButtonRadius)),
      child: Text(lines.join('\n'), style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface)),
    );
  }
}
