# Larp by Ox V11.3 · Profil Shadow et chargement adaptatif

**[Télécharger le ZIP Windows x64](https://github.com/oxmaka/Larp-by-Ox/releases/download/v11.3.0/Larp-by-Ox-V11.3-Win64.zip)**

Cette version cible d’abord **Shadow PC Power avec une RTX A4500 et 28 Go de RAM**. Les autres utilisateurs de NVIDIA RTX peuvent la tester. Le profil est un point de départ. Le gain en jeu sur Shadow reste à mesurer.

## Installation

1. Quittez le jeu et conservez une copie de vos sauvegardes. Si votre lanceur possède déjà le bouton **Vérifier les mises à jour**, cliquez dessus puis confirmez l’installation. Depuis la V11.2 publique, téléchargez le ZIP ci-dessus et extrayez-le en entier dans un nouveau dossier.
2. Ouvrez **Larp by Ox.exe** et vérifiez le dossier de votre propre jeu. Aucune installation préalable de LARP n’est nécessaire. Les composants manquants sont récupérés au lancement.
3. Dans **Réglages**, cliquez sur **Appliquer le profil Shadow**. Vous pouvez ajuster chaque valeur ensuite. Revenez dans **Jouer**.
4. Cliquez sur **Préparer les shaders** pour une première installation, puis sur **Jouer en ×2**. Le cache de la V11.2 reste utilisable. Gardez-le pour le premier essai.

## Un profil modifiable en un clic

| Réglage | Profil Shadow | Autres choix |
| --- | --- | --- |
| Affichage | 1080p sans bordure | 1440p, mode fenêtré |
| Génération | DLSS ×2 avec compatibilité MFG | ×3 expérimental, compatibilité désactivable |
| Échelle du rendu | 87,5 % | 66,7 %, 77 % ou 100 % |
| Netteté | 20 % | De 0 à 50 % par pas de 10 % |
| Threads de rendu | 4 au maximum | Automatique, plafond de 3 ou 5 |
| Lecture des archives | 4 à 6 selon le retard | 4, 5 ou 6 fixes |
| Cache de décompression | Automatique, jusqu’à 512 Mo | 192, 384, 512 ou 768 Mo |
| Prélecture au démarrage | Automatique, jusqu’à 768 Mo | Désactivée, 256, 512, 768 ou 1 024 Mo |

Les textures restent au niveau complet. Les ombres solaires et le chargement anticipé peuvent être désactivés séparément. Les réglages sont enregistrés automatiquement. **La mesure GPU détaillée réduit les performances** et reste décochée par défaut. Comme Menyoo, elle se réinitialise après une partie.

## Chargement des textures et micro-saccades

- Le moteur utilise quatre lecteurs courants. Un cinquième peut travailler à partir de 64 demandes en attente et 50 ms de retard. Le sixième intervient à partir de 256 demandes et 150 ms. Chacun réévalue le besoin avant sa prochaine tâche.
- Si l’anticipation est active et que la file prend du retard, les données contiguës du même fichier peuvent être regroupées jusqu’à 512 Kio. Les lectures individuelles restent disponibles en cas d’échec.
- Le lanceur borne le cache et la prélecture en fonction de la mémoire libre. Il garde quatre lecteurs avec moins de huit processeurs logiques ou de 16 Go libres.
- Le diagnostic compte les relevés de jeu actif où l’écart entre deux images de base atteint 100 ou 200 ms. Il distingue ces écarts du retard des lectures et des pauses de chargement du monde.

## Autres nouveautés depuis la V11.2 publique

- Bouton de vérification manuelle des mises à jour GitHub, contrôle du ZIP, de la version et des empreintes, sauvegarde de la version précédente avant remplacement.
- Menyoo DX12 4.3.2 de joeplenty, facultatif et réservé au solo. Le téléchargement est proposé à la première activation. **Inser** ouvre le menu. **F9** est réservé aux performances de Larp. La caméra de Menyoo passe par défaut sur **F4** si la touche est libre.
- Le moteur est installé dans un dossier distinct. Le chemin du jeu et les choix d’affichage reconnus sont repris. Les sauvegardes restent partagées.

## Contrôles et retours

Le moteur et le lanceur Windows x64 sont compilés. Neuf tests de lecture et quinze scénarios de lancement simulés ont réussi. L’archive, l’installation de la mise à jour et la restauration après échec simulé ont été vérifiées. La fluidité, la qualité des textures et le fonctionnement complet sous Windows restent à confirmer en jeu.

Les retours **Shadow PC Power** sont prioritaires. Pour comparer, gardez le même trajet et la même qualité pendant plus de trois minutes. Comparez le mode adaptatif à « 6 fixes » en ne changeant que cette option. Après avoir quitté le jeu, cliquez sur **Exporter le diagnostic** et relisez le ZIP avant partage. Gardez vos journaux bruts privés.

Les exécutables ne sont pas signés. Les modules tiers sont facultatifs selon les fonctions choisies. Aucun jeu, journal personnel ni fichier de sauvegarde n’est fourni. [Sources et crédits](https://github.com/oxmaka/Larp-by-Ox/tree/v11.3.0) · [Signaler un problème](https://github.com/oxmaka/Larp-by-Ox/issues/new/choose)
