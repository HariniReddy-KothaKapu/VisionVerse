import 'dart:convert';

class Belonging {
  final String id;
  final String item;
  final String location;
  final DateTime timestamp;
  final DateTime? updatedAt;

  Belonging({
    required this.id,
    required this.item,
    required this.location,
    required this.timestamp,
    this.updatedAt,
  });

  Belonging copyWith({
    String? id,
    String? item,
    String? location,
    DateTime? timestamp,
    DateTime? updatedAt,
  }) {
    return Belonging(
      id: id ?? this.id,
      item: item ?? this.item,
      location: location ?? this.location,
      timestamp: timestamp ?? this.timestamp,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item': item,
      'location': location,
      'timestamp': timestamp.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Belonging.fromJson(Map<String, dynamic> json) {
    return Belonging(
      id: json['id'] as String,
      item: json['item'] as String,
      location: json['location'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  static String listToJson(List<Belonging> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<Belonging> listFromJson(String jsonStr) {
    try {
      final list = jsonDecode(jsonStr) as List<dynamic>;
      return list.map((e) => Belonging.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  String toString() => 'Belonging(item: $item, location: $location)';
}
