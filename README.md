# 📚 Read My Book

![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20iPadOS-blue)
![Swift](https://img.shields.io/badge/Swift-5.9-orange)
![SwiftUI](https://img.shields.io/badge/SwiftUI-5.0-purple)
![License](https://img.shields.io/badge/License-MIT-green)

**Read My Book** est une application iOS/iPadOS élégante pour gérer votre bibliothèque personnelle, suivre vos prêts et emprunts de livres.

<p align="center">
  <img src="AppIcon.png" alt="Read My Book Icon" width="200"/>
</p>

---

## ✨ Fonctionnalités

### 📖 Gestion de Bibliothèque
- Cataloguez vos livres avec titre, auteur, résumé, ISBN, année de publication
- Ajoutez des photos de couverture
- Classez par catégories : Roman, SF, Fantasy, Manga, BD, et bien plus
- Suivez l'état de chaque livre (Neuf, Très bon, Bon, Acceptable, Abîmé)

### 🔄 Prêts & Emprunts
- **Prêts** : Suivez les livres que vous avez prêtés
- **Emprunts** : Gardez trace des livres empruntés à d'autres
- Définissez des dates de retour prévisionnelles
- Historique complet des transactions

### 👥 Contacts
- Gérez vos contacts (amis, famille, collègues)
- Coordonnées : téléphone, email, notes
- Visualisez l'historique des prêts par personne

### 📍 Emplacements
- Organisez vos livres par lieu de rangement
- Retrouvez facilement où sont rangés vos livres

### 🤖 Reconnaissance IA (Optionnel)
- Scannez une couverture de livre
- L'IA (Google Gemini) identifie automatiquement le titre, l'auteur et plus
- Nécessite votre propre clé API Gemini

### 📤 Export
- **PDF** : Générez un catalogue de votre bibliothèque avec couvertures
- **JSON** : Exportez toutes vos données pour sauvegarde
- **Import JSON** : Restaurez vos données facilement

---

## 📱 Captures d'écran

| Bibliothèque | Détail Livre | Prêts |
|:---:|:---:|:---:|
| ![Screenshot 1](screenshots/library.png) | ![Screenshot 2](screenshots/book-detail.png) | ![Screenshot 3](screenshots/loans.png) |

---

## 🛠 Technologies

- **SwiftUI** - Interface utilisateur moderne et réactive
- **Swift 5.9** - Langage de programmation
- **Combine** - Programmation réactive
- **Google Gemini API** - Reconnaissance d'images (optionnel)
- **PDFKit** - Génération de PDF

---

## 📋 Prérequis

- iOS 17.0+ / iPadOS 17.0+
- Xcode 15.0+
- Swift 5.9+

---

## 🚀 Installation

### Depuis l'App Store
1. Recherchez "Read My Book" sur l'App Store
2. Téléchargez et installez l'application

### Pour les développeurs
1. Clonez le repository :
   ```bash
   git clone https://github.com/boboul-cloud/read-my-book.git
   ```

2. Ouvrez le projet dans Xcode :
   ```bash
   cd read-my-book
   open PrêtMat.xcodeproj
   ```

3. Sélectionnez votre appareil ou simulateur

4. Lancez l'application (⌘ + R)

---

## ⚙️ Configuration

### Clé API Gemini (Optionnel)

Pour utiliser la reconnaissance automatique de couverture :

1. Obtenez une clé API sur [Google AI Studio](https://makersuite.google.com/app/apikey)
2. Dans l'application, allez dans **Paramètres** > **Clé API Gemini**
3. Entrez votre clé API

---

## 📁 Structure du Projet

```
PrêtMat/
├── Pre_tMatApp.swift          # Point d'entrée de l'application
├── AppDataStore.swift         # Modèles de données et persistance
├── ContentView.swift          # Vue principale
├── UI_MainTabView.swift       # Navigation par onglets
├── UI_ItemScreens.swift       # Vues pour les livres
├── UI_FriendScreens.swift     # Vues pour les contacts
├── UI_PlaceScreens.swift      # Vues pour les emplacements
├── UI_HistoryScreens.swift    # Vues pour l'historique
├── SettingsView.swift         # Paramètres
├── GeminiService.swift        # Service API Gemini
├── ExportImportService.swift  # Export/Import PDF et JSON
└── Assets.xcassets/           # Ressources graphiques
```

---

## 🔒 Confidentialité

Read My Book respecte votre vie privée :

- ✅ **Stockage local** : Toutes vos données restent sur votre appareil
- ✅ **Pas de compte** : Aucune inscription requise
- ✅ **Pas de tracking** : Aucune collecte de données analytics
- ✅ **API optionnelle** : La reconnaissance Gemini est facultative

📄 [Politique de Confidentialité](docs/PRIVACY_POLICY.md)

---

## 📄 Licence

Ce projet est sous licence MIT. Voir le fichier [LICENSE](LICENSE) pour plus de détails.

---

## 🤝 Contribution

Les contributions sont les bienvenues ! 

1. Forkez le projet
2. Créez votre branche (`git checkout -b feature/nouvelle-fonctionnalite`)
3. Committez vos changements (`git commit -m 'Ajout nouvelle fonctionnalité'`)
4. Poussez vers la branche (`git push origin feature/nouvelle-fonctionnalite`)
5. Ouvrez une Pull Request

---

## 📞 Support

Besoin d'aide ?

- 📧 Email : bob.oulhen@gmail.com
- 🐛 [Signaler un bug](https://github.com/boboul-cloud/read-my-book/issues)
- 💡 [Suggérer une fonctionnalité](https://github.com/boboul-cloud/read-my-book/issues)

📄 [Page de Support](docs/SUPPORT.md)

---

## 📝 Changelog

### Version 1.0.0 (Janvier 2026)
- 🎉 Première version publique
- 📚 Gestion complète de bibliothèque
- 🔄 Système de prêts et emprunts
- 👥 Gestion des contacts
- 📍 Gestion des emplacements
- 🤖 Reconnaissance de couverture par IA
- 📤 Export PDF et JSON
- 📥 Import de sauvegarde JSON

---

## ⭐ Remerciements

Merci à tous ceux qui utilisent et soutiennent Read My Book !

---

<p align="center">
  Fait avec ❤️ par Robert Oulhen
</p>
