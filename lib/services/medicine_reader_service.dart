import 'dart:io';
import 'package:flutter/foundation.dart';
import 'ocr_service.dart';
import 'gemini_vision_service.dart';
import 'local_storage_service.dart';

class MedicineReadResult {
  final String rawText;
  final String message;
  final bool success;

  const MedicineReadResult({
    required this.rawText,
    required this.message,
    required this.success,
  });
}

/// Medicine Label Reader Service.
///
/// When Gemini API key is set:
///   - Reads the medicine name from the label
///   - Tells what condition it treats
///   - States dosage limits
///   - Says if it is prescription (Rx) or over-the-counter (OTC)
///   - States when and how to take it
///   - Reads expiry date if visible
///   - Mentions any visible warnings
///
/// Falls back to ML Kit OCR when no API key is configured.
class MedicineReaderService {
  static final MedicineReaderService _instance =
      MedicineReaderService._internal();
  factory MedicineReaderService() => _instance;
  MedicineReaderService._internal();

  final OcrService _ocr = OcrService();
  final GeminiVisionService _gemini = GeminiVisionService();
  final LocalStorageService _storage = LocalStorageService();

  static const String _medicinePrompt =
      'You are a medical assistant helping a visually impaired person. '
      'Look at this medicine label image. '
      'Speak directly to the person in simple natural sentences — do NOT use numbered lists, '
      'do NOT use headings, do NOT use bullet points, do NOT say "Here is the information". '
      'Just speak naturally like this example: '
      '"This is Paracetamol 500 milligram tablets. '
      'It is used for fever and mild pain relief. '
      'The usual dose is one tablet every 4 to 6 hours. '
      'Do not take more than 4 tablets in 24 hours. '
      'This is an over the counter medicine, available without prescription. '
      'Take it after food to avoid stomach upset. '
      'The expiry date shown is June 2026. '
      'Warning: do not use if you have liver problems. '
      'Always consult a doctor or pharmacist before taking any medicine." '
      'Now describe THIS medicine label in the same natural spoken style. '
      'Only state what you can actually read on the label. '
      'If the image is not a medicine label or the text is unreadable, say that clearly.';

  Future<MedicineReadResult> readLabel(File imageFile) async {
    try {
      final settings = await _storage.loadSettings();
      final apiKey = settings.visionApiKey.trim();

      // ── Tier 1: Gemini (intelligent medicine analysis) ───────────────────
      if (apiKey.isNotEmpty) {
        final result = await _gemini.analyzeWithPrompt(
            imageFile, apiKey, _medicinePrompt);

        // Check if result is a real medicine description or an error message
        final lower = result.toLowerCase();
        final isApiError = lower.startsWith('no api key') ||
            lower.startsWith('network') ||
            lower.startsWith('could not connect') ||
            lower.startsWith('api key invalid') ||
            lower.startsWith('rate limit') ||
            lower.startsWith('google servers') ||
            lower.startsWith('bad request') ||
            lower.startsWith('api error') ||
            result.length < 20;

        if (!isApiError) {
          // Gemini returned a real response — use it
          return MedicineReadResult(
            rawText: result,
            message: result,
            success: true,
          );
        }

        // Gemini returned an error — tell the user and fall back to OCR
        // but include the error so they know what happened
        final ocrFallback = await _readWithOcr(imageFile);
        final errorMsg = 'Note: Smart medicine analysis was unavailable ($result). '
            'Here is the basic label text: ';
        return MedicineReadResult(
          rawText: ocrFallback.rawText,
          message: errorMsg + ocrFallback.message,
          success: ocrFallback.success,
        );
      }

      // ── No API key — use OCR only ─────────────────────────────────────────
      return await _readWithOcr(imageFile);
    } catch (e) {
      debugPrint('Medicine reader error: $e');
      return const MedicineReadResult(
        rawText: '',
        message: 'Medicine label reading failed. Please try again.',
        success: false,
      );
    }
  }

  Future<MedicineReadResult> _readWithOcr(File imageFile) async {
    final ocrResult = await _ocr.recognizeFromFile(imageFile);

    if (ocrResult.isEmpty || ocrResult.fullText.trim().isEmpty) {
      return const MedicineReadResult(
        rawText: '',
        success: false,
        message: 'I could not read any text from the medicine label. '
            'Ensure the label is facing the camera and well lit, then try again. '
            'For complete medicine information, add a Gemini API key in Settings.',
      );
    }

    final text = ocrResult.fullText;
    debugPrint('[Medicine] OCR result: $text');

    final parsed = _ocr.parseMedicineLabel(text);
    final parts = <String>[];

    if (parsed['name'] != null) parts.add('Medicine: ${parsed['name']}.');
    if (parsed['strength_or_form'] != null) {
      parts.add('Strength: ${parsed['strength_or_form']}.');
    }
    if (parsed['instructions'] != null) {
      parts.add('Instructions: ${parsed['instructions']}.');
    }
    if (parsed['expiry'] != null) parts.add('Expiry: ${parsed['expiry']}.');
    if (parsed['batch'] != null) parts.add('Batch: ${parsed['batch']}.');
    if (parsed['manufacturer'] != null) {
      parts.add('Manufacturer: ${parsed['manufacturer']}.');
    }

    final labelText = parts.isEmpty
        ? 'The label text reads: $text'
        : parts.join(' ');

    final message = '$labelText '
        'Always consult a doctor or pharmacist before taking any medicine.';

    return MedicineReadResult(
      rawText: text,
      success: true,
      message: message,
    );
  }
}
