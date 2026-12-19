# Larp by Ox · V11.3

**Windows x64 · 1080p ou 1440p · NVIDIA RTX · Édition expérimentale**

Larp by Ox est une version de [larp-more-better 0.6.3](Moteur/README.md) adaptée en priorité à **Shadow PC Power**. Le travail porte sur les saccades et les blocages de l’image et du son, en particulier lors des déplacements rapides en ville.

La configuration visée est un Shadow PC Power avec une **RTX A4500 de 20 Go** et **28 Go de RAM**. Les autres utilisateurs de NVIDIA RTX sont invités à tester la build. La compatibilité avec chaque carte, le mode ×3 et les performances sur d’autres PC restent à confirmer.

**[Télécharger la V11.3 pour Windows x64](https://github.com/oxmaka/Larp-by-Ox/releases/download/v11.3.0/Larp-by-Ox-V11.3-Win64.zip)** · [Page de la release](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.3.0) · [Notes de version](docs/RELEASE-V11.3.md) · [Signaler un problème](https://github.com/oxmaka/Larp-by-Ox/issues/new/choose)

> [!IMPORTANT]
> **« Mesure GPU détaillée » réduit les performances.** Elle est décochée par défaut. Activez-la uniquement pour un diagnostic ciblé. Elle se décoche après la partie. L’export du diagnostic ordinaire reste disponible quand elle est désactivée.

![Aperçu du lanceur Larp by Ox V11.3 et des choix de génération DLSS](docs/apercu-lanceur.png)

## Installation

1. Dans **Releases**, ouvrez [Larp by Ox V11.3](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.3.0) et téléchargez **Larp-by-Ox-V11.3-Win64.zip** dans la liste des fichiers. Les archives « Source code » sont destinées au développement.
2. Choisissez **Extraire tout** dans Windows. Utilisez un dossier neuf, séparé du jeu et de l’ancienne version.
3. Lancez **Larp by Ox.exe** et cliquez sur **Parcourir**. Choisissez le dossier contenant `MicrosoftGame.config` et l’exécutable de votre jeu.
4. Dans **Réglages**, cliquez sur **Appliquer le profil Shadow** si vous utilisez Shadow PC Power. Revenez dans **Jouer** puis lancez **Préparer les shaders**. Laissez le lanceur vérifier les composants et terminez l’installation de Microsoft Visual C++ x64 si sa fenêtre s’ouvre. La préparation des pipelines connus peut prendre quelques minutes.
5. Cliquez sur **Jouer en ×2**. De nouvelles zones peuvent encore nécessiter une compilation, notamment lors de la première partie.

Aucune installation préalable de LARP, de Vodka, de Rust ou de Visual Studio n’est nécessaire pour jouer. Aucun jeu, compte ou fichier de sauvegarde n’est fourni. Utilisez votre propre copie du jeu.

### Configuration et téléchargements

- Windows 10 ou 11 x64, DirectX 12, processeur x86-64-v3 avec AVX2, carte NVIDIA RTX avec pilote compatible, .NET Framework 4.7.2 ou ultérieur et Windows PowerShell 5.1.
- Prévoyez environ **380 Mo** de téléchargements si tous les composants manquent, plus Visual C++ si nécessaire. Le cache des shaders grandit au fil des parties.
- Le lanceur Ox est **non signé**. Les fichiers téléchargés sont vérifiés avant utilisation. Les versions, les adresses et les empreintes des modules sont dans le [manifeste](Ox/Programme/Composants.json). Le programme d’installation de Visual C++ est contrôlé séparément.
- La case de compatibilité, cochée au départ, propose le module tiers [MFG Unlocker 1.7.3](https://github.com/dashdogy/MFG-Unlocker/releases/tag/v1.7.3). Le lanceur demande votre accord avant le premier téléchargement. Décochez cette option pour demander uniquement la génération native.

## Choisir son mode

| Mode | Usage |
| --- | --- |
| **DLSS ×2** | Mode conseillé pour commencer. Demande une image supplémentaire par image calculée. |
| **DLSS ×3** | Essai expérimental. Demande deux images supplémentaires. Si la conduite devient moins régulière ou si des dédoublements apparaissent, revenez au ×2. |

Le profil Shadow demande une sortie **1 920 × 1 080 sans bordure**, les textures complètes, le DLSS à 87,5 %, une netteté de 20 %, Reflex et un plafond de 30 images de base par seconde. La génération dépend de la carte, du pilote et des composants. Le bilan ne mesure pas directement le flux vidéo reçu par le client Shadow.

## Réglages de la V11.3

![Onglet Réglages et profil Shadow](docs/apercu-reglages.png)

Le bouton **Appliquer le profil Shadow** rétablit les valeurs conseillées sans modifier le chemin du jeu. Tous les réglages restent modifiables. Le lanceur sauvegarde les préférences dans `Choix-113.txt`. Le mode **Personnalisé** s’affiche dès qu’une valeur du profil change. Menyoo et la mesure GPU détaillée sont temporaires.

- **Rendu**. Choisissez l’échelle DLSS, la netteté et le plafond de threads de rendu. La résolution, le plein écran et la génération d’images sont dans **Jouer**.
- **Archives**. Le mode adaptatif conserve quatre lecteurs et peut en mobiliser deux autres si les données s’accumulent. Les lectures contiguës peuvent atteindre 512 Kio en charge. Des modes fixes permettent de comparer sur le même trajet.
- **Mémoire**. Le lanceur limite le cache de décompression et la prélecture selon la RAM libre au démarrage. Il conserve quatre lecteurs sous huit processeurs logiques ou 16 Go libres.
- **Diagnostic**. Les relevés avec des intervalles de 100 et 200 ms entre images de base sont distingués des pauses de chargement et des temps d’attente des lectures. Les gains sur Shadow restent à mesurer.

## Mise à jour et Menyoo

La V11.2 publique nécessite une extraction manuelle de la V11.3. Si votre lanceur propose déjà **Vérifier les mises à jour**, il peut télécharger la dernière version stable après votre accord. Il contrôle le fichier, conserve la version précédente et relance le programme. Sauvegardez vos données avant une mise à jour. La V11.3 partage le cache de la V11.2 et installe son moteur dans `bin-113`.

[Menyoo DX12 4.3.2](https://github.com/joeplenty/menyoo-dx12/releases/tag/v4.3.2) de joeplenty est facultatif et réservé au solo. Cochez la case pour une seule partie. L’installation nécessite un téléchargement initial d’environ 93 Mo. **Inser** ouvre le menu, **F9** affiche les performances et la caméra de Menyoo utilise **F4** si la touche est libre. Consultez le [guide du lanceur](Ox/Lisez-moi.txt) pour les détails.

## Changements depuis la version 0.6.3

- Préparation ciblée des pipelines lents et maintien en mémoire lorsque la marge disponible le permet.
- Répartition des opérations d’entretien GPU et adaptation des attentes actives à la charge du processeur.
- Regroupement des lectures de fichiers proches, anticipation d’un bloc voisin et renfort temporaire sur les files en retard.
- Ajustements des ombres des personnages, des reflets, des effets volumétriques et de la netteté.
- Lanceur français autonome, vérification des composants et export local d’un diagnostic.

Les [notes historiques](docs/NOTES-V11.md) détaillent la chronologie de la V1 à la V11 et les 31 fichiers du moteur concernés. Les [notes V11.2](docs/RELEASE-V11.2.md) décrivent les changements et les contrôles de cette publication.

## Retours

Les retours **Shadow PC Power** sont prioritaires. Pour comparer les modes, gardez la même sauvegarde et le même trajet. Jouez plus de trois minutes si possible. Après fermeture du jeu, cliquez sur **Exporter le diagnostic**. Indiquez la carte graphique, le pilote, le mode choisi, l’heure et la durée du problème, et précisez si le son s’est figé lui aussi.

**Vérifiez le contenu avant de le publier.** Une issue publique est lisible par tout le monde. Évitez les journaux bruts, les dossiers de jeu et les sauvegardes. Aucun diagnostic n’est envoyé automatiquement.

Le bouton **Dossier local** ouvre `%LOCALAPPDATA%\Larp by Ox\V11`. Les sauvegardes et réglages se trouvent sous `data`. Les anciennes sauvegardes ne sont pas importées automatiquement.

## Sources et crédits

| Dossier | Contenu |
| --- | --- |
| [Moteur](Moteur/) | Sources de la couche de compatibilité et adaptations V11.3 |
| [Ombres](Ombres/) | Shader solaire et script de compilation DXC |
| [Ox/Sources/Lanceur](Ox/Sources/Lanceur/) | Lanceur Windows en C# |
| [Ox/Programme](Ox/Programme/) | Installation, scripts de session, paramètres et diagnostic |
| [Documentation](docs/CONSTRUIRE.md) | Reconstruction sous Windows, tests et provenance |
| [Empreintes](docs/SHA256SUMS.txt) | SHA-256 des fichiers de la distribution |

Merci aux contributeurs de **LARP** et de **larp-more-better**. Le travail sur les masques adapte la [contribution de motixo](https://github.com/skuza-oss/vodka/pull/1850). Le shader solaire et des références de composants proviennent de Vodka 0.7.7. Il s’agit d’une édition communautaire indépendante. Le code LARP et les ajouts Ox sont sous [GPL-3.0-or-later](LICENSE). Les composants tiers restent soumis à leurs [licences respectives](Ox/Sources/Notes.txt).
