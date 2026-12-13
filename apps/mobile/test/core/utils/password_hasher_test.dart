import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/utils/password_hasher.dart';

String hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('pbkdf2Sha256 matches published PBKDF2-HMAC-SHA256 vectors', () {
    final salt = 'salt'.codeUnits;
    test('c = 1', () {
      expect(
        hex(pbkdf2Sha256('password', salt, 1, 32)),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });
    test('c = 2', () {
      expect(
        hex(pbkdf2Sha256('password', salt, 2, 32)),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });
    test('c = 4096', () {
      expect(
        hex(pbkdf2Sha256('password', salt, 4096, 32)),
        'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      );
    });
    test('multi-block output (dkLen 40)', () {
      expect(
        hex(
          pbkdf2Sha256(
            'passwordPASSWORDpassword',
            'saltSALTsaltSALTsaltSALTsaltSALTsalt'.codeUnits,
            4096,
            40,
          ),
        ),
        '348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1'
        'c635518c7dac47e9',
      );
    });
  });

  group('PasswordHasher', () {
    const hasher = PasswordHasher(iterations: 10, useIsolate: false);

    test('verifies the right password and rejects others', () async {
      final h = await hasher.hash('bimat-123');
      expect(h.iterations, 10);
      expect(h.salt, hasLength(32));
      expect(h.hash, hasLength(64));
      expect(h.hash, isNot(contains('bimat-123')));
      expect(await hasher.verify('bimat-123', h), isTrue);
      expect(await hasher.verify('bimat-12E', h), isFalse);
      expect(await hasher.verify('', h), isFalse);
    });

    test('uses a fresh salt every time', () async {
      final a = await hasher.hash('same');
      final b = await hasher.hash('same');
      expect(a.salt, isNot(b.salt));
      expect(a.hash, isNot(b.hash));
    });

    test('verifies with the stored iteration count', () async {
      final old = await const PasswordHasher(
        iterations: 3,
        useIsolate: false,
      ).hash('pw123456');
      expect(await hasher.verify('pw123456', old), isTrue);
    });

    test('runs in a background isolate by default', () async {
      const isolated = PasswordHasher(iterations: 50);
      final h = await isolated.hash('vietnam');
      expect(await isolated.verify('vietnam', h), isTrue);
    });

    test('Unicode passwords are UTF-8 encoded', () async {
      final h = await hasher.hash('mậtkhẩu');
      expect(await hasher.verify('mậtkhẩu', h), isTrue);
      expect(await hasher.verify('matkhau', h), isFalse);
    });
  });

  test('constantTimeEquals', () {
    expect(constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
    expect(constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
    expect(constantTimeEquals([1, 2], [1, 2, 3]), isFalse);
  });
}
