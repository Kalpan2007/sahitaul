// lib/app_router.dart
// Navigation routes for SahiTaul app

import 'package:flutter/material.dart';
import 'ui/screens/setup_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/check_bill_screen.dart';
import 'ui/screens/check_scale_screen.dart';
import 'ui/screens/result_screen.dart';
import 'ui/screens/history_screen.dart';
import 'core/scale_math.dart';

class AppRouter {
  static const String setup = SetupScreen.routeName;
  static const String home = HomeScreen.routeName;
  static const String checkBill = CheckBillScreen.routeName;
  static const String checkScale = CheckScaleScreen.routeName;
  static const String result = ResultScreen.routeName;
  static const String history = HistoryScreen.routeName;

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case setup:
        return MaterialPageRoute(builder: (_) => const SetupScreen());
      case home:
        return MaterialPageRoute(builder: (_) => const HomeScreen());
      case checkBill:
        return MaterialPageRoute(builder: (_) => const CheckBillScreen());
      case checkScale:
        return MaterialPageRoute(builder: (_) => const CheckScaleScreen());
      case result:
        final args = settings.arguments as Map<String, dynamic>?;
        if (args == null) {
          return _errorRoute('Missing arguments for ResultScreen');
        }
        return MaterialPageRoute(
          builder: (_) => ResultScreen(
            result: args['result'] as ScaleCheckResult,
            input: args['input'] as ScaleCheckInput,
            confirmedTwice: args['confirmedTwice'] as bool? ?? false,
          ),
        );
      case history:
        return MaterialPageRoute(builder: (_) => const HistoryScreen());
      default:
        return _errorRoute('No route defined for ${settings.name}');
    }
  }

  static MaterialPageRoute _errorRoute(String message) {
    return MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Error')),
        body: Center(child: Text(message)),
      ),
    );
  }
}

// Extension to easily navigate to result screen with arguments
extension ResultNavigation on BuildContext {
  void navigateToResult({
    required ScaleCheckResult result,
    required ScaleCheckInput input,
    bool confirmedTwice = false,
  }) {
    Navigator.pushNamed(
      this,
      AppRouter.result,
      arguments: {
        'result': result,
        'input': input,
        'confirmedTwice': confirmedTwice,
      },
    );
  }
}