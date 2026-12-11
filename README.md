# touchbar

Petit outil en ligne de commande pour afficher ses propres messages sur la **Touch Bar** du MacBook Pro.

Le message prend toute la Touch Bar, **quelle que soit l'application au premier plan**. S'il est trop long pour tenir, il défile automatiquement.

```bash
touchbar "Bonjour !"
```

---

## Sommaire

- [Prérequis](#prérequis)
- [Installation](#installation)
- [Utilisation](#utilisation)
- [Options](#options)
- [Fermer le message](#fermer-le-message)
- [Exemples pratiques](#exemples-pratiques)
- [Codes de sortie](#codes-de-sortie)
- [Fonctionnement](#fonctionnement)
- [Limites connues](#limites-connues)
- [Dépannage](#dépannage)
- [Désinstallation](#désinstallation)

---

## Prérequis

- Un **MacBook Pro équipé d'une Touch Bar** (modèles 2016 à 2022). Testé sur un MacBook Pro 13" M1 (2020), `MacBookPro17,1`.
- Les **Command Line Tools** d'Xcode, pour compiler. Si ce n'est pas déjà fait :
  ```bash
  xcode-select --install
  ```

## Installation

Le code source tient dans un seul fichier : `main.swift`.

```bash
cd ~/touchbar
swiftc -O main.swift -o touchbar
cp touchbar ~/.local/bin/
```

`~/.local/bin` doit faire partie de ton `PATH` (c'est déjà le cas sur cette machine). Pour vérifier :

```bash
which touchbar
# /Users/plc/.local/bin/touchbar
```

Après chaque modification de `main.swift`, relance les deux dernières commandes (compilation, puis copie).

## Utilisation

```
touchbar [-t secondes] [-c couleur] [-s taille] [--] "message"
echo "message" | touchbar [options]
```

- **Message en argument :** s'il y a plusieurs mots sans guillemets, ils sont recollés avec des espaces. `touchbar Bonjour à tous` donne donc la même chose que `touchbar "Bonjour à tous"`.
- **Message sur l'entrée standard :** s'il n'y a aucun message en argument, `touchbar` lit ce qu'une autre commande lui envoie par un pipe (`|`). Les retours à la ligne sont remplacés par `  ·  ` pour que tout tienne sur une seule ligne.
- **Sans message :** l'aide s'affiche.
- **Durée :** la commande reste en cours tant que le message est affiché. Ajoute `&` à la fin pour garder la main sur le Terminal.

## Options

| Option | Forme longue | Description | Défaut |
|---|---|---|---|
| `-t N` | `--time N` | Affiche le message pendant `N` secondes, puis le retire. Les décimales sont acceptées (`-t 2.5`). | jusqu'à fermeture manuelle |
| `-c COULEUR` | `--color COULEUR` | Couleur du texte (voir ci-dessous). | `white` |
| `-s N` | `--size N` | Taille de la police, en points. | `17` |
| `-h` | `--help` | Affiche l'aide. | |
| `--` | | Fin des options : tout ce qui suit est affiché tel quel, même si ça ressemble à une option. | |

Les options peuvent être placées avant ou après le message, mais pas après `--`.

### Afficher un texte qui ressemble à une option

Sans précaution, `touchbar "-c"` est pris pour l'option couleur, à laquelle il manque une valeur. Pour l'afficher comme du texte, place `--` devant :

```bash
touchbar -- "-c"                  # affiche « -c »
touchbar -t 5 -c red -- -t 3      # affiche « -t 3 » en rouge pendant 5 secondes
touchbar -- "$message"            # sûr, quel que soit le contenu de la variable
```

Les options doivent être placées **avant** `--`. Dans un script où le message vient d'une variable, d'un fichier ou d'une autre commande, mets toujours `--` devant le message : c'est le moyen de ne jamais avoir de surprise.

Si rien ne suit `--`, `touchbar` lit l'entrée standard comme d'habitude (`echo "-t" | touchbar --`). Le texte qui arrive par un pipe n'est jamais interprété comme une option, `--` ou pas.

### Couleurs disponibles

Les noms ne tiennent pas compte des majuscules, et chaque couleur existe en anglais et en français :

| Anglais | Français |
|---|---|
| `white` | `blanc` |
| `red` | `rouge` |
| `green` | `vert` |
| `blue` | `bleu` |
| `yellow` | `jaune` |
| `orange` | `orange` |
| `purple` | `violet` |
| `pink` | `rose` |

Ce sont les couleurs système de macOS : elles restent lisibles sur le fond noir de la Touch Bar.

### Taille du texte

La Touch Bar fait environ 30 points de haut. Au-delà de **22 à 24**, le texte risque d'être coupé en haut et en bas.

## Fermer le message

Le message disparaît dans l'un de ces cas :

- tu appuies sur le **✕** à gauche de la Touch Bar ;
- tu **touches le message** lui-même ;
- tu fais **Ctrl-C** dans le Terminal où tourne la commande ;
- la durée donnée avec `-t` est écoulée ;
- le processus reçoit un signal `SIGTERM` ou `SIGHUP`, par exemple avec `kill` ou `pkill touchbar`, ou quand on ferme la fenêtre du Terminal.

Dans tous les cas, la Touch Bar revient à son état normal.

## Exemples pratiques

**Message simple**
```bash
touchbar "Ne pas oublier d'appeler Marie"
```

**Message temporaire, sans bloquer le Terminal**
```bash
touchbar -t 10 "Pause café ☕" &
```

**Être prévenu quand une longue commande est finie**
```bash
make && touchbar -c green "Build OK ✅" || touchbar -c red "Build en échec ❌"
```

**Minuteur**
```bash
(sleep 1500 && touchbar -c orange "25 minutes écoulées 🍅") &
```

**Afficher le résultat d'une commande**
```bash
date "+%H:%M — %A %d %B" | touchbar -t 5
curl -s "wttr.in/Paris?format=3" | touchbar -t 10
```

**Afficher le message d'un script** (dans un script shell)
```bash
#!/bin/zsh
./sauvegarde.sh
touchbar -t 8 -c blue "Sauvegarde terminée"
```

**Retirer depuis un autre Terminal un message laissé affiché**
```bash
pkill touchbar
```

**Raccourci dans `~/.zshrc`** : une fonction qui prévient à la fin de n'importe quelle commande, avec le bon message selon qu'elle a réussi ou échoué :
```bash
notif() { "$@" && touchbar -t 5 -c green -- "✅ $1 terminé" || touchbar -t 5 -c red -- "❌ $1 a échoué"; }
# utilisation : notif npm test
```

## Codes de sortie

| Code | Signification |
|---|---|
| `0` | Message affiché puis fermé normalement, ou aide affichée. |
| `1` | Erreur : option invalide (couleur inconnue, durée ou taille incorrecte), ou Touch Bar impossible à utiliser. Le message d'erreur est écrit sur la sortie d'erreur (`stderr`). |

## Fonctionnement

Pour les développeurs qui voudraient modifier le code.

Avec l'API publique d'Apple (`NSTouchBar`), une application ne peut afficher sa Touch Bar que lorsqu'elle est **au premier plan**. Un outil lancé depuis le Terminal ne l'est jamais. `touchbar` utilise donc l'API **privée** qui sert au système lui-même pour ses Touch Bar « modales » :

1. Le programme démarre comme une application AppKit **sans icône dans le Dock** (`.accessory`).
2. Il construit un `NSTouchBar` contenant un seul élément personnalisé (`MessageView`). Celui-ci affiche le texte dans une étiquette standard (`NSTextField`) alignée à gauche, ou le fait défiler à 60 images/s s'il dépasse la largeur disponible (environ 621 points à côté du ✕). La vue ne doit **pas** utiliser de calque (`wantsLayer`) : sur macOS 27, le contenu des vues à calque n'est pas transmis à la Touch Bar et seul le ✕ apparaît.
3. Il appelle la méthode privée `+[NSTouchBar presentSystemModalTouchBar:systemTrayItemIdentifier:]`. Si elle n'existe pas, il essaie l'ancien nom `presentSystemModalFunctionBar:…`.
4. La fonction privée `DFRSystemModalShowsCloseBoxWhenFrontMost` de `DFRFoundation.framework` affiche le bouton ✕. Elle est chargée dynamiquement avec `dlopen`/`dlsym`.
5. À la fermeture, `dismissSystemModalTouchBar:` rend la main au système. Un minuteur vérifie toutes les 0,5 s si la barre est encore visible : si l'utilisateur l'a fermée avec le ✕, le programme se termine aussi.

Chaque appel privé est d'abord vérifié (`responds(to:)`, `dlsym`). Si l'API n'existe plus, le programme s'arrête avec une erreur au lieu de planter.

### Organisation de `main.swift`

| Section | Rôle |
|---|---|
| `Arguments` | Lecture des options (dont `--`) et du message, en arguments ou sur l'entrée standard. |
| `API privée DFRFoundation` | Chargement des fonctions privées, affichage et retrait de la Touch Bar système. |
| `Vue du message` | `MessageView` : étiquette du texte, défilement, retrait au toucher. |
| `Application` | `AppDelegate`, gestion des signaux (Ctrl-C…), détection du ✕, boucle principale. |

## Limites connues

- **API non documentée :** Apple ne garantit rien. Une future mise à jour de macOS peut la modifier ou la supprimer, et `touchbar` s'arrêterait alors avec l'erreur *« impossible d'afficher sur la Touch Bar »*.
- **Un seul message à la fois conseillé :** le comportement avec plusieurs `touchbar` lancés en même temps n'a pas été testé. Le dernier lancé devrait passer au-dessus.
- **Messages qui ressemblent à des options :** sans `--`, un mot qui vaut exactement `-t`, `-c`, `-s`, `-h`, `--` (ou une forme longue) est pris pour une option. Les autres textes commençant par un tiret, comme `-5°C`, s'affichent normalement. Mets `--` devant le message pour éviter le problème (voir [Afficher un texte qui ressemble à une option](#afficher-un-texte-qui-ressemble-à-une-option)).
- **Pas d'emoji en couleur garanti :** les emoji s'affichent, mais leur rendu dépend de la police système.
- **Mise en forme :** le texte tient sur une seule ligne, sans gras ni mélange de couleurs dans un même message.

## Dépannage

**`command not found: touchbar`**
Le binaire n'est pas dans ton `PATH`. Vérifie avec `ls ~/.local/bin/touchbar`, ou lance-le avec son chemin complet : `~/touchbar/touchbar "test"`.

**`touchbar : impossible d'afficher sur la Touch Bar`**
L'API privée n'est pas disponible : Mac sans Touch Bar, ou version de macOS qui l'a modifiée.

**Seul le ✕ s'affiche, sans le texte**
Tu utilises une ancienne version qui active `wantsLayer` sur la vue du message. Recompile et réinstalle depuis le `main.swift` actuel (voir [Installation](#installation)).

**La commande tourne mais rien ne s'affiche**
Redémarre le service de la Touch Bar, puis réessaie :
```bash
sudo pkill TouchBarServer; killall ControlStrip
```

**Le message reste affiché après un plantage**
Lance `pkill touchbar`. Si ça ne suffit pas, redémarre le service comme ci-dessus.

**Erreur de compilation `xcrun: error: invalid active developer path`**
Les Command Line Tools manquent : `xcode-select --install`.

## Désinstallation

```bash
rm ~/.local/bin/touchbar
rm -rf ~/touchbar      # supprime aussi le code source et cette documentation
```
