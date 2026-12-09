import 'package:flutter/material.dart';
import 'package:flutter_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter_app/features/profile/cubit/profile_state.dart';
import 'package:flutter_app/features/profile/models/employee_model.dart';
import 'package:flutter_app/features/profile/pages/job_details.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('employee details remains scrollable on a compact phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = _TestProfileCubit(
      Employee(
        id: 1,
        name: 'Kavya Employee With A Long Name',
        employeeCode: 'GEN-Sales-2026-0308',
        jobTitle: 'Senior Business Development Executive',
        workEmail: 'kavya.employee.with.a.long.name@example.com',
        mobilePhone: '7533249864',
        workPhone: '9000371621',
        gender: 'Female',
        birthday: DateTime(1997, 11, 20),
        marital: 'Single',
        bloodGroup: 'O+',
        aadharNo: '123456789012',
        panNo: 'ABCDE1234F',
        passportId: 'P123456789012345',
        identificationId: 'ID123456789012345',
      ),
    );
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider<ProfileCubit>.value(
        value: cubit,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: const EdgeInsets.only(top: 59)),
              child: const JobDetailsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final layoutException = tester.takeException();
    expect(layoutException, isNull, reason: '$layoutException');
    expect(find.text('Contact Information'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Addresses'),
      300,
      scrollable: find.byType(Scrollable).at(1),
    );
    await tester.pumpAndSettle();
    expect(find.text('Addresses'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestProfileCubit extends ProfileCubit {
  _TestProfileCubit(Employee employee) {
    emit(ProfileState(status: ProfileStatus.success, employee: employee));
  }
}
