import '/app_kit/app_icon_button.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_web_view.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'adult_nin_typeform_model.dart';
export 'adult_nin_typeform_model.dart';

class AdultNinTypeformWidget extends StatefulWidget {
  const AdultNinTypeformWidget({super.key});

  @override
  State<AdultNinTypeformWidget> createState() => _AdultNinTypeformWidgetState();
}

class _AdultNinTypeformWidgetState extends State<AdultNinTypeformWidget> {
  late AdultNinTypeformModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => AdultNinTypeformModel());

    logFirebaseEvent('screen_view',
        parameters: {'screen_name': 'adult_nin_typeform'});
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
        title: 'adult_nin_typeform',
        color: AppTheme.of(context).primary.withAlpha(0XFF),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Scaffold(
            key: scaffoldKey,
            backgroundColor: AppTheme.of(context).accent1,
            appBar: AppBar(
              backgroundColor: AppTheme.of(context).primaryBackground,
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
                                  'ADULT_NIN_TYPEFORM_Icon_ua2n0fnm_ON_TAP');
                              logFirebaseEvent('Icon_navigate_to');

                              context.goNamed(
                                'nin_service',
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
                          label: 'Arrow back  rounded',
                          child: InkWell(
                            splashColor: Colors.transparent,
                            focusColor: Colors.transparent,
                            hoverColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                            onTap: () async {
                              logFirebaseEvent(
                                  'ADULT_NIN_TYPEFORM_Icon_oa32ckd0_ON_TAP');
                              logFirebaseEvent('Icon_navigate_to');

                              context.goNamed(
                                'nin_service',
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
                  label: ' Filled Form',
                  child: Text(
                    'NIN Service',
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
                Padding(
                  padding: EdgeInsets.all(6.0),
                  child: AppIconButton(
                    borderColor: AppTheme.of(context).primaryBackground,
                    borderRadius: 30.0,
                    borderWidth: 0.0,
                    fillColor: AppTheme.of(context).primaryBackground,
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
              centerTitle: false,
              elevation: 0.0,
            ),
            body: SafeArea(
              top: true,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  AppWebView(
                    content:
                        '<div data-tf-live=\"01J6RTEH6Y9X77JZTTDPTRE0VR\"></div><script src=\"//embed.typeform.com/next/embed.js\"></script>',
                    width: 400.0,
                    height: 750.0,
                    verticalScroll: false,
                    horizontalScroll: false,
                    html: true,
                  ),
                ],
              ),
            ),
          ),
        ));
  }
}
