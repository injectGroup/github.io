import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'back_text_model.dart';
export 'back_text_model.dart';

class BackTextWidget extends StatefulWidget {
  const BackTextWidget({super.key});

  @override
  State<BackTextWidget> createState() => _BackTextWidgetState();
}

class _BackTextWidgetState extends State<BackTextWidget> {
  late BackTextModel _model;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => BackTextModel());

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(4.0, 0.0, 0.0, 0.0),
      child: Text(
        'Back text',
        style: FlutterFlowTheme.of(context).headlineMedium.override(
              fontFamily: 'Roboto',
              color: FlutterFlowTheme.of(context).primary,
              fontSize: 22.0,
              letterSpacing: 0.0,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}
