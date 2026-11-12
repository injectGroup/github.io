import '/app_kit/app_icon_button.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'scan_model.dart';
export 'scan_model.dart';

class ScanWidget extends StatefulWidget {
  const ScanWidget({super.key});

  @override
  State<ScanWidget> createState() => _ScanWidgetState();
}

class _ScanWidgetState extends State<ScanWidget> {
  late ScanModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ScanModel());

    logFirebaseEvent('screen_view', parameters: {'screen_name': 'scan'});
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
        title: 'scan',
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
              title: Padding(
                padding: EdgeInsets.all(6.0),
                child: Text(
                  'Scanner',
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
              elevation: 2.0,
            ),
            body: SafeArea(
              top: true,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding:
                        EdgeInsetsDirectional.fromSTEB(16.0, 0.0, 16.0, 0.0),
                    child: Container(
                      width: double.infinity,
                      height: 400.0,
                      decoration: BoxDecoration(
                        color: AppTheme.of(context).secondaryBackground,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: AppIconButton(
                          borderRadius: 30.0,
                          buttonSize: 80.0,
                          fillColor:
                              AppTheme.of(context).primaryBackground,
                          icon: Icon(
                            Icons.camera_alt_rounded,
                            color: AppTheme.of(context).primaryText,
                            size: 48.0,
                          ),
                          onPressed: () {
                            print('IconButton pressed ...');
                          },
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding:
                        EdgeInsetsDirectional.fromSTEB(16.0, 16.0, 0.0, 16.0),
                    child: Text(
                      'Place your document within the frame and take a photo.',
                      style: AppTheme.of(context).bodyMedium.override(
                            fontFamily: 'Roboto',
                            color: AppTheme.of(context).primaryText,
                            fontSize: 16.0,
                            letterSpacing: 0.0,
                            fontWeight: FontWeight.normal,
                          ),
                    ),
                  ),
                  Padding(
                    padding:
                        EdgeInsetsDirectional.fromSTEB(16.0, 24.0, 16.0, 24.0),
                    child: AppButton(
                      onPressed: () {
                        print('Button pressed ...');
                      },
                      text: 'Capture Image',
                      options: AppButtonOptions(
                        width: double.infinity,
                        height: 55.0,
                        padding:
                            EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 0.0),
                        iconPadding:
                            EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 0.0),
                        color: AppTheme.of(context).primary,
                        textStyle:
                            AppTheme.of(context).titleMedium.override(
                                  fontFamily: 'Roboto',
                                  color: Colors.white,
                                  letterSpacing: 0.0,
                                ),
                        elevation: 2.0,
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
  }
}
