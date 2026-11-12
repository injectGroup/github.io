import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'thanks_for_paying_popup_model.dart';
export 'thanks_for_paying_popup_model.dart';

class ThanksForPayingPopupWidget extends StatefulWidget {
  const ThanksForPayingPopupWidget({super.key});

  @override
  State<ThanksForPayingPopupWidget> createState() =>
      _ThanksForPayingPopupWidgetState();
}

class _ThanksForPayingPopupWidgetState
    extends State<ThanksForPayingPopupWidget> {
  late ThanksForPayingPopupModel _model;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ThanksForPayingPopupModel());

    // On component load action.
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      logFirebaseEvent('THANKS_FOR_PAYING_POPUP_thanks_for_payin');
      logFirebaseEvent('thanks_for_paying-popup_bottom_sheet');
      Navigator.pop(context);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.of(context).accent4,
        borderRadius: BorderRadius.circular(20.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20.0, 20.0, 20.0, 0.0),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  splashColor: Colors.transparent,
                  focusColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  onTap: () async {
                    logFirebaseEvent(
                        'THANKS_FOR_PAYING_POPUP_Icon_qcyxw6ap_ON');
                    logFirebaseEvent('Icon_navigate_back');
                    context.safePop();
                  },
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.black,
                    size: 30.0,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(20.0),
            child: Image.asset(
              'assets/images/3.webp',
              width: 360.0,
              height: 300.0,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20.0, 0.0, 20.0, 0.0),
            child: Text(
              'Thank you  so much  for using our service!',
              style: AppTheme.of(context).titleMedium.override(
                    fontFamily: 'Roboto',
                    color: AppTheme.of(context).primaryText,
                    letterSpacing: 0.0,
                  ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20.0, 6.0, 20.0, 0.0),
            child: Text(
              'You have successfully filled your form and paid. We will update you in the chat. Click the button below to learn how the whole process works',
              style: AppTheme.of(context).bodyMedium.override(
                    fontFamily: 'Roboto',
                    letterSpacing: 0.0,
                  ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(10.0),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(0.0, 50.0, 0.0, 20.0),
                  child: AppButton(
                    onPressed: () {
                      print('Button pressed ...');
                    },
                    text: 'How we work',
                    options: AppButtonOptions(
                      height: 60.0,
                      padding: EdgeInsets.all(20.0),
                      iconPadding:
                          EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 0.0),
                      color: AppTheme.of(context).primaryBackground,
                      textStyle:
                          AppTheme.of(context).titleSmall.override(
                                fontFamily: 'Roboto',
                                color: AppTheme.of(context).primary,
                                letterSpacing: 0.0,
                              ),
                      borderSide: BorderSide(
                        color: AppTheme.of(context).lineColor,
                        width: 1.0,
                      ),
                      borderRadius: BorderRadius.circular(100.0),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(6.0, 130.0, 6.0, 6.0),
                  child: AppButton(
                    onPressed: () async {
                      logFirebaseEvent(
                          'THANKS_FOR_PAYING_POPUP_CLOSE_BTN_ON_TAP');
                      logFirebaseEvent('Button_close_dialog_drawer_etc');
                      Navigator.pop(context);
                    },
                    text: 'close page',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 15.0,
                    ),
                    options: AppButtonOptions(
                      padding: EdgeInsets.all(24.0),
                      iconPadding:
                          EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 0.0),
                      color: Color(0xFFF6E0BB),
                      textStyle:
                          AppTheme.of(context).titleSmall.override(
                                fontFamily: 'Roboto',
                                color: AppTheme.of(context).primaryText,
                                letterSpacing: 0.0,
                              ),
                      borderSide: BorderSide(
                        width: 1.0,
                      ),
                      borderRadius: BorderRadius.circular(100.0),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
