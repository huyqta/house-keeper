import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/env.dart';

void main() {
  group('AppEnv.isConfigured', () {
    test('true for http url + anon key', () {
      const env = AppEnv(
        supabaseUrl: 'http://127.0.0.1:54321',
        supabaseAnonKey: 'anon',
      );
      expect(env.isConfigured, isTrue);
    });

    test('false when values are missing or malformed', () {
      expect(
        const AppEnv(supabaseUrl: '', supabaseAnonKey: 'anon').isConfigured,
        isFalse,
      );
      expect(
        const AppEnv(
          supabaseUrl: 'ftp://x.y',
          supabaseAnonKey: 'anon',
        ).isConfigured,
        isFalse,
      );
      expect(
        const AppEnv(
          supabaseUrl: 'https://x.supabase.co',
          supabaseAnonKey: '',
        ).isConfigured,
        isFalse,
      );
    });

    test('fromDefines is empty without --dart-define', () {
      expect(AppEnv.fromDefines().isConfigured, isFalse);
    });
  });
}
