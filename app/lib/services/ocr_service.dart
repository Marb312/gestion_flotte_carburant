import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Résultat structuré de l'extraction OCR d'un ticket de carburant.
class TicketOcrData {
  const TicketOcrData({
    this.station,
    this.dateHeureIso,
    this.dateAffichage,
    this.numeroBon,
    this.vehiculeLabel,
    this.immatriculation,
    this.conducteurNom,
    this.kilometrage,
    this.typeCarburant,
    this.litres,
    this.prixUnitaire,
    this.montant,
    this.rawText = '',
  });

  final String? station;
  final String? dateHeureIso;
  final String? dateAffichage;
  final String? numeroBon;
  final String? vehiculeLabel;
  final String? immatriculation;
  final String? conducteurNom;
  final int? kilometrage;
  final String? typeCarburant;
  final double? litres;
  final double? prixUnitaire;
  final double? montant;
  final String rawText;

  int get nombreChampsDetectes {
    int count = 0;
    if (station != null && station!.isNotEmpty) count++;
    if (dateHeureIso != null && dateHeureIso!.isNotEmpty) count++;
    if (numeroBon != null && numeroBon!.isNotEmpty) count++;
    if (immatriculation != null && immatriculation!.isNotEmpty) count++;
    if (conducteurNom != null && conducteurNom!.isNotEmpty) count++;
    if (kilometrage != null) count++;
    if (typeCarburant != null && typeCarburant!.isNotEmpty) count++;
    if (litres != null) count++;
    if (prixUnitaire != null) count++;
    if (montant != null) count++;
    return count;
  }
}

/// Analyseur pur Dart (testable unitairement sans appareil) du texte OCR brut d'un ticket.
class TicketOcrParser {
  const TicketOcrParser._();

  static final List<String> _knownStations = [
    'Station Oasis Thiès',
    'Station Horizon Mbour',
    'Station Teranga Rufisque',
    'Station Sahel Diamniadio',
    'Station Baobab Kaolack',
  ];

  static String _normalizeForSearch(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll(RegExp(r'ç'), 'c')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static TicketOcrData parse(String rawText) {
    final normalizedLines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final fullNorm = _normalizeForSearch(rawText);

    // 1. Station
    String? station;
    for (final s in _knownStations) {
      if (fullNorm.contains(_normalizeForSearch(s))) {
        station = s;
        break;
      }
    }
    if (station == null) {
      for (final line in normalizedLines) {
        if (_normalizeForSearch(line).startsWith('station ')) {
          station = line;
          break;
        }
      }
    }

    // 2. Date et heure (ex: 14/12/2026 08:42 ou 14-12-2026 08:42)
    String? dateIso;
    String? dateAffichage;
    final dateMatch = RegExp(
      r'(\d{2})[/.-](\d{2})[/.-](\d{4})(?:\s+(\d{2})[:h](\d{2}))?',
    ).firstMatch(rawText);
    if (dateMatch != null) {
      final dd = dateMatch.group(1)!;
      final mm = dateMatch.group(2)!;
      final yyyy = dateMatch.group(3)!;
      final hh = dateMatch.group(4) ?? '12';
      final min = dateMatch.group(5) ?? '00';
      dateIso = '$yyyy-$mm-${dd}T$hh:$min:00';
      dateAffichage = '$dd/$mm/$yyyy $hh:$min';
    }

    // 3. Numéro du bon (ex: BC-2026-0142)
    String? numeroBon;
    final bonMatch = RegExp(
      r'\b(BC[-\s]?\d{4}[-\s]?\d{3,6})\b',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (bonMatch != null) {
      numeroBon = bonMatch
          .group(1)!
          .toUpperCase()
          .replaceAll(RegExp(r'\s+'), '-')
          .replaceAll(RegExp(r'-+'), '-');
    } else {
      final fallbackBon = RegExp(
        r'bon\s*(?:carb\.?|n°|no|#)?\s*[:\-]?\s*([A-Z0-9\-]{5,})',
        caseSensitive: false,
      ).firstMatch(rawText);
      numeroBon = fallbackBon?.group(1)?.toUpperCase().trim();
    }

    // 4. Véhicule (label)
    String? vehiculeLabel;
    final vehMatch = RegExp(
      r'v[eé]hicule\s*[:\-]\s*(.+)',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (vehMatch != null) {
      vehiculeLabel = vehMatch.group(1)!.trim();
    }

    // 5. Immatriculation (plaque sénégalaise ex: DK-4521-AB ou TH-1234-CD)
    String? plaque;
    final plateMatch = RegExp(
      r'\b([A-Z]{2})[-\s]?(\d{3,4})[-\s]?([A-Z]{2})\b',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (plateMatch != null) {
      plaque =
          '${plateMatch.group(1)!.toUpperCase()}-${plateMatch.group(2)!}-${plateMatch.group(3)!.toUpperCase()}';
    }

    // 6. Conducteur
    String? conducteur;
    final condMatch = RegExp(
      r'conducteur\s*[:\-]\s*(.+)',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (condMatch != null) {
      conducteur = condMatch.group(1)!.trim();
    }

    // 7. Kilométrage (ex: 184 320 km)
    int? kilometrage;
    final kmMatch = RegExp(
      r'kilom[eé]trage\s*[:\-]\s*([\d\s.,]+)\s*km?',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (kmMatch != null) {
      final digits = kmMatch.group(1)!.replaceAll(RegExp(r'[^\d]'), '');
      kilometrage = int.tryParse(digits);
    } else {
      final kmFallback = RegExp(r'([\d\s]{4,9})\s*km\b', caseSensitive: false)
          .firstMatch(rawText);
      if (kmFallback != null) {
        final digits = kmFallback.group(1)!.replaceAll(RegExp(r'[^\d]'), '');
        kilometrage = int.tryParse(digits);
      }
    }

    // 8. Type de carburant
    String? typeCarburant;
    if (fullNorm.contains('super sans plomb') || fullNorm.contains('super')) {
      typeCarburant = 'Super sans plomb';
    } else if (fullNorm.contains('gasoil') || fullNorm.contains('diesel')) {
      typeCarburant = 'Gasoil';
    } else if (fullNorm.contains('essence')) {
      typeCarburant = 'Super sans plomb';
    }

    // 9. Litres / Quantité (ex: 85.00 L ou 42,30 L)
    double? litres;
    final qteMatch = RegExp(
      r'quantit[eé]\s*[:\-]\s*([\d\s]+[.,]?\d*)\s*L?',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (qteMatch != null) {
      litres = _parseDecimal(qteMatch.group(1)!);
    } else {
      final lFallback = RegExp(
        r'(\d+[.,]\d{1,2})\s*L\b',
        caseSensitive: false,
      ).firstMatch(rawText);
      if (lFallback != null) {
        litres = _parseDecimal(lFallback.group(1)!);
      }
    }

    // 10. Prix unitaire (ex: 755 FCFA/L)
    double? prixUnitaire;
    final puMatch = RegExp(
      r'prix\s*unit\.?\s*[:\-]\s*([\d\s]+[.,]?\d*)\s*(?:FCFA|F)?',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (puMatch != null) {
      prixUnitaire = _parseNumberWithSpaces(puMatch.group(1)!);
    }

    // 11. Montant total (ex: TOTAL : 64 175 FCFA)
    double? montant;
    final totalMatch = RegExp(
      r'total\s*[:\-]\s*([\d\s]+(?:[.,]\d{1,2})?)\s*(?:FCFA|F)?',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (totalMatch != null) {
      montant = _parseNumberWithSpaces(totalMatch.group(1)!);
    }

    return TicketOcrData(
      station: station,
      dateHeureIso: dateIso,
      dateAffichage: dateAffichage,
      numeroBon: numeroBon,
      vehiculeLabel: vehiculeLabel,
      immatriculation: plaque,
      conducteurNom: conducteur,
      kilometrage: kilometrage,
      typeCarburant: typeCarburant,
      litres: litres,
      prixUnitaire: prixUnitaire,
      montant: montant,
      rawText: rawText,
    );
  }

  static double? _parseDecimal(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(cleaned);
  }

  static double? _parseNumberWithSpaces(String raw) {
    var cleaned = raw.trim().replaceAll(RegExp(r'[\s\u00A0]'), '');
    if (cleaned.contains(',') && !cleaned.contains('.')) {
      cleaned = cleaned.replaceAll(',', '.');
    }
    return double.tryParse(cleaned);
  }
}

/// Service ML Kit encapsulant la reconnaissance de texte sur appareil (hors ligne).
class OcrService {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  Future<TicketOcrData> scanImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizedText = await _recognizer.processImage(inputImage);
    return TicketOcrParser.parse(recognizedText.text);
  }

  Future<void> dispose() async {
    await _recognizer.close();
  }
}
