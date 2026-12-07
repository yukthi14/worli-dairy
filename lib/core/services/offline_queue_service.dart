import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/offline_action.dart';

class OfflineQueueService {
  static const _storageKey = 'dairydelight_offline_rider_queue_v1';

  Future<List<OfflineDeliveryAction>> getQueuedActions() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_storageKey) ?? const [];
    return rawList
        .map((s) => OfflineDeliveryAction.fromMap(
            Map<String, dynamic>.from(jsonDecode(s) as Map)))
        .toList();
  }

  Future<void> enqueue(OfflineDeliveryAction action) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await getQueuedActions();
    // Prevent duplicate queuing for the same actionId or deliveryId
    final filtered = existing
        .where((a) =>
            a.actionId != action.actionId && a.deliveryId != action.deliveryId)
        .toList();
    filtered.add(action);
    await prefs.setStringList(
      _storageKey,
      filtered.map((a) => jsonEncode(a.toMap())).toList(),
    );
  }

  Future<void> removeAction(String actionId) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await getQueuedActions();
    final remaining = existing.where((a) => a.actionId != actionId).toList();
    await prefs.setStringList(
      _storageKey,
      remaining.map((a) => jsonEncode(a.toMap())).toList(),
    );
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
