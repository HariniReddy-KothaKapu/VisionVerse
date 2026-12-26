import 'dart:io';
import 'dart:math' as math;
import 'dart:math' show Point; // FaceLandmark.position is Point<int>
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:uuid/uuid.dart';
import '../models/face_person.dart';
import 'local_storage_service.dart';

/// Result of a face enrollment attempt.
class EnrollResult {
  final bool success;
  final String message;
  final FacePerson? person;
  EnrollResult({required this.success, required this.message, this.person});
}

/// Result of a face recognition attempt.
class RecognizeResult {
  final bool faceDetected;
  final bool matched;
  final String? name;
  final double? similarity;
  final String message;
  RecognizeResult({
    required this.faceDetected,
    required this.matched,
    required this.message,
    this.name,
    this.similarity,
  });
}

/// Face recognition service using ML Kit Face Detection.
///
/// How it works:
/// - Enrollment: ML Kit detects a face in the photo and extracts the
///   positions of all available face landmarks (eyes, nose, mouth corners,
///   cheeks, etc.).  We build a normalised geometry vector from those
///   inter-landmark distances and save it alongside the person's name.
///
/// - Recognition: The same geometry vector is computed for the query photo
///   and compared against every enrolled vector using cosine similarity.
///   The closest match above the threshold is returned.
///
/// Limitations:
/// - Geometry-based embedding is simpler than a deep face recognition
///   network (e.g. ArcFace/FaceNet).  It is reliable for consistent
///   lighting and camera angle but may fail on extreme pose changes.
/// - A full deep-learning face-recognition model would need tflite_flutter
///   and a model file (e.g. MobileFaceNet .tflite, ~1 MB).  The slot for
///   that upgrade is documented in assets/models/README.md.
class FaceRecognitionService {
  static final FaceRecognitionService _instance =
      FaceRecognitionService._internal();
  factory FaceRecognitionService() => _instance;
  FaceRecognitionService._internal();

  final LocalStorageService _storage = LocalStorageService();
  final Uuid _uuid = const Uuid();

  FaceDetector? _detector;

  // Cosine-similarity threshold: 0.0 = orthogonal, 1.0 = identical.
  // Geometry vectors from the same person typically score > 0.82.
  static const double _matchThreshold = 0.82;

  void _ensureDetector() {
    _detector ??= FaceDetector(
      options: FaceDetectorOptions(
        enableLandmarks: true,
        enableClassification: false,
        enableTracking: false,
        minFaceSize: 0.15, // face must be at least 15% of image width
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
  }

  // ── Enroll ─────────────────────────────────────────────────────────────────

  Future<EnrollResult> enroll(File imageFile, String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      return EnrollResult(
        success: false,
        message: 'Please provide a name for this person.',
      );
    }
    try {
      _ensureDetector();
      final inputImage = InputImage.fromFile(imageFile);
      final faces = await _detector!.processImage(inputImage);

      if (faces.isEmpty) {
        return EnrollResult(
          success: false,
          message: 'No face detected in the photo. '
              'Make sure the person\'s face is clearly visible and well lit.',
        );
      }
      if (faces.length > 1) {
        return EnrollResult(
          success: false,
          message: 'Multiple faces detected. '
              'Please take a photo with only one person in frame.',
        );
      }

      final embedding = _buildEmbedding(faces.first);
      if (embedding == null) {
        return EnrollResult(
          success: false,
          message: 'Could not extract face features. '
              'Move closer and ensure the face is fully visible.',
        );
      }

      // Check for duplicate name
      final persons = await _storage.loadFacePersons();
      final existing = persons.indexWhere(
        (p) => p.name.toLowerCase() == cleanName.toLowerCase(),
      );

      final person = FacePerson(
        id: existing >= 0 ? persons[existing].id : _uuid.v4(),
        name: cleanName,
        embedding: embedding,
        enrolledAt: DateTime.now(),
      );

      if (existing >= 0) {
        persons[existing] = person;
        await _storage.saveFacePersons(persons);
        return EnrollResult(
          success: true,
          message: 'Updated face data for $cleanName.',
          person: person,
        );
      } else {
        persons.add(person);
        await _storage.saveFacePersons(persons);
        return EnrollResult(
          success: true,
          message: 'Enrolled $cleanName successfully. '
              'I will recognise them next time.',
          person: person,
        );
      }
    } catch (e) {
      debugPrint('Face enroll error: $e');
      return EnrollResult(
        success: false,
        message: 'Face enrollment failed. Please try again.',
      );
    }
  }

  // ── Recognize ──────────────────────────────────────────────────────────────

  Future<RecognizeResult> recognize(File imageFile) async {
    try {
      _ensureDetector();
      final inputImage = InputImage.fromFile(imageFile);
      final faces = await _detector!.processImage(inputImage);

      if (faces.isEmpty) {
        return RecognizeResult(
          faceDetected: false,
          matched: false,
          message: 'No face detected in the photo. '
              'Make sure the person\'s face is clearly visible.',
        );
      }

      final persons = await _storage.loadFacePersons();
      if (persons.isEmpty) {
        return RecognizeResult(
          faceDetected: true,
          matched: false,
          message: 'A face was detected but no people have been enrolled yet. '
              'Say "Enroll face" to register someone.',
        );
      }

      // Match each detected face against enrolled persons
      final results = <String>[];
      for (final face in faces) {
        final embedding = _buildEmbedding(face);
        if (embedding == null) continue;

        double bestScore = -1;
        FacePerson? bestMatch;
        for (final person in persons) {
          final score = _cosineSimilarity(embedding, person.embedding);
          if (score > bestScore) {
            bestScore = score;
            bestMatch = person;
          }
        }

        if (bestMatch != null && bestScore >= _matchThreshold) {
          results.add(bestMatch.name);
        }
      }

      if (results.isEmpty) {
        return RecognizeResult(
          faceDetected: true,
          matched: false,
          message: faces.length == 1
              ? 'This person\'s face is not enrolled. '
                'Say "Enroll face" to register them.'
              : 'None of the ${faces.length} detected faces are enrolled.',
        );
      }

      final nameList = results.join(' and ');
      return RecognizeResult(
        faceDetected: true,
        matched: true,
        name: nameList,
        message: results.length == 1
            ? 'I recognise ${results.first}.'
            : 'I can see $nameList.',
      );
    } catch (e) {
      debugPrint('Face recognize error: $e');
      return RecognizeResult(
        faceDetected: false,
        matched: false,
        message: 'Face recognition failed. Please try again.',
      );
    }
  }

  // ── Enrolled persons list ──────────────────────────────────────────────────

  Future<List<FacePerson>> listEnrolled() async =>
      _storage.loadFacePersons();

  Future<void> forgetPerson(String name) async {
    final persons = await _storage.loadFacePersons();
    persons.removeWhere(
        (p) => p.name.toLowerCase() == name.trim().toLowerCase());
    await _storage.saveFacePersons(persons);
  }

  Future<void> clearAll() async => _storage.clearFacePersons();

  // ── Embedding helpers ──────────────────────────────────────────────────────

  /// Builds a normalised geometry embedding from ML Kit face landmarks.
  /// Returns null if insufficient landmarks are available.
  List<double>? _buildEmbedding(Face face) {
    final landmarks = <FaceLandmarkType, Point<int>>{};
    for (final type in FaceLandmarkType.values) {
      final lm = face.landmarks[type];
      if (lm != null) landmarks[type] = lm.position;
    }
    if (landmarks.length < 4) return null; // need at least 4 landmarks

    // Compute pairwise distances between all available landmarks
    final positions = landmarks.values.toList();
    final distances = <double>[];
    for (int i = 0; i < positions.length; i++) {
      for (int j = i + 1; j < positions.length; j++) {
        final dx = (positions[i].x - positions[j].x).toDouble();
        final dy = (positions[i].y - positions[j].y).toDouble();
        distances.add(math.sqrt(dx * dx + dy * dy));
      }
    }

    // Normalise by the face bounding-box diagonal so the vector is
    // scale-invariant (works regardless of how close the camera is)
    final bb = face.boundingBox;
    final diag = math.sqrt(
        bb.width * bb.width + bb.height * bb.height);
    if (diag == 0) return null;

    final normalised = distances.map((d) => d / diag).toList();
    return _l2Normalise(normalised);
  }

  List<double> _l2Normalise(List<double> v) {
    final norm = math.sqrt(v.fold(0.0, (s, x) => s + x * x));
    if (norm == 0) return v;
    return v.map((x) => x / norm).toList();
  }

  double _cosineSimilarity(List<double> a, List<double> b) {
    // Pad shorter vector with zeros if lengths differ (different landmark sets)
    final len = math.max(a.length, b.length);
    double dot = 0, magA = 0, magB = 0;
    for (int i = 0; i < len; i++) {
      final ai = i < a.length ? a[i] : 0.0;
      final bi = i < b.length ? b[i] : 0.0;
      dot += ai * bi;
      magA += ai * ai;
      magB += bi * bi;
    }
    final denom = math.sqrt(magA) * math.sqrt(magB);
    return denom == 0 ? 0 : dot / denom;
  }

  void dispose() {
    _detector?.close();
    _detector = null;
  }
}
