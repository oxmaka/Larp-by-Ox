# Construire Larp by Ox depuis les sources

Le téléchargement Windows compilé se trouve dans la section **Releases**. La procédure qui suit est réservée au développement.

## Historique et origine

La base fournie est [larp-more-better 0.6.3](../Moteur/README.md), dont le README mentionne la révision moteur **e605cbd**. Le dépôt ne contient pas l’historique Git antérieur à cet import. Les deux premiers commits isolent la base puis les 31 fichiers ajoutés ou modifiés pour le moteur V11. Le troisième ajoute le lanceur Ox et ses scripts.

La comparaison historique entre la base et la V11 se trouve dans [modifications.patch](../Ox/Sources/modifications.patch). Le moteur sous [Moteur](../Moteur/) intègre déjà ce correctif. Les notices et licences d’origine sont conservées. Les [changements de la V11 à la V11.2](https://github.com/oxmaka/Larp-by-Ox/compare/v11.0.0...v11.2.0) sont suivis dans Git. Les sources HLSL et leur script de compilation se trouvent dans [Ombres](../Ombres/). Les références de Vodka et les conditions de compilation figurent dans les [notes techniques](../Ox/Sources/Notes.txt).

La [V11.3](RELEASE-V11.3.md) modifie les files de lecture dans `dstorage.rs` et le regroupement dans `dstorage/batch.rs`. Les tests de ce dernier fichier sont autonomes. Depuis la racine du dépôt, sur un hôte équipé de Rust, on peut lancer le test sans données de jeu.

~~~powershell
$check = Join-Path $env:TEMP 'Ox-lecture.rs'
'#[path="' + ((Resolve-Path .\Moteur\crates\larp-hle\src\modules\dstorage\batch.rs).Path.Replace('\','/')) + '"] mod batch;' | Set-Content -LiteralPath $check -Encoding UTF8
rustc --edition 2024 --test $check -o "$env:TEMP\Ox-lecture.exe"
& "$env:TEMP\Ox-lecture.exe"
~~~

## Compilation Windows

Prérequis de développement

- Git pour Windows et Windows PowerShell 5.1 x64.
- Rust via rustup avec la cible x86_64-pc-windows-msvc. Le [fichier du projet](../Moteur/rust-toolchain.toml) fixe la version de Rust.
- Visual Studio Build Tools avec MSVC x64 et un SDK Windows récent.
- .NET Framework 4.7.2 ou ultérieur avec le compilateur C# du Framework.
- DirectX Shader Compiler (DXC) pour les variantes des ombres. La distribution utilise la version 1.10.2611. Ajoutez `dxc.exe` au PATH ou passez `-DXC C:\Outils\dxc.exe` à la commande ci-dessous.

Clonez le dépôt dans un chemin court et ouvrez PowerShell depuis sa racine. Les modifications de Moteur, Ombres et Ox doivent être enregistrées dans Git. Choisissez une destination encore inexistante.

~~~powershell
.\Construire.ps1 -Sortie C:\OxDev
~~~

Le script prend les sources du commit courant, compile les quatre variantes DXIL avec DXC dans un dossier de travail séparé, puis appelle [Reconstruire.ps1](../Ox/Sources/Reconstruire.ps1) avec l’option du moteur. Il produit le dossier **C:\OxDev\BuildOx\Larp by Ox**. La première compilation peut nécessiter un téléchargement des dépendances Rust. Le moteur cible x86-64-v3. Le script régénère les empreintes des fichiers et compile le lanceur x64. Le nouveau binaire peut différer de la V11.3 précompilée.

Pour contrôler uniquement la préparation des sources, utilisez un autre dossier.

~~~powershell
.\Construire.ps1 -SourcesSeulement -Sortie C:\OxSources
~~~

Cette commande n’exécute aucun fichier du jeu et n’installe aucun runtime. Elle produit `Entree\Ox\Sources\Moteur-113.zip` avec les sources de Moteur et Ombres suivies dans Git, sans nécessiter DXC.

## Vérification d’une distribution

Comparez le résultat de cette commande aux [empreintes de la V11.3](SHA256SUMS.txt).

~~~powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\Larp-by-Ox-V11.3-Win64.zip
~~~

Contrôlez ensuite le lancement sur un profil Windows de test, la récupération des dépendances et la préparation des shaders. Laissez **Mesure GPU détaillée** décochée pour éviter son coût en jeu. Pour comparer le ×2 et le ×3, utilisez la même scène et vérifiez les retours Streamline dans le bilan. Gardez les journaux bruts privés. Les fichiers exécutables, les archives de distribution, les caches et les données de jeu doivent rester hors de Git.
