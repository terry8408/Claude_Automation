# rec.sh — Terminal Work Recorder

Records commands and their output into a clean text log, so a support
session or an RMA investigation leaves reusable written evidence.

Only commands prefixed with `run` are recorded. Type trial-and-error
commands normally; prefix a command with `run` when the result is worth
keeping. The log ends up in `$HOME/rec_logs/YYYYmmdd_HHMMSS.log`.

> This document is in English on purpose. The Linux virtual console
> (tty) font cannot render CJK glyphs, so Korean shows up as broken
> boxes on a physical server console. It is a console-font limitation,
> not a file-encoding problem — the same UTF-8 text renders fine over
> an SSH client such as MobaXterm. A Korean guide lives in
> [`README.md`](README.md), for reading on a normal workstation.

---

## Install

One line per machine:

```bash
curl -fsSL https://raw.githubusercontent.com/terry8408/Claude_Automation/main/rec/install.sh | bash
source ~/.bashrc              # or just log in again
rec-on
```

`install.sh` writes a `rec-on` function into `~/.bashrc`. Re-running it
replaces the existing block rather than appending, so it is safe to run
again at any time.

| Option | Effect |
| --- | --- |
| (none) | install into `~/.bashrc` — this user only |
| `--system` | install into `/etc/profile.d/rec.sh` — all users |
| `--uninstall` | remove `rec-on` and the cache. **Work logs are kept** |
| `--purge` | `--uninstall` plus deleting the logs (counts them, asks y/N) |
| `--help` | usage |

Pass options after `bash -s --`:

```bash
curl -fsSL .../install.sh | bash -s -- --uninstall
```

### What rec-on does

It replaces `source rec.sh` as the entry point. In order, it:

1. fetches the current `rec.sh` from GitHub (`curl`)
2. caches it at `~/.cache/rec/rec.sh`
3. falls back to that cache when the network is unreachable
4. sources it, defining `run` / `rec-off` / `rec-help` in your shell

**The block installed into `~/.bashrc` never changes**, so every session
picks up the current rec.sh by itself — there are no copies left to keep
in sync.

The cache fallback exists because this tool is usually wanted *while
something is already broken*. An unresponsive network is given up on
after 5 seconds rather than hanging.

> Note: `raw.githubusercontent.com` caches for 5 minutes, so a change to
> rec.sh takes up to that long to reach machines.

### Usage

```bash
rec-on                        # asks resume-or-new if a log exists
rec-on -r                     # resume the latest log straight away

run nvidia-smi -L
run 'nvidia-smi -q | egrep -i "Serial|Bus"'

cat "$RECLOG"                 # everything recorded so far
rec-off                       # stop recording (log files are kept)
```

### Which shells see rec-on

Installed into `~/.bashrc` it is available in essentially any
interactive shell. `--system` (`/etc/profile.d`) is read by **login
shells only**.

| Situation | Login shell? | `~/.bashrc` | `--system` |
| --- | --- | --- | --- |
| Console (tty) login | yes | works | works |
| SSH session | yes | works | works |
| `su - user`, `sudo -i` | yes | works | works |
| `bash` inside an existing session | no | works | **no** |
| `su user` (no hyphen) | no | works | **no** |
| `ssh host 'cmd'` (non-interactive) | no | no | no |

For machines reached only by console or SSH both cover everything, so
`--system` is worth it only when several accounts share a machine.

## Other ways to install

**git clone** — when you want the source alongside the other tools:

```bash
git clone https://github.com/terry8408/Claude_Automation.git
cd Claude_Automation/rec
source rec.sh                 # note: SOURCE it, do not execute it
```

**Single file** — for air-gapped machines:

```bash
scp rec.sh user@server:~/     # then, on the server: source ~/rec.sh
```

rec.sh is deliberately self-contained: one file is enough, and the
help text is embedded so `rec-help` works without these documents.

## Versioning

Every log header records the version that produced it:

```
##### rec.sh v1.2.0 | session started: 2026-11-21 13:03:34 (/dev/tty1) #####
```

Installations update themselves, so without this you could not tell
later which behaviour a given log reflects. Resuming a log (`-r`) after
an update writes a fresh header, leaving the version boundary visible
at the exact point it changed. Also available in `$REC_VERSION`.

`REC_VERSION` near the top of rec.sh must be bumped whenever recording
behaviour changes — that is what makes the stamp meaningful.

---

## Why it must be sourced

`source rec.sh` defines `run` and `rec-off` **in your current shell**.
Executing `./rec.sh` would define them inside a child shell that exits
immediately, leaving nothing behind — so running it directly just prints
this help and stops.

The script detects the difference by comparing `$0` with
`${BASH_SOURCE[0]}`: they match only when the file is executed.

---

## Starting and resuming

| Command | Behaviour |
| --- | --- |
| `rec-on` | Lists previous logs and asks which one to resume |
| `rec-on -n` | Always start a **new** log file, no prompt |
| `rec-on -r` | Always **resume** the most recent log, no prompt |
| `rec-on --help` | Print the help text and stop |
| `./rec.sh` | Print the help text and stop (see above) |

A timestamp filename says nothing about what was being investigated, so
the list shows **the last three commands of each log**:

```
Previous logs in /root/rec_logs
  1) 20261121_125000.log        3 cmds    16K  2026-11-21 12:50
       nvidia-smi -q
       storcli /call show all
       smartctl -a /dev/sdd
  2) 20261121_123801.log        0 cmds    4.0K  2026-11-21 12:38
       (nothing recorded)
  n) start a NEW log
Resume which? [n]
```

Ordering is by modification time, so a log you resumed moves to the top.
It is capped at five because each entry takes four lines, and more than
that pushes the prompt off an 80x25 console.

A reboot starts a fresh shell, so the functions are gone and you must
source again. Use `source rec.sh -r` to keep appending to the previous
log. A separator marks the boundary so sessions stay distinguishable:

```
##### session resumed: 2026-07-08 13:00:00 (/dev/tty1) #####
```

**Log location.** `$HOME/rec_logs/` — a fixed absolute path, so it does
not matter which directory you source from. Override it with:

```bash
REC_DIR=/your/absolute/path source rec.sh
```

The current log path is always in `$RECLOG`.

---

## Recording commands

Simple commands need no quoting:

```bash
run lsblk
run smartctl -a /dev/sdd
run grep -c "Chassis Serial" /var/log/syslog
```

Anything involving shell syntax — pipes, redirects, `;`, `&&` — must be
quoted **as a whole**:

```bash
run 'nvidia-smi -q | egrep -i "Serial|Bus"'
run 'storcli /call show all | grep Status'
run 'dmesg | tail -50 > /tmp/dmesg.txt; wc -l /tmp/dmesg.txt'
```

Without the quotes the outer shell splits the pipeline *before* `run` is
called, so only the part before the first `|` reaches the recorder and
the rest never appears in the log.

### Forgetting the quotes is refused

What makes this dangerous is that it is not an error. The screen shows
correctly filtered output while the first stage alone is what reached
the recorder — so recording it would file that command's full
unfiltered output as evidence, under a command line nobody typed.

So `run` checks whether its own stdout is a pipe and refuses the line:

```
$ run nvidia-smi -q | egrep -i "Serial|Bus"
rec: REFUSED   the shell split this line at '|' before run saw it.
rec:           nothing was run, and nothing was recorded.
rec:           retype it with the whole command quoted:
rec:             run 'nvidia-smi -q | egrep -i "Serial|Bus"'
```

**Nothing executed and the log was not touched**, so retyping the
suggested line is the whole fix — there is no state to undo and no
half-finished command. The suggestion adapts to the quotes already in
the command, so it is always a line that works as printed:

| the command contains | suggested as |
|---|---|
| no quotes | `run 'cmd \| grep x'` |
| `'...'` | `run "cmd \| grep 'x'"` |
| `"..."` | `run 'cmd \| grep "x"'` |

The message goes to stderr, so it never pollutes output flowing down the
pipe, and a plain file redirect (`run cmd > file`) is left alone — a pipe
is told apart from a file by testing stdout for a FIFO.

Until 1.1.1 the line was run anyway and the entry tagged
`##### INCOMPLETE ... #####`. That left a wrong entry in the evidence
file that had to be deleted with `rec-undo` afterwards, so the log was
dirty by default. Refusing keeps the log clean.

### Why the quotes cannot be added for you

The tail of the pipeline cannot be recovered inside `run`: by the time
any shell function runs, the shell has already parsed and split the
line, and the downstream command is a separate process that was
started independently.

Adding the quotes earlier — from a readline binding on Enter, before
the shell parses the line — does work, and was tested. It was not
adopted because the rewritten line is what lands in **history**:
recalling it with the up arrow or `Ctrl-R` feeds the already-quoted
line back in, it gets quoted a second time, and the command breaks.
Telling an already-quoted line from one that needs quoting means
reimplementing the shell's own quote parsing inside the script.

Multi-line input (a heredoc, or a trailing `\`) breaks under that
scheme too: the wrap stops the shell continuing the line, and the
follow-up lines execute as bare commands.

### The quoting rule worth memorising

Inside `'...'`, use `"..."` for the inner quotes — **never `'...'`
again**:

```bash
run 'nvidia-smi -q | egrep -i "Serial|Bus"'    # GOOD
run "nvidia-smi -q | egrep -i 'Serial|Bus'"    # GOOD
run 'nvidia-smi -q | egrep -i 'Serial|Bus''    # BROKEN
```

The broken line is not a recorder problem and cannot be fixed inside the
script. The shell cannot nest single quotes, so it closes the first
quote at the second `'`, treats the `|` as a real pipe, and tries to run
`Bus` as a separate command — all before `run` ever executes:

```
run 'nvidia-smi -q | egrep -i Serial'  |  Bus
                                       ↑ real pipe   ↑ separate command
```

Symptom: `Command 'bus' not found` together with a truncated line in the
log. If you genuinely need single quotes inside single quotes, close and
reopen them:

```bash
run 'egrep -i '\''Serial|Bus'\'' /tmp/gpu.txt'
```

Note that `"..."` lets the **outer** shell expand `$VAR` and `` `cmd` ``
before the recorder sees them, so the log stores the expanded text.
Prefer `'...'` when you want the command recorded exactly as typed.

A command whose path contains spaces needs inner quotes too, because a
single argument is parsed as a command line:

```bash
run '"/opt/my tool.sh" --flag'
```

---

## How arguments are handled

`run` dispatches on the number of arguments it receives:

- **One argument** — treated as a command *line* and evaluated, so
  pipes, redirects and other shell syntax work. Logged verbatim.
- **Several arguments** — passed straight to `command`, which needs no
  quoting and cannot re-split the arguments. The quoting is restored in
  the log, so the recorded line stays replayable:

  ```
  run grep -c "Chassis Serial" file
  →  $ grep -c 'Chassis Serial' file
  ```

  Only arguments that need quoting get it, so ordinary commands look
  unchanged in the log.

  The outer shell strips quotes before `run` is called, so the quote
  character you typed cannot be recovered: `"..."` is always logged as
  `'...'`. That is deliberate. Single quotes are what the quoting rule
  above tells you to use, and unlike `"..."` they cannot re-expand
  `$VAR` or `` `cmd` `` if the line is replayed later.

  Since 1.1.1 the log uses `'...'` instead of per-character backslash
  escaping. Both replay identically, but the old form did not read as
  the command that ran — which matters for grep patterns, the thing
  this tool records most:

  ```
  run grep -E "(Serial|Bus).*[0-9]" file
  before  $ grep -E \(Serial\|Bus\).\*\[0-9\] file   # reads as another regex
  now     $ grep -E '(Serial|Bus).*[0-9]' file
  ```

  An argument containing a literal `'`, a newline or a control
  character still falls back to `$'...'` escaping, which keeps the
  whole entry on one line.

The command text is taken from the shell's arguments, never scraped from
the screen, so tab-completion, arrow-key editing and paste cannot
corrupt what gets recorded.

---

## Verified shell syntax

All of the following are recorded and executed correctly:

| Syntax | Example |
| --- | --- |
| Pipe | `run 'dmesg \| tail -20'` |
| Redirect | `run 'nvidia-smi > /tmp/gpu.txt; cat /tmp/gpu.txt'` |
| Sequencing | `run 'echo a; echo b'` |
| Conditionals | `run 'true && echo yes \|\| echo no'` |
| Variables | `run 'echo "home=$HOME"'` |
| Substitution | `` run 'echo "n=$(nproc)"' `` and backticks |
| Globs | `run 'ls /dev/nvidia*'`, `?`, `[abc]`, `{1..3}` |
| Tilde | `run 'ls ~'` |
| Subshell | `run '(cd /etc && pwd)'` |
| Escapes | `run 'printf "a\tb\n"'`, `run 'echo "price: \$5"'` |
| Both quote styles | nested either way, per the rule above |

---

## Output cleaning

Plenty of commands emit colour (`ls`, `grep --color`, `systemctl`, some
vendor tools). It looks fine on screen, but **saving that output to a
file embeds the control characters**:

```
on screen:  Serial OK / Bus FAIL           <- green / red
in file:    Serial ^[[0;32mOK^[[0m / Bus ^[[0;31mFAIL^[[0m
```

Those `^[[0;32m` sequences follow the text into a ticket or an email to
the manufacturer. `ansi2txt` strips them, leaving clean text:

```bash
apt install colorized-logs      # Debian / Ubuntu
```

**It is optional.** Without it the script passes output through
unchanged — everything still works, the log just keeps the escapes.

Output is written to the screen and the file at the same time (`tee -a`),
so you see results live while they are recorded.

---

## Removing a wrongly recorded command

For a typo or a command that should not stay in the evidence:

```bash
rec-undo
```

It shows the last five entries, each with up to 10 lines of its output,
and asks which to drop:

```
Last 3 of 3 recorded commands in 20261121_130334.log

  [1] $ nvidia-smi
      | Sat Nov 21 13:03:39 2026
      ... (9 more lines)

  [2] $ nvidia-sm -q
      | Command 'nvidia-sm' not found

  [3] $ dmidecode -t system
      | # dmidecode 3.3
      ... (9 more lines)

Delete which?  e.g.  2    several:  1 3  or  1,3    (Enter to cancel) 2
```

Spaces and commas both separate numbers. A bad entry re-asks rather than
exiting, since the list is still on screen. Enter cancels. The selection
is shown once more and confirmed before anything is written.

Entry boundaries are found by looking for lines starting with `$ `, which
output could in principle imitate. Two things guard against that: every
deletion is displayed in full and confirmed, and the previous log is kept
as `<name>.bak`. Only entries from the list above can be chosen, so
nothing unseen is ever removed.

That `.bak` is a short-term safety net, not an archive — stale near-copies
of evidence are worse than useless when reading logs back, so it is
removed by `rec-off` and when a new log starts. **A resumed log keeps its
`.bak`**, since that work is still in progress. To keep one, copy it
elsewhere before ending the session.

## Stopping

```bash
rec-off
```

Removes `run`, `rec-off`, the internal helpers and `$RECLOG` from the
shell. **Log files on disk are kept.** No `exit` or Ctrl+D needed —
useful when you want to stop recording but keep working in the same
session.

---

## Using several ttys

Shell functions are per-process, so a second tty cannot reuse the `run`
function sourced on the first one. On the second tty run:

```bash
source rec.sh -r
```

to append to the **same** log file. Use the ttys one at a time; append
mode (`tee -a`) keeps the two from overwriting each other, but
interleaved concurrent writes would still be confusing to read.

---

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| `run: command not found` | The script was executed instead of sourced, or a new shell was opened. Run `source rec.sh -r`. |
| `Command 'bus' not found` | Nested single quotes. See the quoting rule above. |
| Log line stops at the first `\|` | Same cause — the outer shell split the pipeline. |
| `<command>: command not found` where the whole line is the name | A quoted command line reached `command` instead of being evaluated. Upgrade to the current version, which evaluates single arguments. |
| Log full of `ESC[0m` sequences | `ansi2txt` is missing — install `colorized-logs`. |
| Korean text is broken boxes on the console | tty font limitation, not the file. Read the docs over SSH instead. |
