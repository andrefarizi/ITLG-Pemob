// Riwayat aksi Gyro (audit): apa saja yang dibuka, diisi, atau diubah Gyro.
// Disimpan lokal di HP (30 terakhir).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gyro_types.dart';

class GyroActionLog extends ChangeNotifier {
  GyroActionLog._();
  static final GyroActionLog instance = GyroActionLog._();

  static const String _key = 'gyro_action_log_v1';
  static const int _max = 30;

  final List<GyroTrace> _items = [];
  bool _loaded = false;

  List<GyroTrace> get items => List.unmodifiable(_items);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final list = jsonDecode(raw) as List;
      _items
        ..clear()
        ..addAll([
          for (final e in list)
            GyroTrace.fromJson((e as Map).cast<String, dynamic>()),
        ]);
      notifyListeners();
    } catch (e) {
      debugPrint('[GyroLog] gagal memuat: $e');
    }
  }

  Future<void> add(GyroTrace trace) async {
    await load();
    _items.insert(0, trace);
    while (_items.length > _max) {
      _items.removeLast();
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final t in _items) t.toJson()]),
      );
    } catch (e) {
      debugPrint('[GyroLog] gagal menyimpan: $e');
    }
  }

  Future<void> clear() async {
    _items.clear();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
