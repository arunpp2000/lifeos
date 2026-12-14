import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/theme/app_theme.dart';
import 'package:lifeos/core/widgets/widgets.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child));

  testWidgets('EmptyStateWidget shows title, message and action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(wrap(EmptyStateWidget(
      icon: Icons.inbox_rounded,
      title: 'Nothing here',
      message: 'Add something',
      actionLabel: 'Add',
      onAction: () => tapped = true,
    )));
    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.text('Add something'), findsOneWidget);
    await tester.tap(find.text('Add'));
    expect(tapped, isTrue);
  });

  testWidgets('PrimaryButton shows a spinner while loading', (tester) async {
    await tester.pumpWidget(wrap(const PrimaryButton(label: 'Save', isLoading: true)));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('CustomBottomNavigation reports taps', (tester) async {
    var index = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        bottomNavigationBar: CustomBottomNavigation(
          items: const [
            BottomNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
            BottomNavItem(icon: Icons.timer_outlined, activeIcon: Icons.timer, label: 'Focus'),
          ],
          currentIndex: 0,
          onTap: (i) => index = i,
        ),
      ),
    ));
    await tester.tap(find.text('Focus'));
    expect(index, 1);
  });
}
