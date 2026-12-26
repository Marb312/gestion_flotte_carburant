/// Règles métier de contrôle et de validation des bons de carburant.
class FuelValidationResult {
  const FuelValidationResult({
    required this.isValid,
    this.errors = const [],
  });

  final bool isValid;
  final List<String> errors;
}

class ValidationService {
  const ValidationService._();

  /// Tolérance : 2 % ou 50 FCFA pour accepter les arrondis de pompe.
  static bool montantCoherent({
    required double litres,
    required double prixUnitaire,
    required double montant,
  }) {
    final expected = litres * prixUnitaire;
    final tolerance = (expected * 0.02) > 50 ? (expected * 0.02) : 50.0;
    return (montant - expected).abs() <= tolerance;
  }

  static FuelValidationResult validateBon({
    required String numeroBon,
    required double litres,
    required double prixUnitaire,
    required double montant,
    required int kilometrage,
    required double capaciteReservoir,
    required int kilometragePrecedent,
    bool ignoreMileageCheck = false,
  }) {
    final errors = <String>[];

    if (numeroBon.trim().isEmpty) {
      errors.add('Le numéro du bon est obligatoire.');
    }
    if (litres <= 0) {
      errors.add('La quantité en litres doit être supérieure à 0.');
    }
    if (prixUnitaire <= 0) {
      errors.add('Le prix unitaire doit être supérieur à 0 FCFA.');
    }
    if (montant <= 0) {
      errors.add('Le montant total doit être supérieur à 0 FCFA.');
    }
    if (litres > capaciteReservoir) {
      errors.add(
        'Quantité impossible : ${litres.toStringAsFixed(2)} L dépasse la capacité du réservoir (${capaciteReservoir.toStringAsFixed(0)} L).',
      );
    }
    if (litres > 0 &&
        prixUnitaire > 0 &&
        montant > 0 &&
        !montantCoherent(
          litres: litres,
          prixUnitaire: prixUnitaire,
          montant: montant,
        )) {
      final expected = (litres * prixUnitaire).round();
      errors.add(
        'Incohérence de montant : ${montant.round()} FCFA au lieu d’environ $expected FCFA (${litres.toStringAsFixed(2)} × ${prixUnitaire.round()}).',
      );
    }
    if (!ignoreMileageCheck && kilometrage <= kilometragePrecedent) {
      errors.add(
        'Le kilométrage ($kilometrage km) doit être supérieur au précédent ($kilometragePrecedent km).',
      );
    }

    return FuelValidationResult(isValid: errors.isEmpty, errors: errors);
  }

  static bool isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
  }
}
