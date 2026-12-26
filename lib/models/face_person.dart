import 'dart:convert';

/// Represents an enrolled person with their name and stored face landmark
/// embeddings (as a flat list of doubles derived from ML Kit face geometry).
class FacePerson {
  final String id;
  final String name;
  /// Face embedding vector — distances between key facial landmarks,
  /// normalised to unit length. Used for cosine-similarity matching.
  final List<double> embedding;
  final DateTime enrolledAt;

  FacePerson({
    required this.id,
    required this.name,
    required this.embedding,
    required this.enrolledAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'embedding': embedding,
        'enrolledAt': enrolledAt.toIso8601String(),
      };

  factory FacePerson.fromJson(Map<String, dynamic> json) => FacePerson(
        id: json['id'] as String,
        name: json['name'] as String,
        embedding: (json['embedding'] as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList(),
        enrolledAt: DateTime.parse(json['enrolledAt'] as String),
      );

  static String listToJson(List<FacePerson> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<FacePerson> listFromJson(String jsonStr) {
    try {
      final list = jsonDecode(jsonStr) as List<dynamic>;
      return list
          .map((e) => FacePerson.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
