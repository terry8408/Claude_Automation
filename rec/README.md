# rec.sh — 터미널 작업 기록기

명령어와 그 출력을 **깨끗한 텍스트 로그로 남기는** 셸 스크립트입니다.
장애 대응이나 RMA 조사처럼 "무엇을 확인했는지" 증거로 남겨야 하는 작업에
쓰려고 만들었습니다.

`run`을 붙인 명령만 기록됩니다. 시행착오로 이것저것 쳐보는 명령은 그냥
치고, **증거로 남길 가치가 있는 명령에만** `run`을 붙이면 됩니다.
로그는 `$HOME/rec_logs/YYYYmmdd_HHMMSS.log`에 쌓입니다.

> 영어 레퍼런스는 [`rec-help.md`](rec-help.md)에 있습니다. 스크립트에
> 내장된 `rec-help` 도움말도 영어인데, 이는 리눅스 콘솔(tty) 폰트가
> 한글 글리프를 렌더링하지 못해 실제 서버 콘솔에서는 한글이 깨진 네모로
> 보이기 때문입니다. 파일 인코딩 문제가 아니라 콘솔 폰트의 한계라,
> MobaXterm 같은 SSH 클라이언트로 접속하면 같은 UTF-8 텍스트가 정상적으로
> 보입니다. 이 문서는 워크스테이션에서 읽는 용도입니다.

---

## 설치

머신마다 **한 줄만** 실행하면 끝납니다.

```bash
curl -fsSL https://raw.githubusercontent.com/terry8408/Claude_Automation/main/rec/install.sh | bash
source ~/.bashrc              # 또는 다시 로그인
rec-on
```

`install.sh`는 `~/.bashrc`에 `rec-on` 함수를 심습니다. 여러 번 실행해도
중복 추가되지 않으므로(기존 블록을 교체) 그대로 재실행하시면 됩니다.

| 옵션 | 동작 |
| --- | --- |
| (없음) | `~/.bashrc`에 설치 — 해당 계정만 |
| `--system` | `/etc/profile.d/rec.sh`에 설치 — 전체 계정 |
| `--uninstall` | `rec-on`과 캐시 제거. **작업 로그는 보존** |
| `--purge` | `--uninstall` + 로그까지 삭제 (개수 확인 후 y/N) |
| `--help` | 도움말 |

옵션을 붙일 때는 `bash -s --` 뒤에 씁니다.

```bash
curl -fsSL .../install.sh | bash -s -- --uninstall
```

### `rec-on`이 하는 일

기존의 `source rec.sh`를 대체하는 **진입점**입니다. 순서대로:

1. GitHub에서 최신 `rec.sh`를 받아옴 (`curl`)
2. `~/.cache/rec/rec.sh`에 캐시로 저장
3. 네트워크가 죽어 있으면 캐시본을 대신 사용
4. 그 파일을 `source` 해서 `run` / `rec-off` / `rec-help`를 현재 셸에 정의

**`~/.bashrc`에 들어가는 이 블록은 앞으로 바뀌지 않습니다.** rec.sh를 아무리
고쳐도 각 머신은 다음 `rec-on` 때 자동으로 최신을 씁니다. 즉 **복사본을
일일이 업데이트할 일이 없어집니다.**

캐시 폴백이 있는 이유는, 이 도구가 보통 **뭔가 고장난 상황에서** 필요하기
때문입니다. GitHub이 안 열려도 한 번이라도 받아둔 적이 있으면 동작합니다.
응답 없는 네트워크에서는 5초 후 포기하므로 멈춰 있지 않습니다.

> 참고: `raw.githubusercontent.com`은 5분간 캐시되므로, rec.sh를 고친 뒤
> 서버에 반영되기까지 최대 5분 걸립니다.

### 사용

```bash
rec-on                        # 이전 로그가 있으면 이어쓸지 물어봄
rec-on -r                     # 이전 로그에 바로 이어쓰기

run nvidia-smi -L
run 'nvidia-smi -q | egrep -i "Serial|Bus"'

cat "$RECLOG"                 # 지금까지 기록된 내용 전체
rec-off                       # 기록 중지 (로그 파일은 그대로 남습니다)
```

### `rec-on`이 어느 셸에서 뜨는가

`~/.bashrc`에 설치하면 **대화형 셸이면 거의 다** 뜹니다. `--system`
(`/etc/profile.d`)은 **로그인 셸에서만** 읽힙니다.

| 상황 | 로그인 셸? | `~/.bashrc` | `--system` |
| --- | --- | --- | --- |
| 콘솔(tty) 로그인 | O | 동작 | 동작 |
| SSH 접속 | O | 동작 | 동작 |
| `su - user`, `sudo -i` | O | 동작 | 동작 |
| 로그인 후 `bash` 입력 | X | 동작 | **안 됨** |
| `su user` (하이픈 없이) | X | 동작 | **안 됨** |
| `ssh host '명령'` (비대화형) | X | 안 됨 | 안 됨 |

서버를 콘솔이나 SSH로만 쓰신다면 두 방식 모두 커버되므로, 한 장비를 여러
계정이 쓸 때만 `--system`을 고려하시면 됩니다.

## 신규 OS에 세팅할 때

최소 설치 이미지에는 `curl`이 없을 수 있습니다.

```bash
apt install -y curl                  # 필수
apt install -y colorized-logs        # 선택 (아래 설명)
curl -fsSL https://raw.githubusercontent.com/terry8408/Claude_Automation/main/rec/install.sh | bash
source ~/.bashrc
rec-on
```

## 기존에 rec.sh를 복사해 쓰던 환경에서

```bash
curl -fsSL https://raw.githubusercontent.com/terry8408/Claude_Automation/main/rec/install.sh | bash
source ~/.bashrc
rec-on                               # 'rec.sh v1.1.1' 이 뜨면 정상
```

그리고 **예전에 복사해둔 rec.sh는 지우세요.** 습관적으로 그걸 `source` 하면
파이프라인 버그가 있는 구버전을 쓰게 됩니다.

```bash
ls ~/rec.sh ~/*/rec.sh 2>/dev/null   # 찾아서 삭제
```

기존 로그(`~/rec_logs/`)는 **그대로 유지**되고 `rec-on -r`로 이어쓸 수
있습니다. 다만 예전 로그에는 버전 헤더가 없고, 앞으로 생성되는 것부터 찍힙니다.

## 그 밖의 설치 방법

**git clone** — 여러 도구를 같이 쓰거나 소스를 직접 두고 볼 때.

```bash
git clone https://github.com/terry8408/Claude_Automation.git
cd Claude_Automation/rec
source rec.sh                 # 실행(./rec.sh)이 아니라 source 해야 합니다
```

**단일 파일 복사** — 폐쇄망 등 네트워크가 없는 장비.

```bash
scp rec.sh user@server:~/     # 서버에서: source ~/rec.sh
```

rec.sh는 **파일 하나만 있어도 완결되게** 만들어져 있습니다. 도움말(`rec-help`)도
스크립트에 내장돼 있어 이 문서 없이도 사용법을 볼 수 있습니다.

## 버전 확인

로그 헤더에 **어느 버전이 만든 기록인지** 찍힙니다.

```
##### rec.sh v1.1.1 | session started: 2026-11-21 13:03:34 (/dev/tty1) #####
```

자동 업데이트 방식이라 시간이 지나면 "이 로그가 어떤 동작의 산출물인지"가
흐려질 수 있는데, 이 헤더가 그걸 막아줍니다. 이어쓰기(`-r`) 중간에 버전이
올라가면 그 지점에 새 헤더가 찍혀 경계가 남습니다. 현재 버전은
`$REC_VERSION`에도 들어 있습니다.

---

## 왜 `source` 해야 하나요

`source rec.sh`는 `run`과 `rec-off` 함수를 **현재 셸에** 정의합니다.
`./rec.sh`로 실행하면 자식 셸에 정의됐다가 그 셸이 끝나면서 같이 사라지므로
아무것도 남지 않습니다. 그래서 직접 실행하면 도움말만 출력하고 종료합니다.

스크립트는 `$0`와 `${BASH_SOURCE[0]}`를 비교해 이를 구분합니다. 두 값은
파일을 실행했을 때만 일치합니다.

---

## 시작과 이어쓰기

| 명령 | 동작 |
| --- | --- |
| `rec-on` | 이전 로그 목록을 보여주고 어느 것을 이어쓸지 물어봄 |
| `rec-on -n` | 항상 **새 로그** 파일로 시작 (묻지 않음) |
| `rec-on -r` | 항상 최신 로그에 **이어쓰기** (묻지 않음) |
| `rec-on --help` | 도움말 출력 후 종료 |
| `./rec.sh` | 도움말 출력 후 종료 (위 설명 참고) |

`rec-on`을 그냥 치면 최근 로그 5개를 보여줍니다. 파일명이 타임스탬프뿐이라
어떤 작업이었는지 알 수 없으므로, **각 로그의 마지막 명령 3개**를 같이
보여줍니다.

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

목록은 **최종 수정 시각 순**입니다 — 오래된 로그에 이어쓰면 그게 맨 위로
올라옵니다. 5개로 제한한 이유는 한 항목이 4줄이라, 그 이상이면 80x25 물리
콘솔에서 프롬프트가 화면 밖으로 밀려나기 때문입니다.

**재부팅한 경우.** 새 셸이 뜨면서 함수가 사라지므로 `rec-on`을 다시 해야
합니다. `rec-on -r`를 쓰면 이전 로그에 계속 이어서 기록합니다. 세션 경계는
아래 구분선으로 표시되어 나중에 봐도 어디서 끊겼는지 알 수 있습니다.

```
##### rec.sh v1.1.1 | session resumed: 2026-11-21 13:00:00 (/dev/tty1) #####
```

**로그 위치.** `$HOME/rec_logs/` 고정 절대 경로라 어느 디렉터리에서
source 하든 동일합니다. 바꾸려면:

```bash
REC_DIR=/원하는/절대경로 source rec.sh
```

현재 로그 파일 경로는 항상 `$RECLOG`에 들어 있습니다.

---

## 명령 기록하기

단순한 명령은 따옴표 없이 그대로 씁니다.

```bash
run lsblk
run smartctl -a /dev/sdd
run grep -c "Chassis Serial" /var/log/syslog
```

파이프, 리다이렉트, `;`, `&&` 등 **셸 문법이 들어가면 명령 전체를
따옴표로 감싸야** 합니다.

```bash
run 'nvidia-smi -q | egrep -i "Serial|Bus"'
run 'storcli /call show all | grep Status'
run 'dmesg | tail -50 > /tmp/dmesg.txt; wc -l /tmp/dmesg.txt'
```

따옴표가 없으면 바깥 셸이 `run`을 호출하기 **전에** 파이프라인을 먼저
쪼개버립니다. 그러면 첫 `|` 앞부분만 기록기에 전달되고 나머지는 로그에
아예 남지 않습니다.

### 따옴표를 빼먹으면 경고합니다

이게 위험한 이유는 **에러가 안 나기 때문**입니다. 화면에는 제대로 걸러진
결과가 보이는데, 로그에는 명령줄도 출력도 틀린 게 남습니다. 나중에 로그를
열어볼 때야 — 장비를 이미 반납한 뒤일 수도 있고 — 발견됩니다.

그래서 `run`이 자기 stdout이 파이프인지 보고 그 자리에서 알려줍니다.

```
$ run nvidia-smi -q | egrep -i "Serial|Bus"
rec: WARNING  the shell split this line at '|' before run saw it.
rec:          only the part before '|' is recorded, unfiltered.
rec:          record it as one unit:
rec:            run 'nvidia-smi -q | egrep -i "Serial|Bus"'
```

**고친 명령을 그대로 보여주니** 복사해서 다시 실행하면 됩니다. 로그에도
결함이 기록되어, 증거가 스스로 불완전함을 신고합니다.

```
##### INCOMPLETE: line was split at a pipe; output below is unfiltered #####
```

경고는 stderr로 나가므로 파이프로 넘어가는 출력을 오염시키지 않습니다.
`run cmd > file` 같은 **정상적인 파일 리다이렉트는 경고하지 않습니다**
(stdout이 FIFO인지로 구분).

파이프라인의 뒷부분은 `run` 안에서 복구할 방법이 없습니다. 셸이 함수에
전달조차 하지 않기 때문입니다. 그래서 자동으로 고치지 않고 알려만 줍니다.

### 꼭 기억할 따옴표 규칙

`'...'` 안에서는 `"..."`를 쓰세요. **`'...'`를 또 쓰면 안 됩니다.**

```bash
run 'nvidia-smi -q | egrep -i "Serial|Bus"'    # 정상
run "nvidia-smi -q | egrep -i 'Serial|Bus'"    # 정상
run 'nvidia-smi -q | egrep -i 'Serial|Bus''    # 깨짐
```

마지막 줄은 **스크립트 버그가 아니고, 스크립트 안에서 고칠 수도 없습니다.**
셸은 작은따옴표를 중첩할 수 없어서, 두 번째 `'`에서 첫 따옴표를 닫고 `|`를
진짜 파이프로 해석한 뒤 `Bus`를 별개 명령으로 실행하려 합니다. 이 모든 게
`run`이 호출되기도 전에 일어납니다.

```
run 'nvidia-smi -q | egrep -i Serial'  |  Bus
                                       ↑ 진짜 파이프  ↑ 별개 명령
```

증상은 `Command 'bus' not found`와 함께 로그에 잘린 명령줄이 남는 것입니다.
작은따옴표 안에 작은따옴표를 꼭 써야 한다면 닫았다 다시 열면 됩니다.

```bash
run 'egrep -i '\''Serial|Bus'\'' /tmp/gpu.txt'
```

`"..."`를 쓰면 **바깥 셸이** `$VAR`와 `` `cmd` ``를 먼저 확장한 뒤 기록기에
넘깁니다. 즉 로그에는 확장된 결과가 남습니다. 입력한 그대로 남기고 싶으면
`'...'`를 쓰세요.

실행 파일 경로에 공백이 있으면 안쪽 따옴표가 필요합니다. 인자가 하나면
명령줄로 해석하기 때문입니다.

```bash
run '"/opt/my tool.sh" --flag'
```

---

## 인자 처리 방식

`run`은 받은 인자 개수로 동작을 나눕니다.

- **인자 1개** — 명령 *줄*로 보고 평가합니다. 그래서 파이프, 리다이렉트 등
  셸 문법이 동작합니다. 로그에는 입력 그대로 기록됩니다.
- **인자 여러 개** — `command`로 그대로 넘깁니다. 따옴표가 필요 없고 인자가
  다시 쪼개질 일도 없습니다. 로그에는 따옴표를 복원해 기록하므로, 로그를
  복사해 재실행해도 같은 명령이 됩니다.

  ```
  run grep -c "Chassis Serial" file
  →  $ grep -c 'Chassis Serial' file
  ```

  따옴표가 필요한 인자만 처리하므로 평범한 명령은 로그 모양이 그대로입니다.

  바깥 셸이 `run`을 호출하기 전에 따옴표를 떼어내므로, 사용자가 큰따옴표를
  썼는지 작은따옴표를 썼는지는 복원할 수 없습니다. 그래서 `"..."`도 항상
  `'...'`로 기록됩니다. 이건 의도된 동작입니다. 작은따옴표는 위 따옴표
  규칙에서 권장하는 형태이고, `"..."`와 달리 나중에 로그를 재실행할 때
  `$VAR`나 `` `cmd` ``가 다시 전개될 위험이 없습니다.

  **1.1.1에서 바뀐 점**: 이전에는 문자 단위 백슬래시 이스케이프
  (`printf %q`)를 썼습니다. 재실행 결과는 같지만, 로그에 적힌 명령이
  실제로 실행된 명령처럼 **읽히지 않는** 문제가 있었습니다. 이 도구가
  가장 많이 기록하는 grep 패턴에서 특히 심했습니다.

  ```
  run grep -E "(Serial|Bus).*[0-9]" file
  이전  $ grep -E \(Serial\|Bus\).\*\[0-9\] file   # 다른 정규식처럼 보임
  현재  $ grep -E '(Serial|Bus).*[0-9]' file
  ```

  화면에 친 명령과 로그에 적힌 명령이 달라 보이면, RMA 증거로 제출했을 때
  읽는 사람이 다른 명령을 실행한 것으로 오해할 수 있습니다. 로그는 셸에
  붙여넣기만 하는 게 아니라 **사람이 읽는** 증거이므로 읽히는 모양이
  중요합니다.

  인자 안에 작은따옴표(`'`)나 개행, 제어문자가 들어 있으면 여전히
  `$'...'` 형태로 이스케이프합니다. 이렇게 하면 한 항목이 여러 줄로
  쪼개지지 않습니다.

명령 텍스트는 화면에서 긁어오는 게 아니라 **셸이 넘겨준 인자에서** 가져옵니다.
그래서 탭 완성, 방향키 편집, 붙여넣기를 아무리 해도 기록되는 명령이
망가지지 않습니다.

---

## 동작 확인된 셸 문법

아래는 모두 정상 실행 + 정상 기록됩니다.

| 문법 | 예시 |
| --- | --- |
| 파이프 | `run 'dmesg \| tail -20'` |
| 리다이렉트 | `run 'nvidia-smi > /tmp/gpu.txt; cat /tmp/gpu.txt'` |
| 순차 실행 | `run 'echo a; echo b'` |
| 조건 실행 | `run 'true && echo yes \|\| echo no'` |
| 변수 | `run 'echo "home=$HOME"'` |
| 명령 치환 | `` run 'echo "n=$(nproc)"' `` 및 백틱 |
| 글롭 | `run 'ls /dev/nvidia*'`, `?`, `[abc]`, `{1..3}` |
| 틸드 | `run 'ls ~'` |
| 서브셸 | `run '(cd /etc && pwd)'` |
| 이스케이프 | `run 'printf "a\tb\n"'`, `run 'echo "price: \$5"'` |
| 따옴표 중첩 | 위 규칙대로 양방향 모두 |

---

## 출력 정리

많은 명령이 컬러로 출력합니다 (`ls`, `grep --color`, `systemctl`, 일부 벤더
툴). 터미널에서는 예쁘지만 **그 출력을 파일로 저장하면 제어문자가 그대로
박힙니다.**

```
터미널 화면:   Serial OK / Bus FAIL          ← 초록/빨강으로 보임
파일 속 실제:  Serial ^[[0;32mOK^[[0m / Bus ^[[0;31mFAIL^[[0m
```

RMA 로그를 티켓에 붙여넣거나 제조사에 메일로 보낼 때 저 `^[[0;32m`들이 그대로
따라갑니다. `ansi2txt`가 그걸 걸러내 깨끗한 텍스트만 남깁니다.

```bash
apt install colorized-logs      # Debian / Ubuntu
```

**필수는 아닙니다.** 없으면 출력을 그대로 통과시키므로 기능은 전부 동작하고,
로그에 이스케이프 시퀀스가 남을 뿐입니다.

출력은 화면과 파일에 **동시에** 기록되므로(`tee -a`), 결과를 실시간으로
보면서 작업할 수 있습니다.

---

## 잘못 기록한 명령 지우기

오타를 치거나 엉뚱한 명령을 기록했을 때 `rec-undo`로 지웁니다.

```bash
rec-undo
```

최근 기록 5개를 **출력 10줄까지 미리보기**와 함께 보여주고, 어떤 걸 지울지
물어봅니다.

```
Last 3 of 3 recorded commands in 20261121_130334.log

  [1] $ nvidia-smi
      | Sat Nov 21 13:03:39 2026
      | +------------------------------------------+
      ... (9 more lines)

  [2] $ nvidia-sm -q
      | Command 'nvidia-sm' not found

  [3] $ dmidecode -t system
      | # dmidecode 3.3
      ... (9 more lines)

Delete which?  e.g.  2    several:  1 3  or  1,3    (Enter to cancel) 2
```

지우기 전에 대상을 한 번 더 보여주고 확인받습니다. 띄어쓰기(`1 3`)와
쉼표(`1,3`) 둘 다 되고, 잘못 입력하면 목록이 화면에 그대로 있으니 종료하지
않고 다시 물어봅니다. Enter는 취소입니다.

**항목 경계는 `$ `로 시작하는 줄을 기준으로 찾습니다.** 출력에 `$ `로
시작하는 줄이 있으면 오인할 수 있어서, ① 지울 내용을 전부 보여주고
확인받고 ② 덮어쓰기 전에 `.bak`을 남깁니다. 보여준 5개 범위 밖은 선택할 수
없으므로 안 본 것이 지워지는 일은 없습니다.

```
deleted 1 entry(ies). previous log kept as 20261121_130334.log.bak
  (that backup is removed by rec-off or by starting a new log)
```

`.bak`은 **임시 안전망이지 보관본이 아닙니다.** 증거 로그의 낡은 사본이
쌓이면 나중에 읽을 때 오히려 해가 되므로, `rec-off` 할 때와 새 로그를 시작할
때 자동으로 지워집니다. **이어쓰기(resume) 중인 로그의 `.bak`은 유지됩니다**
— 그 작업은 아직 진행 중이니까요. 보관하려면 세션을 끝내기 전에 다른 곳으로
복사하세요.

---

## 기록 중지

```bash
rec-off
```

`run`, `rec-off`, 내부 헬퍼 함수와 `$RECLOG`를 셸에서 제거합니다.
**디스크의 로그 파일은 그대로 남습니다.** `exit`이나 Ctrl+D가 필요 없어서,
같은 세션에서 계속 작업하면서 기록만 멈추고 싶을 때 유용합니다.

---

## 여러 tty에서 쓸 때

셸 함수는 프로세스 단위라 tty1에서 source 한 `run` 함수를 tty2가 재사용할 수
없습니다. tty2에서는 이렇게 실행하세요.

```bash
source rec.sh -r
```

그러면 **같은 로그 파일에** 이어서 기록합니다. 다만 tty는 한 번에 하나씩
쓰시는 게 좋습니다. append 모드(`tee -a`)라 서로 덮어쓰지는 않지만, 동시에
쓰면 로그가 뒤섞여 읽기 어려워집니다.

---

## 문제 해결

| 증상 | 원인 |
| --- | --- |
| `run: command not found` | source 하지 않고 실행했거나, 새 셸이 열렸습니다. `source rec.sh -r` 하세요. |
| `Command 'bus' not found` | 작은따옴표 중첩입니다. 위 따옴표 규칙 참고. |
| 로그가 첫 `\|`에서 잘림 | 같은 원인 — 바깥 셸이 파이프라인을 먼저 쪼갰습니다. |
| 명령줄 전체가 통째로 "not found" | 따옴표로 감싼 명령줄이 평가되지 않고 `command`로 넘어간 경우입니다. 인자 1개를 평가하는 현재 버전으로 업데이트하세요. |
| 로그에 `ESC[0m` 같은 게 잔뜩 | `ansi2txt`가 없습니다. `colorized-logs` 설치. |
| 콘솔에서 한글이 네모로 깨짐 | tty 폰트 한계입니다. 파일 문제가 아니니 SSH로 접속해서 보세요. |
