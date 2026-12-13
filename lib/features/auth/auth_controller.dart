import '../../core/services/exam_sync_service.dart';
import '../../core/services/jadwal_sync_service.dart';
import '../../core/services/lab_desk_sync_service.dart';
import '../../core/services/nilai_sync_service.dart';
import '../../core/services/notification_sync_service.dart';
import '../../core/services/praktikum_sync_service.dart';
import '../../core/services/presensi_sync_service.dart';
import '../../core/services/shift_sync_service.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/constants.dart';
import '../shared/profil_data.dart';
import 'models/user_profile.dart';
import 'services/auth_service.dart';

class AuthController extends ChangeNotifier {
  static final AuthController instance = AuthController._internal();
  factory AuthController() => instance;
  AuthController._internal();

  UserRole _currentRole = UserRole.praktikan;
  bool _isLoggedIn = true;
  String _userIdentifier = '241402105'; // default NIM/NIP
  String _userName = 'Andre Al Farizi Sebayang';
  UserProfile? _currentProfile;
  bool _rememberMe = false;
  String? _rememberedIdentifier;
  UserRole? _rememberedRole;

  UserRole get currentRole => _currentRole;
  bool get isLoggedIn => _isLoggedIn;
  String get userIdentifier => _currentProfile?.identifier ?? _userIdentifier;
  String get userName => _currentProfile?.fullName ?? _userName;
  UserProfile? get currentProfile => _currentProfile;
  bool get rememberMe => _rememberMe;
  String? get rememberedIdentifier => _rememberedIdentifier;
  UserRole? get rememberedRole => _rememberedRole;

  static const String _kRemember = 'auth.remember_me';
  static const String _kIdentifier = 'auth.remembered_identifier';
  static const String _kRole = 'auth.remembered_role';

  /// Muat NIM/NIP & peran "Ingat Saya" (kata sandi tidak disimpan).
  Future<void> loadRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_kIdentifier);
      final roleName = prefs.getString(_kRole);
      _rememberMe = (prefs.getBool(_kRemember) ?? false) && id != null;
      _rememberedIdentifier = _rememberMe ? id : null;
      _rememberedRole = _rememberMe
          ? UserRole.values.where((r) => r.name == roleName).firstOrNull
          : null;
    } catch (e) {
      debugPrint('[Auth] Gagal membaca Ingat Saya: $e');
    }
  }

  Future<void> _saveRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe && _rememberedIdentifier != null) {
        await prefs.setBool(_kRemember, true);
        await prefs.setString(_kIdentifier, _rememberedIdentifier!);
        await prefs.setString(_kRole, (_rememberedRole ?? _currentRole).name);
      } else {
        await prefs.remove(_kRemember);
        await prefs.remove(_kIdentifier);
        await prefs.remove(_kRole);
      }
    } catch (e) {
      debugPrint('[Auth] Gagal menyimpan Ingat Saya: $e');
    }
  }

  /// Masuk otomatis bila "Ingat Saya" aktif dan sesi Supabase masih berlaku.
  Future<bool> tryRestoreSession() async {
    await loadRemembered();
    final id = _rememberedIdentifier;
    final role = _rememberedRole;
    if (!_rememberMe || id == null || role == null) return false;
    final profile = await AuthService.instance.restoreSession(
      identifier: id,
      role: role,
    );
    if (profile == null) {
      debugPrint('[Auth] Ingat Saya: sesi tidak bisa dipulihkan');
      return false;
    }
    await _loadServerData();
    _applyLogin(profile);
    return true;
  }

  /// Muat ulang semua data begitu sesi aktif. Data hanya terbaca setelah login,
  /// jadi pemuatan saat aplikasi dibuka bisa kosong dan menyisakan data contoh.
  /// Ditunggu paling lama 5 detik; sisanya lanjut di latar belakang.
  Future<void> _loadServerData() async {
    try {
      await Future.wait([
        PraktikumSyncService.instance.refreshFromBackend(),
        PresensiSyncService.instance.refreshFromBackend(),
        JadwalSyncService.instance.refreshFromBackend(),
        NilaiSyncService.instance.refreshFromBackend(),
        LabDeskSyncService.instance.refreshFromBackend(),
        ShiftSyncService.instance.refreshFromBackend(),
        ExamSyncService.instance.refreshFromBackend(),
      ]).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[Auth] Data server belum lengkap saat masuk: $e');
    }
  }

  void _applyLogin(UserProfile profile) {
    _isLoggedIn = true;
    _currentProfile = profile;
    _currentRole = profile.role;
    _userIdentifier = profile.identifier;
    _userName = profile.fullName;
    notifyListeners();
    NotificationSyncService.instance.onUserLogin();
  }

  void setRole(UserRole role) {
    _currentRole = role;
    _currentProfile = AuthService.instance.defaultProfile(role);
    _userIdentifier = _currentProfile!.identifier;
    _userName = _currentProfile!.fullName;
    notifyListeners();
  }

  /// Login resmi dengan backend Supabase / PostgreSQL & fallback Dummy
  Future<AuthResult> loginWithCredentials({
    required String identifier,
    required String password,
    required UserRole role,
    bool rememberMe = false,
  }) async {
    final result = await AuthService.instance.login(
      identifier: identifier,
      password: password,
      selectedRole: role,
    );

    if (result.success && result.profile != null) {
      _rememberMe = rememberMe;
      if (rememberMe) {
        _rememberedIdentifier = identifier.trim();
        _rememberedRole = result.profile!.role;
      } else {
        _rememberedIdentifier = null;
        _rememberedRole = null;
      }
      await _saveRemembered();
      await _loadServerData();
      _applyLogin(result.profile!);
    }

    return result;
  }

  /// Update profil pengguna (simpan ke Supabase dan memori lokal)
  Future<void> updateProfile({
    required String fullName,
    required String email,
    required String phone,
  }) async {
    if (_currentProfile != null) {
      await AuthService.instance.updateProfile(
        userId: _currentProfile!.id,
        fullName: fullName,
        email: email,
        phone: phone,
      );
      _currentProfile = _currentProfile!.copyWith(
        fullName: fullName,
        email: email,
        phone: phone,
      );
      _userName = fullName;
    }
    notifyListeners();
  }

  /// Update foto profil (avatar_url) di Supabase dan memori lokal.
  Future<void> updateAvatar(String? avatarUrl) async {
    if (_currentProfile != null) {
      await AuthService.instance.updateAvatar(
        userId: _currentProfile!.id,
        avatarUrl: avatarUrl,
      );
      _currentProfile = _currentProfile!.copyWith(
        avatarUrl: avatarUrl,
        clearAvatar: avatarUrl == null,
      );
    }
    notifyListeners();
  }

  /// Verifikasi kata sandi saat ini dan simpan kata sandi baru ke Supabase Auth.
  Future<AuthResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final profile =
        _currentProfile ?? AuthService.instance.defaultProfile(_currentRole);
    return AuthService.instance.changePassword(
      email: profile.email,
      identifier: profile.identifier,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  /// Sinkron login untuk kompatibilitas
  void login({required String identifier, required UserRole role}) {
    _isLoggedIn = true;
    _userIdentifier = identifier;
    setRole(role);
  }

  /// Keluar; [endSession] false hanya mereset status aplikasi tanpa menutup sesi Supabase.
  Future<void> logout({bool endSession = true}) async {
    debugPrint('[Auth] keluar (akhiri sesi: $endSession)');
    if (endSession) await AuthService.instance.logout();
    _isLoggedIn = false;
    _currentProfile = null;
    ProfilData.resetAll();
    // Jangan bawa sesi presensi milik akun sebelumnya ke akun berikutnya.
    PresensiSyncService.instance.onLogout();
    notifyListeners();
  }
}
