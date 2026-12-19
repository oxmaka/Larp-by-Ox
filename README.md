# Larp by Ox · V11.2

**Windows x64 · 1080p · NVIDIA RTX · Édition expérimentale**

Larp by Ox est une version de [larp-more-better 0.6.3](Moteur/README.md) adaptée en priorité à **Shadow PC Power**. Le travail porte sur les saccades et les blocages de l’image et du son, en particulier lors des déplacements rapides en ville.

La configuration visée est un Shadow PC Power avec une **RTX A4500 de 20 Go** et **28 Go de RAM**. Les autres utilisateurs de NVIDIA RTX sont invités à tester la build. La compatibilité avec chaque carte, le mode ×3 et les performances sur d’autres PC restent à confirmer.

**[Télécharger la V11.2 pour Windows x64](https://github.com/oxmaka/Larp-by-Ox/releases/download/v11.2.0/Larp-by-Ox-V11.2-Win64.zip)** · [Page de la release](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.2.0) · [Notes de version](docs/RELEASE-V11.2.md) · [Signaler un problème](https://github.com/oxmaka/Larp-by-Ox/issues/new/choose)

> [!IMPORTANT]
> **« Mesure GPU détaillée » réduit les performances.** Elle est décochée par défaut. Activez-la uniquement pour un diagnostic ciblé, puis décochez-la. L’export du diagnostic ordinaire reste disponible quand elle est désactivée.

![Aperçu du lanceur Larp by Ox V11.2 et des choix de génération DLSS](docs/apercu-lanceur.png)

## Installation

1. Dans **Releases**, ouvrez [Larp by Ox V11.2](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.2.0) et téléchargez **Larp-by-Ox-V11.2-Win64.zip** dans la liste des fichiers. Les archives « Source code » sont destinées au développement.
2. Choisissez **Extraire tout** dans Windows. Utilisez un dossier neuf, séparé du jeu et de l’ancienne version.
3. Lancez **Larp by Ox.exe** et cliquez sur **Parcourir**. Choisissez le dossier contenant `MicrosoftGame.config` et l’exécutable de votre jeu.
4. Choisissez **DLSS ×2** et lancez **Préparer les shaders**. Laissez le lanceur vérifier les composants et terminez l’installation de Microsoft Visual C++ x64 si sa fenêtre s’ouvre. La préparation des pipelines connus peut prendre quelques minutes.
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

La sortie est fixée à **1 920 × 1 080**, avec textures complètes, DLSS à 87,5 %, Reflex demandé et plafond de 30 images de base par seconde. La génération dépend du matériel et du pilote. Un retour positif de Streamline ne garantit pas la cadence reçue à l’écran, notamment en streaming.

## Nouveautés de la V11.2

Le moteur réduit les échanges entre groupes de calcul pour trois masques d’ombres sur les GPU Wave32. Vous pouvez tester chaque option du lanceur séparément.

| Option | Par défaut | Effet |
| --- | --- | --- |
| Ombres solaires | Activée | Utilise une autre méthode de calcul des ombres du soleil. Décochez-la en cas de défaut visuel. |
| Chargement anticipé | Activé | Adapte la lecture à l’avance des données à la mémoire disponible. |
| Mesure GPU détaillée | Désactivée | Chronomètre les calculs graphiques. Cette mesure réduit les performances. |

Le moteur et les caches de la V11.2 sont séparés de ceux de la [V11](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.0.0). Les sauvegardes et les réglages sont partagés. Faites une copie de vos données avant une mise à jour. Si vous avez déjà la V11.2 de test, son cache reste utilisable.

## Changements depuis la version 0.6.3

- Préparation ciblée des pipelines lents et maintien en mémoire lorsque la marge disponible le permet.
- Répartition des opérations d’entretien GPU et adaptation des attentes actives à la charge du processeur.
- Regroupement des lectures de fichiers proches, anticipation d’un bloc voisin et renfort temporaire sur les files en retard.
- Ajustements des ombres des personnages, des reflets, des effets volumétriques et de la netteté.
- Lanceur français autonome, vérification des composants et export local d’un diagnostic.

Les [notes historiques](docs/NOTES-V11.md) détaillent la chronologie de la V1 à la V11 et les 31 fichiers du moteur concernés. Les [notes V11.2](docs/RELEASE-V11.2.md) décrivent les changements et les contrôles de cette publication.

## Retours

Pour comparer les modes, gardez la même sauvegarde et le même trajet. Jouez plus de trois minutes si possible. Après fermeture du jeu, cliquez sur **Exporter le diagnostic**. Indiquez la carte graphique, le pilote, le mode choisi, l’heure et la durée du problème, et précisez si le son s’est figé lui aussi.

**Vérifiez le contenu avant de le publier.** Une issue publique est lisible par tout le monde. Évitez les journaux bruts, les dossiers de jeu et les sauvegardes. Aucun diagnostic n’est envoyé automatiquement.

Le bouton **Dossier local** ouvre `%LOCALAPPDATA%\Larp by Ox\V11`. Les sauvegardes et réglages se trouvent sous `data`. Les anciennes sauvegardes ne sont pas importées automatiquement.

## Sources et crédits

| Dossier | Contenu |
| --- | --- |
| [Moteur](Moteur/) | Sources de la couche de compatibilité et adaptations V11.2 |
| [Ombres](Ombres/) | Shader solaire et script de compilation DXC |
| [Ox/Sources/Lanceur](Ox/Sources/Lanceur/) | Lanceur Windows en C# |
| [Ox/Programme](Ox/Programme/) | Installation, scripts de session, paramètres et diagnostic |
| [Documentation](docs/CONSTRUIRE.md) | Reconstruction sous Windows, tests et provenance |
| [Empreintes](docs/SHA256SUMS.txt) | SHA-256 des fichiers de la distribution |

Merci aux contributeurs de **LARP** et de **larp-more-better**. Le travail sur les masques adapte la [contribution de motixo](https://github.com/skuza-oss/vodka/pull/1850). Le shader solaire et des références de composants proviennent de Vodka 0.7.7. Il s’agit d’une édition communautaire indépendante. Le code LARP et les ajouts Ox sont sous [GPL-3.0-or-later](LICENSE). Les composants tiers restent soumis à leurs [licences respectives](Ox/Sources/Notes.txt).
