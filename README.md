# Appli ETS TAP-PAUL AMANA

Application mobile Android et iPhone (Flutter) pour commander les services
d'ETS TAP-PAUL AMANA à N'Djamena : auto detailing, Amana Nadif (canapés,
matelas, salle à manger, tapis), nettoyage de chantier sur devis et
installation GPS voiture / moto.

## Ce qui fonctionne

- Choix de la langue au premier lancement (français ou arabe, affichage de
  droite à gauche en arabe), modifiable dans les paramètres.
- Détection de la position du client à l'ouverture.
- Catalogue des quatre services avec les tarifs officiels (`lib/catalog.dart`).
- Calcul du total (catégorie de véhicule, quantités, tapis au m²).
- Récapitulatif : date et heure, repère, paiement (espèces, Airtel Money,
  Moov Money).

- Envoi des commandes et des demandes de devis à Firebase (projet
  `amana-app-d24c0`, collections `commandes` et `devis`), avec la position GPS
  et un lien d'itinéraire.

## Règles de sécurité

Le fichier `firestore.rules` est à coller dans la console Firebase
(Firestore, onglet Règles, puis Publier). Les clients peuvent seulement créer
une commande ; la lecture se fait dans la console.

- Espace administration (Paramètres > Espace administration) : connexion
  par e-mail, commandes et devis en temps réel, appel du client, itinéraire,
  changement de statut.

## Donner l'accès administrateur

1. Console Firebase > Authentication > Méthode de connexion : activer
   « Adresse e-mail/Mot de passe ».
2. Authentication > Utilisateurs > Ajouter un utilisateur (e-mail + mot de
   passe), puis copier son « UID utilisateur ».
3. Firestore > Données > Commencer une collection `admins`, ID du document =
   l'UID copié, un champ `nom` (texte).

## À venir

- Espace agent, suivi en temps réel et chat.
- Paiement mobile money automatique (contrat marchand Airtel / Moov).

## Lancer l'appli

```
flutter pub get
flutter run
```

Les traductions arabes sont dans `lib/l10n.dart` et doivent être relues par
un locuteur natif.
