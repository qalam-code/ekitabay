# eKitabay — rapport d'avancement

*Mis à jour le 4 décembre 2026.*

## État actuel : version 1.0 (stable)

| Module | Contenu |
|---|---|
| Coran | Mushaf de Médine 1441 (images + surlignage des versets), lecture avec traduction (dont le wolof), translittération, récitateurs mp3quran avec minutage, répétition de versets et de plages, tafsir, signets |
| Hadith | Les six livres, le Muwaṭṭaʾ, les 40 de an-Nawawī |
| Invocations | Ḥiṣn al-Muslim avec compteur |
| Mémorisation | Masquage progressif, écoute répétée, récitation vérifiée par IA (Tarteel, hors ligne), groupes de versets, validation à 3 niveaux (seul, +2, +4 versets précédents), validation forcée possible |
| Tajwid | Leçons avec exemples audio (Mishary al-ʿAfāsy, extraits de versets) |
| Usul | Textes fondamentaux de la croyance, arabe / français |
| Fiqh | 10 leçons sur les piliers (attestation, purification, prière, zakat, jeûne, pèlerinage) avec preuves et exercices, bibliothèque IslamHouse |
| Arabe | Alphabet, voyelles, cours de naḥw et ṣarf, Ājurrūmiyya |
| Wird | Pratiques régulières (Coran, mémorisation, hadith, leçon, adhkâr…), jours et heure de rappel, case « fait », série de jours |
| Partage | Texte, image (6 modèles, taille ajustée à la longueur) ou vidéo (image + récitation ou voix de l'utilisateur), signature eKitabay ; bouton Partager dans les notifications du jour |
| Rappels | Notifications locales : adhkâr du matin (6 h 30), verset du jour (8 h), hadith du jour (13 h), adhkâr du soir (17 h 30), heures réglables |

### Dernières corrections (1.0.x)

- Barres de titre lisibles sur fond clair (Invocations, Hadith, Tajwid, Arabe, Mémorisation).
- Répétition audio : le nombre réglé est respecté (Mushaf, traduction, Mémorisation).
- Basmala entendue en début de sourate ; numérotation corrigée quand mp3quran compte à partir de 0 (al-Ḥuṣarī, Al-Fātiḥa).
- Mushaf : page agrandie à la zone de texte, zoom à deux doigts (×3), pleine largeur en paysage, rendu plus net ; pages 1 et 2 agrandies.
- Nouveau : rappels quotidiens et module Wird ; partage en texte, image et vidéo (à tester sur téléphone).
- Audio : correction du décalage du minutage limitée à Al-Fātiḥa (al-Ḥudhayfī, Al-Anfāl sautait le verset 1).

## Améliorations à venir

### Mushaf : lisibilité

- [ ] **Images en plus haute résolution** (1920 px de large, mêmes proportions) pour garder un texte net en zoom et en paysage. Les coordonnées des versets se convertissent par simple multiplication.
- [ ] **Mushaf dessiné avec les polices de la King Fahd** (méthode de quran.com) : texte net à toute taille, même mise en page que le Mushaf de Médine. Solution définitive, chantier important.
- [ ] **Taille réglable du texte arabe** dans la lecture avec traduction.

### Audio : minutage des récitateurs

- [ ] **Vérification automatique du minutage** au téléchargement : comparer la durée de chaque verset à sa longueur (cadres des versets du Mushaf) pour corriger un décalage d'un verset, reconnaître une entrée 0 (basmala ou verset), repérer les versets manquants et les données incohérentes.
- [ ] Script de contrôle à lancer une fois sur le PC : parcourir tous les récitateurs et toutes les sourates de mp3quran et produire un rapport des anomalies.
- Connu : al-Ḥudhayfī, Al-Anfāl : mp3quran ne fournit pas le minutage du verset 75.

### Partage

- [ ] Découper un texte très long en plusieurs images (1/2, 2/2).
- [ ] Vidéo d'une suite de versets ; vidéo sur iPhone (code iOS à écrire).
- [ ] Remplacer le lien provisoire (page GitHub) par le lien du Play Store dans `lib/core/share/share_content.dart`.

### Publication

- [ ] Remplacer l'identifiant `com.example.ekitabay` par l'identifiant définitif (impossible à changer après publication sur le Play Store).
- [ ] Créer la clé de signature (à garder hors du dépôt) et construire l'App Bundle pour le Play Store.

### Contenus à vérifier ou compléter

- [ ] Faire relire les leçons du module Fiqh (`content/fiqh/lessons.json`) par une personne de science.
- [ ] Obtenir l'accord de Drouss pour la traduction wolof (`content/translations/wo.lo.json`, non publiée tant que l'accord n'est pas obtenu). Le verset 20:46 manque dans le PDF source.
- [ ] Trouver des traductions françaises autorisées pour *Uṣūl as-Sunna* et *al-ʿAqīda al-Wāsiṭiyya* (en maintenance).
- [ ] Sources libres pour un module « Paroles des Salaf ».
- [ ] Livre d'Ibn Bāz « Questions/réponses sur la prière » : remplacer les formules d'éloge (m), (h), (g)… écrites dans une police spéciale.

### Mémorisation

- [ ] Suivre la précision de la reconnaissance vocale sur les téléphones modestes ; envisager un modèle plus grand sur les téléphones puissants.
