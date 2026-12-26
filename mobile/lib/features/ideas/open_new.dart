// OWNER: Member 5. `?new=1` (contracts/navigation_ui.md section 2): the page opens its existing add form ONCE and
// removes `new` from the address. Also used by the goals and journal pages.
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

mixin OpenNewOnce<T extends StatefulWidget> on State<T> {
  /// True while the address carries `new=1`.
  bool get wantsNew;

  /// The address of the page without `new`.
  String get cleanLocation;

  /// Opens the form; completes when it is closed.
  Future<void> openNewForm();

  bool _scheduled = false;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _checkNew();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkNew();
  }

  void _checkNew() {
    if (!wantsNew) {
      _scheduled = false;
      return;
    }
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // replace keeps this page (and its state) and the pages below it
      context.replace(cleanLocation);
      // a second request while the form is still open opens nothing on top of it
      if (_open) return;
      _open = true;
      try {
        await openNewForm();
      } finally {
        _open = false;
      }
    });
  }
}
