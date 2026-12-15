<div align="center">
  <img src="assets/icon/renovo_logo.png" alt="Logo Renovo" width="96" height="96" />
  <h1>Renovo</h1>
  <p><strong>Renouveau &amp; Paix intérieure</strong></p>
  <p>
    Application mobile minimaliste et apaisante pour suivre son rythme de confession,
    planifier ses prochaines échéances sur un cycle personnalisable et visualiser son cheminement spirituel.
  </p>

  <p>
    <a href="https://github.com/CrepinJr/renovo/releases/latest">
      <img src="https://img.shields.io/badge/Télécharger-APK%20Android%20(v2.2.0)-2C3E6B?style=for-the-badge&logo=android&logoColor=white" alt="Télécharger l'APK" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Firebase-Auth%20%26%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Firebase" />
    <img src="https://img.shields.io/badge/Architecture-Offline--First-2E7D5B?style=for-the-badge" alt="Offline-First" />
  </p>
</div>

---

## Aperçu

**Renovo** a été conçue selon la philosophie **Sacred Minimalism** : une interface épurée, silencieuse et sans surcharge cognitive, pensée pour accompagner la régularité de la vie sacramentelle en toute confidentialité.

L'application fonctionne aussi bien **100 % hors-ligne** (stockage local SQLite) qu'en **synchronisation cloud multi-appareils** via Google Sign-In et Cloud Firestore.

---

## Fonctionnalités principales

- **Calendrier & planification personnalisée (v2.2.0) :**
  - Suivi visuel sur une légende claire en une seule ligne : **Effectuée** (Vert Émeraude), **Prévue** (selon votre jour préféré) et **Non effectuée** (bascule automatique après 72h sans confirmation).
  - Actions contextuelles intelligentes selon la date sélectionnée sur le calendrier : **« Marquer effectuée »** (aujourd'hui ou date passée) et **« Planifier »** (aujourd'hui ou date future), avec suppression rapide d'une confession planifiée.
  - Cycle configurable de **1 à 12 semaines**, aligné sur le jour préféré de la semaine (**Lundi à Dimanche**), avec recalcul automatique des échéances futures et notifications locales progressives (`J-7`, `J-3`, `J-24h`, `J+24h`, `J+72h`).
  - Carte de bienvenue dismissible au premier lancement, avec restauration directe des données et réglages depuis le compte cloud.
- **Kit du pénitent & À propos :**
  - Guide en **4 étapes illustrées** (*1. Les conditions pour se confesser*, *2. Préparer sa confession*, *3. Examen de conscience*, *4. Le déroulement de la confession*) chargé dynamiquement depuis un fichier JSON (`assets/data/kit_penitent.json`) et accompagné d'illustrations vectorielles légères (`.svg`).
  - Page **« À propos »** accessible depuis le tiroir latéral pour prendre en main l'application et comprendre les repères du calendrier.
- **Architecture hybride Offline-First & Cloud Sync :**
  - **Mode local :** utilisation immédiate sans création de compte grâce à SQLite.
  - **Sauvegarde Cloud :** connexion en un geste avec Google Sign-In, migration automatique et sans doublon des données locales vers Cloud Firestore, et persistance hors-ligne native.
  - **Déconnexion maîtrisée :** choix explicite entre conserver une copie locale sur l'appareil ou effacer les données locales lors de la déconnexion.
- **Bilan annuel & Partage respectueux de la vie privée :**
  - Sélecteur d'année dynamique avec statistiques consolidées et grille d'activité sur 12 mois.
  - **Export CSV :** téléchargement complet de l'historique annuel au format tableur.
  - **Carte de partage PNG haute résolution :** génération d'une carte visuelle personnalisable avec choix d'un **pseudo** (et masquage de l'adresse e-mail par défaut) prête à être partagée.
- **Thèmes Clair & Sombre :**
  - Palette *Albâtre* (`#FAF8F5`) le jour et *Obsidienne* (`#121316`) la nuit, relevée par l'Indigo liturgique (`#2C3E6B`), l'Or antique (`#C59B27`) et le Vert Émeraude (`#2E7D5B`).

---

## Installation sur Android

1. Rendez-vous sur la page des [**Releases GitHub**](https://github.com/CrepinJr/renovo/releases) ou téléchargez directement l'APK universel de la dernière version :
  - [**Renovo-v2.2.0-universal.apk**](https://github.com/CrepinJr/renovo/releases/download/v2.2.0/Renovo-v2.2.0-universal.apk) *(Android 7.0+ / compatible architectures 32-bit `armeabi-v7a` et 64-bit `arm64-v8a`)*.
2. Ouvrez le fichier `.apk` téléchargé sur votre smartphone Android.
3. Si Android le demande, autorisez l'installation d'applications provenant de cette source, puis finalisez l'installation.

---

## Stack technique & Architecture

- **Framework :** Flutter & Dart
- **Gestion d'état :** Riverpod (`flutter_riverpod`)
- **Persistance locale :** SQLite (`sqflite`)
- **Backend & Synchronisation :** Firebase Authentication (Google Sign-In) & Cloud Firestore (persistance locale activée)
- **Notifications & Médias :** `flutter_local_notifications`, `flutter_svg`
- **Export & Partage :** `share_plus`, `path_provider`, `shared_preferences`, capture `RepaintBoundary` haute densité (`pixelRatio: 3.0`)
- **Typographie :** `Lora` (titres et compteurs) & `Plus Jakarta Sans` (interface et corps de texte)

### Structure du projet

    assets/
    ├── data/               # Contenu éditorial structuré (kit_penitent.json)
    ├── icon/               # Logo et icône adaptative de l'application
    └── illustrations/      # Illustrations vectorielles SVG légères (< 100 Ko)
    lib/
    ├── core/
    │   ├── theme/          # Charte Sacred Minimalism (Clair / Sombre)
    │   └── utils/          # Utilitaires de dates et calcul des cycles
    ├── data/
    │   ├── database/       # Helper SQLite local
    │   ├── models/         # Modèles de données (Confession, KitPenitent)
    │   └── repositories/   # Implémentations Local & Firestore + migration sans doublon
    ├── providers/          # Providers Riverpod (auth, confessions, prédictions, thème)
    ├── screens/            # Écran principal, Kit du pénitent, À propos, Paramètres, Compte
    ├── services/           # Services d'authentification Firebase & notifications locales
    └── widgets/            # Calendrier, carte bilan annuel, modales et exports PNG

---

## Compiler le projet depuis les sources

### Prérequis
- Flutter SDK (`>= 3.x`)
- Android Studio / JDK 17
- Un projet Firebase configuré (si vous souhaitez activer la synchronisation cloud sur votre propre instance)

### Étapes de compilation

1. **Cloner le dépôt :**

       git clone https://github.com/CrepinJr/renovo.git
       cd renovo

2. **Installer les dépendances :**

       flutter pub get

3. **Lancer les vérifications et tests :**

       flutter analyze
       flutter test

4. **Générer l'APK Release universel (`armeabi-v7a` + `arm64-v8a`) :**

       flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols

   *(Pour signer l'APK avec votre propre certificat, créez un fichier `android/key.properties` référençant votre keystore et ajoutez son empreinte SHA-1/SHA-256 dans la console Firebase).*

---

## Sécurité & Confidentialité

- Les données enregistrées en mode local ne quittent jamais l'appareil.
- En mode synchronisé, l'accès à Cloud Firestore est strictement isolé par identifiant utilisateur (`request.auth.uid == userId`) : aucun utilisateur ne peut consulter ni modifier les données d'un autre compte.
- Lors de l'exportation d'un bilan annuel en image, l'adresse e-mail est masquée par défaut et remplacée par un pseudonyme librement configurable.

---

## Versions

- **`v2.2.0`** — Actions contextuelles sur le calendrier (*Marquer effectuée* / *Planifier*), suppression d'une confession planifiée, choix du jour préféré (1 à 12 semaines), écrans **Kit du pénitent** (piloté par JSON + SVG légers) et **À propos**, et APK universel (32-bit & 64-bit).
- **`v2.0.0`** — Synchronisation Cloud Firestore, Google Sign-In, migration locale sans doublon, options de déconnexion, bilan annuel CSV & carte de partage personnalisable.
- **`v1.0.0`** — Version initiale 100 % hors-ligne (SQLite), calendrier interactif et cycle prédictif de 21 jours.

---

## Auteur

Développé par **Crépin Généreux Junior HOUESSOU** ([@CrepinJr](https://github.com/CrepinJr)).