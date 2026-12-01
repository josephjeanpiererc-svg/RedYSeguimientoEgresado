import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  static const _defaultNotificationFrequency = 'Cada 30 s';
  static const _defaultStartScreen = 'Inicio';
  static const _defaultVisibleRecordCount = 10;
  static const _defaultDateFormat = 'dd/MM/yyyy';

  bool showNotificationBadge = true;
  bool notifyReceivedEmails = true;
  bool notifyPendingFollowUps = true;
  String notificationFrequency = _defaultNotificationFrequency;
  String startScreen = _defaultStartScreen;
  int visibleRecordCount = _defaultVisibleRecordCount;
  String dateFormat = _defaultDateFormat;
  ThemeMode themeMode = ThemeMode.system;
  bool largeText = false;
  Object? loadError;
  String? _accountId;

  String _storageKey(String key) =>
      _accountId == null ? key : '${key}_$_accountId';

  Future<void> load({String? accountId}) async {
    final normalizedId = accountId?.trim();
    if (accountId != null && (normalizedId == null || normalizedId.isEmpty)) {
      throw ArgumentError.value(
        accountId,
        'accountId',
        'No puede estar vacío.',
      );
    }
    _accountId = normalizedId;
    showNotificationBadge = true;
    notifyReceivedEmails = true;
    notifyPendingFollowUps = true;
    notificationFrequency = _defaultNotificationFrequency;
    startScreen = _defaultStartScreen;
    visibleRecordCount = _defaultVisibleRecordCount;
    dateFormat = _defaultDateFormat;
    themeMode = ThemeMode.system;
    largeText = false;
    loadError = null;
    try {
      final preferences = await SharedPreferences.getInstance();
      showNotificationBadge =
          preferences.getBool(_storageKey('notif_campana')) ??
          showNotificationBadge;
      notifyReceivedEmails =
          preferences.getBool(_storageKey('notif_correos')) ??
          notifyReceivedEmails;
      notifyPendingFollowUps =
          preferences.getBool(_storageKey('notif_seguimiento')) ??
          notifyPendingFollowUps;
      final savedFrequency = preferences.getString(
        _storageKey('notif_frecuencia'),
      );
      if (const [
        'Manual',
        'Cada 30 s',
        'Cada 1 min',
      ].contains(savedFrequency)) {
        notificationFrequency = savedFrequency!;
      }
      final savedStartScreen = preferences.getString(
        _storageKey('start_screen'),
      );
      if (const [
        'Inicio',
        'Egresados',
        'Registros',
      ].contains(savedStartScreen)) {
        startScreen = savedStartScreen!;
      }
      final savedRecordCount = preferences.getInt(
        _storageKey('visible_record_count'),
      );
      if (const [10, 25, 50].contains(savedRecordCount)) {
        visibleRecordCount = savedRecordCount!;
      }
      final savedDateFormat = preferences.getString(_storageKey('date_format'));
      if (const ['dd/MM/yyyy', 'yyyy-MM-dd'].contains(savedDateFormat)) {
        dateFormat = savedDateFormat!;
      }
      themeMode = switch (preferences.getString(_storageKey('theme_mode'))) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      largeText = preferences.getBool(_storageKey('large_text')) ?? largeText;
      loadError = null;
      notifyListeners();
    } catch (error) {
      loadError = error;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setShowNotificationBadge(bool value) =>
      _update('notif_campana', value, () => showNotificationBadge, (next) {
        showNotificationBadge = next;
      });

  Future<void> setNotifyReceivedEmails(bool value) =>
      _update('notif_correos', value, () => notifyReceivedEmails, (next) {
        notifyReceivedEmails = next;
      });

  Future<void> setNotifyPendingFollowUps(bool value) =>
      _update('notif_seguimiento', value, () => notifyPendingFollowUps, (next) {
        notifyPendingFollowUps = next;
      });

  Future<void> setNotificationFrequency(String value) =>
      _update('notif_frecuencia', value, () => notificationFrequency, (next) {
        notificationFrequency = next;
      });

  Future<void> setStartScreen(String value) =>
      _update('start_screen', value, () => startScreen, (next) {
        startScreen = next;
      });

  Future<void> setVisibleRecordCount(int value) =>
      _update('visible_record_count', value, () => visibleRecordCount, (next) {
        visibleRecordCount = next;
      });

  Future<void> setDateFormat(String value) =>
      _update('date_format', value, () => dateFormat, (next) {
        dateFormat = next;
      });

  Future<void> setThemeMode(ThemeMode value) =>
      _update('theme_mode', value, () => themeMode, (next) {
        themeMode = next;
      });

  Future<void> setLargeText(bool value) =>
      _update('large_text', value, () => largeText, (next) {
        largeText = next;
      });

  Future<void> _update<T extends Object>(
    String key,
    T value,
    T Function() read,
    void Function(T) write,
  ) async {
    final previous = read();
    write(value);
    notifyListeners();
    try {
      await _save(key, value);
    } catch (_) {
      write(previous);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _save(String key, Object value) async {
    final preferences = await SharedPreferences.getInstance();
    final scopedKey = _storageKey(key);
    final saved = switch (value) {
      bool boolean => await preferences.setBool(scopedKey, boolean),
      int integer => await preferences.setInt(scopedKey, integer),
      String string => await preferences.setString(scopedKey, string),
      ThemeMode mode => await preferences.setString(scopedKey, mode.name),
      _ => false,
    };
    if (!saved) {
      throw StateError('No se pudo guardar la preferencia "$key".');
    }
  }
}
