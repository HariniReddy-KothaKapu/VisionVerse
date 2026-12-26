import 'dart:convert';

enum ActivityType {
  objectDetection,
  sceneDescription,
  textReading,
  currencyRecognition,
  busDisplay,
  medicineLabel,
  belonging,
  obstacleCheck,
  faceEnrollment,
  faceRecognition,
}

extension ActivityTypeLabel on ActivityType {
  String get label {
    switch (this) {
      case ActivityType.objectDetection:
        return 'Object Detection';
      case ActivityType.sceneDescription:
        return 'Scene Description';
      case ActivityType.textReading:
        return 'Text Reading';
      case ActivityType.currencyRecognition:
        return 'Currency Recognition';
      case ActivityType.busDisplay:
        return 'Bus Display';
      case ActivityType.medicineLabel:
        return 'Medicine Label';
      case ActivityType.belonging:
        return 'Belonging Memory';
      case ActivityType.obstacleCheck:
        return 'Obstacle Check';
      case ActivityType.faceEnrollment:
        return 'Face Enrollment';
      case ActivityType.faceRecognition:
        return 'Face Recognition';
    }
  }

  String get icon {
    switch (this) {
      case ActivityType.objectDetection:
        return '🔍';
      case ActivityType.sceneDescription:
        return '🌐';
      case ActivityType.textReading:
        return '📄';
      case ActivityType.currencyRecognition:
        return '💰';
      case ActivityType.busDisplay:
        return '🚌';
      case ActivityType.medicineLabel:
        return '💊';
      case ActivityType.belonging:
        return '🗂️';
      case ActivityType.obstacleCheck:
        return '⚠️';
      case ActivityType.faceEnrollment:
        return '👤';
      case ActivityType.faceRecognition:
        return '🧑';
    }
  }
}

class ActivityItem {
  final String id;
  final ActivityType type;
  final String query;
  final String result;
  final DateTime timestamp;

  ActivityItem({
    required this.id,
    required this.type,
    required this.query,
    required this.result,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'query': query,
      'result': result,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ActivityItem.fromJson(Map<String, dynamic> json) {
    return ActivityItem(
      id: json['id'] as String,
      type: ActivityType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ActivityType.objectDetection,
      ),
      query: json['query'] as String,
      result: json['result'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  static String listToJson(List<ActivityItem> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<ActivityItem> listFromJson(String jsonStr) {
    try {
      final list = jsonDecode(jsonStr) as List<dynamic>;
      return list.map((e) => ActivityItem.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }
}
