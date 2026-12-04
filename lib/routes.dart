import 'package:flutter/widgets.dart';
import 'package:flutter_app/features/profile/pages/helpdeskpage.dart';
import 'package:flutter_app/features/profile/pages/personal_information.dart';
import 'package:flutter_app/features/auth/login_screen.dart';
import 'package:flutter_app/ats/routes/app_routes.dart' as ats;
import 'package:flutter_app/features/main/presentation/main_page.dart';
import 'package:flutter_app/features/onboard/onboard_page.dart';
import 'package:flutter_app/features/payroll/payroll_screen.dart';
import 'package:flutter_app/features/profile/pages/change_password.dart';
import 'package:flutter_app/features/profile/pages/holidays_calendar.dart';
import 'package:flutter_app/features/profile/pages/job_details.dart';
import 'package:flutter_app/features/profile/pages/language.dart';
import 'package:flutter_app/features/profile/pages/leave_balance.dart';
import 'package:flutter_app/features/profile/pages/perform_review.dart';
import 'package:flutter_app/features/profile/pages/reimbursement_page.dart';
import 'package:flutter_app/features/profile/pages/training_learning.dart';
import 'package:flutter_app/features/screens/ai_chat_bot_page.dart';
import 'package:flutter_app/features/document/presentation/doc_box_page.dart';
import 'package:flutter_app/features/attendance/presentation/attendance_report.dart';
import 'package:flutter_app/features/attendance/presentation/attendance_requests_page.dart';
import 'package:flutter_app/features/attendance/presentation/overtime_onduty_page.dart';
import 'package:flutter_app/features/leave/presentation/leave_list_screen.dart';
import 'package:flutter_app/features/leave/presentation/apply_leave_screen.dart';
import 'package:flutter_app/features/maintenance/presentation/assigned_assets_page.dart';
import 'package:flutter_app/features/notifications/presentation/notification_page.dart';
import 'package:flutter_app/features/maintenance/presentation/new_equipment_page.dart';
import 'package:flutter_app/features/events/presentation/events_list_page.dart';
import 'package:flutter_app/features/events/presentation/event_details_page.dart';
import 'package:flutter_app/features/events/models/event_model.dart';
import 'package:flutter_app/features/projects/presentation/projects_page.dart';
import 'package:flutter_app/features/payroll/presentation/it_declaration_page.dart';
import 'package:flutter_app/features/payroll/presentation/tax_regime_comparison_page.dart';

class Routes {
  Routes._();
  static String onboarding = '/onboarding';
  static String login = '/login';
  static String admin = '/admin';
  static String main = '/main';
  static String leaveList = '/leave-list';
  static String applyLeave = '/apply-leave';
  static String leave = '/leave';
  static String myPay = '/myPay';
  static String inOutReport = '/inout-report';
  static String attendanceRequests = '/attendance-requests';
  static String overtimeOnDuty = '/overtime-onduty';
  static String docbox = '/docbox';
 
  static String aichatbot = '/aichatbot';
  // profilepage
  static String jobdetails = '/jobdetails';
  static String personalinf = '/personalInf';
  static String leavebalance = '/leavebalance';
  static String performRev = '/performRev';
  static String holidayCalendar = '/holidayCalendar';
  static String reimbursements = '/reimbursements';
  static String learnTraing = '/learnTraing';
  static String changepassword = '/changepassword';
  static String language = '/language';
  static const String assignedAssets = "/assigned-assets";
  static const String notifications = "/notifications";
  static String newEquipment = '/new-equipment';
  static const String events = "/events";
  static const String eventDetails = "/event-details";
  static const String projects = "/projects";
  static String itDeclarations = '/it-declarations';
  static String taxComparison = '/tax-comparison';
  static String helpDesk='/helpDesk';
  static Map<String, WidgetBuilder> getAll() {
    return {
      onboarding: (c) => const OnboardingScreen(),
      login: (c) => const LoginScreen(),
      helpDesk: (c) => const HelpDeskPage(),
      main: (c) => MainPage(),
      leaveList: (c) => const LeaveListScreen(),
      applyLeave: (c) => const ApplyLeaveScreen(),
     
      myPay: (c) => PayrollScreen(),
      inOutReport: (c) => InOutReportPage(),
      attendanceRequests: (c) => const AttendanceRequestsPage(),
      overtimeOnDuty: (c) => const OvertimeOnDutyPage(),
      docbox: (c) => DocBoxPage(),
      aichatbot: (c) => AiChatBotPage(),
      jobdetails: (c) => JobDetailsPage(),
      personalinf: (c) => const ProfileFullDetailsPage(),
      leavebalance: (c) => LeaveBalanceModernPage(),
      performRev: (c) => PerformanceReviewPage(),
      holidayCalendar: (c) => HolidayCalendarPage(),
      reimbursements: (c) => ReimbursementPage(),
      learnTraing: (c) => TrainingLearningPage(),
      changepassword: (c) => ChangePasswordPage(),
      language: (c) => LanguagePage(),
      Routes.assignedAssets: (context) => const AssignedAssetsPage(),
      Routes.notifications: (context) => const NotificationPage(),
      newEquipment: (c) => const NewEquipmentPage(),
      // events: (c) => const EventsListPage(),
      // eventDetails: (c) => EventDetailsPage(event: ModalRoute.of(c)!.settings.arguments as EventModel),
      // projects: (c) => const ProjectsPage(),
      itDeclarations: (c) => const ItDeclarationPage(),
      taxComparison: (c) => const TaxRegimeComparisonPage(),
    };
  }

  static Route<dynamic>? generateRoute(RouteSettings settings) {
    // Delegate ATS routes directly to the ATS routing system
    if (settings.name == ats.AppRoutes.recruitermainlayout ||
        settings.name == ats.AppRoutes.candidate ||
        settings.name == ats.AppRoutes.candidatepage ||
        settings.name == ats.AppRoutes.resume ||
        settings.name == ats.AppRoutes.editprofile ||
        settings.name == ats.AppRoutes.onboard ||
        settings.name == ats.AppRoutes.signup ||
        settings.name == ats.AppRoutes.mainlayout ||
        settings.name == ats.AppRoutes.splashPage) {
      return ats.AppRoutes.generateRoute(settings);
    }

    final routes = getAll();
    final builder = routes[settings.name];
    if (builder != null) {
      return PageRouteBuilder(
        settings: settings,
        pageBuilder: (context, animation, secondaryAnimation) => builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 0.05); // Subtle slide up
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;

          var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          var offsetAnimation = animation.drive(tween);

          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: offsetAnimation,
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 280),
      );
    }
    return null;
  }
}
