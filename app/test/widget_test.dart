import 'package:fleet_fuel_app/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Affiche l’écran de connexion au démarrage',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FleetFuelApp(skipSessionRestore: true));
    await tester.pumpAndSettle();

    expect(find.text('FleetFuel UIDT'), findsOneWidget);
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
