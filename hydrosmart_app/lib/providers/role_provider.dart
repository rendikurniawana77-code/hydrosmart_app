import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/access_config.dart';

/// Dua peran pengguna HydroSmart.
enum UserRole {
  admin,
  viewer,
}

/// Menyimpan & mengelola peran pengguna yang sedang aktif.
///
/// - Admin   : masuk dengan PIN, akses penuh (kontrol pompa, siklus tanam,
///             ambang batas, kalibrasi, reset galat).
/// - Penampil: masuk dengan memindai QR Penampil, hanya bisa melihat.
class RoleProvider
    extends
        ChangeNotifier {
  static const String _prefsKey = 'hydrosmart_user_role';

  UserRole? _role;
  bool _loaded = false;

  RoleProvider() {
    _restore();
  }

  UserRole? get role => _role;
  bool get isLoaded => _loaded;
  bool get isLoggedIn =>
      _role !=
      null;
  bool get isAdmin =>
      _role ==
      UserRole.admin;
  bool get isViewer =>
      _role ==
      UserRole.viewer;

  String get label => switch (_role) {
    UserRole.admin => 'ADMIN',
    UserRole.viewer => 'PENAMPIL',
    null => '',
  };

  Future<
    void
  >
  _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(
          seconds: 5,
        ),
      );
      final saved = prefs.getString(
        _prefsKey,
      );
      _role = switch (saved) {
        'admin' => UserRole.admin,
        'viewer' => UserRole.viewer,
        _ => null,
      };
    } catch (
      e
    ) {
      debugPrint(
        'Gagal membaca peran tersimpan: $e',
      );
    }
    _loaded = true;
    notifyListeners();
  }

  Future<
    void
  >
  _setRole(
    UserRole? role,
  ) async {
    _role = role;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (role ==
          null) {
        await prefs.remove(
          _prefsKey,
        );
      } else {
        await prefs.setString(
          _prefsKey,
          role.name,
        );
      }
    } catch (
      e
    ) {
      debugPrint(
        'Gagal menyimpan peran: $e',
      );
    }
  }

  /// Masuk sebagai Admin. Mengembalikan true jika PIN benar.
  bool loginAdmin(
    String pin,
  ) {
    if (pin.trim() !=
        kAdminPin)
      return false;
    _setRole(
      UserRole.admin,
    );
    return true;
  }

  /// Masuk sebagai Penampil dari isi QR.
  /// Mengembalikan null jika berhasil, atau pesan galat jika QR ditolak.
  String? loginViewerWithQr(
    String raw,
  ) {
    dynamic data;
    try {
      data = jsonDecode(
        raw.trim(),
      );
    } catch (
      _
    ) {
      return 'Format QR tidak dikenali (bukan QR Penampil HydroSmart)';
    }
    if (data
        is! Map) {
      return 'Format QR tidak dikenali (bukan QR Penampil HydroSmart)';
    }
    if (data['app'] !=
            'hydrosmart' ||
        data['role'] !=
            'viewer') {
      return 'QR ini bukan QR Penampil HydroSmart';
    }
    if (data['v'] !=
        kViewerQrVersion) {
      return 'Versi QR Penampil tidak dikenal: ${data['v']}';
    }
    if (data['key'] !=
        kViewerQrKey) {
      return 'Kunci QR Penampil tidak valid';
    }
    _setRole(
      UserRole.viewer,
    );
    return null;
  }

  /// Keluar dan kembali ke layar pemilihan peran.
  Future<
    void
  >
  logout() => _setRole(
    null,
  );
}
