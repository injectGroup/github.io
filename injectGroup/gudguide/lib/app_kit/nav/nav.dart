import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:page_transition/page_transition.dart';
import 'package:provider/provider.dart';
import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';

import '/auth/base_auth_user_provider.dart';

import '/backend/push_notifications/push_notifications_handler.dart'
    show PushNotificationsHandler;
import '/index.dart';
import '/main.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/lat_lng.dart';
import '/app_kit/place.dart';
import '/app_kit/app_util.dart';
import 'serialization_util.dart';

export 'package:go_router/go_router.dart';
export 'serialization_util.dart';

const kTransitionInfoKey = '__transition_info__';

GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class AppStateNotifier extends ChangeNotifier {
  AppStateNotifier._();

  static AppStateNotifier? _instance;
  static AppStateNotifier get instance => _instance ??= AppStateNotifier._();

  BaseAuthUser? initialUser;
  BaseAuthUser? user;
  bool showSplashImage = true;
  String? _redirectLocation;

  /// Determines whether the app will refresh and build again when a sign
  /// in or sign out happens. This is useful when the app is launched or
  /// on an unexpected logout. However, this must be turned off when we
  /// intend to sign in/out and then navigate or perform any actions after.
  /// Otherwise, this will trigger a refresh and interrupt the action(s).
  bool notifyOnAuthChange = true;

  bool get loading => showSplashImage;
  bool get loggedIn => user?.loggedIn ?? false;
  bool get initiallyLoggedIn => initialUser?.loggedIn ?? false;
  bool get shouldRedirect => loggedIn && _redirectLocation != null;

  String getRedirectLocation() => _redirectLocation!;
  bool hasRedirect() => _redirectLocation != null;
  void setRedirectLocationIfUnset(String loc) => _redirectLocation ??= loc;
  void clearRedirectLocation() => _redirectLocation = null;

  /// Mark as not needing to notify on a sign in / out when we intend
  /// to perform subsequent actions (such as navigation) afterwards.
  void updateNotifyOnAuthChange(bool notify) => notifyOnAuthChange = notify;

  void update(BaseAuthUser newUser) {
    final shouldUpdate =
        user?.uid == null || newUser.uid == null || user?.uid != newUser.uid;
    initialUser ??= newUser;
    user = newUser;
    // Refresh the app on auth change unless explicitly marked otherwise.
    // No need to update unless the user has changed.
    if (notifyOnAuthChange && shouldUpdate) {
      notifyListeners();
    }
    // Once again mark the notifier as needing to update on auth change
    // (in order to catch sign in / out events).
    updateNotifyOnAuthChange(true);
  }

  void stopShowingSplashImage() {
    showSplashImage = false;
    notifyListeners();
  }
}

GoRouter createRouter(AppStateNotifier appStateNotifier) => GoRouter(
      initialLocation: '/',
      debugLogDiagnostics: true,
      refreshListenable: appStateNotifier,
      navigatorKey: appNavigatorKey,
      errorBuilder: (context, state) =>
          appStateNotifier.loggedIn ? NavBarPage() : OnboardingWidget(),
      routes: [
        AppRoute(
          name: '_initialize',
          path: '/',
          builder: (context, _) =>
              appStateNotifier.loggedIn ? NavBarPage() : OnboardingWidget(),
        ),
        AppRoute(
          name: 'onboarding',
          path: '/onboarding',
          builder: (context, params) => OnboardingWidget(),
        ),
        AppRoute(
          name: 'signup',
          path: '/signup',
          builder: (context, params) => SignupWidget(),
        ),
        AppRoute(
          name: 'phone_signup',
          path: '/phone_signup',
          builder: (context, params) => PhoneSignupWidget(),
        ),
        AppRoute(
          name: 'phone_verification',
          path: '/phoneVerification',
          builder: (context, params) => PhoneVerificationWidget(),
        ),
        AppRoute(
          name: 'email_login',
          path: '/emailLogin',
          builder: (context, params) => EmailLoginWidget(),
        ),
        AppRoute(
          name: 'services',
          path: '/services',
          builder: (context, params) => params.isEmpty
              ? NavBarPage(initialPage: 'services')
              : ServicesWidget(),
        ),
        AppRoute(
          name: 'settings',
          path: '/me',
          builder: (context, params) => params.isEmpty
              ? NavBarPage(initialPage: 'settings')
              : SettingsWidget(),
        ),
        AppRoute(
          name: 'edit_profile',
          path: '/profile',
          builder: (context, params) => EditProfileWidget(),
        ),
        AppRoute(
          name: 'nin_service',
          path: '/ninService',
          builder: (context, params) => NinServiceWidget(),
        ),
        AppRoute(
          name: 'nin_adult',
          path: '/ninAdult',
          builder: (context, params) => NinAdultWidget(
            cartItemNone: params.getParam(
              'cartItemNone',
              ParamType.DocumentReference,
              isList: false,
              collectionNamePath: ['cartItemDetail'],
            ),
          ),
        ),
        AppRoute(
          name: 'nin_minor',
          path: '/ninMinor',
          builder: (context, params) => NinMinorWidget(),
        ),
        AppRoute(
          name: 'passport_service',
          path: '/passportService',
          builder: (context, params) => PassportServiceWidget(),
        ),
        AppRoute(
          name: 'first_passport',
          path: '/firstPassport',
          builder: (context, params) => FirstPassportWidget(),
        ),
        AppRoute(
          name: 'lost_passport',
          path: '/lostPassport',
          builder: (context, params) => LostPassportWidget(),
        ),
        AppRoute(
          name: 'visa_on_arrival',
          path: '/visaOnArrival',
          builder: (context, params) => VisaOnArrivalWidget(),
        ),
        AppRoute(
          name: 'express_passport',
          path: '/expressPassport',
          builder: (context, params) => ExpressPassportWidget(),
        ),
        AppRoute(
          name: 'travel_certificate',
          path: '/travelCertificate',
          builder: (context, params) => TravelCertificateWidget(),
        ),
        AppRoute(
          name: 'passport_renewal',
          path: '/passportRenewal',
          builder: (context, params) => PassportRenewalWidget(),
        ),
        AppRoute(
          name: 'admin',
          path: '/admin',
          builder: (context, params) => AdminWidget(),
        ),
        AppRoute(
          name: 'appointments',
          path: '/appointments',
          builder: (context, params) => AppointmentsWidget(),
        ),
        AppRoute(
          name: 'appointment_detail',
          path: '/appointmentDetail',
          builder: (context, params) => AppointmentDetailWidget(),
        ),
        AppRoute(
          name: 'support_page',
          path: '/supportPage',
          builder: (context, params) => SupportPageWidget(),
        ),
        AppRoute(
          name: 'blog',
          path: '/blog',
          builder: (context, params) => BlogWidget(),
        ),
        AppRoute(
          name: 'sms_multifactor_auth',
          path: '/smsMultifactorAuth',
          builder: (context, params) => SmsMultifactorAuthWidget(),
        ),
        AppRoute(
          name: 'adult_nin_filled_form',
          path: '/adultNinFilledForm',
          builder: (context, params) => AdultNinFilledFormWidget(),
        ),
        AppRoute(
          name: 'payment',
          path: '/payment',
          builder: (context, params) => PaymentWidget(),
        ),
        AppRoute(
          name: 'purchase_history',
          path: '/purchaseHistory',
          builder: (context, params) => PurchaseHistoryWidget(),
        ),
        AppRoute(
          name: 'tawk_chat',
          path: '/tawkChat',
          builder: (context, params) => params.isEmpty
              ? NavBarPage(initialPage: 'tawk_chat')
              : TawkChatWidget(),
        ),
        AppRoute(
          name: 'scan',
          path: '/scan',
          builder: (context, params) => ScanWidget(),
        ),
        AppRoute(
          name: 'under_dev',
          path: '/underDev',
          builder: (context, params) => UnderDevWidget(),
        ),
        AppRoute(
          name: 'under_negotiations',
          path: '/underNegotiations',
          builder: (context, params) => UnderNegotiationsWidget(),
        ),
        AppRoute(
          name: 'speak_to_agent',
          path: '/speakToAgent',
          builder: (context, params) => SpeakToAgentWidget(),
        ),
        AppRoute(
          name: 'push_notification',
          path: '/pushNotification',
          builder: (context, params) => PushNotificationWidget(),
        ),
        AppRoute(
          name: 'adult_nin_filled_formCopy',
          path: '/adultNinFilledFormCopy',
          builder: (context, params) => AdultNinFilledFormCopyWidget(),
        ),
        AppRoute(
          name: 'terms',
          path: '/terms',
          builder: (context, params) => TermsWidget(),
        ),
        AppRoute(
          name: 'legallist',
          path: '/legal',
          builder: (context, params) => LegallistWidget(),
        ),
        AppRoute(
          name: 'privacy',
          path: '/privacy',
          builder: (context, params) => PrivacyWidget(),
        ),
        AppRoute(
          name: 'enduser',
          path: '/enduser',
          builder: (context, params) => EnduserWidget(),
        ),
        AppRoute(
          name: 'cookies',
          path: '/cookies',
          builder: (context, params) => CookiesWidget(),
        ),
        AppRoute(
          name: 'about',
          path: '/about',
          builder: (context, params) => AboutWidget(),
        ),
        AppRoute(
          name: 'nin_under_negotiation',
          path: '/ninUnderNegotiation',
          builder: (context, params) => NinUnderNegotiationWidget(),
        ),
        AppRoute(
          name: 'passport_speak_to_agent',
          path: '/passportSpeakToAgent',
          builder: (context, params) => PassportSpeakToAgentWidget(),
        ),
        AppRoute(
          name: 'fb',
          path: '/fb',
          builder: (context, params) => FbWidget(),
        ),
        AppRoute(
          name: 'youtube',
          path: '/youtube',
          builder: (context, params) => YoutubeWidget(),
        ),
        AppRoute(
          name: 'instagram',
          path: '/instagram',
          builder: (context, params) => InstagramWidget(),
        ),
        AppRoute(
          name: 'linkedin',
          path: '/linkedin',
          builder: (context, params) => LinkedinWidget(),
        ),
        AppRoute(
          name: 'tiktok',
          path: '/tiktok',
          builder: (context, params) => TiktokWidget(),
        ),
        AppRoute(
          name: 'bvn',
          path: '/bvn',
          builder: (context, params) => BvnWidget(),
        ),
        AppRoute(
          name: 'BookAppointment',
          path: '/bookAppointment',
          builder: (context, params) => BookAppointmentWidget(),
        ),
        AppRoute(
          name: 'adult_nin_typeform',
          path: '/adultNinTypeform',
          builder: (context, params) => AdultNinTypeformWidget(),
        ),
        AppRoute(
          name: 'passport_renewal_typeform',
          path: '/passportRenewalTypeform',
          builder: (context, params) => PassportRenewalTypeformWidget(),
        ),
        AppRoute(
          name: 'passport_lost_typeform',
          path: '/passportLostTypeform',
          builder: (context, params) => PassportLostTypeformWidget(),
        ),
        AppRoute(
          name: 'passport_first_adult_typeform',
          path: '/passportFirstAdultTypeform',
          builder: (context, params) => PassportFirstAdultTypeformWidget(),
        ),
        AppRoute(
          name: 'passport_first_minor_typeform',
          path: '/passportFirstMinorTypeform',
          builder: (context, params) => PassportFirstMinorTypeformWidget(),
        ),
        AppRoute(
          name: 'visa_on_arrival_typeform',
          path: '/visaOnArrivalTypeform',
          builder: (context, params) => VisaOnArrivalTypeformWidget(),
        ),
        AppRoute(
          name: 'visiting_visa_typeform',
          path: '/visitingVisaTypeform',
          builder: (context, params) => VisitingVisaTypeformWidget(),
        ),
        AppRoute(
          name: 'minor_nin_typeform',
          path: '/minorNinTypeform',
          builder: (context, params) => MinorNinTypeformWidget(),
        ),
        AppRoute(
          name: 'travel_cert_typeform',
          path: '/travelCertTypeform',
          builder: (context, params) => TravelCertTypeformWidget(),
        ),
        AppRoute(
          name: 'tourist_visa_typeform',
          path: '/touristVisaTypeform',
          builder: (context, params) => TouristVisaTypeformWidget(),
        ),
        AppRoute(
          name: 'travel_cert_service',
          path: '/travelCertService',
          builder: (context, params) => TravelCertServiceWidget(),
        ),
        AppRoute(
          name: 'visa_service',
          path: '/visaService',
          builder: (context, params) => VisaServiceWidget(),
        )
      ].map((r) => r.toRoute(appStateNotifier)).toList(),
    );

extension NavParamExtensions on Map<String, String?> {
  Map<String, String> get withoutNulls => Map.fromEntries(
        entries
            .where((e) => e.value != null)
            .map((e) => MapEntry(e.key, e.value!)),
      );
}

extension NavigationExtensions on BuildContext {
  void goNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : goNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void pushNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : pushNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void safePop() {
    // If there is only one route on the stack, navigate to the initial
    // page instead of popping.
    if (canPop()) {
      pop();
    } else {
      go('/');
    }
  }
}

extension GoRouterExtensions on GoRouter {
  AppStateNotifier get appState => AppStateNotifier.instance;
  void prepareAuthEvent([bool ignoreRedirect = false]) =>
      appState.hasRedirect() && !ignoreRedirect
          ? null
          : appState.updateNotifyOnAuthChange(false);
  bool shouldRedirect(bool ignoreRedirect) =>
      !ignoreRedirect && appState.hasRedirect();
  void clearRedirectLocation() => appState.clearRedirectLocation();
  void setRedirectLocationIfUnset(String location) =>
      appState.updateNotifyOnAuthChange(false);
}

extension _GoRouterStateExtensions on GoRouterState {
  Map<String, dynamic> get extraMap =>
      extra != null ? extra as Map<String, dynamic> : {};
  Map<String, dynamic> get allParams => <String, dynamic>{}
    ..addAll(pathParameters)
    ..addAll(uri.queryParameters)
    ..addAll(extraMap);
  TransitionInfo get transitionInfo => extraMap.containsKey(kTransitionInfoKey)
      ? extraMap[kTransitionInfoKey] as TransitionInfo
      : TransitionInfo.appDefault();
}

class AppParameters {
  AppParameters(this.state, [this.asyncParams = const {}]);

  final GoRouterState state;
  final Map<String, Future<dynamic> Function(String)> asyncParams;

  Map<String, dynamic> futureParamValues = {};

  // Parameters are empty if the params map is empty or if the only parameter
  // present is the special extra parameter reserved for the transition info.
  bool get isEmpty =>
      state.allParams.isEmpty ||
      (state.allParams.length == 1 &&
          state.extraMap.containsKey(kTransitionInfoKey));
  bool isAsyncParam(MapEntry<String, dynamic> param) =>
      asyncParams.containsKey(param.key) && param.value is String;
  bool get hasFutures => state.allParams.entries.any(isAsyncParam);
  Future<bool> completeFutures() => Future.wait(
        state.allParams.entries.where(isAsyncParam).map(
          (param) async {
            final doc = await asyncParams[param.key]!(param.value)
                .onError((_, __) => null);
            if (doc != null) {
              futureParamValues[param.key] = doc;
              return true;
            }
            return false;
          },
        ),
      ).onError((_, __) => [false]).then((v) => v.every((e) => e));

  dynamic getParam<T>(
    String paramName,
    ParamType type, {
    bool isList = false,
    List<String>? collectionNamePath,
    StructBuilder<T>? structBuilder,
  }) {
    if (futureParamValues.containsKey(paramName)) {
      return futureParamValues[paramName];
    }
    if (!state.allParams.containsKey(paramName)) {
      return null;
    }
    final param = state.allParams[paramName];
    // Got parameter from `extras`, so just directly return it.
    if (param is! String) {
      return param;
    }
    // Return serialized value.
    return deserializeParam<T>(
      param,
      type,
      isList,
      collectionNamePath: collectionNamePath,
      structBuilder: structBuilder,
    );
  }
}

class AppRoute {
  const AppRoute({
    required this.name,
    required this.path,
    required this.builder,
    this.requireAuth = false,
    this.asyncParams = const {},
    this.routes = const [],
  });

  final String name;
  final String path;
  final bool requireAuth;
  final Map<String, Future<dynamic> Function(String)> asyncParams;
  final Widget Function(BuildContext, AppParameters) builder;
  final List<GoRoute> routes;

  GoRoute toRoute(AppStateNotifier appStateNotifier) => GoRoute(
        name: name,
        path: path,
        redirect: (context, state) {
          if (appStateNotifier.shouldRedirect) {
            final redirectLocation = appStateNotifier.getRedirectLocation();
            appStateNotifier.clearRedirectLocation();
            return redirectLocation;
          }

          if (requireAuth && !appStateNotifier.loggedIn) {
            appStateNotifier.setRedirectLocationIfUnset(state.uri.toString());
            return '/onboarding';
          }
          return null;
        },
        pageBuilder: (context, state) {
          fixStatusBarOniOS16AndBelow(context);
          final ffParams = AppParameters(state, asyncParams);
          final page = ffParams.hasFutures
              ? FutureBuilder(
                  future: ffParams.completeFutures(),
                  builder: (context, _) => builder(context, ffParams),
                )
              : builder(context, ffParams);
          // Listen directly: go_router may reuse MaterialPage with the same
          // key on refreshListenable, which left the splash child stuck forever.
          final child = ListenableBuilder(
            listenable: appStateNotifier,
            builder: (context, _) {
              if (appStateNotifier.loading) {
                return Container(
                  color: Colors.black,
                  child: Center(
                    child: Image.asset(
                      'assets/images/goodguid_logo.png',
                      width: 160.0,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              }
              return PushNotificationsHandler(child: page);
            },
          );

          final transitionInfo = state.transitionInfo;
          return transitionInfo.hasTransition
              ? CustomTransitionPage(
                  key: state.pageKey,
                  child: child,
                  transitionDuration: transitionInfo.duration,
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          PageTransition(
                    type: transitionInfo.transitionType,
                    duration: transitionInfo.duration,
                    reverseDuration: transitionInfo.duration,
                    alignment: transitionInfo.alignment,
                    child: child,
                  ).buildTransitions(
                    context,
                    animation,
                    secondaryAnimation,
                    child,
                  ),
                )
              : MaterialPage(key: state.pageKey, child: child);
        },
        routes: routes,
      );
}

class TransitionInfo {
  const TransitionInfo({
    required this.hasTransition,
    this.transitionType = PageTransitionType.fade,
    this.duration = const Duration(milliseconds: 300),
    this.alignment,
  });

  final bool hasTransition;
  final PageTransitionType transitionType;
  final Duration duration;
  final Alignment? alignment;

  static TransitionInfo appDefault() => TransitionInfo(hasTransition: false);
}

class RootPageContext {
  const RootPageContext(this.isRootPage, [this.errorRoute]);
  final bool isRootPage;
  final String? errorRoute;

  static bool isInactiveRootPage(BuildContext context) {
    final rootPageContext = context.read<RootPageContext?>();
    final isRootPage = rootPageContext?.isRootPage ?? false;
    final location = GoRouterState.of(context).uri.toString();
    return isRootPage &&
        location != '/' &&
        location != rootPageContext?.errorRoute;
  }

  static Widget wrap(Widget child, {String? errorRoute}) => Provider.value(
        value: RootPageContext(true, errorRoute),
        child: child,
      );
}

extension GoRouterLocationExtension on GoRouter {
  String getCurrentLocation() {
    final RouteMatch lastMatch = routerDelegate.currentConfiguration.last;
    final RouteMatchList matchList = lastMatch is ImperativeRouteMatch
        ? lastMatch.matches
        : routerDelegate.currentConfiguration;
    return matchList.uri.toString();
  }
}
