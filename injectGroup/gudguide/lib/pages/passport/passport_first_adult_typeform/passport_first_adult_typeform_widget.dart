import '/app_kit/app_icon_button.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_web_view.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'passport_first_adult_typeform_model.dart';
export 'passport_first_adult_typeform_model.dart';

class PassportFirstAdultTypeformWidget extends StatefulWidget {
  const PassportFirstAdultTypeformWidget({super.key});

  @override
  State<PassportFirstAdultTypeformWidget> createState() =>
      _PassportFirstAdultTypeformWidgetState();
}

class _PassportFirstAdultTypeformWidgetState
    extends State<PassportFirstAdultTypeformWidget> {
  late PassportFirstAdultTypeformModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => PassportFirstAdultTypeformModel());

    logFirebaseEvent('screen_view',
        parameters: {'screen_name': 'passport_first_adult_typeform'});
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
        title: 'passport_first_adult_typeform',
        color: AppTheme.of(context).primary.withAlpha(0XFF),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Scaffold(
            key: scaffoldKey,
            backgroundColor: AppTheme.of(context).accent4,
            appBar: AppBar(
              backgroundColor: Colors.white,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(10.0, 0.0, 0.0, 0.0),
                child: InkWell(
                  splashColor: Colors.transparent,
                  focusColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () async {
                    logFirebaseEvent(
                        'PASSPORT_FIRST_ADULT_TYPEFORM_Backiosand');
                    logFirebaseEvent('Backiosandroid_navigate_to');

                    context.goNamed(
                      'passport_service',
                      extra: <String, dynamic>{
                        kTransitionInfoKey: TransitionInfo(
                          hasTransition: true,
                          transitionType: PageTransitionType.leftToRight,
                          duration: Duration(milliseconds: 300),
                        ),
                      },
                    );
                  },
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
                          Icon(
                            Icons.arrow_back_ios_rounded,
                            color: AppTheme.of(context).primary,
                            size: 30.0,
                          ),
                        if (isiOS == false)
                          Icon(
                            Icons.arrow_back_rounded,
                            color: AppTheme.of(context).primary,
                            size: 30.0,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              title: Padding(
                padding: EdgeInsets.all(6.0),
                child: Text(
                  'Passport services',
                  style: AppTheme.of(context).headlineMedium.override(
                        fontFamily: 'Roboto',
                        color: AppTheme.of(context).primary,
                        fontSize: 22.0,
                        letterSpacing: 0.0,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
              actions: [
                AppIconButton(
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
              ],
              centerTitle: false,
              elevation: 2.0,
            ),
            body: SafeArea(
              top: true,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Container(
                    height: MediaQuery.sizeOf(context).height * 0.9,
                    decoration: BoxDecoration(
                      color: AppTheme.of(context).primaryBackground,
                    ),
                    child: AppWebView(
                      content:
                          '<div data-tf-live=\"01J9BHS6N4FQB7YTJ37REFGJKH\"></div><script src=\"//embed.typeform.com/next/embed.js\"></script>',
                      height: 500.0,
                      verticalScroll: false,
                      horizontalScroll: false,
                      html: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
  }
}
