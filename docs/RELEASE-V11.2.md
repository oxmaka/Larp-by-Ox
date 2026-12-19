## Larp by Ox V11.2 pour Windows x64

**[Télécharger Larp-by-Ox-V11.2-Win64.zip](https://github.com/oxmaka/Larp-by-Ox/releases/download/v11.2.0/Larp-by-Ox-V11.2-Win64.zip)** · [Guide et aperçu du lanceur](https://github.com/oxmaka/Larp-by-Ox/tree/v11.2.0#installation)

Cette édition communautaire cible **Shadow PC Power avec une RTX A4500 de 20 Go et 28 Go de RAM**. Les autres utilisateurs de NVIDIA RTX peuvent l’essayer. La compatibilité et le gain de fluidité dépendent de la configuration.

> [!IMPORTANT]
> **« Mesure GPU détaillée » réduit les performances.** La case est décochée à chaque ouverture du lanceur. Activez-la uniquement pour un diagnostic ciblé, puis décochez-la avant de rejouer. Vous pouvez exporter un diagnostic ordinaire en la laissant désactivée.

### Ce qui change depuis la V11

- **Ombres des personnages et des cheveux.** Sur les GPU Wave32, le moteur traite le cœur de trois calculs de masque par groupes de 32, tout en conservant les échanges finaux sur 64 voies. Cette modification vise à alléger le calcul sans baisser la définition de l’image.
- **Ombres solaires.** Le lanceur permet d’essayer un autre calcul des ombres du soleil par tuiles. L’option est activée par défaut. En cas de défaut visuel, décochez-la. Le travail sur les masques reste actif.
- **Chargement anticipé.** Cette option est activée par défaut. Le lanceur adapte la quantité de données lues à l’avance à la mémoire disponible. Il peut aussi augmenter le nombre de lectures simultanées sur les configurations disposant de ressources suffisantes.
- **Cache séparé.** Le moteur et les caches de la V11.2 utilisent les dossiers `bin-112` et `cache-112`. Le lanceur reprend les catalogues compatibles déjà présents et vérifie les composants avant de les réutiliser. Une recompilation des shaders peut être nécessaire.
- **Diagnostic.** Le bilan indique les options sélectionnées et relève davantage de délais de synchronisation DLSS. La mesure facultative permet de suivre le temps passé sur les masques et les ombres solaires.

La V11.2 publique conserve le moteur de la V11.2 de test. Le profil reste en **1 920 × 1 080**, avec textures complètes, DLSS à 87,5 % et plafond de 30 images de base par seconde. **DLSS ×2 est recommandé** pour commencer. Le ×3 reste expérimental. Ces choix demandent une génération d’images au pilote et ne garantissent pas la cadence affichée.

### Installation et mise à jour

1. Fermez l’ancienne version. Téléchargez **Larp-by-Ox-V11.2-Win64.zip** dans les fichiers de cette publication et extrayez-le entièrement dans un nouveau dossier.
2. Ouvrez **Larp by Ox.exe**. Vérifiez le chemin de votre jeu ou sélectionnez le dossier contenant `MicrosoftGame.config` et son exécutable.
3. Choisissez **DLSS ×2**, cliquez sur **Préparer les shaders** et attendez la fin. Les composants manquants sont téléchargés et vérifiés. Si aucun catalogue n’est encore disponible sur ce PC, des compilations auront aussi lieu en jeu.
4. Cliquez sur **Jouer en ×2**. Le module tiers MFG Unlocker est facultatif. Décochez la case de compatibilité pour essayer le mode natif.

Aucune installation antérieure de LARP n’est nécessaire. Le ZIP contient le moteur et le lanceur Windows x64 non signés, les sources et les licences. Vous devez fournir votre propre jeu. La V11 et la V11.2 partagent leurs sauvegardes et réglages. Sauvegardez vos données avant de changer de version. Les utilisateurs de la V11.2 de test peuvent conserver leur cache.

### Vérifications et retours

Les contrôles ont couvert l’intégrité du ZIP, les quatre variantes du shader solaire et 13 scénarios avec un moteur simulé, dont les modes ×2 et ×3. Ils ne mesurent pas les performances sur votre PC.

Après avoir quitté le jeu, cliquez sur **Exporter le diagnostic**. Pour [signaler un problème](https://github.com/oxmaka/Larp-by-Ox/issues/new/choose), indiquez la carte, le mode DLSS, les options et l’heure du problème. Vérifiez le ZIP avant de le joindre à un message public. Gardez les journaux bruts et les sauvegardes privés.

[Notes techniques et crédits](https://github.com/oxmaka/Larp-by-Ox/blob/v11.2.0/Ox/Sources/Notes.txt) · [Changements depuis la V11](https://github.com/oxmaka/Larp-by-Ox/compare/v11.0.0...v11.2.0) · [Retour à la V11](https://github.com/oxmaka/Larp-by-Ox/releases/tag/v11.0.0)
