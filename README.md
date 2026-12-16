# AMANA NADIF

Application mobile Android et iPhone (Flutter + Firebase) d'ETS TAP-PAUL AMANA,
à N'Djamena. Référence métier : cahier des charges AMANA NADIF du 11/12/2026
et décisions de la direction du 11/12.

## Trois espaces dans une seule appli

| Espace | Connexion | Voit |
|---|---|---|
| Client | Inscription sans SMS : nom complet, téléphone, quartier | Ses propres commandes uniquement |
| Équipes A, B, C, D | Un compte e-mail + mot de passe partagé par équipe | Les missions de son équipe uniquement |
| Direction | Compte e-mail + mot de passe avec un document `admins/{uid}` | Tout |

Les droits sont contrôlés côté serveur par `firestore.rules` (cacher un bouton
ne suffit pas). Les règles sont testées dans `firestore-tests/` (137 cas).

## Catégories et calculs

- AMANA NADIF : canapés, salle à manger, matelas, tapis léger 1 000 FCFA/m²,
  moquette lourde 1 500 FCFA/m², nettoyage après chantier sur devis.
- AMANA AUTO DETAILING : 11 prestations × 4 catégories de véhicule, POLISSAGE.
  Réduction multi-prestations : 2 = 6 %, 3 = 10 %, 4 et plus = 15 %.
- AMANA SÉCURITÉ GPS : GPS auto 100 000, moto 50 000, caméra 75 000, camion
  carburant 300 000, diagnostic 25 000. Forfait data 2 000 FCFA/mois payé par
  le client, affiché à part et jamais ajouté au prix.
- AUTRES SERVICES : gérés par la direction dans l'appli.
- Commission : 6 % par agent et par prestation AMANA NADIF terminée, + 500 FCFA
  de pause une fois par agent et par jour. Jamais pour l'auto, le GPS ou les
  autres services.

Tous les tarifs sont dans `lib/catalog.dart`, les calculs dans `lib/finance.dart`,
testés dans `test/widget_test.dart`.

## Mise en route Firebase (console, projet `amana-app-d24c0`)

1. Authentication > Méthodes de connexion : activer **Anonyme** et
   **Adresse e-mail/Mot de passe**.
2. Authentication > Utilisateurs : créer le compte de la direction et un
   compte par équipe (A, B, C, D). Les mots de passe ne sont jamais écrits
   dans le code.
3. Firestore > Données : créer `admins/{UID de la direction}` (un champ
   `nom` suffit).
4. Firestore > Règles : coller `firestore.rules`, puis Publier.
5. Dans l'appli, espace direction : Équipes (rattacher chaque UID d'équipe à
   sa lettre, ajouter les noms des agents), Quartiers (importer la liste de
   départ puis la corriger), Autres services.

## Limites du forfait gratuit (Spark)

- Notifications : affichées par l'appli quand elle est ouverte ou récemment
  en arrière-plan. Les notifications garanties appli fermée demandent Cloud
  Functions (forfait Blaze, payant) : à valider par la direction.
- Photos : compressées et stockées dans Firestore (Cloud Storage demande
  Blaze). Facultatives.

## Construire

- Android : chaque envoi sur `main` construit l'APK (GitHub Actions,
  artefact `amana-app-apk`).
- iPhone : nécessite un Mac avec Xcode et un compte Apple Developer.
- Tests : `flutter test` ; règles : `cd firestore-tests && npm i && npm test`.

## Signature de l'APK (1.6.0)

L'APK de release est signé avec la clé fixe d'ETS TAP-PAUL AMANA, fournie à
GitHub Actions par deux secrets du dépôt : `AMANA_KEYSTORE_BASE64` (le fichier
`.jks` en base64) et `AMANA_KEYSTORE_PASSWORD` (alias `amana`). Ni la clé ni le
mot de passe ne sont dans le code. Sans ces secrets, la construction utilise
une clé de test et affiche un avertissement. Empreinte SHA-256 attendue :
`54:B7:3E:46:1B:6A:0B:36:FA:B1:D1:FD:11:C4:40:D0:FC:8B:3C:0B:DF:45:29:B2:59:03:F4:8C:1D:CE:B6:5C`.
