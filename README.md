# touchbar

Petit outil en ligne de commande pour afficher ses propres messages sur la **Touch Bar** du MacBook Pro.

Le message prend toute la Touch Bar, **quelle que soit l'application au premier plan**. S'il est trop long pour tenir, il défile automatiquement.

```bash
touchbar "Bonjour !"
touchbar -b -t 10 "Pause café ☕"   # en tâche de fond, rend la main tout de suite
touchbar -close                     # retire le message affiché
```

Un seul message est affiché à la fois : un nouveau `touchbar` remplace le précédent.

---

## Sommaire

- [Prérequis](#prérequis)
- [Installation](#installation)
- [Utilisation](#utilisation)
- [Options](#options)
- [Fermer le message](#fermer-le-message)
- [Exemples pratiques](#exemples-pratiques)
- [Afficher l'activité de Claude Code](#afficher-lactivité-de-claude-code)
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
touchbar [-t secondes] [-c couleur] [-s taille] [-b] [--] "message"
echo "message" | touchbar [options]
touchbar -close
```

- **Message en argument :** s'il y a plusieurs mots sans guillemets, ils sont recollés avec des espaces. `touchbar Bonjour à tous` donne donc la même chose que `touchbar "Bonjour à tous"`.
- **Message sur l'entrée standard :** s'il n'y a aucun message en argument, `touchbar` lit ce qu'une autre commande lui envoie par un pipe (`|`). Les retours à la ligne sont remplacés par `  ·  ` pour que tout tienne sur une seule ligne.
- **Sans message :** l'aide s'affiche.
- **Durée :** la commande reste en cours tant que le message est affiché. Ajoute `-b` (`--background`) pour la lancer en tâche de fond et garder la main sur le Terminal.
- **Un seul message à la fois :** si un `touchbar` précédent est encore en cours, le nouveau retire d'abord son message, puis affiche le sien.

## Options

| Option | Forme longue | Description | Défaut |
|---|---|---|---|
| `-t N` | `--time N` | Affiche le message pendant `N` secondes, puis le retire. Les décimales sont acceptées (`-t 2.5`). | jusqu'à fermeture manuelle |
| `-c COULEUR` | `--color COULEUR` | Couleur du texte (voir ci-dessous). | `white` |
| `-s N` | `--size N` | Taille de la police, en points. | `17` |
| `-b` | `--background`, `-background` | Lance l'affichage en tâche de fond, détaché du Terminal, et rend la main tout de suite. Le message reste affiché même si on ferme la fenêtre du Terminal. | |
| `-close` | `--close` | Retire le message affiché par un `touchbar` précédent, puis quitte. Sans effet (et sans erreur) s'il n'y en a pas. Un éventuel message donné avec `-close` est ignoré. | |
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
- tu fais **Ctrl-C** dans le Terminal où tourne la commande (sauf avec `-b`) ;
- tu lances **`touchbar -close`** ;
- tu lances un **nouveau `touchbar`** : son message remplace le précédent ;
- la durée donnée avec `-t` est écoulée ;
- le processus reçoit un signal `SIGTERM` ou `SIGHUP`, par exemple avec `kill` ou `pkill touchbar`, ou quand on ferme la fenêtre du Terminal (sauf avec `-b`).

Dans tous les cas, la Touch Bar revient à son état normal.

## Exemples pratiques

**Message simple**
```bash
touchbar "Ne pas oublier d'appeler Marie"
```

**Message temporaire, sans bloquer le Terminal**
```bash
touchbar -b -t 10 "Pause café ☕"
```

**Être prévenu quand une longue commande est finie**
```bash
make && touchbar -c green "Build OK ✅" || touchbar -c red "Build en échec ❌"
```

**Minuteur**
```bash
(sleep 1500 && touchbar -b -c orange "25 minutes écoulées 🍅") &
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

**Afficher un message pendant une tâche, puis le retirer**
```bash
touchbar -b -c yellow "Sauvegarde en cours…"
./sauvegarde.sh
touchbar -close
```

**Retirer depuis un autre Terminal un message laissé affiché**
```bash
touchbar -close
```

**Raccourci dans `~/.zshrc`** : une fonction qui prévient à la fin de n'importe quelle commande, avec le bon message selon qu'elle a réussi ou échoué :
```bash
notif() { "$@" && touchbar -t 5 -c green -- "✅ $1 terminé" || touchbar -t 5 -c red -- "❌ $1 a échoué"; }
# utilisation : notif npm test
```

## Afficher l'activité de Claude Code

`touchbar` peut montrer en direct ce que fait [Claude Code](https://claude.com/claude-code) : une réflexion, la lecture ou la modification d'un fichier, une question qui t'attend, etc. On utilise pour cela les **hooks** de Claude Code, des commandes qu'il lance automatiquement à certains moments.

Les deux fichiers nécessaires sont dans le dossier [`claude/`](claude/) de ce dépôt.

### Ce qui s'affiche

| Moment (événement du hook) | Message | Couleur | Durée |
|---|---|---|---|
| Démarrage ou reprise d'une session (`SessionStart`) | Claude est prêt | vert | 15 s |
| Envoi d'une question (`UserPromptSubmit`) | 💭 Je réfléchis… « début de la question » | bleu | 10 min |
| Avant chaque outil (`PreToolUse`) | ⚙️ description de la commande, 📖 Lecture de *fichier*, ✏️ Modification de *fichier*, 🔍 Recherche…, 🌐…, 🤖 Agent… | jaune | 10 min |
| Après chaque outil (`PostToolUse`) | 💭 Je réfléchis… | bleu | 10 min |
| Compaction du contexte (`PreCompact`) | 🗜️ Compaction du contexte… | violet | 10 min |
| Claude attend une réponse ou une autorisation (`Notification`) | ⏳ *message de Claude* | orange | jusqu'à fermeture |
| Fin de la réponse (`Stop`) | ✅ Claude a terminé — *dossier* | vert | jusqu'au message suivant |
| Fermeture de Claude Code (`SessionEnd`) | *(le message affiché est retiré, avec `touchbar -close`)* | | |

Chaque nouveau message remplace le précédent. Les durées de 10 min sont un garde-fou : le message suivant arrive normalement bien avant. Les messages trop longs sont coupés à 70 caractères.

### Installation

**Prérequis :** `touchbar` installé dans `~/.local/bin` (voir [Installation](#installation)), et `jq`, fourni avec macOS depuis la version 15 (sinon : `brew install jq`).

1. **Copier le script des hooks :**
   ```bash
   mkdir -p ~/.claude/hooks
   cp ~/touchbar/claude/touchbar-status.sh ~/.claude/hooks/
   ```

2. **Déclarer les hooks dans `~/.claude/settings.json`.** Le fichier [`claude/settings-hooks.json`](claude/settings-hooks.json) contient la clé `hooks` à ajouter. Elle déclare le même script pour les 8 événements :
   ```json
   {
     "hooks": {
       "SessionStart": [
         { "matcher": "startup|resume",
           "hooks": [{ "type": "command", "timeout": 5,
                       "command": "sh \"$HOME/.claude/hooks/touchbar-status.sh\" || true" }] }
       ],
       "UserPromptSubmit": [
         { "hooks": [{ "type": "command", "timeout": 5,
                       "command": "sh \"$HOME/.claude/hooks/touchbar-status.sh\" || true" }] }
       ]
     }
   }
   ```
   (Même bloc pour `PreToolUse`, `PostToolUse`, `PreCompact`, `Notification`, `Stop` et `SessionEnd`.)

   - **S'il n'y a pas encore de `~/.claude/settings.json` :**
     ```bash
     cp ~/touchbar/claude/settings-hooks.json ~/.claude/settings.json
     ```
   - **S'il existe déjà, mais sans clé `hooks` :** fusionner avec `jq`, après une sauvegarde :
     ```bash
     cp ~/.claude/settings.json ~/.claude/settings.json.bak
     jq -s '.[0] * .[1]' ~/.claude/settings.json.bak ~/touchbar/claude/settings-hooks.json > ~/.claude/settings.json
     ```
   - **S'il contient déjà des hooks :** ajoute les blocs à la main, car la fusion ci-dessus remplacerait les tiens pour les mêmes événements.

3. **Relancer Claude Code.** « Claude est prêt » doit s'afficher en vert. Avec `/hooks` dans Claude Code, tu peux vérifier que les hooks sont bien pris en compte.

### Fonctionnement

Claude Code envoie au script, sur son entrée standard, un JSON qui décrit l'événement (`hook_event_name`, `tool_name`, `tool_input`, `prompt`, `cwd`, etc.). Le script en tire une couleur, une durée et un message avec `jq`, puis lance `touchbar -b … -- "message"`. Avec `-b`, l'affichage part en tâche de fond et Claude n'est jamais ralenti. Avec `--`, aucun texte ne peut être pris pour une option. À la fermeture de Claude Code (`SessionEnd`), le script lance `touchbar -close` : le dernier message ne reste donc pas affiché une fois Claude quitté.

Le script ne fait **jamais** échouer Claude : il quitte sans rien faire si `touchbar` est absent, ignore toutes les erreurs, et chaque hook se termine par `|| true` avec un délai maximum de 5 s.

Pour changer un texte, une couleur ou une durée, modifie `~/.claude/hooks/touchbar-status.sh` : chaque événement correspond à une ligne `[couleur, durée, message]`, où la durée `"0"` signifie « jusqu'à fermeture ». La modification est prise en compte immédiatement, sans relancer Claude.

### Désactiver

Retire la clé `hooks` (ou les blocs qui appellent `touchbar-status.sh`) de `~/.claude/settings.json`, puis supprime le script :
```bash
rm ~/.claude/hooks/touchbar-status.sh
```

## Codes de sortie

| Code | Signification |
|---|---|
| `0` | Message affiché puis fermé normalement, aide affichée, `-close` exécuté (qu'il y ait eu un message à retirer ou non), ou lancement en tâche de fond réussi. |
| `1` | Erreur : option invalide (couleur inconnue, durée ou taille incorrecte), ou Touch Bar impossible à utiliser. Le message d'erreur est écrit sur la sortie d'erreur (`stderr`). |

## Fonctionnement

Pour les développeurs qui voudraient modifier le code.

Avec l'API publique d'Apple (`NSTouchBar`), une application ne peut afficher sa Touch Bar que lorsqu'elle est **au premier plan**. Un outil lancé depuis le Terminal ne l'est jamais. `touchbar` utilise donc l'API **privée** qui sert au système lui-même pour ses Touch Bar « modales » :

1. Le programme démarre comme une application AppKit **sans icône dans le Dock** (`.accessory`).
2. Il construit un `NSTouchBar` contenant un seul élément personnalisé (`MessageView`). Celui-ci affiche le texte dans une étiquette standard (`NSTextField`) alignée à gauche, ou le fait défiler à 60 images/s s'il dépasse la largeur disponible (environ 621 points à côté du ✕). La vue ne doit **pas** utiliser de calque (`wantsLayer`) : sur macOS 27, le contenu des vues à calque n'est pas transmis à la Touch Bar et seul le ✕ apparaît.
3. Il appelle la méthode privée `+[NSTouchBar presentSystemModalTouchBar:systemTrayItemIdentifier:]`. Si elle n'existe pas, il essaie l'ancien nom `presentSystemModalFunctionBar:…`.
4. La fonction privée `DFRSystemModalShowsCloseBoxWhenFrontMost` de `DFRFoundation.framework` affiche le bouton ✕. Elle est chargée dynamiquement avec `dlopen`/`dlsym`.
5. À la fermeture, `dismissSystemModalTouchBar:` rend la main au système. Un minuteur vérifie toutes les 0,5 s si la barre est encore visible : si l'utilisateur l'a fermée avec le ✕, le programme se termine aussi.

6. **Un seul message à la fois :** le PID du `touchbar` en cours est noté dans `$TMPDIR/touchbar.pid`. Au démarrage (et avec `-close`), s'il désigne un processus encore vivant nommé `touchbar`, celui-ci reçoit `SIGTERM` ; on attend qu'il ait retiré sa barre et quitté (au plus 2 s, sinon `SIGKILL`). Le fichier est supprimé à la sortie, seulement s'il contient encore notre PID. Ces étapes se font sous un verrou exclusif (`flock` sur `$TMPDIR/touchbar.lock`) : sans lui, deux `touchbar` lancés au même instant (fréquent avec des hooks) lisaient le même ancien PID, et l'un des deux restait affiché indéfiniment.
7. **Tâche de fond (`-b`) :** le programme se relance lui-même avec `posix_spawn`, dans une nouvelle session (`POSIX_SPAWN_SETSID`, donc pas de `SIGHUP` à la fermeture du Terminal), entrée et sortie standard redirigées vers `/dev/null`. L'entrée standard ayant déjà été lue, le message est passé en argument après `--`. La sortie d'erreur reste celle du Terminal.

Chaque appel privé est d'abord vérifié (`responds(to:)`, `dlsym`). Si l'API n'existe plus, le programme s'arrête avec une erreur au lieu de planter.

### Organisation de `main.swift`

| Section | Rôle |
|---|---|
| `Arguments` | Lecture des options (dont `--`) et du message, en arguments ou sur l'entrée standard. |
| `Instance précédente` | Fichier PID, `-close`, retrait du message d'un `touchbar` précédent. |
| `Tâche de fond` | Relance détachée du programme pour `-b`. |
| `API privée DFRFoundation` | Chargement des fonctions privées, affichage et retrait de la Touch Bar système. |
| `Vue du message` | `MessageView` : étiquette du texte, défilement, retrait au toucher. |
| `Application` | `AppDelegate`, gestion des signaux (Ctrl-C…), détection du ✕, boucle principale. |

## Limites connues

- **API non documentée :** Apple ne garantit rien. Une future mise à jour de macOS peut la modifier ou la supprimer, et `touchbar` s'arrêterait alors avec l'erreur *« impossible d'afficher sur la Touch Bar »*.
- **Un seul message à la fois :** chaque nouveau `touchbar` retire le précédent. Seuls les `touchbar` de cette version (qui écrivent le fichier PID) sont détectés : un ancien encore en cours se retire avec `pkill touchbar`.
- **Messages qui ressemblent à des options :** sans `--`, un mot qui vaut exactement `-t`, `-c`, `-s`, `-b`, `-close`, `-h`, `--` (ou une forme longue) est pris pour une option. Les autres textes commençant par un tiret, comme `-5°C`, s'affichent normalement. Mets `--` devant le message pour éviter le problème (voir [Afficher un texte qui ressemble à une option](#afficher-un-texte-qui-ressemble-à-une-option)).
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
Lance `touchbar -close`, ou `pkill touchbar`. Si ça ne suffit pas, redémarre le service comme ci-dessus.

**Erreur de compilation `xcrun: error: invalid active developer path`**
Les Command Line Tools manquent : `xcode-select --install`.

## Désinstallation

Si tu as configuré l'[intégration Claude Code](#afficher-lactivité-de-claude-code), retire aussi ses hooks de `~/.claude/settings.json`.

```bash
rm ~/.local/bin/touchbar
rm ~/.claude/hooks/touchbar-status.sh   # si tu as installé l'intégration Claude Code
rm -rf ~/touchbar      # supprime aussi le code source et cette documentation
```
