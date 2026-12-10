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

## À venir

- Envoi des commandes au serveur (Firebase) et espace administration.
- Espace agent, suivi en temps réel et chat.
- Paiement mobile money automatique (contrat marchand Airtel / Moov).

## Lancer l'appli

```
flutter pub get
flutter run
```

Les traductions arabes sont dans `lib/l10n.dart` et doivent être relues par
un locuteur natif.
