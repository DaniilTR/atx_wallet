// lib/services/auth_service.dart
// Локальный сервис аутентификации с хранением данных на устройстве
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../WalletSecureStorage/password_kdf.dart';
import '../WalletSecureStorage/random_bytes.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    this.email,
    this.prefersDarkTheme = true,
  });

  final String id;
  final String username;
  final String? email;
  final bool prefersDarkTheme;

  AuthUser copyWith({
    String? id,
    String? username,
    String? email,
    bool? prefersDarkTheme,
  }) {
    return AuthUser(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      prefersDarkTheme: prefersDarkTheme ?? this.prefersDarkTheme,
    );
  }
}

class AuthService {
  AuthService({SharedPreferences? preferences})
    : _prefsFuture = preferences != null
          ? Future.value(preferences)
          : SharedPreferences.getInstance();

  static const _usersStorageKey = 'local_auth_users_v1';
  static const _currentUserKey = 'local_auth_current_user_v1';

  final Map<String, _UserRecord> _users = {};
  final Future<SharedPreferences> _prefsFuture;
  AuthUser? _currentUser;
  bool _initialized = false;

  bool get isAuthenticated => _currentUser != null;
  AuthUser? get currentUser => _currentUser;

  Future<void> _ensureLoaded() async {
    if (_initialized) return;
    final prefs = await _prefsFuture;
    final raw = prefs.getString(_usersStorageKey);
    final shouldRewriteToDropEmail =
        raw != null && raw.isNotEmpty && raw.contains('"email"');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            _users[key] = _UserRecord.fromJson(value);
          }
        });
      } catch (_) {
        await prefs.remove(_usersStorageKey);
        _users.clear();
      }
    }
    final currentUsername = prefs.getString(_currentUserKey);
    if (currentUsername != null) {
      _currentUser = _users[currentUsername]?.user;
    }
    _initialized = true;

    // Миграция: ранее email мог сохраняться в SharedPreferences.
    // Теперь мы его не храним вообще, поэтому перезаписываем хранилище
    // при первом чтении старого формата.
    if (shouldRewriteToDropEmail) {
      await _persistUsers();
    }
  }

  Future<void> _persistUsers() async {
    final prefs = await _prefsFuture;
    final serializable = _users.map(
      (key, value) => MapEntry(key, value.toJson()),
    );
    await prefs.setString(_usersStorageKey, jsonEncode(serializable));
  }

  Future<void> _persistCurrentUser() async {
    final prefs = await _prefsFuture;
    if (_currentUser != null) {
      await prefs.setString(_currentUserKey, _currentUser!.username);
    } else {
      await prefs.remove(_currentUserKey);
    }
  }

  Future<AuthUser> register({
    required String username,
    required String password,
    String? email,
  }) async {
    await _ensureLoaded();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_users.containsKey(username)) {
      throw AuthException('Пользователь с таким никнеймом уже существует');
    }

    final user = AuthUser(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      username: username,
      // Email больше не используем и не храним.
      email: null,
    );

    final salt = await secureRandomBytes(PasswordKdf.defaultSaltBytes);
    final verifier = await PasswordKdf.deriveVerifier(
      password: password,
      salt: salt,
      iterations: PasswordKdf.defaultIterations,
    );

    _users[username] = _UserRecord(
      user: user,
      passwordAlg: PasswordKdf.alg,
      passwordIterations: PasswordKdf.defaultIterations,
      passwordSaltB64: base64Encode(salt),
      passwordVerifierB64: base64Encode(verifier),
    );
    _currentUser = user;
    await _persistUsers();
    await _persistCurrentUser();
    return user;
  }

  Future<AuthUser> login({
    required String login,
    required String password,
  }) async {
    await _ensureLoaded();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final stored = _users[login];

    if (stored == null) {
      throw AuthException('Неверный никнейм или пароль');
    }

    // Миграция legacy plaintext записей (если остались в prefs).
    // ВНИМАНИЕ (безопасность): этот путь оставлен временно, чтобы
    // старые аккаунты, созданные до перехода на PBKDF2, могли войти.
    // При первом успешном входе пароль тут же апгрейдится до verifier,
    // legacyPassword обнуляется и больше никогда не сохраняется.
    // Когда все legacy-аккаунты миграцируют — ветку можно удалить.
    if (stored.legacyPassword != null) {
      if (stored.legacyPassword != password) {
        throw AuthException('Неверный никнейм или пароль');
      }
      final salt = await secureRandomBytes(PasswordKdf.defaultSaltBytes);
      final verifier = await PasswordKdf.deriveVerifier(
        password: password,
        salt: salt,
        iterations: PasswordKdf.defaultIterations,
      );
      final upgraded = stored.copyWith(
        legacyPassword: null,
        passwordAlg: PasswordKdf.alg,
        passwordIterations: PasswordKdf.defaultIterations,
        passwordSaltB64: base64Encode(salt),
        passwordVerifierB64: base64Encode(verifier),
      );
      _users[login] = upgraded;
      await _persistUsers();
    } else {
      final salt = base64Decode(stored.passwordSaltB64);
      final verifier = await PasswordKdf.deriveVerifier(
        password: password,
        salt: Uint8List.fromList(salt),
        iterations: stored.passwordIterations,
      );
      final storedVerifier = base64Decode(stored.passwordVerifierB64);
      if (!PasswordKdf.constantTimeEquals(
        Uint8List.fromList(storedVerifier),
        verifier,
      )) {
        throw AuthException('Неверный никнейм или пароль');
      }
    }

    _currentUser = stored.user;
    await _persistCurrentUser();
    return stored.user;
  }

  Future<AuthUser?> restore() async {
    await _ensureLoaded();
    return _currentUser;
  }

  Future<AuthUser> setThemePreference({required bool prefersDarkTheme}) async {
    await _ensureLoaded();
    final current = _currentUser;
    if (current == null) {
      throw AuthException('Пользователь не авторизован');
    }

    final record = _users[current.username];
    if (record == null) {
      // На всякий случай не падаем, просто обновим текущего.
      final updated = current.copyWith(prefersDarkTheme: prefersDarkTheme);
      _currentUser = updated;
      await _persistCurrentUser();
      return updated;
    }

    final updatedUser = current.copyWith(prefersDarkTheme: prefersDarkTheme);
    _users[current.username] = record.copyWith(user: updatedUser);
    _currentUser = updatedUser;
    await _persistUsers();
    await _persistCurrentUser();
    return updatedUser;
  }

  Future<void> logout() async {
    await _ensureLoaded();
    _currentUser = null;
    await _persistCurrentUser();
  }

  /// Установить текущего пользователя без проверки пароля.
  ///
  /// Используется после успешной биометрии, когда доступ к локальному vault уже
  /// подтверждён устройством.
  Future<AuthUser?> loginWithBiometrics(String username) async {
    await _ensureLoaded();
    final record = _users[username];
    if (record == null) return null;
    _currentUser = record.user;
    await _persistCurrentUser();
    return record.user;
  }

  /// Найти внутренний `id` пользователя по `username`.
  /// Важно: ключи SharedPreferences в Dart без префикса `flutter.`.
  Future<String?> findUserId(String username) async {
    await _ensureLoaded();
    final record = _users[username];
    return record?.user.id;
  }

  /// Есть ли хоть один локальный пользователь на устройстве.
  Future<bool> hasAnyUsers() async {
    await _ensureLoaded();
    return _users.isNotEmpty;
  }
}

class _UserRecord {
  const _UserRecord({
    required this.user,
    required this.passwordAlg,
    required this.passwordIterations,
    required this.passwordSaltB64,
    required this.passwordVerifierB64,
    this.legacyPassword,
  });

  final AuthUser user;
  final String passwordAlg;
  final int passwordIterations;
  final String passwordSaltB64;
  final String passwordVerifierB64;
  final String? legacyPassword;

  _UserRecord copyWith({
    AuthUser? user,
    String? passwordAlg,
    int? passwordIterations,
    String? passwordSaltB64,
    String? passwordVerifierB64,
    String? legacyPassword,
  }) {
    return _UserRecord(
      user: user ?? this.user,
      passwordAlg: passwordAlg ?? this.passwordAlg,
      passwordIterations: passwordIterations ?? this.passwordIterations,
      passwordSaltB64: passwordSaltB64 ?? this.passwordSaltB64,
      passwordVerifierB64: passwordVerifierB64 ?? this.passwordVerifierB64,
      legacyPassword: legacyPassword,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': user.id,
    'username': user.username,
    'prefersDarkTheme': user.prefersDarkTheme,
    'password': legacyPassword,
    'passwordAlg': passwordAlg,
    'passwordIterations': passwordIterations,
    'passwordSaltB64': passwordSaltB64,
    'passwordVerifierB64': passwordVerifierB64,
  };

  factory _UserRecord.fromJson(Map<String, dynamic> json) {
    return _UserRecord(
      user: AuthUser(
        id:
            json['id'] as String? ??
            'local_${DateTime.now().millisecondsSinceEpoch}',
        username: json['username'] as String? ?? 'unknown',
        // Email больше не используем и не храним.
        email: null,
        prefersDarkTheme: json['prefersDarkTheme'] as bool? ?? true,
      ),
      legacyPassword: json['password'] as String?,
      passwordAlg: (json['passwordAlg'] as String?) ?? PasswordKdf.alg,
      passwordIterations:
          (json['passwordIterations'] as num?)?.toInt() ??
          PasswordKdf.defaultIterations,
      passwordSaltB64: (json['passwordSaltB64'] as String?) ?? '',
      passwordVerifierB64: (json['passwordVerifierB64'] as String?) ?? '',
    );
  }
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}
