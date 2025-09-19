import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService with ChangeNotifier {
  Session? session;
  bool loading = true;

  AuthService() {
    _init();
  }

  void _init() async {
    final currentSession = Supabase.instance.client.auth.currentSession;
    session = currentSession;
    Supabase.instance.client.auth.onAuthStateChange.listen((event) {
      session = event.session;
      notifyListeners();
    });
    loading = false;
    notifyListeners();
  }

  bool get isLoggedIn => session != null;

  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut();
  }
}
