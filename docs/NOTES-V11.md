# Larp by Ox V11

**Notes de version cumulatives • 18 décembre 2026 • Windows x64 • 1080p**

## Une V11 prête à lancer

Pour la première fois dans la série Shadow, le moteur Windows testé et le lanceur français sont réunis dans un ZIP autonome. Il suffit de fournir son propre jeu. Aucune installation préalable de LARP ou de Vodka, aucune compilation du moteur et aucun outil de développement ne sont nécessaires pour jouer.

### Ce qui change depuis LARP 0.6.3

- **Conduite rapide.** Le moteur regroupe les lectures proches et peut préparer le prochain bloc de décor lorsqu’une file prend du retard.
- **Fluidité.** Il répartit l’entretien graphique, adapte ses attentes à la charge du processeur et prépare en priorité des pipelines associés à des blocages.
- **Image.** Le profil 1080p conserve les textures complètes, traite les points lumineux isolés et ajuste les ombres sur les personnages.
- **Partage.** Le lanceur mémorise le dossier du jeu, vérifie les composants et propose un diagnostic ZIP après chaque essai.

### Première partie

1. Choisissez **Extraire tout** dans Windows. Gardez le dossier extrait à part du jeu.
2. Ouvrez `Larp by Ox.exe`, puis cliquez sur **Parcourir**. Indiquez le dossier contenant `MicrosoftGame.config` et l’exécutable du jeu.
3. Gardez **DLSS ×2** pour le premier essai. La case de compatibilité propose un module tiers facultatif. Décochez-la pour le mode natif.
4. Cliquez sur **Jouer en ×2**. Le bouton **Préparer les shaders** permet aussi de préparer les pipelines connus avant de jouer.

> **Configuration visée.** Windows 10 ou 11 x64, DirectX 12, processeur x86-64-v3 avec AVX2, NVIDIA RTX et pilote compatible, .NET Framework 4.7.2 ou ultérieur et Windows PowerShell 5.1. Une connexion Internet est nécessaire pour récupérer les composants manquants.

## De la V1 à la V11

La base de comparaison est l’archive source `larp-more-better-0.6.3`. Les premières versions utilisaient le lanceur installé. Les essais suivants ont servi à distinguer les interruptions de chargement, la saturation du processeur et les défauts de rendu.

| Version | Travaux et essais | Ce que conserve la V11 |
| --- | --- | --- |
| V1 | Premier profil Shadow A4500. Sortie 1080p, DLSS Équilibré, Reflex, 30 i/s de base et génération coupée. Ajout de deux pipelines lents et d’un contrôle de la RAM. | Préparation ciblée, gestion du cache du pilote et plafond de 30 i/s. |
| V2 | Essai en ville avec distance de détail à 0,75, ombres allégées, relevés asynchrones et budgets mémoire conditionnels. | Budgets mémoire et relevés asynchrones. La distance à 0,75 a été abandonnée. |
| V3 | DLSS Performance. Baisse temporaire de l’éclairage global et local, des miroirs, des ombres locales et des reflets, retrait des ombres longues et limite volumétrique rétablie. | Fin de la réduction globale de qualité. Les réglages de la distribution sont séparés. |
| V4 | Priorités CPU, entretien GPU réparti et suivi du jeu, de l’image et du son. Une horloge indépendante aidait à identifier les blocages. | Suivi intégré et gestion des priorités. L’horloge verte a été retirée du lanceur. |
| V5 | Comparaison FSR ×2, MVFG ×3 et sans génération. Détection du silence, suivi de la caméra et réduction des attentes actives. | Mesures et adaptation CPU. Ces trois profils de comparaison ne sont plus proposés. |
| V6 | Séparation des menus et des attentes de zone. Priorité des lectures en retard, suivi de la décompression et de la présentation. | Gestion des files et diagnostic des pauses. La présentation simple sur caméra fixe concernait FSR et MVFG. |
| V7 | Essai en 1440p avec DLSS Qualité. Prélecture d’archives d’après les sessions précédentes, accès supplémentaires et préparation séparée des pipelines. | Accès concurrents et préparation facultative. Prélecture historique désactivée. |
| V8 | Retour en 1080p avec DLAA. Regroupement des lectures et mesure des attentes entre mises à jour du jeu. | Sortie 1080p, lectures groupées et compteurs de réutilisation. |
| V9 | Essais DLSS ×2 via Streamline et modules utilisés par Vodka. Ajout d’un cinquième fil de lecture en renfort. | Suivi des présentations et renfort conditionnel. Les modules sont désormais récupérés directement. |
| V10 | Comparaison du DLAA et du profil Fluide à 87,5 %. Filtre de luminance, reflets moyens et limite des effets volumétriques. | Profil Fluide, filtre de netteté adapté et réglages ciblés. |
| V11 | Troisième pipeline lent, anticipation du bloc suivant, ombres des personnages et comptage exact des retours triples. | Moteur précompilé, lanceur Ox, choix ×2 ou ×3, installation automatique et diagnostic exportable. |

> **Repère.** Les fonctions DLSS, Reflex, DirectStorage et les caches existaient déjà dans LARP. Les changements Ox portent sur leur utilisation, les mécanismes détaillés ci-après et le lancement de la V11.

## Réduire les blocages du moteur

Un pipeline graphique rassemble les programmes et les réglages nécessaires à un rendu. Même avec ses données sur disque, le pilote peut prendre du temps pour recréer l’objet utilisable par le GPU.

### Préparer les pipelines coûteux

Une session V10 a enregistré **11,41 secondes d’attente** sur le pipeline `b34cfff9…`, déjà présent dans le cache disque. La V11 cherche à le préparer avant que le jeu en ait besoin et indique dans le bilan si l’objet a réellement été créé.

- La liste des pipelines graphiques déjà rencontrés passe de **2 403 à 2 406**. Les trois ajouts commencent par `b4466739`, `ffe3aa17` et `b34cfff9`. Les 283 entrées de la liste des quadrilatères restent inchangées.
- Le profil cible trois shaders de pixels et autorise jusqu’à **96 variantes supplémentaires** pendant le préchargement. Il faut au moins 4 Gio de RAM physique disponible et 4 Gio de marge d’engagement mémoire. Une mesure inconnue bloque cette réservation supplémentaire.
- Quatre fils sont demandés pour préparer les pipelines au lancement et un pour la compilation en cours de jeu. Le moteur privilégie les pipelines déjà dessinés. Les contrôles de validité et les attentes obligatoires restent actifs.
- Le nettoyage courant des pages du cache du pilote est évité ou interrompu dès que la RAM disponible atteint 4 Gio. La récupération de mémoire d’urgence reste indépendante. Le lanceur ne vide pas le cache à chaque partie.

### Répartir le travail sur le processeur

| Situation | Comportement du moteur |
| --- | --- |
| Fil principal identifié | Si Windows lui a attribué la priorité critique 15, le moteur demande 2. La promotion automatique de certains fils de rendu passe de +2 à +1. Le mixeur audio garde sa priorité. |
| CPU saturé | Après deux relevés consécutifs avec images de base, CPU total à 95 % ou plus et LARP à 75 % ou plus, les attentes actives sont plafonnées à 32 tours pour certaines tâches et 128 pour certains verrous. |
| Charge en baisse | Les limites habituelles reviennent après trois relevés sous 90 % de CPU total ou 65 % pour LARP. En l’absence de compteurs ou d’images de base, la réduction s’arrête immédiatement. |
| Entretien du GPU | Cinq groupes de tâches sont espacés d’environ 200 ms. Après une interruption prolongée, le moteur peut les réunir en un passage. Les contrôles de fin de travail du GPU sont préservés. |

> **À prévoir.** La préparation peut allonger le démarrage. Une zone inédite ou un pilote récent peut encore nécessiter des compilations pendant la partie. Les 11,41 secondes correspondent à un incident V10. Le gain en V11 reste à mesurer.

## Charger le décor en conduite rapide

Lorsque la voiture traverse plusieurs quartiers, le jeu peut demander de nombreuses petites portions d’une même archive. La V11 cherche à éviter les lectures répétées et à utiliser le temps d’attente pour préparer des données déjà demandées.

### Une file de lecture qui s’adapte à la charge

1. **Traiter les retards.** Les accès parallèles ne demandent plus une priorité basse à Windows. Après 8 ms d’attente ou pendant un chargement de zone, une tâche normalement moins prioritaire peut revenir à la priorité normale. Cette préférence dure 125 ms pour le lot.
2. **Regrouper les demandes.** Le moteur examine jusqu’à 48 demandes suivantes du même fichier et de la même file. Il respecte la prochaine barrière de fin de lecture. Un bloc couvre au maximum 256 Kio et les blocs partagés occupent au total jusqu’à 16 Mio.
3. **Réutiliser les données.** Chaque demande récupère sa plage exacte dans le bloc commun, y compris pour le cache de décompression zlib. Une lecture incomplète ou une allocation impossible déclenche une lecture individuelle. Les destinations et statuts restent séparés.
4. **Anticiper le bloc suivant.** Si au moins 64 lectures restent en file et qu’une demande a attendu 50 ms, un fil qui allait patienter peut lire un groupe voisin déjà soumis. Ce mécanisme reste dans la même archive, sans franchir la barrière suivante.
5. **Mobiliser un renfort.** Avec quatre fils de lecture actifs, un cinquième peut aider si 64 lectures sont en attente, si la plus ancienne a attendu au moins 50 ms et si une réutilisation de bloc a pris au moins 4 ms dans les 250 dernières millisecondes.

### Adapter les accès et la mémoire à la machine

| Ressource | Politique de la V11 |
| --- | --- |
| Stockage virtuel ou inconnu | Jusqu’à trois accès auxiliaires par archive en cas de concurrence avec les lectures groupées. Un refus de réouverture laisse l’accès principal disponible. |
| Disque avec temps de recherche | Un accès auxiliaire au maximum. Sur un volume sans pénalité signalée, le mécanisme parallèle habituel de LARP est conservé. |
| Au moins 18 Gio de RAM libre avant lancement | Le profil demande 384 Mio pour le cache de décompression et 64 Mio pour les données DirectStorage en transit. En dessous du seuil ou si la mesure échoue, les budgets du lanceur restent en place. |

> **Deux opérations distinctes.** La prélecture historique de la V7, qui apprenait les blocs fréquents pour le démarrage suivant, reste désactivée. L’anticipation de la V11 intervient pendant la partie sur des lectures déjà demandées. Le jeu reste libre d’attendre la fin d’un chargement.

## Image et génération DLSS

Pour un écran Full HD, le profil Fluide demande au moteur de calculer la scène à 87,5 % de la définition de sortie sur chaque axe. Après l’alignement du moteur, le rendu attendu est de **1 680 × 944** avant reconstruction DLSS en **1 920 × 1 080**.

### Quel mode choisir ?

| Mode | Images demandées | Avec 20 i/s de base | Conseil |
| --- | --- | --- | --- |
| DLSS ×2 | Une image générée par image de base | Jusqu’à 40 i/s théoriques | Premier essai recommandé, en particulier en ville. |
| DLSS ×3 | Deux images générées par image de base | Jusqu’à 60 i/s théoriques | Expérimental. Revenez au ×2 si la conduite devient moins régulière. |

Le plafond demandé est de **30 images de base par seconde**. Les exemples supposent une cadence de base inchangée et toutes les images générées avec succès. Une baisse des images de base, la latence des commandes ou un blocage du moteur peuvent rester perceptibles.

### Compatibilité NVIDIA

La génération passe par Streamline. La case de compatibilité V11 est cochée au premier lancement. Elle propose **MFG Unlocker 1.7.3**, un module tiers de dashdogy. Le lanceur demande un accord avant le premier téléchargement de ce module. Décochez la case pour demander le fonctionnement natif. Le matériel et le pilote déterminent les possibilités réelles.

### Traitement de l’image

- **Détail.** Textures complètes, netteté à 0,2, Reflex demandé et flou de mouvement désactivé. Les reflets passent au niveau moyen et les effets volumétriques retrouvent leur limite de résolution habituelle.
- **Éclairage.** Dans le traitement HDR de netteté NVIDIA, un filtre compare la luminance de chaque point à celle de ses huit voisins. Il réduit l’accentuation des points isolés sans ajouter de seconde passe. Si la variante ne compile pas, le moteur réessaie avec le filtre NVIDIA d’origine.
- **Personnages.** Les ombres directionnelles en espace écran sont réglées sur 0, les ombres douces sur bas et les ombres RT du soleil limitées à bas. Le jeu reprend la main sur les ombres des cheveux. Ces réglages visent les carrés visibles sur la peau et les vêtements.

> **Limites visuelles.** Les ombres peuvent paraître plus dures, les cheveux plus clairs à contre-jour et certains petits reflets moins visibles. Le filtre intervient avant la génération d’images et la compression vidéo. Des dédoublements ou des artefacts peuvent donc encore apparaître.

## Installer la distribution autonome

Le lanceur français rassemble le choix du jeu, le mode DLSS, la préparation des shaders et l’export du diagnostic. Le dossier peut être sélectionné, collé ou déposé dans le champ. Les choix sont conservés pour le compte Windows courant.

### Composants récupérés à la demande

| Composant | Version | Utilisation |
| --- | --- | --- |
| Microsoft DirectX 12 Agility SDK | 1.620.2 | Composant Direct3D 12 du moteur. |
| SDL3 | 3.4.20 | Fenêtre, entrées et fonctions multimédias. |
| NVIDIA DLSS | 310.9.16 | Reconstruction de l’image. |
| NVIDIA Streamline | 2.14.16 | Génération d’images et Reflex pendant le jeu. |
| MFG Unlocker | 1.7.3 | Compatibilité facultative, avec accord du joueur. |
| Microsoft Visual C++ x64 | v14.50 ou ultérieure | Installation Microsoft si les bibliothèques nécessaires manquent ou sont trop anciennes. |

Comptez environ **380 Mo** si tous les modules sont absents, plus Visual C++ si nécessaire. Si une fenêtre Microsoft apparaît, terminez l’installation et redémarrez Windows si demandé. La préparation seule ne télécharge ni Streamline ni MFG Unlocker.

### Contrôles et réparation

- Le lanceur vérifie les 16 fichiers de `Programme` par SHA-256. Le moteur est contrôlé à nouveau lors de sa copie locale. Une copie altérée dans le ZIP extrait nécessite une nouvelle extraction.
- Les modules manquants ou dont l’empreinte diffère sont récupérés en HTTPS, avec jusqu’à trois tentatives. Chaque fichier est contrôlé avant remplacement. Les fichiers conformes sont réutilisés.
- Windows vérifie aussi la signature des nouvelles DLL Microsoft et NVIDIA. Le programme d’installation de Visual C++ utilise le lien actualisé de Microsoft et fait l’objet d’un contrôle de signature et de produit. **Le lanceur Ox lui-même est non signé.**

### Reprendre une installation existante

Extrayez la V11 dans un nouveau dossier. Les anciennes sauvegardes ne sont pas importées automatiquement. Conservez votre ancien dossier de données. Le cache partagé `%LOCALAPPDATA%\larp-epoch3-frontier\cache-v06` peut être réutilisé. Un cache local prend le relais si nécessaire.

> **Pour partager la version**, transmettez le ZIP original. Chaque joueur fournit son jeu et crée ses propres données. Les réglages personnels, sauvegardes, caches et journaux de vos parties restent sur votre PC.

## Signaler un problème à Ox

Après la fermeture du jeu, attendez le bilan puis choisissez **Exporter le diagnostic**. Le lanceur copie le dernier ZIP vers l’emplacement choisi. Vous pouvez l’ouvrir avant de le transmettre. Aucun diagnostic n’est envoyé automatiquement.

### Ce que contient le bilan

- `Session.txt` indique le mode demandé, la compatibilité MFG, l’étape atteinte, le code de sortie et les informations matérielles disponibles. Il regroupe aussi les alertes par catégorie ou code.
- `Bilan.txt`, lorsqu’il est disponible, distingue simulation, images de base, présentation, cadence audio, silence, activité de la caméra, menus et attentes de zone. Il détaille les lectures, la décompression, les retards en file et les pipelines lents.
- Les retours Streamline valides sont comptés séparément des appels de présentation du moteur. Le bilan distingue les retours doubles des retours triples exacts. Un résultat positif confirme une observation ponctuelle. La cadence reçue à l’écran, notamment sur Shadow, reste inconnue.

### Comparer deux sessions

Repartez de la même sauvegarde et effectuez le même trajet en ville dans les deux modes. Attendez la fin des trois premières minutes avant la portion à comparer. Les moyennes en jeu actif écartent les menus, les pauses, les états inconnus et les fenêtres de suivi de plus de 1,5 s. Notez l’heure, le lieu, la durée et si le son s’est arrêté avec l’image.

| Symptôme | Action conseillée |
| --- | --- |
| Dossier du jeu refusé | Vérifiez la présence du manifeste et de l’exécutable correspondant. Sans manifeste, le lanceur peut reconnaître un seul exécutable admissible. |
| Textures lentes au premier trajet | Laissez la préparation finir et refaites le même trajet avant d’effacer quoi que ce soit. La préparation concerne les pipelines connus. |
| ×3 non confirmé ou voiture dédoublée | Revenez au ×2 et comparez la même scène. Indiquez si la compatibilité MFG était cochée. |
| Image et son figés | Signalez les pauses volontaires et les ouvertures de carte. Joignez le diagnostic, même si la moyenne d’images par seconde paraît correcte. |

### Où trouver ses données ?

Le bouton **Dossier local** ouvre `%LOCALAPPDATA%\Larp by Ox\V11`. Le dossier `data` contient les sauvegardes et réglages, `bin` les composants, `Diagnostics` les ZIP et `logs` les journaux bruts. Le ZIP exporté exclut les journaux bruts, les sauvegardes et le chemin du jeu.

> **État des essais.** Le moteur V11 a été essayé en jeu sur Shadow Power avec une RTX A4500 et 28 Go de RAM. Les téléchargements ont été vérifiés séparément. La première installation sur profil vide a été simulée. La validation complète sur une installation Windows vierge reste à faire.

## Du lanceur d’origine à l’édition Ox

La V11 distribuée remplace le parcours d’installation des versions de test. L’interface française prépare les données de l’utilisateur, puis appelle le script de lancement de LARP 0.6.3 avec le profil de la session.

### Changements du premier lancement

- **Sélection du jeu.** Le lanceur lit le manifeste sans autoriser de références XML externes. Il recherche un exécutable dans le dossier choisi et vérifie les premiers octets du fichier. Il écarte les installateurs et les exécutables du lanceur. Cette vérification ne garantit pas la compatibilité de chaque jeu.
- **Session isolée.** Le lanceur écarte les variables `LARP_` héritées du processus parent puis applique le profil avec un fichier temporaire. Il demande au script d’origine de ne pas sélectionner automatiquement un autre préréglage matériel.
- **Installation locale.** Le lanceur crée une copie du moteur et de ses scripts dans le profil Windows. Il initialise les options et les commandes si elles sont absentes. Le chargement automatique des mods génériques est désactivé. L’option MFG est gérée séparément. La session laisse le réglage Xbox Game Bar inchangé.
- **Suivi du démarrage.** La fenêtre affiche la vérification des fichiers, le volume téléchargé, la préparation des pipelines et l’état du jeu. En cas d’échec, le message peut signaler une DLL manquante, une instruction CPU non prise en charge ou un code de sortie du moteur.

### Fonctions des prototypes et choix de publication

- **V1 à V4.** Les scripts d’origine permettaient de lancer un profil seul ou de compiler une copie locale du moteur. La V3 sauvegardait les réglages avant d’en modifier temporairement sept. La distribution crée ses propres données dès le premier lancement.
- **V5 à V8.** Les raccourcis de comparaison, l’horloge externe et les relevés détaillés ont servi à caractériser les blocages. La prélecture de la V7 pouvait mémoriser jusqu’à 8 192 blocs et consacrer 40 secondes aux lectures au démarrage. Son budget est à zéro dans la V11.
- **V9 à V11.** Les essais utilisaient les modules d’une installation Vodka ou d’une version Shadow précédente. Le lanceur public récupère chaque dépendance depuis sa source. Le profil de mesure GPU, les variantes de cheveux et le lancement sans génération restent hors du menu principal.

> **Portée du portage.** Les optimisations Shadow du moteur visent Windows natif. Elles ne modifient ni l’affinité globale du processeur, ni les pilotes, ni les priorités audio du système. La V11 ne requiert aucun changement de BIOS. Les profils ×2 et ×3 emploient tous deux le générateur DLSS.

## Inventaire du moteur, partie 1

La comparaison fichier par fichier entre le projet 0.6.3 fourni et les sources de `Moteur-V11.zip` donne **1 015 fichiers d’origine, 24 modifiés, 7 ajoutés et aucun supprimé**. Le correctif comprend 2 685 lignes ajoutées et 81 retirées, tests et commentaires compris. Les fichiers du nouveau lanceur sont comptés séparément.

| Fichier source | État | Objet du changement |
| --- | --- | --- |
| `apps/larp/src/hooks.rs` | Modifié | Limite deux boucles d’attente sous charge et relève à chaque mise à jour les états du jeu, du menu et du chargement. |
| `apps/larp/src/run.rs` | Modifié | Initialise le suivi de session et appelle la prélecture optionnelle à l’exécution du jeu. |
| `crates/larp-core/src/lib.rs` | Modifié | Expose le module Shadow au reste du moteur. |
| `crates/larp-core/src/shadow_pc.rs` | Ajout | Gère les priorités, la pression CPU et les relevés périodiques de simulation, image, caméra et son. |
| `crates/larp-core/src/shadow_pc/preheat.rs` | Ajout | Indexe les blocs fréquents ou lents et permet une relecture limitée au démarrage. Fonction inactive dans le profil fourni. |
| `crates/larp-core/src/shadow_pc/stream.rs` | Ajout | Classe les pauses, mesure les files, suit les blocs anticipés, commande le renfort et distingue les présentations Streamline. |
| `crates/larp-game/src/seed_pipelines.rs` | Modifié | Vérifie par test la présence des trois nouvelles clés et les tailles des listes de pipelines. |
| `crates/larp-game/src/seed_pipelines/drawn-b99f876b74d4a77f.txt` | Modifié | Ajoute les trois clés graphiques aux entrées à préparer lorsqu’une recette est disponible. |
| `crates/larp-game/src/settings.rs` | Modifié | Expose quatre réglages au profil de session. Ils contrôlent le flou, les reflets, les ombres directionnelles à l’écran et les effets volumétriques. |
| `crates/larp-gpu/src/dlssfg.rs` | Modifié | Suit les images générées et la caméra. Pour FSR et MVFG, permet la présentation simple en attente de zone si deux vues sont identiques. |
| `crates/larp-gpu/src/drivercache.rs` | Modifié | Conditionne la réduction des pages mémoire du cache du pilote à la RAM disponible. |
| `crates/larp-gpu/src/host.rs` | Modifié | Répartit les tâches de nettoyage GPU et horodate les étapes de présentation. |
| `crates/larp-gpu/src/host/maintenance.rs` | Ajout | Planifie cinq groupes de maintenance et regroupe le travail en retard après une longue interruption. |
| `crates/larp-gpu/src/lib.rs` | Modifié | Enregistre le module de préparation ciblée des pipelines. |
| `crates/larp-gpu/src/pager.rs` | Modifié | Lit les motifs de pause sans intervenir sur la reprise du jeu et distingue les refus liés au budget ou à l’espace disponible. |
| `crates/larp-gpu/src/pipeline/make.rs` | Modifié | Prépare les variantes ciblées et journalise l’état de résidence, les attentes bloquantes, le délai de grâce et les restaurations depuis le disque. |

### Interpréter le préchargement

Pour le pipeline ciblé `b34cfff9`, l’association de `live` et d’un préchargement à `true` indique que l’objet a été créé et retenu à l’avance. `deferred` signale un report, `failed` un échec et `?` une information indisponible.

## Inventaire du moteur, partie 2

Cette seconde partie couvre le filtre de netteté, le suivi de la génération d’images et la couche qui adapte les appels du jeu à Windows. Les chemins sont relatifs au dossier `Moteur` de l’archive source.

| Fichier source | État | Objet du changement |
| --- | --- | --- |
| `crates/larp-gpu/src/shadow_grain.hlsli` | Ajout | Calcule une correction de luminance bornée à partir des huit pixels voisins, en tenant compte des zones sombres. |
| `crates/larp-gpu/src/sharpen.rs` | Modifié | Intègre le filtre à la passe HDR de netteté NVIDIA et revient au traitement habituel en cas d’échec de compilation. |
| `crates/larp-gpu/src/slfg.rs` | Modifié | Réutilise la requête Streamline existante. Les codes d’erreur, états anormaux et alertes de mémoire sont séparés des retours valides. |
| `crates/larp-gpu/src/warm_policy.rs` | Ajout | Valide les identifiants de shaders et les seuils mémoire. Borne les réservations concurrentes et teste les cas limites. |
| `crates/larp-hle/src/joinwake.rs` | Modifié | Applique le plafond de priorité au fil principal identifié lors de l’entrée dans le monde, hors mode de simple observation. |
| `crates/larp-hle/src/mapmouse.rs` | Modifié | Signale une mise à jour récente de la carte, sans parcourir les objets de l’interface depuis un autre fil. |
| `crates/larp-hle/src/modules/audio/spatial.rs` | Modifié | Distingue l’activité de la sortie spatiale des tampons PCM silencieux. Le suivi ne conserve aucun enregistrement sonore. |
| `crates/larp-hle/src/modules/dstorage.rs` | Modifié | Gère les accès parallèles, les priorités, les groupes, le fil de renfort et l’anticipation avant les barrières de fin de lecture. |
| `crates/larp-hle/src/modules/dstorage/batch.rs` | Ajout | Fusionne les plages proches en blocs partagés, limite la mémoire utilisée et autorise la lecture d’un groupe voisin sans enchaînement récursif. |
| `crates/larp-hle/src/modules/dstorage/inflate_cache.rs` | Modifié | Permet au cache de décompression de lire les octets compressés dans un bloc partagé. |
| `crates/larp-hle/src/modules/dstorage/stats.rs` | Modifié | Horodate les lots en mode de suivi pour mesurer leur attente dans la version distribuée. |
| `crates/larp-hle/src/modules/placement.rs` | Modifié | Adapte la promotion de priorité des fils qui enregistrent les commandes de rendu. |
| `crates/larp-hle/src/modules/waits.rs` | Modifié | Relève les deux points de synchronisation de la cadence audio, même si les lectures de voix sont absentes. |
| `crates/larp-hle/src/mousehook.rs` | Modifié | Détecte les menus du jeu, les pauses, la carte et les réglages de LARP. Un état illisible reste indéterminé. |
| `crates/larp-hle/src/settings.rs` | Modifié | Décode et borne les nouvelles valeurs du profil. Les tests couvrent notamment les valeurs hors plage, le flou et la qualité des ombres. |

### Où s’arrête le suivi ?

Le signal d’attente de zone expire après 250 ms sans nouvelle mesure. Pour estimer les durées, le moteur écarte les intervalles entre mises à jour dépassant 500 ms. Une longue interruption peut donc échapper à cet indicateur. Une caméra fixe et un tampon silencieux peuvent aussi correspondre à un menu ou à une pause volontaire.

> **Pour les développeurs.** Le fichier `modifications.patch` dans `Sources/Moteur-V11.zip` contient le détail ligne par ligne du moteur. Les modifications sont déjà appliquées. Le script `Sources/Reconstruire.ps1` crée une copie séparée, avec l’option `-AvecMoteur` pour recompiler aussi le moteur Rust.

## Profil technique de la V11

Voici les 66 entrées de `Programme/V11.ini` avant les ajustements de session. Le lanceur contrôle l’empreinte des fichiers distribués. Ces valeurs servent à documenter la version publiée. Une modification manuelle des fichiers protégés empêche leur validation.

```ini
LARP_RESOLUTION=1920x1080
LARP_UPSCALER=dlss
LARP_UPSCALER_SCALE=0.875
LARP_TEXTURE_DETAIL=full
LARP_SHARPENING=0.2
LARP_SHADOW_MOTION_BLUR=off
LARP_FRAME_GENERATION=2x
LARP_FRAME_GENERATOR=dlss
LARP_FG_BACKEND=streamline
LARP_REFLEX=on
LARP_FRAME_RATE=30
LARP_FRAME_PACING=cap
LARP_FRAME_PACING_FPS=auto
LARP_CARD_BUDGET_PERCENT=85
LARP_CVV=0
LARP_REBAR_FED_HEAP=0
LARP_PRELOAD_THREADS=4
LARP_IN_PLAY_WORKERS=1
LARP_PREWARM_TIER=full
LARP_PIPELINE_WAIT=1
LARP_PIPELINE_WAIT_MS=1
LARP_SEED_PIPELINES=1
LARP_KEEP_DRAWN_PIPELINES=1
LARP_KEEP_GRAPHICS_PIPELINES=0
LARP_KEEP_LASTING_PIPELINES=0
LARP_CULL_FIRST=1
LARP_SHADOW_WAIT=1
LARP_PIPELINE_DEMAND_ONLY=0
LARP_DXCACHE_WS_TRIM=once
LARP_DXCACHE_MIN_FREE_MB=4096
LARP_PSO_WARM_PIXELS=b7cfd8dda91ebb6b,9727fc3c51b2f11c,945d4e0d52b0ec13
LARP_ASYNC_METER=1
LARP_AUDIO_TELEMETRY=1
LARP_SHADOW_PC=1
LARP_SHADOW_WATCH=1
LARP_FLIGHT_RECORDER=0
LARP_CARD_CLOCK=0
LARP_SHADOW_ADAPT=1
LARP_FRAME_WARP=off
LARP_FRAME_CAP=off
LARP_FG_HUDLESS=1
LARP_FG_PACE_MADE=1
LARP_FG_TARGET=off
LARP_FG_MIN_FPS=off
LARP_AUDIO_SPATIAL_PCM=0
LARP_SHADOW_STREAM=1
LARP_DSTORAGE_LOW_IO_PRIO=0
LARP_SHADOW_READ_PAIR=1
LARP_SHADOW_PREHEAT_MB=0
LARP_SHADOW_BATCH=1
LARP_DSTORAGE_WORKERS=4
LARP_PRELOAD=0
LARP_SHADOW_RELIEF=1
LARP_MFG_UNLOCKER=0
LARP_SHADOW_REFLECTIONS=medium
LARP_SHADOW_UNCLAMPED=off
LARP_SHADOW_GRAIN=1
LARP_CARD_TIMES=0
LARP_SHADOW_SCREEN=0
LARP_SOFT_SHADOWS_LOW=1
LARP_RT_SUN_ABOVE_LOW=0
LARP_RT_LOCAL_SHADOWS_ABOVE_RETAIL=0
LARP_HAIR_TILE_SHADOWS=off
LARP_SHADOW_AHEAD=1
LARP_NO_MODS=1
LARP_GAMEBAR=0
```

### Valeurs appliquées pendant la session

- **Jeu.** Le lanceur sélectionne `2x` ou `3x`, active les mesures PCM, indique les dossiers DLSS et Streamline et applique l’option MFG choisie. Le chemin du module tiers est fourni uniquement lorsque la compatibilité est activée.
- **Préparation.** La génération est coupée, le mode de chargement `ngx` est sélectionné et la lecture par accès jumelés est coupée. Le moteur reçoit `LARP_PRELOAD=1` et `LARP_PRELOAD_FLUSH_S=180`. Le bilan vérifie la fin de la passe et l’écriture du cache.
- **Mémoire et processeur.** Les seuils de RAM conditionnent les deux budgets décrits dans la section sur le décor. Le moteur embarqué cible `x86-64-v3`. Le profil désactive les chemins CVV et ReBAR de LARP. Aucun réglage du BIOS n’est demandé.

## Réglages initiaux et distribution

`Programme/Reglages.ini` initialise le fichier de réglages du jeu uniquement s’il est absent. Les choix imposés pour la session peuvent primer sur ces valeurs. Les autres réglages peuvent évoluer dans le menu du jeu.

```ini
; Larp by Ox V11 - image initiale, ajustable depuis F10.
resolution = 1920x1080
frame_rate = 30
upscaler = dlss
upscaler_mode = 0.875
upscaler_sharpening = 0.2
reflex = on
texture_detail = full
texture_bias = auto
motion_blur = off
scaling_mode = 1/1
desired_fps = 30
directional_shadow_quality = high
global_illumination_quality = high
lighting_quality = high
local_shadow_quality = high
mirror_quality = high
particle_quality = high
reflection_quality = medium
subsurface_scatter_quality = high
tessellation = high
texture_quality = high
volumetrics_quality = medium
water_quality = high
async_compute_enabled = off
damage_models_enabled = on
decal_quality = high
decoration_resolution_shift = 0
deepsurface_quality = high
directional_screen_space_shadow_quality = 0
fur_display_quality = high
hair_gpu_memory_budget = high
hair_simulation_quality = high
texture_streaming_quality = medium
ped_max_texture_quality = high
ped_prop_max_texture_quality = high
pom_quality = high
rt_directional_shadows = low
rt_lod_light_shadows = off
rt_dynamic_shadows = off
shadow_alpha_shadow_quality = high
shadow_alpha_tinted_shadows = on
shadow_grass_shadows = high
shadow_long_shadows = on
shadow_particle_shadows = on
shadow_soft_shadows = low
tree_tessellation_enabled = off
vehicle_max_texture_quality = ultra
vehicle_hd_count = 2
volumetrics_lighting_quality = medium
volumetrics_raymarch_resolution_unclamped = off
water_lighting_quality = high
water_simulation_quality = high
water_surface_wave_sim_quality = high
weapon_max_texture_quality = medium
map_msaa = on
vrs_enabled = off
timecycle_quality = medium
```

### Fichiers propres à l’édition Ox

- **Lanceur C#** — `Ox.cs`, `Skin.cs` et `Integrity.cs` gèrent la fenêtre, les choix, la progression, les contrôles d’intégrité et l’export. Le lanceur empêche deux sessions simultanées et se réduit si on le ferme pendant une partie.
- **Installation et session** — `Installation.ps1`, `Composants.json` et `Session.ps1` gèrent les téléchargements, le contrôle du dossier du jeu et les réglages temporaires. `Diagnostic.ps1` et `Bilan.ps1` créent le ZIP de compte rendu.
- **Éléments d’origine** — Les scripts `launch.ps1`, `setup.ps1`, `gamesettings.ps1` et `tracks.ps1`, le modèle de réglages, les options, les commandes et la table des shaders sont identiques à ceux de la base 0.6.3.

### Références et intégrité

Le moteur et les ajouts Ox sont fournis sous GPL-3.0-or-later. Les composants tiers conservent leurs licences. Le dossier `Sources` contient les notices, les sources et les empreintes des fichiers. Les liens suivants documentent les composants utilisés.

[NVIDIA DLSS](https://www.nvidia.com/fr-fr/geforce/technologies/dlss/) · [Streamline](https://github.com/NVIDIA-RTX/Streamline/tree/v2.14.16) · [MFG Unlocker](https://github.com/dashdogy/MFG-Unlocker/releases/tag/v1.7.3) · [Visual C++](https://learn.microsoft.com/fr-fr/cpp/windows/latest-supported-vc-redist) · [Agility SDK](https://www.nuget.org/packages/Microsoft.Direct3D.D3D12/1.620.2) · [SDL3](https://github.com/libsdl-org/SDL/releases/tag/release-3.4.20)

**SHA-256 de l’archive `Larp-by-Ox-V11-Win64.zip`**

`a102cf82459ee7523d460a991d6cae470028d21f3caef688213f51ba16796003`
