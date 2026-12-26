import 'package:fleet_fuel_app/services/validation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ValidationService — Contrôles métier des bons de carburant', () {
    test('Ticket 1 valide (85 L × 755 = 64 175 FCFA, réservoir 400 L)', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0142',
        litres: 85.0,
        prixUnitaire: 755,
        montant: 64175,
        kilometrage: 184320,
        capaciteReservoir: 400,
        kilometragePrecedent: 184000,
      );
      expect(res.isValid, isTrue);
      expect(res.errors, isEmpty);
    });

    test('Ticket 2 valide (120 L × 755 = 90 600 FCFA, réservoir 350 L)', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0157',
        litres: 120.0,
        prixUnitaire: 755,
        montant: 90600,
        kilometrage: 251604,
        capaciteReservoir: 350,
        kilometragePrecedent: 251200,
      );
      expect(res.isValid, isTrue);
    });

    test('Ticket 3 valide (42,30 L × 990 = 41 877 FCFA, réservoir 80 L)', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0163',
        litres: 42.30,
        prixUnitaire: 990,
        montant: 41877,
        kilometrage: 96750,
        capaciteReservoir: 80,
        kilometragePrecedent: 96350,
      );
      expect(res.isValid, isTrue);
    });

    test('Refuse si litres > capacité du réservoir', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0999',
        litres: 95,
        prixUnitaire: 990,
        montant: 94050,
        kilometrage: 97000,
        capaciteReservoir: 80,
        kilometragePrecedent: 96350,
      );
      expect(res.isValid, isFalse);
      expect(res.errors.any((e) => e.contains('réservoir')), isTrue);
    });

    test('Refuse si montant incohérent avec litres × prix unitaire', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0998',
        litres: 50,
        prixUnitaire: 755,
        montant: 60000, // attendu 37 750
        kilometrage: 185000,
        capaciteReservoir: 400,
        kilometragePrecedent: 184000,
      );
      expect(res.isValid, isFalse);
      expect(res.errors.any((e) => e.contains('Incohérence de montant')), isTrue);
    });

    test('Refuse si kilométrage <= précédent', () {
      final res = ValidationService.validateBon(
        numeroBon: 'BC-2026-0997',
        litres: 50,
        prixUnitaire: 755,
        montant: 37750,
        kilometrage: 183500,
        capaciteReservoir: 400,
        kilometragePrecedent: 184000,
      );
      expect(res.isValid, isFalse);
      expect(res.errors.any((e) => e.contains('kilométrage')), isTrue);
    });

    test('Refuse si numéro de bon vide', () {
      final res = ValidationService.validateBon(
        numeroBon: '   ',
        litres: 50,
        prixUnitaire: 755,
        montant: 37750,
        kilometrage: 185000,
        capaciteReservoir: 400,
        kilometragePrecedent: 184000,
      );
      expect(res.isValid, isFalse);
      expect(res.errors.any((e) => e.contains('numéro')), isTrue);
    });

    test('Validation email', () {
      expect(ValidationService.isValidEmail('gestionnaire@flotte.sn'), isTrue);
      expect(ValidationService.isValidEmail('email-invalide'), isFalse);
    });
  });
}
