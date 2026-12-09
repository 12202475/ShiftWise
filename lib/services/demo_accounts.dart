import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalUser {
  const LocalUser({required this.name, required this.email});

  final String name;
  final String email;

  String get firstName => name.split(RegExp(r'\s+')).first;
}

class AccountError implements Exception {
  const AccountError(this.message);

  final String message;
}

class DemoAccounts {
  DemoAccounts({required this.read, required this.write});

  factory DemoAccounts.device() {
    const key = 'shiftwise.demo_account.v1';
    final preferences = SharedPreferencesAsync();
    return DemoAccounts(
      read: () => preferences.getString(key),
      write: (value) => preferences.setString(key, value),
    );
  }

  final Future<String?> Function() read;
  final Future<void> Function(String) write;

  Future<LocalUser?> restore() async {
    final account = await _load();
    return account != null && account['signedIn'] == true
        ? _user(account)
        : null;
  }

  Future<void> register(String name, String email, String password) async {
    if (await _load() != null) {
      throw const AccountError(
        'This device already has a demo account. Log in to continue.',
      );
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final hash = await _hash(password, salt);
    await write(
      jsonEncode({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'salt': base64Encode(salt),
        'hash': base64Encode(hash),
        'signedIn': true,
      }),
    );
  }

  Future<void> login(String email, String password) async {
    final account = await _load();
    if (account == null) {
      throw const AccountError(
        'No account exists on this device. Create an account first.',
      );
    }
    if (account['email'] != email.trim().toLowerCase()) {
      throw const AccountError('The email or password is incorrect.');
    }
    final actual = await _hash(
      password,
      base64Decode(account['salt'] as String),
    );
    final expected = base64Decode(account['hash'] as String);
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= expected[i] ^ actual[i];
    }
    if (difference != 0) {
      throw const AccountError('The email or password is incorrect.');
    }
    await write(jsonEncode({...account, 'signedIn': true}));
  }

  Future<void> logout() async {
    final account = await _load();
    if (account != null) {
      await write(jsonEncode({...account, 'signedIn': false}));
    }
  }

  Future<Map<String, Object?>?> _load() async {
    final saved = await read();
    if (saved == null) return null;
    try {
      final data = jsonDecode(saved);
      if (data
          case {
            'name': String name,
            'email': String email,
            'salt': String salt,
            'hash': String hash,
          }
          when name.trim().isNotEmpty &&
              email.isNotEmpty &&
              base64Decode(salt).length == 16 &&
              base64Decode(hash).length == 32) {
        return Map<String, Object?>.from(data);
      }
    } on FormatException {
      // An unreadable record cannot restore a session.
    }
    return null;
  }

  LocalUser _user(Map<String, Object?> account) => LocalUser(
    name: account['name'] as String,
    email: account['email'] as String,
  );

  Future<List<int>> _hash(String password, List<int> salt) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: 100000,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    return key.extractBytes();
  }
}
