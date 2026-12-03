# ============================================================
#  Terminal work recorder (commands + output as clean text)
#
#  Start:   source rec.sh          # must be SOURCED (not ./rec.sh)
#  Record:  run <command>          # only 'run'-prefixed lines are logged
#  Stop:    rec-off                # remove functions/vars (log file kept)
#  Help:    rec-help  /  ./rec.sh  /  source rec.sh --help
#
#  Principle: the command is taken from the shell's arguments ($*),
#             not scraped from the screen, so Tab-completion / arrow
#             editing / paste never corrupt the recorded command.
#
#  English-only on purpose: the Linux virtual console (tty) font
#  cannot render CJK glyphs, so Korean would look broken there. It is
#  a console-font limitation, not a file-encoding problem -- the same
#  UTF-8 text renders fine over an SSH client such as MobaXterm.
# ============================================================

# Bump this whenever the recording behaviour changes. It is stamped into
# every log header, so a log always states which version produced it --
# necessary because installations fetch this file from main and update
# themselves silently.
REC_VERSION="1.2.0"

# ---- help ----
rec-help() {
  cat <<'EOF'
=== Terminal work recorder =================================
[What]
  Records commands (prefixed with 'run') and their output into a
  clean text log. Type trial-and-error commands WITHOUT 'run', and
  prefix only the commands you want to keep as RMA evidence.

[Start]
  source rec.sh        lists previous logs (newest first, with command
                       counts and dates) and asks which to resume, or
                       'n' for a new one
  source rec.sh -n     always start a NEW log file (no prompt)
  source rec.sh -r     always RESUME the latest log (no prompt)
  * Running ./rec.sh directly only prints this help: the functions
    would be defined in a child shell and vanish when it exits.

[Install once, stay current]
  Put this in ~/.bashrc on each machine. The line never changes, so
  every session picks up the latest rec.sh by itself -- no copies to
  keep in sync. It caches the file and falls back to the cache when
  the network is down, which matters during an outage.

    rec-on() {
      local u=https://raw.githubusercontent.com/terry8408/Claude_Automation/main/rec/rec.sh
      local c=~/.cache/rec/rec.sh
      mkdir -p "${c%/*}"
      if curl -fsSL --max-time 5 "$u" -o "$c.tmp" 2>/dev/null; then
        mv "$c.tmp" "$c"
      else
        rm -f "$c.tmp"
        [ -f "$c" ] && echo "rec: offline, using cached copy" >&2
      fi
      [ -f "$c" ] || { echo "rec: no network and no cache" >&2; return 1; }
      source "$c" "$@"
    }

  Then use 'rec-on' / 'rec-on -r' instead of 'source rec.sh'.

[Version]
  Every log header records the version that produced it:
      ##### rec.sh v1.0.0 | session started: ... (/dev/tty1) #####
  Since installs update themselves, this is how you tell later which
  behaviour a given log reflects. Also in $REC_VERSION.

[Resume after reboot]
  A reboot starts a fresh shell, so the functions are gone and you
  must source again. Use:
      source rec.sh -r
  to keep appending to the previous log. A separator like
      ##### session resumed: 2026-07-08 13:00:00 (/dev/tty1) #####
  is inserted so session boundaries stay visible.

[Record]
  run lsblk
  run smartctl -a /dev/sdd
  Commands typed without 'run' are NOT logged.

  Pipes, redirects and other shell syntax: QUOTE THE WHOLE COMMAND.
      run 'nvidia-smi -q | egrep -i "Serial|bus"'
      run 'storcli /call show all | grep Status'
  A single quoted argument is interpreted as a command line, so the
  pipeline runs (and is logged) as one unit. Without the quotes the
  outer shell splits the pipeline first, and only the part before
  the first '|' would reach the recorder.

[Quoting rule -- the one thing to remember]
  Inside '...' use "..." for the inner quotes, never '...' again:
      run 'nvidia-smi -q | egrep -i "Serial|bus"'    GOOD
      run "nvidia-smi -q | egrep -i 'Serial|bus'"    GOOD
      run 'nvidia-smi -q | egrep -i 'Serial|bus''    BROKEN
  The broken line is not a recorder problem and cannot be fixed here:
  the shell cannot nest single quotes, so it ends the first quote at
  the second ', leaves the | as a real pipe, and tries to run 'bus' as
  a separate command -- all before 'run' is ever called. Symptom:
  "Command 'bus' not found" plus a truncated line in the log.
  If you must keep single quotes inside single quotes, close and
  re-open them:  run 'egrep -i '\''Serial|bus'\'' file'

  Note that "..." lets the OUTER shell expand $VAR and `cmd` before
  the recorder sees them. Prefer '...' when you want the command
  logged exactly as typed.

  A command whose PATH contains spaces needs inner quotes too, since a
  single argument is parsed as a command line:
      run '"/opt/my tool.sh" --flag'

  Forgetting the quotes is caught and REFUSED. The shell hands 'run'
  only the part before '|', and the tail of the pipeline cannot be
  recovered from inside the function, so recording the first stage
  alone would mean filing its unfiltered output as evidence under a
  command line nobody typed. Instead:

      $ run nvidia-smi -q | grep -i serial
      rec: REFUSED   the shell split this line at '|' before run saw it.
      rec:           nothing was run, and nothing was recorded.
      rec:           retype it with the whole command quoted:
      rec:             run 'nvidia-smi -q | grep -i serial'

  Nothing ran and the log was not touched, so retyping the suggested
  line is the whole fix. The quotes cannot be added for you: by the
  time any shell function runs, the shell has already split the line.

[Undo]  mistyped or wrong command recorded?
  rec-undo          shows the last 5 recorded commands with the first
                    10 lines of their output, asks which to delete,
                    confirms, then rewrites the log. The previous log
                    is kept as <name>.bak.
                      2      delete entry 2
                      1 3    delete entries 1 and 3
                      1,3    the same -- spaces or commas both work
  * That .bak is a short-term safety net, not an archive: it is deleted
    by rec-off and when a new log is started, so stale near-copies of
    the evidence do not pile up. A RESUMED log keeps its .bak. To keep
    one, copy it somewhere else before ending the session.

[Check]
  echo "$RECLOG"    current log file path
  cat  "$RECLOG"    show everything recorded so far

[Stop]  (without exit / Ctrl+D)
  rec-off           removes functions/vars only; log files remain
                    (run, rec-undo, rec-help, rec-off and $RECLOG)

[Log location]
  $HOME/rec_logs/   fixed absolute path (same no matter where you
                    source from).
  Override:  REC_DIR=/your/absolute/path source rec.sh

[Multiple ttys]
  Shell functions are per-process, so tty2 cannot reuse the 'run'
  function sourced on tty1. Instead run 'source rec.sh -r' on tty2 to
  append to the SAME log file. Use the ttys one at a time; append mode
  (tee -a) keeps the two from overwriting each other.
============================================================
EOF
}

# ---- direct-exec guard ----
# When sourced, $0 is the shell name (bash) while BASH_SOURCE is this
# file -> they differ. When run as ./rec.sh, both are this file ->
# they match -> just print help and exit, because the functions would
# die together with the child shell and starting would be pointless.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  echo "WARNING: source this script, do not run it directly:"
  echo ""
  echo "    source rec.sh"
  echo ""
  rec-help
  exit 0
fi

# ---- --help / -h ----
if [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
  rec-help
  return 0
fi

# ---- drop rec-undo backups ----
# The .bak rec-undo leaves behind is a short-term safety net. Keeping
# them forever litters the log directory with stale near-copies of the
# evidence, which is worse than useless when reading logs back, so they
# are cleared when a session ends or a new log starts. A resumed log
# keeps its .bak: that work is still in progress.
# Defined here because the log-selection code below already needs it.
__REC_CLEAN_BAK() {
  local dir="$1" f n=0
  [ -n "$dir" ] && [ -d "$dir" ] || return 0
  for f in "$dir"/*.log.bak; do
    [ -e "$f" ] || continue
    rm -f "$f" && n=$((n + 1))
  done
  [ "$n" -gt 0 ] && printf 'removed %d rec-undo backup(s)\n' "$n"
  return 0
}

# ---- choose log file: new vs resume ----
REC_DIR="${REC_DIR:-$HOME/rec_logs}"
mkdir -p "$REC_DIR"

# Most recent first, by mtime: a resumed old log sorts ahead of a newer
# but untouched one, which name-sorting would get wrong.
__REC_LIST="$(ls -1t "$REC_DIR"/*.log 2>/dev/null | head -5)"
__REC_LATEST="$(printf '%s\n' "$__REC_LIST" | head -1)"

__REC_MODE="ask"
[ "$1" = "-n" ] && __REC_MODE="new"
[ "$1" = "-r" ] && __REC_MODE="resume"

__REC_PICK=""
if [ "$__REC_MODE" = "ask" ] && [ -n "$__REC_LATEST" ]; then
  printf 'Previous logs in %s\n' "$REC_DIR"
  __REC_I=0
  while IFS= read -r __REC_F; do
    [ -n "$__REC_F" ] || continue
    __REC_I=$((__REC_I + 1))
    # grep -c prints 0 AND exits 1 when nothing matches, so a '|| echo 0'
    # fallback would append a second 0 and break the column alignment.
    __REC_CNT="$(grep -c '^\$ ' "$__REC_F" 2>/dev/null)"
    [ -n "$__REC_CNT" ] || __REC_CNT=0
    printf '  %d) %-24s %3s cmds  %6s  %s\n' \
      "$__REC_I" "${__REC_F##*/}" "$__REC_CNT" \
      "$(du -h "$__REC_F" 2>/dev/null | cut -f1)" \
      "$(date -r "$__REC_F" '+%Y-%m-%d %H:%M' 2>/dev/null)"
    # A timestamp filename says nothing about what was being looked at,
    # so show where each log left off.
    if [ "$__REC_CNT" -gt 0 ]; then
      grep '^\$ ' "$__REC_F" 2>/dev/null | tail -3 | cut -c3- \
      | while IFS= read -r __REC_C; do
          if [ "${#__REC_C}" -gt 58 ]; then
            printf '       %.58s...\n' "$__REC_C"
          else
            printf '       %s\n' "$__REC_C"
          fi
        done
    else
      printf '       (nothing recorded)\n'
    fi
  done <<EOF
$__REC_LIST
EOF
  printf '  n) start a NEW log\n'

  while :; do
    # -e gives readline editing, so backspace erases instead of showing ^H
    read -e -r -p 'Resume which? [n] ' __REC_ANS
    case "$__REC_ANS" in
      ''|n|N) __REC_MODE="new"; break ;;
      *[!0-9]*) printf '  enter a number from the list, or n\n' ;;
      *)
        if [ "$__REC_ANS" -ge 1 ] 2>/dev/null && [ "$__REC_ANS" -le "$__REC_I" ]; then
          __REC_PICK="$(printf '%s\n' "$__REC_LIST" | sed -n "${__REC_ANS}p")"
          __REC_MODE="resume"
          break
        fi
        printf '  no such entry: %s\n' "$__REC_ANS"
        ;;
    esac
  done
fi

# -r resumes the most recent; an explicit pick from the list wins
[ "$__REC_MODE" = "resume" ] && [ -z "$__REC_PICK" ] && __REC_PICK="$__REC_LATEST"

if [ "$__REC_MODE" = "resume" ] && [ -n "$__REC_PICK" ]; then
  export RECLOG="$__REC_PICK"
  __REC_EVENT="session resumed"
else
  export RECLOG="$REC_DIR/$(date +%Y%m%d_%H%M%S).log"
  # Two starts inside the same second would otherwise collide, and a log
  # chosen as NEW would silently append to the previous investigation.
  if [ -e "$RECLOG" ]; then
    __REC_N=2
    while [ -e "${RECLOG%.log}_${__REC_N}.log" ]; do __REC_N=$((__REC_N + 1)); done
    RECLOG="${RECLOG%.log}_${__REC_N}.log"
  fi
  __REC_EVENT="session started"
  __REC_CLEAN_BAK "$REC_DIR"        # new log: nothing left to undo
fi

# Header on both paths: a resumed log that was updated in between then
# shows the version change at the exact point it happened.
if __REC_TTY="$(tty)"; then :; else __REC_TTY="n/a"; fi
printf '\n##### rec.sh v%s | %s: %s (%s) #####\n' \
       "$REC_VERSION" "$__REC_EVENT" "$(date '+%Y-%m-%d %H:%M:%S')" "$__REC_TTY" \
       >> "$RECLOG"

unset __REC_MODE __REC_LATEST __REC_ANS __REC_TTY __REC_EVENT \
      __REC_LIST __REC_PICK __REC_I __REC_F __REC_N __REC_CNT __REC_C

# ---- output stripper: ansi2txt if present, else passthrough ----
if command -v ansi2txt >/dev/null 2>&1; then
  __REC_STRIP() { ansi2txt; }
else
  __REC_STRIP() { cat; }   # fallback when colorized-logs is not installed
fi

# ---- command dispatcher ----
# A single argument is treated as a command LINE and evaluated, so
# quoted pipelines/redirects work: run 'cmd | grep x'. Bare multi-word
# invocations (run smartctl -a /dev/sdd) keep going through 'command',
# which needs no quoting and cannot re-split the arguments.
__REC_EXEC() {
  if [ "$#" -eq 1 ]; then
    eval "$1"
  else
    command "$@"
  fi
}

# ---- command formatter (for the log line) ----
# With several arguments, "$*" would flatten them and silently drop the
# quoting: run grep -c "Chassis Serial" f would be logged as
# `grep -c Chassis Serial f`, which means something else when replayed.
# Re-quote only the arguments that need it, so the logged line stays
# both readable and copy-paste accurate.
#
# Quote with '...' rather than printf %q. Both replay correctly, but %q
# escapes character by character, and this tool is used almost entirely
# on grep/egrep patterns full of regex metacharacters, where the result
# no longer reads as the pattern that ran:
#     typed  run grep -E "(Serial|Bus).*[0-9]" f
#     %q     grep -E \(Serial\|Bus\).\*\[0-9\] f     <- reads as another regex
#     '...'  grep -E '(Serial|Bus).*[0-9]' f         <- same as typed
# The log is evidence that gets read by people, so the rendering has to
# survive being read, not just being pasted back into a shell.
#
# The outer shell strips quotes before run is called, so the quotes the
# user typed cannot be recovered; "..." is therefore logged as '...'.
# Single quotes are the right canonical form: they are what rec-help
# tells people to use, and unlike "..." they cannot re-expand $VAR or
# `cmd` if the line is ever replayed.
__REC_FMT() {
  local out= a
  for a in "$@"; do
    case $a in
      '')
        out="$out ''" ;;
      # A literal ' cannot go inside '...', and a newline or other
      # control character would split the entry across lines and break
      # the one-command-per-'$ '-line format that rec-undo and the log
      # list depend on. Leave those two to %q, which escapes a newline
      # as $'\n' and keeps the entry on one line.
      *\'*|*[[:cntrl:]]*)
        out="$out $(printf '%q' "$a")" ;;
      *[!A-Za-z0-9_.,:=@%+/-]*)
        out="$out '$a'" ;;
      *)
        out="$out $a" ;;
    esac
  done
  printf '%s' "${out# }"
}

# ---- unquoted-pipeline guard ----
# 'run cmd | grep x' without quotes is split by the shell before run is
# called, so the tail of the pipeline never reaches this function and
# cannot be recovered. Only the first stage is left, and recording that
# would put the wrong thing in the evidence log: the command's full
# UNFILTERED output under a command line that is not what was typed.
# The screen still looks right, so the mistake would surface only when
# reading the log back.
#
# So refuse the line outright: run nothing, record nothing, and print
# the quoted form to retype. Because nothing happened, retyping is the
# whole fix -- no state to undo, no half-finished command.
#
# Earlier versions ran it anyway and tagged the entry INCOMPLETE. That
# left a wrong entry in the log that had to be deleted with rec-undo
# afterwards, so the evidence file was dirty by default.
#
# Auto-quoting the line instead is not possible: by the time any shell
# function runs, the shell has already parsed and split the line. Doing
# it earlier, from a readline binding on Enter, does work, but the
# rewritten line is what lands in history, so recalling it with the up
# arrow quotes it a second time and breaks it. Refusing is the honest
# behaviour.
#
# A pipe is told apart from a plain file redirect ('run cmd > f', which
# is legitimate) by testing stdout for a FIFO.
#
# Returns non-zero when it has refused the line.
__REC_PIPE_GUARD() {
  [ -t 1 ] && return 0
  [ -p /dev/stdout ] || return 0

  local typed="" body="" sug=""
  # Read-only use of history: recovering the text is safe, whereas
  # re-executing it would run commands twice.
  typed="$(HISTTIMEFORMAT= history 1 2>/dev/null \
           | sed 's/^[[:space:]]*[0-9][0-9]*[[:space:]]*//')"

  case "$typed" in
    run\ *\|*)
      body="${typed#run }"
      case $body in
        # A ' inside the command cannot sit inside '...' -- suggesting
        # that would hand back the nested-quote form that cannot work.
        *\'*) case $body in
                *\"*) sug="run '${body//\'/\'\\\'\'}'" ;;  # both: splice
                *)    sug="run \"$body\"" ;;               # only ': use "..."
              esac ;;
        *)    sug="run '$body'" ;;
      esac ;;
  esac

  {
    echo "rec: REFUSED   the shell split this line at '|' before run saw it."
    echo "rec:           nothing was run, and nothing was recorded."
    echo "rec:           retype it with the whole command quoted:"
    if [ -n "$sug" ]; then
      echo "rec:             $sug"
    else
      echo "rec:             run 'cmd | grep ...'"
    fi
  } >&2
  return 1
}

# ---- record function ----
run() {
  # Refused lines stop here: nothing is executed and the log is left
  # untouched, so there is nothing to clean up afterwards.
  __REC_PIPE_GUARD || return 1

  local __rec_line
  if [ "$#" -eq 1 ]; then
    __rec_line="$1"              # already a command line: log it verbatim
  else
    __rec_line="$(__REC_FMT "$@")"
  fi
  {
    printf '\n$ %s\n' "$__rec_line"    # command: straight from args (never corrupted)
    __REC_EXEC "$@" 2>&1 | __REC_STRIP # output: color/control chars stripped
  } | tee -a "$RECLOG"                 # screen + file at the same time
}

# ---- undo: drop a recorded entry ----
# For mistyped or wrong commands that should not stay in the evidence.
# Entry boundaries are found heuristically ('$ ' starts a command, a
# '#####' header ends one), so every deletion is shown in full and
# confirmed first, and the previous log is kept as <name>.bak.
rec-undo() {
  local log="${RECLOG:-}"
  [ -n "$log" ] && [ -f "$log" ] || { echo "rec-undo: no active log" >&2; return 1; }

  local -a bline=() bcmd=()
  local ln num rest
  while IFS= read -r ln; do
    num="${ln%%:*}"; rest="${ln#*:}"
    bline+=("$num")
    case "$rest" in '$ '*) bcmd+=(1) ;; *) bcmd+=(0) ;; esac
  done < <(grep -n -e '^\$ ' -e '^##### ' "$log")

  local total; total="$(wc -l < "$log")"

  local -a estart=() eend=() ecmd=()
  local i j
  for i in "${!bline[@]}"; do
    [ "${bcmd[$i]}" = 1 ] || continue
    j=$((i + 1))
    estart+=("${bline[$i]}")
    if [ -n "${bline[$j]:-}" ]; then eend+=("$(( ${bline[$j]} - 1 ))"); else eend+=("$total"); fi
    ecmd+=("$(sed -n "${bline[$i]}p" "$log" | cut -c3-)")
  done

  local count=${#estart[@]}
  [ "$count" -gt 0 ] || { echo "rec-undo: nothing recorded in ${log##*/}" >&2; return 1; }

  local first=$((count - 5)); [ "$first" -lt 0 ] && first=0
  printf 'Last %d of %d recorded commands in %s\n' \
         "$((count - first))" "$count" "${log##*/}"

  local s e nout
  for ((i = first; i < count; i++)); do
    printf '\n  [%d] $ %s\n' "$((i + 1))" "${ecmd[$i]}"
    s=$(( ${estart[$i]} + 1 )); e=${eend[$i]}
    if [ "$e" -ge "$s" ]; then
      nout="$(sed -n "${s},${e}p" "$log" | grep -cv '^[[:space:]]*$')"
      if [ "$nout" -gt 0 ]; then
        sed -n "${s},${e}p" "$log" | grep -v '^[[:space:]]*$' | head -10 | sed 's/^/      | /'
        [ "$nout" -gt 10 ] && printf '      | ... (%d more lines)\n' "$((nout - 10))"
      else
        printf '      | (no output)\n'
      fi
    else
      printf '      | (no output)\n'
    fi
  done

  local ans tok seen bad
  local -a sel=()
  printf '\n'
  while :; do
    sel=(); bad=0
    read -e -r -p 'Delete which?  e.g.  2    several:  1 3  or  1,3    (Enter to cancel) ' ans
    [ -n "$ans" ] || { echo "rec-undo: cancelled"; return 0; }

    # Commas are what people reach for first, so take 1,3 as 1 3.
    for tok in ${ans//,/ }; do
      case "$tok" in
        *[!0-9]*) printf '  not a number: %s\n' "$tok"; bad=1; break ;;
      esac
      if [ "$tok" -lt $((first + 1)) ] || [ "$tok" -gt "$count" ]; then
        printf '  %s is not in the list above\n' "$tok"; bad=1; break
      fi
      seen=0
      for s in "${sel[@]}"; do [ "$s" = "$tok" ] && seen=1 && break; done
      [ "$seen" = 1 ] || sel+=("$tok")
    done

    # A bad entry re-asks instead of dropping out: the list above is
    # still on screen, and retyping the whole command to see it again
    # is needless.
    [ "$bad" = 0 ] && [ "${#sel[@]}" -gt 0 ] && break
  done

  printf '\nabout to delete:\n'
  for tok in "${sel[@]}"; do printf '  [%s] $ %s\n' "$tok" "${ecmd[$((tok - 1))]}"; done
  # Lowercase both: a capital N reads as "type a capital letter" to
  # plenty of people, which is not what the convention means.
  read -e -r -p 'Delete permanently? [y/n] ' ans
  case "$ans" in
    y|Y|yes|YES) ;;
    *) echo "rec-undo: cancelled"; return 0 ;;
  esac

  cp -p "$log" "$log.bak" || { echo "rec-undo: backup failed, nothing changed" >&2; return 1; }

  local del; del="$(IFS=,; printf '%s' "${sel[*]}")"
  if awk -v del="$del" '
      BEGIN { n = split(del, a, ","); for (i = 1; i <= n; i++) kill[a[i] + 0] = 1 }
      {
        if ($0 ~ /^\$ /) {
          c++
          # drop this entry together with the blank line separating it
          if (c in kill) { ink = 1; if (held > 0) held--; next }
          ink = 0
        } else if ($0 ~ /^##### /) {
          ink = 0
        } else if ($0 == "") {
          held++                 # may separate the next entry: decided below
          next
        }
        # A real line inside a deleted entry means the blanks buffered so
        # far were its own output, not a separator for what follows.
        if (ink) { held = 0; next }
        for (k = 0; k < held; k++) print ""
        held = 0
        print
      }
      END { for (k = 0; k < held; k++) print "" }
    ' "$log" > "$log.tmp" && cat "$log.tmp" > "$log"; then
    rm -f "$log.tmp"
    printf 'deleted %d entry(ies). previous log kept as %s.bak\n' \
           "${#sel[@]}" "${log##*/}"
    printf '  (that backup is removed by rec-off or by starting a new log)\n'
  else
    rm -f "$log.tmp"
    echo "rec-undo: rewrite failed; restore with: cp '$log.bak' '$log'" >&2
    return 1
  fi
}

# ---- teardown (no exit / Ctrl+D needed) ----
rec-off() {
  __REC_CLEAN_BAK "${REC_DIR:-${RECLOG%/*}}"
  unset RECLOG REC_VERSION
  unset -f run __REC_EXEC __REC_FMT __REC_STRIP __REC_PIPE_GUARD \
           __REC_CLEAN_BAK rec-help rec-undo rec-off
  echo "recorder off (log files are kept on disk)"
}

echo "rec.sh v$REC_VERSION"
echo "recording -> $RECLOG"
echo "usage: run <command>    (details: rec-help)"
echo "stop:  rec-off"
