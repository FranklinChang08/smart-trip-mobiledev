
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthService {
  static const String _webClientId =
      '669555711573-5su8n4ig43a7ugrqjgauucbakt99p3fd.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  Future<void> initialize() async {
    await _googleSignIn.initialize(
      serverClientId: _webClientId,
    );
  }

  Future<String?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount account =
          await _googleSignIn.authenticate();

      final GoogleSignInAuthentication authentication =
          account.authentication;

      return authentication.idToken;
    } catch (e) {
      print('Google Sign-In Error: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }
}
