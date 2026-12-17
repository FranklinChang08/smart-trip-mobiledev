import 'package:flutter/material.dart';
import 'package:google_sign_in_web/web_only.dart' as google_web;

Widget buildGoogleWebButton({
  required bool isLoading,
  bool isRegister = false,
}) {
  return SizedBox(
    width: double.infinity,
    height: 48,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(isRegister ? 10 : 30),
      child: IgnorePointer(
        ignoring: isLoading,
        child: google_web.renderButton(
          configuration: google_web.GSIButtonConfiguration(
            type: google_web.GSIButtonType.standard,
            theme: google_web.GSIButtonTheme.outline,
            size: google_web.GSIButtonSize.large,
            text: isRegister
                ? google_web.GSIButtonText.signupWith
                : google_web.GSIButtonText.signinWith,
            shape: google_web.GSIButtonShape.pill,
            logoAlignment: google_web.GSIButtonLogoAlignment.left,
            minimumWidth: isRegister ? 400 : 600,
          ),
        ),
      ),
    ),
  );
}
