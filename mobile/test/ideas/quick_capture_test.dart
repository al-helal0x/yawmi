// OWNER: Member 5. Widget test: capture works with local repos only (no network, no Supabase).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/quick_capture_sheet.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

void main() {
  setUp(() {
    RepoRegistry.register<Idea>(InMemoryRepo<Idea>(Idea.fromJson));
  });

  testWidgets('حفظ فكرة من الورقة السفلية: محلي، وتبقى الورقة مفتوحة للتالية', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: ElevatedButton(onPressed: () => showQuickCaptureSheet(c), child: const Text('open')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'فكرة تجريبية');
    await tester.pump();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final ideas = await repoOf<Idea>().list();
    expect(ideas.length, 1);
    expect(ideas.first.title, 'فكرة تجريبية');
    expect(ideas.first.status, IdeaStatus.inbox);
    expect(ideas.first.source, IdeaSource.typed);
    // still open and cleared, ready for the next idea
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('فكرة تجريبية'), findsNothing);
  });
}
