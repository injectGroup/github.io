import '/auth/firebase_auth/auth_util.dart';
import '/app_kit/app_icon_button.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'phone_verification_model.dart';
export 'phone_verification_model.dart';

class PhoneVerificationWidget extends StatefulWidget {
  const PhoneVerificationWidget({super.key});

  @override
  State<PhoneVerificationWidget> createState() =>
      _PhoneVerificationWidgetState();
}

class _PhoneVerificationWidgetState extends State<PhoneVerificationWidget> {
  late PhoneVerificationModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => PhoneVerificationModel());

    logFirebaseEvent('screen_view',
        parameters: {'screen_name': 'phone_verification'});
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
        title: 'phone_verification',
        color: AppTheme.of(context).primary.withAlpha(0XFF),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Scaffold(
            key: scaffoldKey,
            backgroundColor: AppTheme.of(context).primaryBackground,
            appBar: AppBar(
              backgroundColor: Colors.white,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(10.0, 0.0, 0.0, 0.0),
                child: Container(
                  width: 50.0,
                  height: 50.0,
                  decoration: BoxDecoration(
                    color: AppTheme.of(context).primaryBackground,
                    border: Border.all(
                      color: AppTheme.of(context).primaryBackground,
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
                                  'PHONE_VERIFICATION_Icon_uix5t3ip_ON_TAP');
                              logFirebaseEvent('Icon_navigate_to');

                              context.goNamed(
                                'phone_signup',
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
                              color: AppTheme.of(context).primary,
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
                                  'PHONE_VERIFICATION_Icon_thnysof6_ON_TAP');
                              logFirebaseEvent('Icon_navigate_to');

                              context.goNamed(
                                'phone_signup',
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
                              color: AppTheme.of(context).primary,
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
                  label: 'Phone signup',
                  child: Text(
                    'Phone signup',
                    style: AppTheme.of(context).headlineMedium.override(
                          fontFamily: 'Roboto',
                          color: AppTheme.of(context).primary,
                          fontSize: 22.0,
                          letterSpacing: 0.0,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              ),
              actions: [
                Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(6.0),
                      child: AppIconButton(
                        borderColor: Colors.transparent,
                        borderRadius: 30.0,
                        borderWidth: 0.0,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: AppTheme.of(context).primary,
                          size: 30.0,
                        ),
                        onPressed: () {
                          print('IconButton pressed ...');
                        },
                      ),
                    ),
                  ],
                ),
              ],
              centerTitle: false,
              elevation: 2.0,
            ),
            body: Form(
              key: _model.formKey,
              autovalidateMode: AutovalidateMode.disabled,
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(0.0, 24.0, 0.0, 0.0),
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                            24.0, 24.0, 24.0, 8.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.max,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Container(
                                width: 380.0,
                                decoration: BoxDecoration(
                                  color: AppTheme.of(context)
                                      .primaryBackground,
                                  border: Border.all(
                                    color: AppTheme.of(context)
                                        .primaryBackground,
                                  ),
                                ),
                                child: Semantics(
                                  label:
                                      'Please enter the 4 digit verification code we sent to ',
                                  child: RichText(
                                    textScaler:
                                        MediaQuery.of(context).textScaler,
                                    text: TextSpan(
                                      children: [
                                        TextSpan(
                                          text:
                                              'Please enter the 4 digit verification code we sent to ',
                                          style: AppTheme.of(context)
                                              .bodyMedium
                                              .override(
                                                fontFamily: 'Roboto',
                                                color:
                                                    AppTheme.of(context)
                                                        .primaryText,
                                                letterSpacing: 0.0,
                                                fontWeight: FontWeight.normal,
                                              ),
                                        ),
                                        TextSpan(
                                          text: currentPhoneNumber,
                                          style: TextStyle(
                                            color: AppTheme.of(context)
                                                .primary,
                                          ),
                                        )
                                      ],
                                      style: AppTheme.of(context)
                                          .bodyMedium
                                          .override(
                                            fontFamily: 'Roboto',
                                            letterSpacing: 0.0,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(5.0, 24.0, 5.0, 24.0),
                      child: Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          maxWidth: 700.0,
                          maxHeight: 210.0,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.of(context).primaryBackground,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child:
                            // TODO: Add logic for number keyboard to pop up on click of this area.
                            Padding(
                          padding: EdgeInsets.all(6.0),
                          child: Semantics(
                            label: 'pincode section',
                            child: PinCodeTextField(
                              autoDisposeControllers: false,
                              appContext: context,
                              length: 6,
                              textStyle: AppTheme.of(context)
                                  .titleSmall
                                  .override(
                                    fontFamily: 'Roboto',
                                    color:
                                        AppTheme.of(context).secondary,
                                    letterSpacing: 0.0,
                                  ),
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              enableActiveFill: false,
                              autoFocus: false,
                              enablePinAutofill: false,
                              errorTextSpace: 16.0,
                              showCursor: true,
                              cursorColor: AppTheme.of(context).primary,
                              obscureText: false,
                              hintCharacter: '●',
                              keyboardType: TextInputType.number,
                              pinTheme: PinTheme(
                                fieldHeight: 60.0,
                                fieldWidth: 60.0,
                                borderWidth: 2.0,
                                borderRadius: BorderRadius.only(
                                  bottomLeft: Radius.circular(12.0),
                                  bottomRight: Radius.circular(12.0),
                                  topLeft: Radius.circular(12.0),
                                  topRight: Radius.circular(12.0),
                                ),
                                shape: PinCodeFieldShape.box,
                                activeColor:
                                    AppTheme.of(context).primary,
                                inactiveColor: Color(0xFFFAFAFA),
                                selectedColor:
                                    AppTheme.of(context).secondaryText,
                              ),
                              controller: _model.pinCodeController,
                              onChanged: (_) {},
                              autovalidateMode: AutovalidateMode.disabled,
                              validator: _model.pinCodeControllerValidator
                                  .asValidator(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(0.0, 50.0, 0.0, 24.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // TODO: Add logic to be able to resend the code to the email.
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 0.0, 5.0, 0.0),
                            child: Semantics(
                              label: 'Resend code button',
                              child: AppButton(
                                onPressed: () async {
                                  logFirebaseEvent(
                                      'PHONE_VERIFICATION_resend_code_ON_TAP');
                                  logFirebaseEvent('resend_code_navigate_to');

                                  context.goNamed(
                                    'phone_signup',
                                    extra: <String, dynamic>{
                                      kTransitionInfoKey: TransitionInfo(
                                        hasTransition: true,
                                        transitionType:
                                            PageTransitionType.leftToRight,
                                        duration: Duration(milliseconds: 400),
                                      ),
                                    },
                                  );
                                },
                                text: 'Resend code',
                                options: AppButtonOptions(
                                  height: 60.0,
                                  padding: EdgeInsets.all(20.0),
                                  iconPadding: EdgeInsetsDirectional.fromSTEB(
                                      0.0, 0.0, 0.0, 0.0),
                                  color: AppTheme.of(context)
                                      .primaryBackground,
                                  textStyle: AppTheme.of(context)
                                      .titleSmall
                                      .override(
                                        fontFamily: 'Roboto',
                                        color: AppTheme.of(context)
                                            .primary,
                                        letterSpacing: 0.0,
                                      ),
                                  borderSide: BorderSide(
                                    color:
                                        AppTheme.of(context).lineColor,
                                    width: 1.0,
                                  ),
                                  borderRadius: BorderRadius.circular(100.0),
                                ),
                              ),
                            ),
                          ),

                          // TODO: Add logic to show copied text, and option for customer to click this button to paste it.
                          Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                5.0, 0.0, 0.0, 0.0),
                            child: Semantics(
                              label: 'Verify code button',
                              child: AppButton(
                                onPressed: () async {
                                  logFirebaseEvent(
                                      'PHONE_VERIFICATION_verify_sms_code_ON_TA');
                                  logFirebaseEvent('verify_sms_code_auth');
                                  GoRouter.of(context).prepareAuthEvent();
                                  final smsCodeVal =
                                      _model.pinCodeController!.text;
                                  if (smsCodeVal == null ||
                                      smsCodeVal.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Enter SMS verification code.'),
                                      ),
                                    );
                                    return;
                                  }
                                  final phoneVerifiedUser =
                                      await authManager.verifySmsCode(
                                    context: context,
                                    smsCode: smsCodeVal,
                                  );
                                  if (phoneVerifiedUser == null) {
                                    return;
                                  }

                                  context.goNamedAuth(
                                      'services', context.mounted);
                                },
                                text: 'Verify code',
                                options: AppButtonOptions(
                                  height: 60.0,
                                  padding: EdgeInsets.all(20.0),
                                  iconPadding: EdgeInsetsDirectional.fromSTEB(
                                      0.0, 0.0, 0.0, 0.0),
                                  color: AppTheme.of(context).primary,
                                  textStyle: AppTheme.of(context)
                                      .titleSmall
                                      .override(
                                        fontFamily: 'Roboto',
                                        color: AppTheme.of(context)
                                            .secondaryText,
                                        letterSpacing: 0.0,
                                      ),
                                  borderSide: BorderSide(
                                    color: AppTheme.of(context).primary,
                                    width: 1.0,
                                  ),
                                  borderRadius: BorderRadius.circular(100.0),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}
