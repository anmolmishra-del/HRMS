import 'package:flutter/material.dart';
import 'package:flutter_app/core/widget/portal_header.dart';
import 'package:flutter_app/features/notifications/cubit/notification_cubit.dart';
import 'package:flutter_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('portal search header fits a short mobile viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});

    final profileCubit = ProfileCubit();
    final notificationCubit = NotificationCubit();
    addTearDown(profileCubit.close);
    addTearDown(notificationCubit.close);

    for (final size in [const Size(320, 700), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: profileCubit),
            BlocProvider.value(value: notificationCubit),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(padding: const EdgeInsets.only(top: 59)),
                  child: Scaffold(
                    body: SafeArea(
                      top: false,
                      bottom: false,
                      left: false,
                      right: false,
                      child: CustomScrollView(
                        slivers: [
                          SliverAppBar(
                            pinned: true,
                            automaticallyImplyLeading: false,
                            toolbarHeight: PortalHeader.toolbarHeightFor(
                              context,
                            ),
                            flexibleSpace: PortalHeader(
                              activePortal: 'hrms',
                              onPortalChanged: (_) {},
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    }
  });
}
