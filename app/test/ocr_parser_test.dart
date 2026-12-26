import 'package:fleet_fuel_app/services/ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TicketOcrParser — Les 3 tickets de l’examen UIDT Thiès', () {
    test('Ticket 1 : Station Oasis Thiès (BC-2026-0142)', () {
      const rawText = '''
STATION OASIS THIES
Route de Dakar, Thies
Tel: 33 951 00 00
TICKET DE CAISSE N° 004821
14/12/2026   08:42
Bon carb.:  BC-2026-0142
Vehicule :  Camion Actros
Plaque   :  DK-4521-AB
Conducteur: Ibrahima SOW
Kilometrage: 184 320 km
Pompe    :  N 3
Produit  : GASOIL
Quantite : 85.00 L
Prix unit.: 755 FCFA/L
TOTAL : 64 175 FCFA
Paiement : Carte flotte
''';

      final data = TicketOcrParser.parse(rawText);

      expect(data.station, 'Station Oasis Thiès');
      expect(data.dateAffichage, '14/12/2026 08:42');
      expect(data.dateHeureIso, '2026-12-14T08:42:00');
      expect(data.numeroBon, 'BC-2026-0142');
      expect(data.vehiculeLabel, 'Camion Actros');
      expect(data.immatriculation, 'DK-4521-AB');
      expect(data.conducteurNom, 'Ibrahima SOW');
      expect(data.kilometrage, 184320);
      expect(data.typeCarburant, 'Gasoil');
      expect(data.litres, 85.00);
      expect(data.prixUnitaire, 755);
      expect(data.montant, 64175);
      expect(data.nombreChampsDetectes, 10);
    });

    test('Ticket 2 : Station Horizon Mbour (BC-2026-0157)', () {
      const rawText = '''
STATION HORIZON MBOUR
Avenue Caroline Faye, Mbour
Tel: 33 957 11 22
TICKET DE CAISSE N° 017394
15/12/2026   14:15
Bon carb.:  BC-2026-0157
Vehicule :  Camion Renault
Plaque   :  DK-7712-EF
Conducteur: Moussa FALL
Kilometrage: 251 604 km
Pompe    :  N 1
Produit  : GASOIL
Quantite : 120.00 L
Prix unit.: 755 FCFA/L
TOTAL : 90 600 FCFA
Paiement : Bon de carburant
''';

      final data = TicketOcrParser.parse(rawText);

      expect(data.station, 'Station Horizon Mbour');
      expect(data.dateAffichage, '15/12/2026 14:15');
      expect(data.dateHeureIso, '2026-12-15T14:15:00');
      expect(data.numeroBon, 'BC-2026-0157');
      expect(data.vehiculeLabel, 'Camion Renault');
      expect(data.immatriculation, 'DK-7712-EF');
      expect(data.conducteurNom, 'Moussa FALL');
      expect(data.kilometrage, 251604);
      expect(data.typeCarburant, 'Gasoil');
      expect(data.litres, 120.00);
      expect(data.prixUnitaire, 755);
      expect(data.montant, 90600);
      expect(data.nombreChampsDetectes, 10);
    });

    test('Ticket 3 : Station Teranga Rufisque (BC-2026-0163)', () {
      const rawText = '''
STATION TERANGA RUFISQUE
Route de Bargny, Rufisque
Tel: 33 836 44 55
TICKET DE CAISSE N° 009267
16/12/2026   17:30
Bon carb.:  BC-2026-0163
Vehicule :  Toyota Hilux
Plaque   :  DK-8830-CD
Conducteur: Awa DIALLO
Kilometrage: 96 750 km
Pompe    :  N 5
Produit  : SUPER SANS PLOMB
Quantite : 42.30 L
Prix unit.: 990 FCFA/L
TOTAL : 41 877 FCFA
Paiement : Especes
''';

      final data = TicketOcrParser.parse(rawText);

      expect(data.station, 'Station Teranga Rufisque');
      expect(data.dateAffichage, '16/12/2026 17:30');
      expect(data.dateHeureIso, '2026-12-16T17:30:00');
      expect(data.numeroBon, 'BC-2026-0163');
      expect(data.vehiculeLabel, 'Toyota Hilux');
      expect(data.immatriculation, 'DK-8830-CD');
      expect(data.conducteurNom, 'Awa DIALLO');
      expect(data.kilometrage, 96750);
      expect(data.typeCarburant, 'Super sans plomb');
      expect(data.litres, 42.30);
      expect(data.prixUnitaire, 990);
      expect(data.montant, 41877);
      expect(data.nombreChampsDetectes, 10);
    });

    test('Variante bruitée OCR (virgule décimale, espaces, minuscules)', () {
      const rawText = '''
station oasis thies
14-12-2026 08h42
bon carb: bc 2026 0142
plaque: dk 4521 ab
kilometrage: 184320 km
gasoil
quantite: 42,30 L
prix unit: 990 f
total: 41 877 fcfa
''';

      final data = TicketOcrParser.parse(rawText);

      expect(data.station, 'Station Oasis Thiès');
      expect(data.dateHeureIso, '2026-12-14T08:42:00');
      expect(data.numeroBon, 'BC-2026-0142');
      expect(data.immatriculation, 'DK-4521-AB');
      expect(data.kilometrage, 184320);
      expect(data.litres, 42.30);
      expect(data.prixUnitaire, 990);
      expect(data.montant, 41877);
    });
  });
}
