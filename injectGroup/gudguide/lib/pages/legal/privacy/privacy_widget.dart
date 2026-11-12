import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'privacy_model.dart';
export 'privacy_model.dart';

class PrivacyWidget extends StatefulWidget {
  const PrivacyWidget({super.key});

  @override
  State<PrivacyWidget> createState() => _PrivacyWidgetState();
}

class _PrivacyWidgetState extends State<PrivacyWidget> {
  late PrivacyModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => PrivacyModel());

    logFirebaseEvent('screen_view', parameters: {'screen_name': 'privacy'});
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Title(
        title: 'privacy',
        color: FlutterFlowTheme.of(context).primary.withAlpha(0XFF),
        child: Scaffold(
          key: scaffoldKey,
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            automaticallyImplyLeading: false,
            leading: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(10.0, 0.0, 0.0, 0.0),
              child: Container(
                width: 50.0,
                height: 50.0,
                decoration: BoxDecoration(
                  color: FlutterFlowTheme.of(context).primaryBackground,
                  border: Border.all(
                    color: FlutterFlowTheme.of(context).primaryBackground,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    if ((isAndroid == false) && (isWeb == false))
                      Semantics(
                        label: 'Arrow back IOS rounded',
                        child: InkWell(
                          splashColor: Colors.transparent,
                          focusColor: Colors.transparent,
                          hoverColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                          onTap: () async {
                            logFirebaseEvent(
                                'PRIVACY_PAGE_Icon_jzpikceb_ON_TAP');
                            logFirebaseEvent('Icon_navigate_to');

                            context.goNamed(
                              'legallist',
                              extra: <String, dynamic>{
                                kTransitionInfoKey: TransitionInfo(
                                  hasTransition: true,
                                  transitionType:
                                      PageTransitionType.leftToRight,
                                  duration: Duration(milliseconds: 200),
                                ),
                              },
                            );
                          },
                          child: Icon(
                            Icons.arrow_back_ios_rounded,
                            color: FlutterFlowTheme.of(context).primary,
                            size: 30.0,
                          ),
                        ),
                      ),
                    if (isiOS == false)
                      Semantics(
                        label: 'Arrow back rounded',
                        child: InkWell(
                          splashColor: Colors.transparent,
                          focusColor: Colors.transparent,
                          hoverColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                          onTap: () async {
                            logFirebaseEvent(
                                'PRIVACY_PAGE_Icon_y4u76pe5_ON_TAP');
                            logFirebaseEvent('Icon_navigate_to');

                            context.goNamed(
                              'legallist',
                              extra: <String, dynamic>{
                                kTransitionInfoKey: TransitionInfo(
                                  hasTransition: true,
                                  transitionType:
                                      PageTransitionType.leftToRight,
                                  duration: Duration(milliseconds: 200),
                                ),
                              },
                            );
                          },
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: FlutterFlowTheme.of(context).primary,
                            size: 30.0,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            title: Padding(
              padding: EdgeInsets.all(6.0),
              child: Semantics(
                label: 'Lagal list',
                child: Text(
                  'Lagal list',
                  style: FlutterFlowTheme.of(context).headlineMedium.override(
                        fontFamily: 'Roboto',
                        color: FlutterFlowTheme.of(context).primary,
                        fontSize: 22.0,
                        letterSpacing: 0.0,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: EdgeInsets.all(6.0),
                child: Icon(
                  Icons.more_vert_rounded,
                  color: FlutterFlowTheme.of(context).primary,
                  size: 24.0,
                ),
              ),
            ],
            centerTitle: false,
            elevation: 0.0,
          ),
          body: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Container(
                      height: 200.0,
                      decoration: BoxDecoration(
                        color: FlutterFlowTheme.of(context).accent4,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 16.0, 0.0, 16.0),
                            child: Semantics(
                              label: 'Customer Privacy Notice',
                              child: Text(
                                'Customer Privacy Notice',
                                style: FlutterFlowTheme.of(context)
                                    .headlineLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label: '17 October 2023, 9:50 PM',
                            child: Text(
                              '17 October 2023, 9:50 PM',
                              style: FlutterFlowTheme.of(context)
                                  .labelMedium
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 12.0, 0.0, 0.0),
                            child: Row(
                              mainAxisSize: MainAxisSize.max,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 60.0,
                                  height: 30.0,
                                  decoration: BoxDecoration(
                                    color: FlutterFlowTheme.of(context)
                                        .customColor1,
                                    borderRadius: BorderRadius.circular(0.0),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.max,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Semantics(
                                        label: 'Version',
                                        child: Text(
                                          'Version',
                                          style: FlutterFlowTheme.of(context)
                                              .labelMedium
                                              .override(
                                                fontFamily: 'Roboto',
                                                color:
                                                    FlutterFlowTheme.of(context)
                                                        .secondaryText,
                                                letterSpacing: 0.0,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 30.0,
                                  height: 30.0,
                                  decoration: BoxDecoration(
                                    color: FlutterFlowTheme.of(context).warning,
                                    borderRadius: BorderRadius.circular(0.0),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.max,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Semantics(
                                        label: '1.0',
                                        child: Text(
                                          '1.0',
                                          style: FlutterFlowTheme.of(context)
                                              .labelMedium
                                              .override(
                                                fontFamily: 'Roboto',
                                                letterSpacing: 0.0,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(20.0, 10.0, 20.0, 0.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Who are we',
                              child: Text(
                                'Who are we',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 20.0),
                            child: Semantics(
                              label:
                                  'We\'re Good Guid Limited (\'we\', \'our\', \'us\') and operate under the name Good Guid.\nWe\'re registered with the UK data protection authority (the Information Commissioner\'s Office or ICO) under number ++++++++.\n\nThis notice explains how and why we use your personal information when you open a current account and use our app, card, or services for account holders on \n\nread our Cookie Notice.\n\n\nFor information about what cookies are and how we use them, please \n\ngoodguid.app\n\n\n\n',
                              child: RichText(
                                textScaler: MediaQuery.of(context).textScaler,
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text:
                                          'We\'re Good Guid Limited(\'we\', \'our\', \'us\') and operate under the name Good Guid.\nWe\'re registered with the UK data protection authority (the Information Commissioner\'s Office or ICO) under number ++++++++.\n\n',
                                      style: FlutterFlowTheme.of(context)
                                          .bodyMedium
                                          .override(
                                            fontFamily: 'Roboto',
                                            color: FlutterFlowTheme.of(context)
                                                .primaryText,
                                            letterSpacing: 0.0,
                                            fontWeight: FontWeight.normal,
                                          ),
                                    ),
                                    TextSpan(
                                      text:
                                          'This notice explains how and why we use your personal information when you open a current account and use our app, card, or services for account holders on ',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryText,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'goodguid.app',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primary,
                                        decoration: TextDecoration.underline,
                                      ),
                                      mouseCursor: SystemMouseCursors.click,
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = () async {
                                          logFirebaseEvent(
                                              'PRIVACY_PAGE_goodguidapp_ON_TAP');
                                          logFirebaseEvent(
                                              'goodguidapp_launch_u_r_l');
                                          await launchURL('goodguid.app');
                                        },
                                    ),
                                    TextSpan(
                                      text:
                                          '\nFor information about what cookies are and how we use them, please ',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryText,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'read our Cookie Notice.',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primary,
                                      ),
                                    )
                                  ],
                                  style: FlutterFlowTheme.of(context)
                                      .bodyMedium
                                      .override(
                                        fontFamily: 'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryBackground,
                                        letterSpacing: 0.0,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 16.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'How you contact us',
                              child: Text(
                                'How you contact us',
                                style: FlutterFlowTheme.of(context)
                                    .headlineSmall
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 24.0,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 20.0),
                            child: Semantics(
                              label:
                                  'If you have any questions, please contact us how ever you prefer:\n\nTalk to a Consultant: \n\nLink To Video, Audio, or chat\n\nBy Email:\n\n info@goodguid.com\n\nBy Mail: \n\nOffice 15, Woodfield Business Centre Carr Hill, Doncaster, DN4 8D, United Kingdom',
                              child: RichText(
                                textScaler: MediaQuery.of(context).textScaler,
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text:
                                          'If you have any questions, please contact us how ever you prefer:\n\n',
                                      style: FlutterFlowTheme.of(context)
                                          .bodyMedium
                                          .override(
                                            fontFamily: 'Roboto',
                                            color: FlutterFlowTheme.of(context)
                                                .primaryText,
                                            letterSpacing: 0.0,
                                            fontWeight: FontWeight.normal,
                                          ),
                                    ),
                                    TextSpan(
                                      text: 'Talk to a Consultant: ',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryText,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'Link To Video, Audio, or chat',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primary,
                                        decoration: TextDecoration.underline,
                                      ),
                                      mouseCursor: SystemMouseCursors.click,
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = () async {
                                          logFirebaseEvent(
                                              'PRIVACY_PAGE_linktovideo_ON_TAP');
                                          logFirebaseEvent(
                                              'linktovideo_navigate_to');

                                          context.goNamed('tawk_chat');
                                        },
                                    ),
                                    TextSpan(
                                      text: '\n\nBy Email:',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryText,
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' info@goodguid.com',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primary,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '\n\nBy Mail: ',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryText,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          'Office 15, Woodfield Business Centre Carr Hill, Doncaster, DN4 8D, United Kingdom',
                                      style: GoogleFonts.getFont(
                                        'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primary,
                                      ),
                                    )
                                  ],
                                  style: FlutterFlowTheme.of(context)
                                      .bodyMedium
                                      .override(
                                        fontFamily: 'Roboto',
                                        color: FlutterFlowTheme.of(context)
                                            .primaryBackground,
                                        letterSpacing: 0.0,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Your rights',
                              child: Text(
                                'Your rights',
                                style: FlutterFlowTheme.of(context)
                                    .headlineSmall
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 24.0,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Your Rights\n\nYou have a right to:\n•\taccess the personal data we hold about you, or to get a copy of it;\n•\task for a copy of your personal data in a portable (machine-readable) format or make us send it to someone else;\n•\tmake us correct inaccurate data;\n•\twithdraw any consent you\'ve given us; and\n•\task a member of staff to review an automated decision.\nTo do any of these things, please get in touch using the details above\n',
                              child: Text(
                                'You have a right to:\n•\taccess the personal data we hold about you, or to get a copy of it;\n•\task for a copy of your personal data in a portable (machine-readable) format or make us send it to someone else;\n•\tmake us correct inaccurate data;\n•\twithdraw any consent you\'ve given us; and\n•\task a member of staff to review an automated decision.\nTo do any of these things, please get in touch using the details above\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Where we store or send your data ',
                              child: Text(
                                'Where we store or send your data ',
                                style: FlutterFlowTheme.of(context)
                                    .headlineSmall
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 24.0,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Where we store your data \n\nWe may store the data we collect from you outside the UK, or transfer it to organisations outside the UK. When we do this, we make sure that your data is protected and that:\n•\tthe Information Commissioner (ICO) has deemed the country or organisation to provide an adequate level of protection for personal data; or\n•\twe\'ve agreed specific contracts approved for use in the UK which give personal data the same protection it has in the UK.\nIf you\'d like more information on how we transfer your personal data out of the UK, please get in touch through in-app chat or by email info@goodguid.com.\n',
                              child: Text(
                                'We may store the data we collect from you outside the UK, or transfer it to organisations outside the UK. When we do this, we make sure that your data is protected and that:\n•\tthe Information Commissioner (ICO) has deemed the country or organisation to provide an adequate level of protection for personal data; or\n•\twe\'ve agreed specific contracts approved for use in the UK which give personal data the same protection it has in the UK.\nIf you\'d like more information on how we transfer your personal data out of the UK, please get in touch through in-app chat or by email info@goodguid.com.\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Who we share your data with',
                              child: Text(
                                'Who we share your data with',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Who we share your data with\n\nWe use your data in line with our terms and conditions, which includes the potential consequences of third parties using your data. Please refer to \"The information we hold about you, and how we use it\" section for further information.',
                              child: Text(
                                'We use your data in line with our terms and conditions, which includes the potential consequences of third parties using your data. Please refer to \"The information we hold about you, and how we use it\" section for further information.',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'How to make a complaint',
                              child: Text(
                                'How to make a complaint',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'How to make a complaints\n\nIf you have a complaint about how we use your personal information, please contact us through the app or send an email to info@goodguid.com and we\'ll do our best to fix the problem. You can also reach our DPO at info@goodguid.com.\nIf you\'re still not happy, you can refer your complaint to the ICO\'s Office, the UK regulator for data protection issues. For more details, visit their website.\n',
                              child: Text(
                                'If you have a complaint about how we use your personal information, please contact us through the app or send an email to info@goodguid.com and we\'ll do our best to fix the problem. You can also reach our DPO at info@goodguid.com. Simply refer the email to DPO.\nIf you\'re still not happy, you can refer your complaint to the ICO\'s Office, the UK regulator for data protection issues. For more details, visit their website.\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Changes to this notice',
                              child: Text(
                                'Changes to this notice',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Changes to thtis notice\n\nWe\'ll post any changes to our privacy notice on this page and if they\'re significant changes we\'ll let you know by email or in the app.',
                              child: Text(
                                'We\'ll post any changes to our privacy notice on this page and if they\'re significant changes we\'ll let you know by email or in the app.',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Customer Accounts',
                              child: Text(
                                'Customer Accounts',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 20.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Custtomer accounts\n\nThe information we hold about you, and how we use it \nInformation you give us through the Good Guid app\nWhen you sign up for a Good Guid account\n',
                              child: Text(
                                'The information we hold about you, and how we use it \nInformation you give us through the Good Guid app\nWhen you sign up for a Good Guid account\n',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                '•\tdetails you give us when you sign up fto use Good Guidt Services\n•\tdetails you give us which we pass to our partners when you let us know you\'re interested in their services\n•\tinformation you give us through in-App chat and Emails; and\n•\tanswers you give to surveys about Good Guid and our services.\n',
                            child: Text(
                              '•\tdetails you give us when you sign up fto use Good Guidt Services\n•\tdetails you give us which we pass to our partners when you let us know you\'re interested in their services\n•\tinformation you give us through in-App chat and Emails; and\n•\tanswers you give to surveys about Good Guid and our services.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'When you sign up for, or use, our services\n',
                              child: Text(
                                'When you sign up for, or use, our services\n',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                '•\tdetails you give us when you sign up for a specific service\n•\tdetails you give us which we pass to our partners when you let us know you\'re interested in their services \n•\tinformation you give us through in-app chat and emails; and\n•\tanswers you give to surveys about Good Guid and our services.\n',
                            child: Text(
                              '•\tdetails you give us when you sign up for a specific service\n•\tdetails you give us which we pass to our partners when you let us know you\'re interested in their services \n•\tinformation you give us through in-App chat and emails; and\n•\tanswers you give to surveys about Good Guid and our services.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'Information we collect or generate if you get in touch',
                              child: Text(
                                'Information we collect or generate if you get in touch',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'If you contact us another way (not using in-App chat), we collect the following information so we can help:\n•\tthe phone number you\'re calling from and information you give us during the call \n•\tthe email address you use and the contents of your email (and any attachments); and\n•\tpublic details from your social media profile (like Facebook, Instagram or Twitter) if you reach out to us via these platforms, and the contents of your messages or posts to us\n',
                            child: Text(
                              'If you contact us another way (not using in-App chat), we collect the following information so we can help:\n•\tthe phone number you\'re calling from and information you give us during the call \n•\tthe email address you use and the contents of your email (and any attachments); and\n•\tpublic details from your social media profile (like Facebook, Instagram or Twitter) if you reach out to us via these platforms, and the contents of your messages or posts to us\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'Information we collect or generate when you use the App and our services',
                              child: Text(
                                'Information we collect or generate when you use the App and our services',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'Information we collect or generate when you use the app or our services\n\nWe collect information about how you use the app to help improve features. This includes:\n•\tdetails about services from us and our partners that you show interest in;\n•\tdetails about how you use our app; and\n',
                            child: Text(
                              'We collect information about how you use the app to help improve features. This includes:\n•\tdetails about services from us and our partners that you show interest in;\n•\tdetails about how you use our app; and\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Information we collect from your phone',
                              child: Text(
                                'Information we collect from your phone',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'Information we collect from your phone\n\nWe collect this information to keep your data safe and to improve features for you. This includes your:\n•\tmobile network and operating system, so we can analyse how our app works and fix any problems;\n•\tIP address and device ID (we\'ll link your mobile number with your device);\n',
                            child: Text(
                              'We collect this information to keep your data safe and to improve features for you. This includes your:\n•\tmobile network and operating system, so we can analyse how our app works and fix any problems;\n•\tIP address and device ID (we\'ll link your mobile number with your device);\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Information we get from external sources',
                              child: Text(
                                'Information we get from external sources',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'Information we get from external sources\n\nIf you provide your information to the Nigeria Identification Management Commission that Good Guid partners with, they will provide your information to us so that we can identify if you already have a National Identification Number (and any issues with your NIN enrolment). The details of which will get passed back to the Nigeria Identification Management Commission.\nIf you sign up to a service from one of our partners through the Good Guid app (like Gas or License), they may share details with us about your deal.\n',
                            child: Text(
                              'If you provide your information to the Nigeria Identification Management Commission that Good Guid partners with, they will provide your information to us so that we can identify if you already have a National Identification Number (and any issues with your NIN enrolment). The details of which will get passed back to the Nigeria Identification Management Commission.\nIf you sign up to a service from one of our partners through the Good Guid app (like Gas or License), they may share details with us about your deal.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Our reasons for using your information ',
                              child: Text(
                                'Our reasons for using your information ',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'Our reasons for using your information\n\nData protection laws say we need to have a lawful basis for using your personal data. At least one of the following must apply:\n•\tcontractual or legal duty\n•\tlegitimate interest\n•\tpublic interest\n•\tvital individual interest\n•\tconsent\nIn this section we explain which one we rely on to use your data in a certain way.\n',
                            child: Text(
                              'Data protection laws say we need to have a lawful basis for using your personal data. At least one of the following must apply:\n•\tcontractual or legal duty\n•\tlegitimate interest\n•\tpublic interest\n•\tvital individual interest\n•\tconsent\nIn this section we explain which one we rely on to use your data in a certain way.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'We need to use your data for a contract we have with you, or to enter into a contract with you',
                              child: Text(
                                'We need to use your data for a contract we have with you, or to enter into a contract with you',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We use details about you to:\n•\tconsider your application;\n•\tgive you the services we agreed to in line with our terms and conditions;\n•\tsend you messages about your account and other services you use if you get in touch, or we need to tell you about something;\n•\texercise our rights under contracts we\'ve entered into with you, like managing, collecting and recovering money you owe us; and\n•\tinvestigate and fix complaints and other problems.\n',
                            child: Text(
                              'We use details about you to:\n•\tconsider your application;\n•\tgive you the services we agreed to in line with our terms and conditions;\n•\tsend you messages about your account and other services you use if you get in touch, or we need to tell you about something;\n•\texercise our rights under contracts we\'ve entered into with you, like managing, collecting and recovering money you owe us; and\n•\tinvestigate and fix complaints and other problems.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'We need to use your data to comply with the law, We:\n',
                              child: Text(
                                'We need to use your data to comply with the law, We:\n',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                '•\tconfirm your identity when you sign up or get in touch;\n•\tkeep records of information we hold about you in line with legal requirements;\n•\tadhere to local and international laws and regulations (these mean we sometimes need to share customer details with regulators, law enforcement or other third parties);\n',
                            child: Text(
                              '•\tconfirm your identity when you sign up or get in touch;\n•\tkeep records of information we hold about you in line with legal requirements;\n•\tadhere to local and international laws and regulations (these mean we sometimes need to share customer details with regulators, law enforcement or other third parties);\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'When it\'s in our \'legitimate interest\'',
                              child: Text(
                                'When it\'s in our \'legitimate interest\'',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We need to use your data for our legitimate interests, or those of a third party. This means using data in a way that you might expect us to, for a reason which is in your and/or our (or a third party\'s) interest and which doesn\'t involve overriding your privacy rights.',
                            child: Text(
                              'We need to use your data for our legitimate interests, or those of a third party. This means using data in a way that you might expect us to, for a reason which is in your and/or our (or a third party\'s) interest and which doesn\'t involve overriding your privacy rights.',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Product development and marketing',
                              child: Text(
                                'Product development and marketing',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We don\'t sell any of your information.\nWe:\n•\ttell you about products and services through the app or other channels, like social media companies, based on how you use our products and services and other information we hold about you;\n•\ttrack, analyse and improve the services we give you and other customers and how you respond to ads we show;\n•\tmay ask for feedback if you\'ve shown interest in a service. We do this so that we can make our products better and understand how to market them;\n•\tuse the personal information you share with us and data you create from using the app to suggest Good Guid features or products you\'d find useful. If you don\'t want us to do this, you can opt-out in the app; \n',
                            child: Text(
                              'We don\'t sell any of your information.\nWe:\n•\ttell you about products and services through the app or other channels, like social media companies, based on how you use our products and services and other information we hold about you;\n•\ttrack, analyse and improve the services we give you and other customers and how you respond to ads we show;\n•\tmay ask for feedback if you\'ve shown interest in a service. We do this so that we can make our products better and understand how to market them;\n•\tuse the personal information you share with us and data you create from using the app to suggest Good Guid features or products you\'d find useful. If you don\'t want us to do this, you can opt-out in the app; \n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Special features',
                              child: Text(
                                'Special features',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We:\n•\tcheck your record to notify you that your passport, driver’s license, gas license, oil license, business license, or CAC may be due for renewal (upcoming). \n',
                            child: Text(
                              'We:\n•\tcheck your record to notify you that your passport, driver’s license, gas license, oil license, business license, or CAC may be due for renewal (upcoming). \n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'Security and business management',
                              child: Text(
                                'Security and business management',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We:\n•\tprotect the rights, property or safety of us, our customers or others;\n•\tcarry out security and maintenance checks to make sure our app, website and other services run smoothly for you;\n•\tmanage Good Guid’s business risk and finances, and protect our customers and staff;\n',
                            child: Text(
                              'We:\n•\tprotect the rights, property or safety of us, our customers or others;\n•\tcarry out security and maintenance checks to make sure our app, website and other services run smoothly for you;\n•\tmanage Good Guid’s business risk and finances, and protect our customers and staff;\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Text(
                              'Companies that give services to us',
                              style: FlutterFlowTheme.of(context)
                                  .headlineMedium
                                  .override(
                                    fontFamily: 'Roboto',
                                    fontSize: 20.0,
                                    letterSpacing: 0.0,
                                  ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We share your information with companies so they can help us provide our services (see \'Who we share your data with\').',
                            child: Text(
                              'We share your information with companies so they can help us provide our services (see \'Who we share your data with\').',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label: 'When we ask for your consent',
                              child: Text(
                                'When we ask for your consent',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We\'ll ask for your consent to:\n•\trecord any issues you want us to know about so we understand how to best support you \n•\ttell you about our, or our partners, products and services by email or push notification if we think they\'re of interest to you. You can unsubscribe from these by email or in the app.\n•\tshow your profile picture in the app if you add one;\n•\tshare information about you with companies we work with when we need your permission (see \'Who we share your data with\').\nYou don\'t have to share information about yourself. But if you don\'t, you may not be able to use some, or any, of our services.\n',
                            child: Text(
                              'We\'ll ask for your consent to:\n•\trecord any issues you want us to know about so we understand how to best support you \n•\ttell you about our, or our partners, products and services by email or push notification if we think they\'re of interest to you. You can unsubscribe from these by email or in the app.\n•\tshow your profile picture in the app if you add one;\n•\tshare information about you with companies we work with when we need your permission (see \'Who we share your data with\').\nYou don\'t have to share information about yourself. But if you don\'t, you may not be able to use some, or any, of our services.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 10.0),
                            child: Semantics(
                              label:
                                  'Our reasons for using special category information',
                              child: Text(
                                'Our reasons for using special category information',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ),
                          Semantics(
                            label:
                                'We may need to process sensitive information about customers that data protection laws call \'special category\' data. This is information that can reveal a person\'s:\n•\tracial or ethnic origin\n•\tpolitical opinions\n•\ttrade union membership\n•\tgenetic or biometric data (if used for identification purposes)\nData protection laws say we need a second lawful basis to use special category data. This can be: explicit consent, exercising legal rights in connection with an employment relationship, protecting vital interests, establishing, defending or exercising legal claims or reasons of substantial public interest. In this section we explain which lawful basis we rely on to use your special category data in a certain way.\n',
                            child: Text(
                              'We may need to process sensitive information about customers that data protection laws call \'special category\' data. This is information that can reveal a person\'s:\n•\tracial or ethnic origin\n•\tpolitical opinions\n•\ttrade union membership\n•\tgenetic or biometric data (if used for identification purposes)\nData protection laws say we need a second lawful basis to use special category data. This can be: explicit consent, exercising legal rights in connection with an employment relationship, protecting vital interests, establishing, defending or exercising legal claims or reasons of substantial public interest. In this section we explain which lawful basis we rely on to use your special category data in a certain way.\n',
                              style: FlutterFlowTheme.of(context)
                                  .bodyLarge
                                  .override(
                                    fontFamily: 'Roboto',
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.normal,
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'It\'s necessary to protect your, or another person\'s, vital interests',
                              child: Text(
                                'It\'s necessary to protect your, or another person\'s, vital interests',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'We may share information about you externally (generally with law enforcement in an emergency), if it\'s necessary to protect your or another person\'s life and you cannot consent.',
                              child: Text(
                                'We may share information about you externally (generally with law enforcement in an emergency), if it\'s necessary to protect your or another person\'s life and you cannot consent.',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'We have your explicit consent',
                              child: Text(
                                'We have your explicit consent',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'We record any issues you want us to know about relating to your health, so we understand how to best support you.',
                              child: Text(
                                'We record any issues you want us to know about relating to your health, so we understand how to best support you.',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Who we share your data with',
                              child: Text(
                                'Who we share your data with',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 24.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Companies that give services to us',
                              child: Text(
                                'Companies that give services to us',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Here we mean companies that help us provide services you use, and need to process details about you for this reason.\nWe share as little information as we can and encrypt and/or make it impossible for the recipient to identify you where possible (for example, by using a User ID rather than your name). These are:\n•\tcard producers and networks, like MasterCard;\n•\tcard processing partners;\n•\tcloud computing power, storage and software providers;\n•\tour business intelligence and analytics platform provider;\n•\tcompanies that help us with functional analytics (to help us solve technical problems with the app, for example);\n•\tcompanies that help us with marketing (we won\'t share identifiable personal data with third parties for their own direct marketing unless you give us permission, and you can opt out any time);\n•\tsoftware companies that we use to email you, or for processing and storing emails with you;\n•\tcompanies that help us with customer support;\n•\tcompanies that help us with fraud prevention;\n•\tcompanies that print written statements and notices; and\n•\tcompanies that manage our CCTV and security if you visit our offices.\n',
                              child: Text(
                                'Here we mean companies that help us provide services you use, and need to process details about you for this reason.\nWe share as little information as we can and encrypt and/or make it impossible for the recipient to identify you where possible (for example, by using a User ID rather than your name). These are:\n•\tcard producers and networks, like MasterCard;\n•\tcard processing partners;\n•\tcloud computing power, storage and software providers;\n•\tour business intelligence and analytics platform provider;\n•\tcompanies that help us with functional analytics (to help us solve technical problems with the app, for example);\n•\tcompanies that help us with marketing (we won\'t share identifiable personal data with third parties for their own direct marketing unless you give us permission, and you can opt out any time);\n•\tsoftware companies that we use to email you, or for processing and storing emails with you;\n•\tcompanies that help us with customer support;\n•\tcompanies that help us with fraud prevention;\n•\tcompanies that print written statements and notices; and\n•\tcompanies that manage our CCTV and security if you visit our offices.\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Anyone you give us permission to share it with',
                              child: Text(
                                'Anyone you give us permission to share it with',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.settings_outlined,
                            color: FlutterFlowTheme.of(context).secondaryText,
                            size: 24.0,
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'We tell you in the app when we need your consent to share your data with:\n•\tcompanies that introduce their own services via the Good Guid app.\n•\tother customers you want to set up joint Good Guid accounts with like family accunt;\n•\tother apps;\n•\tpeople you\'ve asked to represent you, like solicitors.\n\n',
                              child: Text(
                                'We tell you in the app when we need your consent to share your data with:\n•\tcompanies that introduce their own services via the Good Guid app.\n•\tother customers you want to set up joint Good Guid accounts with like family accunt;\n•\tother apps;\n•\tpeople you\'ve asked to represent you, like solicitors.\n\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'Law enforcement and other external parties',
                              child: Text(
                                'Law enforcement and other external parties',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 0.0),
                            child: Semantics(
                              label:
                                  'We may share information about you with:\n•\tauthorities that spot and stop financial crime, money laundering, terrorism and tax evasion if the law says we have to, or if it\'s necessary for other reasons;\n•\tthe police, courts or dispute resolution bodies if we have to;\n•\tlocal health authorities, such as Adult Social Services, to safeguard your wellbeing;\n•\tother banks to help trace money if you\'re a victim of fraud or other crimes, or if there\'s a dispute about a payment; and\n•\tany other third parties where necessary to meet our legal obligations.\n',
                              child: Text(
                                'We may share information about you with:\n•\tauthorities that spot and stop financial crime, money laundering, terrorism and tax evasion if the law says we have to, or if it\'s necessary for other reasons;\n•\tthe police, courts or dispute resolution bodies if we have to;\n•\tlocal health authorities, such as Adult Social Services, to safeguard your wellbeing;\n•\tother banks to help trace money if you\'re a victim of fraud or other crimes, or if there\'s a dispute about a payment; and\n•\tany other third parties where necessary to meet our legal obligations.\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 30.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Who we share your data with ',
                              child: Text(
                                'Who we share your data with ',
                                style: FlutterFlowTheme.of(context)
                                    .headlineMedium
                                    .override(
                                      fontFamily: 'Roboto',
                                      fontSize: 20.0,
                                      letterSpacing: 0.0,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 10.0, 0.0, 100.0),
                            child: Semantics(
                              label:
                                  'We need to share your details with our cloud computing provider, storage and software providers so that they can help us in providing our services. \n\n',
                              child: Text(
                                'We need to share your details with our cloud computing provider, storage and software providers so that they can help us in providing our services. \n\n',
                                style: FlutterFlowTheme.of(context)
                                    .bodyLarge
                                    .override(
                                      fontFamily: 'Roboto',
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.normal,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ));
  }
}
