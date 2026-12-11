import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/utils/constants.dart';
import 'package:itlg_mobile/features/auth/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final auth = AuthController.instance;

  test('Ingat Saya dibaca dari perangkat', () async {
    SharedPreferences.setMockInitialValues({
      'auth.remember_me': true,
      'auth.remembered_identifier': '241402105',
      'auth.remembered_role': 'aslab',
    });
    await auth.loadRemembered();
    expect(auth.rememberMe, isTrue);
    expect(auth.rememberedIdentifier, '241402105');
    expect(auth.rememberedRole, UserRole.aslab);
  });

  test('tanpa NIM tersimpan, Ingat Saya dianggap mati', () async {
    SharedPreferences.setMockInitialValues({'auth.remember_me': true});
    await auth.loadRemembered();
    expect(auth.rememberMe, isFalse);
    expect(auth.rememberedIdentifier, isNull);
  });

  test('peran tak dikenal tidak dipakai', () async {
    SharedPreferences.setMockInitialValues({
      'auth.remember_me': true,
      'auth.remembered_identifier': '241402105',
      'auth.remembered_role': 'admin',
    });
    await auth.loadRemembered();
    expect(auth.rememberedRole, isNull);
  });

  test('tanpa sesi Supabase, pemulihan gagal dengan aman', () async {
    SharedPreferences.setMockInitialValues({
      'auth.remember_me': true,
      'auth.remembered_identifier': '241402105',
      'auth.remembered_role': 'praktikan',
    });
    expect(await auth.tryRestoreSession(), isFalse);
    // NIM tetap diingat untuk mengisi halaman Masuk.
    expect(auth.rememberedIdentifier, '241402105');
  });
}
