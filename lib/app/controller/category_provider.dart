import 'package:flutter/material.dart';
import 'package:app_finanzas/app/model/category.dart';
import 'package:app_finanzas/app/services/local/local_database.dart';

class CategoryProvider extends ChangeNotifier {
  final List<Category> _categories = [];
  bool _isLoading = true;
  List<Category> get categories => List.unmodifiable(_categories);
  bool get isLoading => _isLoading;
  CategoryProvider() {
    refresh();
  }

  Future<void> refresh() async {
    _isLoading = true;
    final saved = await LocalDatabase.getCategories();
    _categories
      ..clear()
      ..addAll(saved.where((c) => c.isArchived != true));
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchIfNeeded({bool force = false}) => refresh();
  Future<bool> createCategory(Map<String, dynamic> data) async {
    final item = Category(
      id: DateTime.now().microsecondsSinceEpoch,
      name: (data['name'] ?? '').toString(),
      type: data['type']?.toString(),
      icon: data['icon']?.toString(),
    );
    await LocalDatabase.upsertCategory(item);
    await refresh();
    return true;
  }

  Future<bool> updateCategory(int id, Map<String, dynamic> data) async {
    final index = _categories.indexWhere((c) => c.id == id);
    if (index < 0) return false;
    final old = _categories[index];
    final item = Category(
      id: id,
      name: (data['name'] ?? old.name).toString(),
      type: data['type']?.toString() ?? old.type,
      icon: data['icon']?.toString() ?? old.icon,
      isArchived: data['is_archived'] as bool? ?? old.isArchived,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
    );
    await LocalDatabase.upsertCategory(item);
    await refresh();
    return true;
  }

  Future<void> removeCategory(Category category) async {
    if (category.id != null) await LocalDatabase.removeCategory(category);
    await refresh();
  }

  Future<void> clear() async {
    _categories.clear();
    await LocalDatabase.saveCategories([]);
    notifyListeners();
  }
}
