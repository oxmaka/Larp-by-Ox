# Construire Larp by Ox depuis les sources

Le téléchargement Windows compilé se trouve dans la section **Releases**. La procédure qui suit est réservée au développement.

## Historique et origine

La base fournie est [larp-more-better 0.6.3](../Moteur/README.md), dont le README mentionne la révision moteur **e605cbd**. Le dépôt ne contient pas l’historique Git antérieur à cet import. Les deux premiers commits isolent la base puis les 31 fichiers ajoutés ou modifiés pour le moteur V11. Le troisième ajoute le lanceur Ox et ses scripts.

La comparaison de référence se trouve dans [modifications.patch](../Ox/Sources/modifications.patch). Le moteur sous [Moteur](../Moteur/) intègre déjà ce correctif. Les notices et licences d’origine sont conservées.

## Compilation Windows

Prérequis de développement

- Git pour Windows et Windows PowerShell 5.1 x64.
- Rust via rustup avec la cible x86_64-pc-windows-msvc. Le [fichier du projet](../Moteur/rust-toolchain.toml) fixe la version de Rust.
- Visual Studio Build Tools avec MSVC x64 et un SDK Windows récent.
- .NET Framework 4.7.2 ou ultérieur avec le compilateur C# du Framework.

Clonez le dépôt dans un chemin court et ouvrez PowerShell depuis sa racine. Les modifications de Moteur et Ox doivent être enregistrées dans Git. Choisissez une destination encore inexistante.

~~~powershell
.\Construire.ps1 -Sortie C:\OxDev
~~~

Le script prend les sources du commit courant, reconstitue le dossier d’entrée puis appelle [Reconstruire.ps1](../Ox/Sources/Reconstruire.ps1) avec l’option du moteur. Il produit le dossier **C:\OxDev\BuildOx\Larp by Ox**. La première compilation peut nécessiter un téléchargement des dépendances Rust. Le moteur cible x86-64-v3. Le script régénère les empreintes des fichiers et compile le lanceur x64. Le nouveau binaire peut différer de la V11 précompilée.

Pour contrôler uniquement la préparation des sources, utilisez un autre dossier.

~~~powershell
.\Construire.ps1 -SourcesSeulement -Sortie C:\OxSources
~~~

Cette commande n’exécute aucun fichier du jeu et n’installe aucun runtime. Elle reconstruit l’archive des sources du moteur à partir des fichiers suivis dans Git. Pour une évolution ultérieure du moteur, actualisez aussi le correctif historique et la documentation.

## Vérification d’une distribution

Comparez le résultat de cette commande aux [empreintes de la V11](SHA256SUMS.txt).

~~~powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\Larp-by-Ox-V11-Win64.zip
~~~

Contrôlez ensuite le lancement sur un profil Windows de test, la récupération des dépendances et la préparation des shaders. Pour comparer le ×2 et le ×3, utilisez la même scène et vérifiez les retours Streamline dans le bilan. Gardez les journaux bruts privés. Les fichiers exécutables, les archives de distribution, les caches et les données de jeu doivent rester hors de Git.
