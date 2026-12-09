import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/theme/app_theme.dart';
import 'package:senclaw_connect/widgets/ui/hub_scaffold.dart';

/// A screen that, standalone, shows a titled bar with one action.
class _Section extends StatelessWidget {
  const _Section(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: hubAwareAppBar(
          context,
          title: Text('Title $name'),
          actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.refresh))],
        ),
        body: Text('Body $name'),
      );
}

void main() {
  testWidgets('standalone screen keeps its title', (tester) async {
    await tester.pumpWidget(
        MaterialApp(theme: AppTheme.dark(), home: const _Section('A')));
    expect(find.text('Title A'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('hub shows one section at a time without its title',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: HubScaffold(title: 'Space', segments: [
        HubSegment('A', (_) => const _Section('A')),
        HubSegment('B', (_) => const _Section('B')),
      ]),
    ));
    expect(find.text('Space'), findsOneWidget);
    expect(find.text('Body A'), findsOneWidget);
    expect(find.text('Title A'), findsNothing);
    expect(find.byIcon(Icons.refresh), findsOneWidget);

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(find.text('Body B'), findsOneWidget);
    expect(find.text('Body A'), findsNothing);
  });
}
