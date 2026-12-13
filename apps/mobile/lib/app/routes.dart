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
}
