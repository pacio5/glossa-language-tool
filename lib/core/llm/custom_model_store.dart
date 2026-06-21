import 'dart:convert';

import 'package:glossa/core/llm/model_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists user-added (custom) models locally, separate from the built-in
/// catalog. Stored as a JSON list in `shared_preferences`.
class CustomModelStore {
  CustomModelStore({SharedPreferences? prefs}) : _prefs = prefs;

  static const _key = 'custom_models';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<CatalogModel>> load() async {
    final prefs = await _instance;
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CatalogModel.fromJson)
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<CatalogModel> models) async {
    final prefs = await _instance;
    await prefs.setString(
      _key,
      jsonEncode(models.map((m) => m.toJson()).toList()),
    );
  }
}
