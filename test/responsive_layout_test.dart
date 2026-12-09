import 'package:flutter/material.dart';
import 'package:flutter_app/features/attendance/presentation/daily_attendance_detail.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('daily attendance timeline fits a compact screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final firstEntry = {
      'check_in': '2026-12-08 09:00:00',
      'check_out': '2026-12-08 12:00:00',
      'worked_hours': 3.0,
      'in_latitude': 0.0,
      'in_longitude': 0.0,
      'out_latitude': 0.0,
      'out_longitude': 0.0,
      'out_mode': 'manual',
    };
    final record = {
      ...firstEntry,
      'check_out': '2026-12-08 18:00:00',
      'worked_hours': 8.0,
      'overtime_hours': 1.0,
      'validated_overtime_hours': 0.5,
      'entries': [
        firstEntry,
        {
          ...firstEntry,
          'check_in': '2026-12-08 13:00:00',
          'check_out': '2026-12-08 18:00:00',
          'worked_hours': 5.0,
          'out_mode': 'auto_check_out',
        },
      ],
    };

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DailyAttendanceDetailPage(record: record),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Auto Check-Out'), findsOneWidget);
  });
}
