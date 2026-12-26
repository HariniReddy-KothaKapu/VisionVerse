import 'package:uuid/uuid.dart';
import '../models/belonging.dart';
import 'local_storage_service.dart';

class BelongingsResult {
  final bool success;
  final String message;
  final Belonging? belonging;
  final List<Belonging>? matches;

  const BelongingsResult({
    required this.success,
    required this.message,
    this.belonging,
    this.matches,
  });
}

class BelongingsService {
  static final BelongingsService _instance = BelongingsService._internal();
  factory BelongingsService() => _instance;
  BelongingsService._internal();

  final LocalStorageService _storage = LocalStorageService();
  final Uuid _uuid = const Uuid();

  Future<BelongingsResult> remember(String item, String location) async {
    final cleanItem = item.trim().toLowerCase();
    final cleanLocation = location.trim().toLowerCase();

    if (cleanItem.isEmpty || cleanLocation.isEmpty) {
      return const BelongingsResult(
        success: false,
        message: 'Please tell me both the item and where you kept it.',
      );
    }

    final items = await _storage.loadBelongings();

    // Check for duplicates and update if found
    final existingIdx = items.indexWhere(
      (b) => _normalize(b.item) == _normalize(cleanItem),
    );
    if (existingIdx >= 0) {
      final updated = items[existingIdx].copyWith(
        location: cleanLocation,
        updatedAt: DateTime.now(),
      );
      items[existingIdx] = updated;
      await _storage.saveBelongings(items);
      return BelongingsResult(
        success: true,
        message: 'Updated: your $cleanItem is now in $cleanLocation.',
        belonging: updated,
      );
    }

    // New record
    final belonging = Belonging(
      id: _uuid.v4(),
      item: cleanItem,
      location: cleanLocation,
      timestamp: DateTime.now(),
    );
    items.add(belonging);
    await _storage.saveBelongings(items);
    return BelongingsResult(
      success: true,
      message: "Got it! I'll remember that your $cleanItem is in $cleanLocation.",
      belonging: belonging,
    );
  }

  Future<BelongingsResult> find(String item) async {
    final cleanItem = _normalize(item.trim().toLowerCase());
    if (cleanItem.isEmpty) {
      return const BelongingsResult(
        success: false,
        message: 'Please tell me what item you are looking for.',
      );
    }

    final items = await _storage.loadBelongings();
    final matches = items.where(
      (b) => _normalize(b.item).contains(cleanItem) || cleanItem.contains(_normalize(b.item)),
    ).toList();

    if (matches.isEmpty) {
      return BelongingsResult(
        success: false,
        message: "I don't have a record for $item. "
            "Try saying 'remember that my $item is somewhere' to save it.",
      );
    }
    if (matches.length == 1) {
      final b = matches.first;
      return BelongingsResult(
        success: true,
        message: 'Your ${b.item} is in ${b.location}.',
        matches: matches,
      );
    }
    // Multiple matches
    final descriptions = matches.map((b) => '${b.item} is in ${b.location}').join('; ');
    return BelongingsResult(
      success: true,
      message: 'I found multiple records: $descriptions.',
      matches: matches,
    );
  }

  Future<BelongingsResult> update(String item, String newLocation) async {
    return await remember(item, newLocation);
  }

  Future<BelongingsResult> forget(String item) async {
    final cleanItem = _normalize(item.trim().toLowerCase());
    if (cleanItem.isEmpty) {
      return const BelongingsResult(
        success: false,
        message: 'Please tell me which item to forget.',
      );
    }

    final items = await _storage.loadBelongings();
    final before = items.length;
    items.removeWhere(
      (b) => _normalize(b.item).contains(cleanItem) || cleanItem.contains(_normalize(b.item)),
    );

    if (items.length == before) {
      return BelongingsResult(
        success: false,
        message: "I don't have a record for $item.",
      );
    }

    await _storage.saveBelongings(items);
    return BelongingsResult(
      success: true,
      message: 'Removed the record for $item.',
    );
  }

  Future<BelongingsResult> listAll() async {
    final items = await _storage.loadBelongings();
    if (items.isEmpty) {
      return const BelongingsResult(
        success: true,
        message: "You haven't stored any items yet. "
            "Say 'remember that my keys are on the table' to get started.",
      );
    }
    final descriptions = items.map((b) => '${b.item} is in ${b.location}').join('; ');
    return BelongingsResult(
      success: true,
      message: 'You have ${items.length} item${items.length == 1 ? '' : 's'} stored: $descriptions.',
      matches: items,
    );
  }

  Future<void> clearAll() async {
    await _storage.clearBelongings();
  }

  /// Normalize text for comparison — removes articles, extra spaces, punctuation.
  String _normalize(String text) {
    return text
        .replaceAll(RegExp(r'\b(my|the|a|an)\b'), '')
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
