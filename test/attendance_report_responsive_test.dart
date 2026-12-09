import 'package:flutter/material.dart';
import 'package:flutter_app/features/attendance/presentation/attendance_report.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('split attendance report fills the right pane', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(padding: const EdgeInsets.only(right: 80)),
            child: const InOutReportPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(InOutReportPage)),
    )!;
    final card = find
        .ancestor(
          of: find.text(l10n.no_records_found),
          matching: find.byType(Container),
        )
        .first;

    expect(tester.takeException(), isNull);
    expect(tester.getRect(card).right, greaterThan(950));
  });
}
