import 'dart:async';
import 'dart:convert';

import 'serialization_util.dart';
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '../../flutter_flow/flutter_flow_util.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../index.dart';
import '../../main.dart';

final _handledMessageIds = <String?>{};

class PushNotificationsHandler extends StatefulWidget {
  const PushNotificationsHandler({Key? key, required this.child})
      : super(key: key);

  final Widget child;

  @override
  _PushNotificationsHandlerState createState() =>
      _PushNotificationsHandlerState();
}

class _PushNotificationsHandlerState extends State<PushNotificationsHandler> {
  bool _loading = false;

  Future handleOpenedPushNotification() async {
    if (isWeb) {
      return;
    }

    final notification = await FirebaseMessaging.instance.getInitialMessage();
    if (notification != null) {
      await _handlePushNotification(notification);
    }
    FirebaseMessaging.onMessageOpenedApp.listen(_handlePushNotification);
  }

  Future _handlePushNotification(RemoteMessage message) async {
    if (_handledMessageIds.contains(message.messageId)) {
      return;
    }
    _handledMessageIds.add(message.messageId);

    safeSetState(() => _loading = true);
    try {
      final initialPageName = message.data['initialPageName'] as String;
      final initialParameterData = getInitialParameterData(message.data);
      final parametersBuilder = parametersBuilderMap[initialPageName];
      if (parametersBuilder != null) {
        final parameterData = await parametersBuilder(initialParameterData);
        context.pushNamed(
          initialPageName,
          pathParameters: parameterData.pathParameters,
          extra: parameterData.extra,
        );
      }
    } catch (e) {
      print('Error: $e');
    } finally {
      safeSetState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      handleOpenedPushNotification();
    });
  }

  @override
  Widget build(BuildContext context) => _loading
      ? Container(
          color: FlutterFlowTheme.of(context).accent4,
          child: Center(
            child: Image.asset(
              'assets/images/goodguid_tag_light.png',
              width: 200.0,
              fit: BoxFit.cover,
            ),
          ),
        )
      : widget.child;
}

class ParameterData {
  const ParameterData(
      {this.requiredParams = const {}, this.allParams = const {}});
  final Map<String, String?> requiredParams;
  final Map<String, dynamic> allParams;

  Map<String, String> get pathParameters => Map.fromEntries(
        requiredParams.entries
            .where((e) => e.value != null)
            .map((e) => MapEntry(e.key, e.value!)),
      );
  Map<String, dynamic> get extra => Map.fromEntries(
        allParams.entries.where((e) => e.value != null),
      );

  static Future<ParameterData> Function(Map<String, dynamic>) none() =>
      (data) async => ParameterData();
}

final parametersBuilderMap =
    <String, Future<ParameterData> Function(Map<String, dynamic>)>{
  'onboarding': ParameterData.none(),
  'signup': ParameterData.none(),
  'phone_signup': ParameterData.none(),
  'phone_verification': ParameterData.none(),
  'email_login': ParameterData.none(),
  'services': ParameterData.none(),
  'settings': ParameterData.none(),
  'edit_profile': ParameterData.none(),
  'nin_service': ParameterData.none(),
  'nin_adult': (data) async => ParameterData(
        allParams: {
          'cartItemNone': getParameter<DocumentReference>(data, 'cartItemNone'),
        },
      ),
  'nin_minor': ParameterData.none(),
  'passport_service': ParameterData.none(),
  'first_passport': ParameterData.none(),
  'lost_passport': ParameterData.none(),
  'visa_on_arrival': ParameterData.none(),
  'express_passport': ParameterData.none(),
  'travel_certificate': ParameterData.none(),
  'passport_renewal': ParameterData.none(),
  'admin': ParameterData.none(),
  'appointments': ParameterData.none(),
  'appointment_detail': ParameterData.none(),
  'support_page': ParameterData.none(),
  'blog': ParameterData.none(),
  'sms_multifactor_auth': ParameterData.none(),
  'adult_nin_filled_form': ParameterData.none(),
  'payment': ParameterData.none(),
  'purchase_history': ParameterData.none(),
  'tawk_chat': ParameterData.none(),
  'scan': ParameterData.none(),
  'under_dev': ParameterData.none(),
  'under_negotiations': ParameterData.none(),
  'speak_to_agent': ParameterData.none(),
  'push_notification': ParameterData.none(),
  'adult_nin_filled_formCopy': ParameterData.none(),
  'terms': ParameterData.none(),
  'legallist': ParameterData.none(),
  'privacy': ParameterData.none(),
  'enduser': ParameterData.none(),
  'cookies': ParameterData.none(),
  'about': ParameterData.none(),
  'nin_under_negotiation': ParameterData.none(),
  'passport_speak_to_agent': ParameterData.none(),
  'fb': ParameterData.none(),
  'youtube': ParameterData.none(),
  'instagram': ParameterData.none(),
  'linkedin': ParameterData.none(),
  'tiktok': ParameterData.none(),
  'bvn': ParameterData.none(),
  'BookAppointment': ParameterData.none(),
  'adult_nin_typeform': ParameterData.none(),
  'passport_renewal_typeform': ParameterData.none(),
  'passport_lost_typeform': ParameterData.none(),
  'passport_first_adult_typeform': ParameterData.none(),
  'passport_first_minor_typeform': ParameterData.none(),
  'visa_on_arrival_typeform': ParameterData.none(),
  'visiting_visa_typeform': ParameterData.none(),
  'minor_nin_typeform': ParameterData.none(),
  'travel_cert_typeform': ParameterData.none(),
  'tourist_visa_typeform': ParameterData.none(),
  'travel_cert_service': ParameterData.none(),
  'visa_service': ParameterData.none(),
};

Map<String, dynamic> getInitialParameterData(Map<String, dynamic> data) {
  try {
    final parameterDataStr = data['parameterData'];
    if (parameterDataStr == null ||
        parameterDataStr is! String ||
        parameterDataStr.isEmpty) {
      return {};
    }
    return jsonDecode(parameterDataStr) as Map<String, dynamic>;
  } catch (e) {
    print('Error parsing parameter data: $e');
    return {};
  }
}
