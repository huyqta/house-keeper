/// Route paths (AI_GUIDE "Màn hình và điều hướng").
abstract final class Routes {
  static const home = '/home';
  static const ledger = '/ledger';
  static const ask = '/ask';
  static const more = '/more';
  static const categories = '/more/categories';

  /// Local username/password sign-in until OAuth (task #4).
  static const login = '/login';
  static const register = '/register';

  /// Manual entry form. The centre button opens it until the camera
  /// (task #8) exists – see DECISIONS.md.
  static const newEntry = '/entry/new';

  static String entry(String id) => '/ledger/$id';

  /// Camera / gallery for receipts (task #8).
  static const capture = '/capture';

  /// Review AI results; `ids` are entry ids in order. Without ids it shows
  /// every pending capture.
  static const reviewPath = '/review';
  static String review([List<String> ids = const []]) =>
      ids.isEmpty ? reviewPath : '$reviewPath?ids=${ids.join(',')}';

  /// User's own Gemini key (BYOK).
  static const aiSettings = '/more/ai';

  /// Check for a newer APK on demand.
  static const update = '/more/update';
}
