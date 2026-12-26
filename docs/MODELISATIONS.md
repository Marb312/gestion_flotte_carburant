# Modélisations UML & Merise — FleetFuel UIDT

**Projet :** Gestion d'une flotte de véhicules et des bons de carburant (Flutter Android + SQLite + API REST JWT)  
**Établissement :** Université Iba Der Thiam de Thiès (UIDT) — UFR/SET — Licence 3 Informatique (2026–2027)

---

## 1. Diagramme de Cas d'Utilisation (UML)

```mermaid
flowchart LR
    C(["Conducteur"])
    G(["Gestionnaire"])
    A(["Administrateur (bonus)"])
    AS(["Agent de station (bonus)"])
    ML(["Google ML Kit OCR"])
    API(["API REST Node.js + JWT"])

    subgraph SYS["Système FleetFuel UIDT (Application Mobile Flutter)"]
        UC1["S'authentifier / S'inscrire"]
        UC2["Consulter le tableau de bord et graphiques fl_chart"]
        UC3["Scanner un ticket (Caméra / Galerie)"]
        UC4["Extraire les champs par OCR"]
        UC5["Vérifier, contrôler et enregistrer un bon"]
        UC6["Contrôle anti-doublon et règles métier"]
        UC7["Consulter / Filtrer les bons de carburant"]
        UC8["Valider ou rejeter un bon (avec motif)"]
        UC9["Gérer les véhicules et affectations (CRUD)"]
        UC10["Gérer les conducteurs (CRUD)"]
        UC11["Gérer les stations-service (CRUD / Désactiver)"]
        UC12["Synchroniser SQLite avec l'API REST"]
        UC13["Consulter les utilisateurs API"]
    end

    A -.->|"hérite de"| G

    C --> UC1
    C --> UC2
    C --> UC3
    C --> UC7
    C --> UC12

    AS --> UC1
    AS --> UC2
    AS --> UC3
    AS --> UC7
    AS --> UC12

    G --> UC1
    G --> UC2
    G --> UC3
    G --> UC7
    G --> UC8
    G --> UC9
    G --> UC10
    G --> UC11
    G --> UC12

    A --> UC13

    UC3 -.->|"include"| UC4
    UC3 -.->|"include"| UC5
    UC5 -.->|"include"| UC6
    UC7 -.->|"extend"| UC8

    UC4 --> ML
    UC1 --> API
    UC12 --> API
    UC13 --> API
```

---

## 2. Diagramme de Classes (UML)

### 2.1 Couche Modèles

```mermaid
classDiagram
    class UserModel {
        +int? id
        +String nom
        +String prenom
        +String adresse
        +String telephone
        +String email
        +String role
        +String? uidDistant
        +int? conducteurId
        +String? passwordHash
        +toMap() Map
        +fromMap(Map) UserModel
        +fromApiJson(Map) UserModel
    }

    class StationModel {
        +int? id
        +String nom
        +String ville
        +String adresse
        +String carburants
        +String contact
        +bool actif
        +toMap() Map
        +fromMap(Map) StationModel
    }

    class ConducteurModel {
        +int? id
        +String nom
        +String prenom
        +String telephone
        +String email
        +String numeroPermis
        +toMap() Map
        +fromMap(Map) ConducteurModel
    }

    class VehiculeModel {
        +int? id
        +String immatriculation
        +String marqueModele
        +String type
        +String carburant
        +double capaciteReservoir
        +int kilometrage
        +String etat
        +int? conducteurId
        +toMap() Map
        +fromMap(Map) VehiculeModel
    }

    class AffectationModel {
        +int? id
        +int vehiculeId
        +int conducteurId
        +String dateDebut
        +String? dateFin
        +String notes
        +bool estActive
        +toMap() Map
        +fromMap(Map) AffectationModel
    }

    class BonCarburantModel {
        +int? id
        +String numeroBon
        +String dateHeure
        +int vehiculeId
        +int conducteurId
        +int stationId
        +String typeCarburant
        +double litres
        +double prixUnitaire
        +double montant
        +int kilometrage
        +String statut
        +String motifRejet
        +String cheminImage
        +String statutSync
        +toMap() Map
        +toSyncJson() Map
        +fromMap(Map) BonCarburantModel
    }

    UserModel "0..1" --> "0..1" ConducteurModel : est lié à
    ConducteurModel "0..1" <-- "0..*" VehiculeModel : conduit actuellement
    VehiculeModel "1" *-- "0..*" AffectationModel : possède historique
    ConducteurModel "1" -- "0..*" AffectationModel : est affecté dans
    VehiculeModel "1" -- "0..*" BonCarburantModel : concerne
    ConducteurModel "1" -- "0..*" BonCarburantModel : effectue
    StationModel "1" -- "0..*" BonCarburantModel : délivre
```

### 2.2 Couche Services & Persistance

```mermaid
classDiagram
    class DatabaseHelper {
        <<Singleton>>
        +DatabaseHelper instance
        +hashPassword(password, email) String
        +getStations() Future~List~StationModel~~
        +getVehicules(query) Future~List~VehiculeModel~~
        +getConducteurs(query) Future~List~ConducteurModel~~
        +getAffectationsForVehicule(id) Future~List~AffectationModel~~
        +getBons(filters) Future~List~BonCarburantModel~~
        +bonExisteDeja(bon) Future~bool~
        +insertBon(bon) Future~int~
        +updateBonStatut(id, statut) Future~void~
    }

    class ApiService {
        <<Singleton>>
        +String baseUrl
        +String? token
        +init() Future~void~
        +setBaseUrl(url) Future~void~
        +setToken(token) Future~void~
        +ping() Future~bool~
        +get(path) Future~dynamic~
        +post(path, body) Future~dynamic~
    }

    class AuthService {
        <<Singleton>>
        +UserModel? currentUser
        +bool isOfflineSession
        +restoreSession() Future~UserModel?~
        +login(email, password) Future~AuthResult~
        +register(...) Future~AuthResult~
        +logout() Future~void~
    }

    class OcrService {
        -TextRecognizer _recognizer
        +scanImage(imagePath) Future~TicketOcrData~
        +dispose() Future~void~
    }

    class TicketOcrParser {
        +parse(rawText) TicketOcrData$
    }

    class ValidationService {
        +montantCoherent(litres, pu, montant) bool$
        +validateBon(...) FuelValidationResult$
        +isValidEmail(email) bool$
    }

    class SyncService {
        <<Singleton>>
        +hasNetworkConnection() Future~bool~
        +synchronize() Future~SyncReport~
    }

    class StatsService {
        +compute(onlyConducteurId) Future~DashboardStats~$
    }

    AuthService --> ApiService
    AuthService --> DatabaseHelper
    SyncService --> ApiService
    SyncService --> DatabaseHelper
    StatsService --> DatabaseHelper
    OcrService --> TicketOcrParser
```

---

## 3. Modélisation Base de Données (MCD / MLD SQLite)

```mermaid
erDiagram
    USERS {
        INTEGER id PK
        TEXT nom
        TEXT prenom
        TEXT adresse
        TEXT telephone
        TEXT email UK
        TEXT password_hash
        TEXT role
        TEXT uid_distant
        INTEGER conducteur_id FK
    }
    STATIONS {
        INTEGER id PK
        TEXT nom
        TEXT ville
        TEXT adresse
        TEXT carburants
        TEXT contact
        INTEGER actif
    }
    CONDUCTEURS {
        INTEGER id PK
        TEXT nom
        TEXT prenom
        TEXT telephone
        TEXT email
        TEXT numero_permis
    }
    VEHICULES {
        INTEGER id PK
        TEXT immatriculation UK
        TEXT marque_modele
        TEXT type
        TEXT carburant
        REAL capacite_reservoir
        INTEGER kilometrage
        TEXT etat
        INTEGER conducteur_id FK
    }
    AFFECTATIONS {
        INTEGER id PK
        INTEGER vehicule_id FK
        INTEGER conducteur_id FK
        TEXT date_debut
        TEXT date_fin
        TEXT notes
    }
    BONS_CARBURANT {
        INTEGER id PK
        TEXT numero_bon UK
        TEXT date_heure
        INTEGER vehicule_id FK
        INTEGER conducteur_id FK
        INTEGER station_id FK
        TEXT type_carburant
        REAL litres
        REAL prix_unitaire
        REAL montant
        INTEGER kilometrage
        TEXT statut
        TEXT motif_rejet
        TEXT chemin_image
        TEXT statut_sync
    }

    CONDUCTEURS ||--o| USERS : "compte"
    CONDUCTEURS ||--o{ VEHICULES : "affectation actuelle"
    VEHICULES ||--o{ AFFECTATIONS : "historique"
    CONDUCTEURS ||--o{ AFFECTATIONS : "périodes"
    VEHICULES ||--o{ BONS_CARBURANT : "pleins"
    CONDUCTEURS ||--o{ BONS_CARBURANT : "effectue"
    STATIONS ||--o{ BONS_CARBURANT : "délivre"
```

---

## 4. Diagrammes de Séquence (UML)

### 4.1 Authentification hybride (JWT + Hors ligne)

```mermaid
sequenceDiagram
    actor U as Utilisateur
    participant UI as LoginScreen
    participant Auth as AuthService
    participant API as ApiService (Node.js)
    participant DB as DatabaseHelper (SQLite)

    U->>UI: Saisit email + mot de passe
    UI->>Auth: login(email, password)
    Auth->>API: POST /api/auth/login
    alt API joignable et valide
        API-->>Auth: 200 OK { token JWT, user }
        Auth->>DB: upsertUser(user + hash SHA-256 salé)
        Auth-->>UI: Session JWT active
    else Mauvais identifiants (401)
        API-->>Auth: ApiException (isNetworkError=false)
        Auth-->>UI: Affiche erreur d'authentification
    else Serveur injoignable
        API-->>Auth: ApiException (isNetworkError=true)
        Auth->>DB: Vérifie hash SHA-256 local
        Auth-->>UI: Session hors ligne SQLite
    end
```

### 4.2 Scan OCR, validation métier et anti-doublon

```mermaid
sequenceDiagram
    actor C as Conducteur
    participant Scan as ScanTicketScreen
    participant OCR as OcrService (ML Kit)
    participant Form as BonFormScreen
    participant Valid as ValidationService
    participant DB as DatabaseHelper (SQLite)

    C->>Scan: Capture caméra / choix galerie
    Scan->>OCR: scanImage(persistedPath)
    OCR-->>Scan: TicketOcrData (10 champs)
    C->>Form: Vérifie / corrige et valide
    Form->>Valid: validateBon(montant, litres, réservoir, km)
    Valid-->>Form: Valide
    Form->>DB: insertBon() + contrôle bonExisteDeja()
    DB-->>Form: Bon enregistré (statut_sync = "local")
```

### 4.3 Synchronisation bidirectionnelle

```mermaid
sequenceDiagram
    actor U as Utilisateur
    participant Sync as SyncService
    participant DB as DatabaseHelper (SQLite)
    participant API as API REST (JWT)

    U->>Sync: synchronize()
    Sync->>DB: getPendingSyncBons()
    Sync->>API: POST /api/sync/push { bons }
    API-->>Sync: { synced, skipped, errors }
    Sync->>DB: markBonSynced()
    Sync->>API: GET /api/sync/pull
    API-->>Sync: { stations, bons }
    Sync->>DB: Met à jour stations & statuts validé/rejeté
    Sync-->>U: Rapport de synchronisation
```

---

## 5. Diagrammes d'États-Transitions (UML)

### 5.1 Statut d'un Bon de carburant

```mermaid
stateDiagram-v2
    [*] --> Cree : Saisie gestionnaire
    [*] --> EnAttente : Scan OCR / saisie conducteur
    Cree --> EnAttente : Soumission
    EnAttente --> Valide : Validation (Gestionnaire / Admin)
    EnAttente --> Rejete : Rejet avec motif
    Rejete --> EnAttente : Correction et resoumission
    Valide --> [*]
```

### 5.2 Statut de synchronisation

```mermaid
stateDiagram-v2
    [*] --> Local : Enregistrement SQLite
    Local --> Synchronise : Push API réussi
    Local --> ErreurSync : Erreur de correspondance serveur
    ErreurSync --> Local : Correction locale
    Synchronise --> Local : Modification locale
```

### 5.3 État d'un Véhicule

```mermaid
stateDiagram-v2
    [*] --> Actif
    Actif --> Maintenance : Entretien / révision
    Actif --> Immobilise : Panne / accident
    Maintenance --> Actif : Fin d'entretien
    Maintenance --> Immobilise : Panne grave
    Immobilise --> Maintenance : Prise en charge atelier
    Immobilise --> Actif : Remise en service
```

---

## 6. Diagramme de Déploiement & Architecture

```mermaid
flowchart TB
    subgraph PHONE["Smartphone Android (API >= 24)"]
        UI["UI Flutter (Stateless / StatefulWidget)"]
        SVC["Services (Auth, OCR, Validation, Sync, Stats, API)"]
        ML["ML Kit OCR (hors ligne)"]
        SQL[("SQLite sqflite (6 tables)")]
        IMG[("Stockage local /tickets/")]
    end

    subgraph SRV["Serveur Node.js >= 22.5"]
        EXP["Express API REST (:3000) + JWT / RBAC"]
        SDB[("SQLite Serveur (WAL)")]
    end

    UI --> SVC
    SVC --> ML
    SVC --> SQL
    SVC --> IMG
    SVC <-->|"HTTP / JSON + Bearer JWT"| EXP
    EXP --> SDB
```
