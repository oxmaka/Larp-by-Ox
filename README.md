# Larp by Ox v12.0.0

**[Télécharger Larp by Ox v12.0.0 pour Windows x64](https://github.com/oxmaka/Larp-by-Ox/releases/download/v12.0.0/Larp-by-Ox-V12.0.0-Win64.zip)**

> **Sources de la v12** · Ouvrez [Larp-by-Ox-V12.0.0-Sources.zip](./Larp-by-Ox-V12.0.0-Sources.zip) dans cette branche. Les dossiers de la v11.3 sont conservés pour référence. Les instructions de compilation actuelles se trouvent dans « Larp by Ox/Sources/Notes.txt » de l’archive.

## Installation

1. Sauvegardez vos données de jeu. **Depuis la 11.3 ou une ancienne édition PowerShell, téléchargez le ZIP Win64 manuellement et extrayez-le dans un nouveau dossier.** Conservez votre ancienne installation. Ces éditions ne peuvent pas installer la v12 automatiquement.
2. Ouvrez `Larp by Ox.exe` et sélectionnez le dossier de votre jeu Xbox Series (GDK). Le jeu et les mods ne sont pas fournis.
3. Choisissez vos réglages puis cliquez sur **Jouer**. Laissez la première préparation des shaders se terminer.

Windows 10 ou 11 x64, processeur x86-64-v3 et pilote graphique compatible requis. Les exécutables ne sont pas signés. Vérifiez le ZIP avec [SHA256SUMS.txt](https://github.com/oxmaka/Larp-by-Ox/releases/download/v12.0.0/SHA256SUMS.txt).

## Nouveautés

- **Ox Fluidité** conserve les textures complètes, prépare les shaders et laisse au moteur le choix du budget de chargement. Les lectures passent en priorité normale, avec une mémoire de décompression adaptée à la RAM disponible. Aucun fichier du jeu ne change de disque.
- **DLSS ou FSR** dès l’accueil, trois niveaux de textures et 176 réglages accessibles dans le lanceur. F9 affiche les performances et F10 ouvre les réglages en jeu.
- **Mods en un clic** pour 150 entrées du catalogue, avec contrôle des empreintes et restauration des fichiers temporaires à la sortie.
- **Mises à jour** vérifiées au démarrage. Ox demande votre accord avant le téléchargement et l’installation.
- **Bilans facultatifs** désactivés par défaut. Consultez le résumé dans Confidentialité avant de choisir de le partager. Les journaux complets et les sauvegardes restent sur votre PC.

## Vérifications et limites

L’installation et la migration depuis la 11.7.8 ont été testées sur des copies isolées. Le chargement initial du titre et la connexion au service de bilans ont été vérifiés. Les performances en partie dépendent du matériel et de la zone. Aucun débit d’images constant n’est garanti.

Les [sources de la v12](https://github.com/oxmaka/Larp-by-Ox/releases/download/v12.0.0/Larp-by-Ox-V12.0.0-Sources.zip) sont également incluses dans le ZIP Win64. Les instructions de compilation et les licences figurent dans `Sources` et `Programme/bin`.

Merci à l’équipe larp-more-better pour son travail sur le moteur, à CuddlyBlanket pour larp-frontier et à tous les contributeurs crédités dans les sources.
