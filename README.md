# FleetFuel UIDT — Gestion d'une flotte de véhicules et des bons de carburant

**Université Iba Der Thiam de Thiès (UIDT)** — UFR/SET — Département Informatique  
**Licence 3 : Développement mobile (2026–2027)**  
**Étudiant :** Babacar Mar *(Travail individuel — Monôme)*  
**Enseignant :** Fallou Ndiaye — Ingénieur logiciel  
**Dépôt GitHub :** https://github.com/Marb312/gestion_flotte_carburant

Application mobile **Flutter (Android)** couplée à une **API REST Node.js / Express + JWT** pour gérer une flotte de véhicules, les conducteurs, les stations-service et la numérisation **OCR** des tickets de carburant (fonctionne **hors ligne** avec SQLite et se synchronise dès que le réseau est disponible).

---

## 1. Choix technologique (Option B : API REST + JWT)

| Composant | Technologie retenue | Justification |
|---|---|---|
| Mobile | **Flutter (Dart)** — Android | Exigé par l'énoncé (`StatelessWidget` / `StatefulWidget` + `setState`) |
| Base locale | **SQLite (`sqflite`)** | Source de vérité hors ligne, 6 tables relationnelles, persistance garantie |
| Données externes | **Option B : API REST Node.js + Express + SQLite (`node:sqlite`)** | Zéro dépendance cloud propriétaire, pas de clé secrète ni `google-services.json` à exposer, déploiement simple et reproductible |
| Authentification | **JWT (`jsonwebtoken` + `bcryptjs`)** | Jetons signés Bearer côté serveur + repli local par hash SHA-256 salé lorsque l'appareil est hors ligne |
| Scan ticket | **`image_picker` + `google_mlkit_text_recognition`** | Capture caméra/galerie et reconnaissance OCR 100 % sur appareil (hors ligne) |
| Graphiques (bonus) | **`fl_chart`** | Dépenses mensuelles (barres) et répartition par station / carburant (camembert) |

---

## 2. Structure du projet

```text
gestion_flotte_carburant/
├── api/                          # Backend API REST Node.js + Express + JWT
│   ├── .env.example
│   ├── package.json
│   └── src/
│       ├── db.js                 # Schéma SQLite serveur + seed automatique
│       ├── middleware/auth.js    # Vérification JWT + contrôle d'accès par rôle (RBAC)
│       ├── routes/               # auth, stations, conducteurs, vehicules, bons, sync
│       └── server.js             # Point d'entrée Express
├── app/                          # Application mobile Flutter (Android)
│   ├── android/                  # Permissions caméra, galerie, internet & config signature
│   ├── lib/
│   │   ├── main.dart
│   │   ├── database/database_helper.dart
│   │   ├── models/               # user, station, conducteur, vehicule, affectation, bon
│   │   ├── services/             # api, auth, ocr, validation, sync, stats
│   │   ├── components/           # theme, badges, kpi_card, api_settings_dialog
│   │   └── screens/              # auth, home, stations, vehicules, conducteurs, bons, profile
│   └── test/                     # Tests unitaires OCR (3 tickets), règles métier & widget test
├── assets_sample_tickets/        # 3 tickets PNG fidèles à l'énoncé + script générateur
├── docs/
│   ├── DOCUMENTATION_TECHNIQUE.pdf   # Dossier technique complet (avec modélisations UML & Merise)
│   ├── DOCUMENTATION_TECHNIQUE.html  # Source HTML du dossier technique
│   └── MODELISATIONS.md              # Modélisations UML & Merise (diagrammes Mermaid GitHub)
└── README.md
```

---

## 3. Comptes de démonstration (pour tests & soutenance)

| Rôle | Email | Mot de passe | Droits principaux |
|---|---|---|---|
| **Gestionnaire** | `gestionnaire@flotte.sn` | `Fleet2026!` | Vue globale, CRUD stations/véhicules/conducteurs, validation/rejet des bons |
| **Conducteur** (Ibrahima Sow) | `ibrahima.sow@flotte.sn` | `Driver2026!` | Voit uniquement ses propres bons, scan OCR & saisie, lecture flotte |
| **Administrateur** *(bonus)* | `admin@flotte.sn` | `Admin2026!` | Tous les droits de gestion + liste utilisateurs API |
| **Agent de station** *(bonus)* | `agent@flotte.sn` | `Agent2026!` | Consultation des stations et enregistrement/suivi des bons |

> Les mots de passe ne sont jamais stockés en clair : `bcryptjs` côté API REST et hash `SHA-256` salé côté SQLite mobile.

---

## 4. Stations-service pré-chargées au premier lancement

1. **Station Oasis Thiès** — Thiès — Route de Dakar (`Gasoil, Super`) — `33 951 00 00`
2. **Station Horizon Mbour** — Mbour — Avenue Caroline Faye (`Gasoil, Super`) — `33 957 11 22`
3. **Station Teranga Rufisque** — Rufisque — Route de Bargny (`Gasoil, Super`) — `33 836 44 55`
4. **Station Sahel Diamniadio** — Diamniadio — Sortie Pôle urbain (`Gasoil, Super`) — `33 890 12 34`
5. **Station Baobab Kaolack** — Kaolack — Route de Kaolack Centre (`Gasoil, Super`) — `33 941 55 66`

---

## 5. Lancer le projet

### 5.1 Démarrer l'API REST (Node.js ≥ 22.5 requis)

```bash
cd api
copy .env.example .env      # (ou cp sous Linux/macOS) — personnaliser JWT_SECRET
npm install
npm start
```

Vérification rapide : ouvrir `http://localhost:3000/api/health`.

### 5.2 Lancer l'application Flutter

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

**Configuration de l'URL API dans l'application :**
- Émulateur Android (par défaut) : `http://10.0.2.2:3000/api`
- Téléphone physique (même Wi-Fi que le PC) : appuyer sur **« Configurer l'API REST »** sur l'écran de connexion (ou dans **Profil**) et saisir `http://<IP-LOCALE-DU-PC>:3000/api` (trouvée avec `ipconfig`).
- Ou au build : `flutter run --dart-define=API_URL=http://<VOTRE-SERVEUR>/api`.

### 5.3 Tester le scan OCR des 3 tickets

Les 3 tickets fictifs fournis dans `assets_sample_tickets/` (`ticket_carburant_1.png`, `ticket_carburant_2.png`, `ticket_carburant_3.png`) ne sont **pas** pré-insérés dans la base afin de pouvoir les scanner sans déclencher l'anti-doublon :
- **Ticket 1** : `BC-2026-0142` — Station Oasis Thiès — `DK-4521-AB` — `184 320 km` — Gasoil — `85,00 L` × `755` = `64 175 FCFA`
- **Ticket 2** : `BC-2026-0157` — Station Horizon Mbour — `DK-7712-EF` — `251 604 km` — Gasoil — `120,00 L` × `755` = `90 600 FCFA`
- **Ticket 3** : `BC-2026-0163` — Station Teranga Rufisque — `DK-8830-CD` — `96 750 km` — Super sans plomb — `42,30 L` × `990` = `41 877 FCFA`

Un second scan d'un même ticket déclenche automatiquement le contrôle **anti-doublon**.

---

## 6. Générer les APKs Android signés

1. Générer un keystore local (exclu de Git via `.gitignore`) :
   ```bash
   keytool -genkey -v -keystore app/android/keystore/release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias fleetfuel
   ```
2. Copier `app/android/key.properties.example` vers `app/android/key.properties` et renseigner les mots de passe.
3. Compiler les APKs découpés par ABI :
   ```bash
   cd app
   flutter build apk --split-per-abi
   ```
   Fichiers générés dans `app/build/app/outputs/flutter-apk/` (`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`). Des builds pré-compilés signés sont également disponibles dans la section **Releases** du dépôt GitHub.

---

## 7. Documentation technique & Modélisations

- **Dossier technique complet (PDF fusionné avec tous les diagrammes UML & Merise)** : [`docs/DOCUMENTATION_TECHNIQUE.pdf`](docs/DOCUMENTATION_TECHNIQUE.pdf)
- **Modélisations UML & Merise (Mermaid)** : [`docs/MODELISATIONS.md`](docs/MODELISATIONS.md)

---

## 8. Sécurité & limites connues

- Les fichiers `.env`, `*.jks`, `*.keystore`, `key.properties` et les bases runtime `*.db` sont strictement exclus par `.gitignore`.
- Permissions Android déclarées dans `app/android/app/src/main/AndroidManifest.xml` : `INTERNET`, `ACCESS_NETWORK_STATE`, `CAMERA`, `READ_MEDIA_IMAGES` (et `READ_EXTERNAL_STORAGE` jusqu'à Android 12).
- La synchronisation envoie les métadonnées des bons (`nom_image`) vers l'API REST ; le téléversement binaire multipart des photos vers un stockage objet (S3/Cloudinary) constitue une évolution future.
