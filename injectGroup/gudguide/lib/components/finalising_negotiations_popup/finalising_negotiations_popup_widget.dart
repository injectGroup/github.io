import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'finalising_negotiations_popup_model.dart';
export 'finalising_negotiations_popup_model.dart';

class FinalisingNegotiationsPopupWidget extends StatefulWidget {
  const FinalisingNegotiationsPopupWidget({super.key});

  @override
  State<FinalisingNegotiationsPopupWidget> createState() =>
      _FinalisingNegotiationsPopupWidgetState();
}

class _FinalisingNegotiationsPopupWidgetState
    extends State<FinalisingNegotiationsPopupWidget> {
  late FinalisingNegotiationsPopupModel _model;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => FinalisingNegotiationsPopupModel());

    // On component load action.
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      logFirebaseEvent('FINALISING_NEGOTIATIONS_POPUP_finalising');
      logFirebaseEvent('finalising_negotiations_popup_bottom_she');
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
                        'FINALISING_NEGOTIATIONS_POPUP_Icon_yt8bx');
                    logFirebaseEvent('Icon_navigate_back');
                    context.safePop();
                  },
                  child: Icon(
                    Icons.close_rounded,
                    color: AppTheme.of(context).primaryText,
                    size: 24.0,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(20.0),
            child: Image.asset(
              'assets/images/4.webp',
              width: 360.0,
              height: 300.0,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20.0, 0.0, 20.0, 0.0),
            child: Text(
              'Finalising negotiations',
              style: AppTheme.of(context).titleMedium.override(
                    fontFamily: 'Roboto',
                    color: AppTheme.of(context).primaryText,
                    letterSpacing: 0.0,
                  ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20.0, 0.0, 20.0, 0.0),
            child: Text(
              'We are finalising negotiations with the government for this service, if you need the service urgently please speak to our consultant, if interested in partnership, inform consultant.',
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
                  padding: EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 20.0),
                  child: AppButton(
                    onPressed: () async {
                      logFirebaseEvent(
                          'FINALISING_NEGOTIATIONS_POPUP_CHAT_WITH_');
                      logFirebaseEvent('Button_navigate_to');

                      context.goNamed('tawk_chat');
                    },
                    text: 'Chat with consultant',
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
                  padding: EdgeInsetsDirectional.fromSTEB(6.0, 200.0, 6.0, 6.0),
                  child: AppButton(
                    onPressed: () async {
                      logFirebaseEvent(
                          'FINALISING_NEGOTIATIONS_POPUP_CLOSE_BTN_');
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
