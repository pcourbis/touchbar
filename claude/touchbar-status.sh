#!/bin/sh
# Affiche l'état de Claude Code sur la Touch Bar.
# Appelé par les hooks de ~/.claude/settings.json ; lit le JSON du hook sur stdin.
# Ne doit jamais faire échouer Claude : toutes les erreurs sont ignorées.

TB="$HOME/.local/bin/touchbar"
[ -x "$TB" ] || exit 0

in=$(cat)

# Fermeture de Claude : retire le dernier message affiché.
if [ "$(printf '%s' "$in" | jq -r '.hook_event_name // ""' 2>/dev/null)" = "SessionEnd" ]; then
  "$TB" -close >/dev/null 2>&1
  exit 0
fi

# Construit "couleur<TAB>durée<TAB>message" selon l'événement.
line=$(printf '%s' "$in" | jq -r '
  def base: split("/") | last;
  def oneline: gsub("\\s+"; " ") | ltrimstr(" ");
  def cut($n): if length > $n then .[0:$n-1] + "…" else . end;
  def dir: (.cwd // "") | base;

  .hook_event_name as $ev
  | if $ev == "SessionStart" then
      if (.source // "startup") == "startup" or .source == "resume"
      then ["green", "15", "Claude est prêt"] else empty end
    elif $ev == "UserPromptSubmit" then
      ["blue", "600", "💭 Je réfléchis… « " + ((.prompt // "") | oneline | cut(40)) + " »"]
    elif $ev == "PreToolUse" then
      .tool_name as $t | (.tool_input // {}) as $i
      | ["yellow", "600",
          if   $t == "Bash"      then "⚙️ " + (($i.description // $i.command // "") | oneline)
          elif $t == "Read"      then "📖 Lecture de " + ($i.file_path | base)
          elif $t == "Edit" or $t == "MultiEdit" then "✏️ Modification de " + ($i.file_path | base)
          elif $t == "Write"     then "📝 Écriture de " + ($i.file_path | base)
          elif $t == "NotebookEdit" then "✏️ Notebook " + ($i.notebook_path | base)
          elif $t == "Grep"      then "🔍 Recherche « " + ($i.pattern // "") + " »"
          elif $t == "Glob"      then "🔍 Fichiers " + ($i.pattern // "")
          elif $t == "LSP"       then "🧭 LSP " + ($i.operation // "") + " " + (($i.filePath // "") | base)
          elif $t == "Agent" or $t == "Task" then "🤖 Agent : " + ($i.description // "")
          elif $t == "WebFetch"  then "🌐 " + ($i.url // "")
          elif $t == "WebSearch" then "🌐 Recherche web : " + ($i.query // "")
          elif $t == "AskUserQuestion" then "❓ J’ai une question pour toi"
          elif ($t | startswith("mcp__")) then "🔌 " + ($t | ltrimstr("mcp__"))
          else "🔧 " + $t end]
    elif $ev == "PostToolUse" then
      ["blue", "600", "💭 Je réfléchis…"]
    elif $ev == "PreCompact" then
      ["purple", "600", "🗜️ Compaction du contexte…"]
    elif $ev == "Notification" then
      ["orange", "0", "⏳ " + (.message // "Claude attend ta réponse")]
    elif $ev == "Stop" then
      ["green", "15", "✅ Claude a terminé" + (dir | if . != "" then " — " + . else "" end)]
    else empty end
  | .[2] |= cut(70)
  | join("\t")
' 2>/dev/null) || exit 0

[ -n "$line" ] || exit 0

color=$(printf '%s' "$line" | cut -f1)
secs=$(printf '%s' "$line" | cut -f2)
msg=$(printf '%s' "$line" | cut -f3-)

if [ "$secs" = "0" ]; then
  "$TB" -b -c "$color" -- "$msg" >/dev/null 2>&1
else
  "$TB" -b -t "$secs" -c "$color" -- "$msg" >/dev/null 2>&1
fi
exit 0
