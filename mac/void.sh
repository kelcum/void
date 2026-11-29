#!/bin/bash

VOID_VERSION="1.5"
VOID_HOME="${VOID_HOME:-$HOME/.void}"
HISTORY_FILE="$VOID_HOME/history.log"
THEME_FILE="$VOID_HOME/theme"
BACKUP_DIR="$VOID_HOME/backups"
export LC_ALL=en_US.UTF-8
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
shopt -s extglob nullglob

COMMANDS=(clean uninstall fix installers purge status disk optimize update speed tools scan virus history remove)
COMMAND_DESC=("clean junk files" "uninstall apps + their leftovers" "remove launch items whose app is gone"
              "old installers in Downloads / Desktop" "dev junk: node_modules, venvs, build caches"
              "live system dashboard" "what's eating your storage" "flush DNS, free memory, rebuild caches..."
              "update everything with Homebrew" "internet speed test (Cloudflare)" "GitHub power tools (btop, dua, Stats...)"
              "suspicious launch agents + login items" "malware second opinion" "what VOID has done" "uninstall VOID itself")

CMD=$(printf '%s' "${1:-}" | tr 'A-Z' 'a-z'); CMD=${CMD#--}
if [[ $CMD == help || $CMD == h || $CMD == '?' ]]; then
    printf '\n  VOID - send your junk to the void\n\n  %-18s%s\n' void "open the menu"
    for i in "${!COMMANDS[@]}"; do printf '  %-18s%s\n' "void ${COMMANDS[i]}" "${COMMAND_DESC[i]}"; done
    echo; exit 0
fi
if [[ -n $CMD && $CMD != __render && $CMD != __selftest ]]; then
    known=0; for c in "${COMMANDS[@]}"; do [[ $c == "$CMD" ]] && known=1; done
    (( known )) || { echo "  unknown command '$CMD' - try: void help"; exit 1; }
fi
if [[ $(uname) != Darwin && -z $VOID_TEST ]]; then
    echo "  this is VOID for macOS - on Windows use the PowerShell version (see the README)"; exit 1
fi
mkdir -p "$VOID_HOME"

E=$'\e'
R="${E}[0m"; BOLD="${E}[1m"; TRACK="${E}[38;2;58;58;78m"
C_TEXT="${E}[38;2;235;235;245m"; C_DIM="${E}[38;2;120;120;145m"; C_WHITE="${E}[38;2;255;255;255m"
C_GOOD="${E}[38;2;74;222;128m";  C_WARN="${E}[38;2;250;204;21m";  C_BAD="${E}[38;2;248;113;113m"

THEME_NAMES=(void inferno matrix ice sakura toxic)
THEME_A=("168 85 247" "255 60 60" "0 255 120" "100 140 255" "255 90 170" "170 255 0")
THEME_B=("34 211 238" "255 190 40" "0 140 70" "190 245 255" "255 195 225" "0 225 190")

set_theme() {
    local i=0 k
    THEME=void
    for k in "${!THEME_NAMES[@]}"; do [[ ${THEME_NAMES[k]} == "$1" ]] && { i=$k; THEME=$1; }; done
    set -- ${THEME_A[i]}; A_R=$1; A_G=$2; A_B=$3
    set -- ${THEME_B[i]}; B_R=$1; B_G=$2; B_B=$3
    C_ACC="${E}[38;2;${B_R};${B_G};${B_B}m"
    C_PUR="${E}[38;2;${A_R};${A_G};${A_B}m"
    SEL_BG="${E}[48;2;$((A_R * 22 / 100));$((A_G * 22 / 100));$((A_B * 22 / 100))m"
    PILL="${E}[48;2;${B_R};${B_G};${B_B}m${E}[38;2;14;14;24m${BOLD}"
}
set_theme "$(cat "$THEME_FILE" 2>/dev/null)"

BLOCK_W=72
SPARK_CHARS='▁▂▃▄▅▆▇█'
NOISE_CHARS='░▒▓█▚▞▀▄'
SPIN_CHARS='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
TAGLINE='s e n d   y o u r   j u n k   t o   t h e   v o i d'
LOGO=(
    '██╗   ██╗ ██████╗ ██╗██████╗ '
    '██║   ██║██╔═══██╗██║██╔══██╗'
    '██║   ██║██║   ██║██║██║  ██║'
    '╚██╗ ██╔╝██║   ██║██║██║  ██║'
    ' ╚████╔╝ ╚██████╔╝██║██████╔╝'
    '  ╚═══╝   ╚═════╝ ╚═╝╚═════╝ '
)
LOGO_W=29

term_size() { COLS=$(tput cols 2>/dev/null || echo 100); ROWS=$(tput lines 2>/dev/null || echo 30); }
pad_for() { local n=$(( (COLS - $1) / 2 )); (( n < 0 )) && n=0; printf -v PAD '%*s' "$n" ''; }
spaces() { printf -v SP '%*s' "$(( $1 > 0 ? $1 : 0 ))" ''; }
rep() { local s; printf -v s '%*s' "$(( $2 > 0 ? $2 : 0 ))" ''; REP=${s// /$1}; }
vislen() {
    local IFS=$E p n=0 first=1
    set -f; local parts=($1); set +f
    for p in "${parts[@]}"; do
        if (( first )); then first=0; else p=${p#*m}; fi
        n=$(( n + ${#p} ))
    done
    VL=$n
}
cls() { printf '\e[H\e[2J'; }
at_row() { printf '\e[%d;1H' "$(( $1 + 1 ))"; }

grad() {
    local text=$1 off=${2:-0} span=${3:-0} shine=${4:--99}
    local n=${#text} i ch p cr cg cb d g out=''
    (( span == 0 )) && span=$n
    local den=$(( span > 1 ? span - 1 : 1 ))
    for (( i = 0; i < n; i++ )); do
        ch=${text:i:1}
        if [[ $ch == ' ' ]]; then out+=' '; continue; fi
        p=$(( (i + off) * 1000 / den )); (( p > 1000 )) && p=1000
        cr=$(( A_R + (B_R - A_R) * p / 1000 )); cg=$(( A_G + (B_G - A_G) * p / 1000 )); cb=$(( A_B + (B_B - A_B) * p / 1000 ))
        if (( shine > -99 )); then
            d=$(( i + off - shine )); (( d < 0 )) && d=$(( -d ))
            if (( d < 5 )); then
                g=$(( (5 - d) * 200 ))
                cr=$(( cr + (255 - cr) * g / 1000 )); cg=$(( cg + (255 - cg) * g / 1000 )); cb=$(( cb + (255 - cb) * g / 1000 ))
            fi
        fi
        out+="${E}[38;2;${cr};${cg};${cb}m${ch}"
    done
    GRAD="$out$R"
}

meter() {
    local pct=${1%.*} w=$2 good=${3:-0} fill lvl f t
    [[ $pct =~ ^-?[0-9]+$ ]] || pct=0
    (( pct < 0 )) && pct=0; (( pct > 100 )) && pct=100
    fill=$(( (w * pct + 50) / 100 )); lvl=$pct; (( good )) && lvl=$(( 100 - pct ))
    rep '━' "$fill"; f=$REP; rep '━' "$(( w - fill ))"; t=$REP
    if (( lvl >= 90 )); then METER="$C_BAD$f$R"
    elif (( lvl >= 75 )); then METER="$C_WARN$f$R"
    elif (( good )); then METER="$C_GOOD$f$R"
    else grad "$f" 0 "$w"; METER=$GRAD; fi
    METER="$METER$TRACK$t$R"
}

spark() {
    local v i out=''
    for v in "$@"; do
        v=${v%.*}; [[ $v =~ ^[0-9]+$ ]] || v=0
        i=$(( v * 8 / 100 )); (( i > 7 )) && i=7
        if (( v >= 90 )); then out+="$C_BAD"; elif (( v >= 60 )); then out+="$C_WARN"; else out+="$C_ACC"; fi
        out+=${SPARK_CHARS:i:1}
    done
    SPARK="$out$R"
}

box() {
    local title=$1 w=$2; shift 2
    local inner=$(( w - 2 )) line head left right
    BOX=()
    if [[ -n $title ]]; then
        grad '╭─ ' 0 "$w"; head=$GRAD
        rep '─' "$(( inner - 3 - ${#title} ))"; grad " ${REP}╮" "$(( ${#title} + 3 ))" "$w"
        BOX+=("$head$BOLD$C_TEXT$title$R$GRAD")
    else
        rep '─' "$inner"; grad "╭${REP}╮"; BOX+=("$GRAD")
    fi
    left="${E}[38;2;${A_R};${A_G};${A_B}m│$R"; right="${E}[38;2;${B_R};${B_G};${B_B}m│$R"
    for line in "$@"; do
        vislen "$line"; spaces "$(( w - 4 - VL ))"
        BOX+=("$left $line$SP $right")
    done
    rep '─' "$inner"; grad "╰${REP}╯"; BOX+=("$GRAD")
}

keys() {
    KEYS=''
    while (( $# >= 2 )); do KEYS+="$PILL $1 $R $C_DIM$2$R   "; shift 2; done
}

selrow() {
    vislen "$1"; spaces "$(( $2 - VL ))"
    SELROW="$SEL_BG${1//"$R"/$R$SEL_BG}$SP$R"
}

limit() {
    local s=$1 n=$2
    if (( ${#s} > n )); then LIMIT="${s:0:$(( n - 1 ))}…"; else spaces "$(( n - ${#s} ))"; LIMIT="$s$SP"; fi
}

fmt_kb() {
    local k=${1%.*}; [[ $k =~ ^[0-9]+$ ]] || k=0
    if   (( k >= 1073741824 )); then SIZE="$(( k / 1073741824 )).$(( k % 1073741824 * 10 / 1073741824 )) TB"
    elif (( k >= 1048576 ));    then SIZE="$(( k / 1048576 )).$(( k % 1048576 * 10 / 1048576 )) GB"
    elif (( k >= 1024 ));       then SIZE="$(( k / 1024 )) MB"
    elif (( k > 0 ));           then SIZE="$k KB"
    else SIZE="0 MB"; fi
}
fmt_rate() {
    local b=${1%.*}; [[ $b =~ ^[0-9]+$ ]] || b=0
    if (( b >= 1048576 )); then RATE="$(( b / 1048576 )).$(( b % 1048576 * 10 / 1048576 )) MB/s"
    elif (( b >= 1024 )); then RATE="$(( b / 1024 )) KB/s"; else RATE="$b B/s"; fi
}
fmt_age() {
    local d=$(( ($(date +%s) - $1) / 86400 ))
    if (( d < 1 )); then AGE=today; elif (( d < 2 )); then AGE=yesterday
    elif (( d < 31 )); then AGE="$d days ago"
    elif (( d < 365 )); then (( d / 30 == 1 )) && AGE='1 month ago' || AGE="$(( d / 30 )) months ago"
    else AGE="$(( d / 365 )).$(( d % 365 * 10 / 365 )) years ago"; fi
}
du_kb() {
    local p total=0 k
    for p in "$@"; do
        [[ -e $p ]] || continue
        k=$(du -sk "$p" 2>/dev/null | awk '{print $1}')
        [[ $k =~ ^[0-9]+$ ]] && total=$(( total + k ))
    done
    KB=$total
}
free_kb() { df -kP "$(data_volume)" 2>/dev/null | awk 'NR==2 {print $4 + 0}'; }
data_volume() { [[ -d /System/Volumes/Data ]] && echo /System/Volumes/Data || echo /; }

say()  { printf '%s  %s%s%s %s%s%s\n' "$P" "$2" "$1" "$R" "$C_TEXT" "$3" "$R"; }
ok()   { say '◆' "$C_GOOD" "$1"; }
warn() { say '▲' "$C_WARN" "$1"; }
fail() { say '■' "$C_BAD" "$1"; }
info() { say '▸' "$C_ACC" "$1"; }
note() { printf '%s  %s%s%s\n' "$P" "$C_DIM" "$1" "$R"; }
log_it() { printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M')" "$1" >> "$HISTORY_FILE" 2>/dev/null; }

OLD_STTY=''
screen_on()  { OLD_STTY=$(stty -g 2>/dev/null); stty -echo -icanon min 0 time 1 2>/dev/null; printf '\e[?1049h\e[?25l'; }
screen_off() { [[ -n $OLD_STTY ]] && stty "$OLD_STTY" 2>/dev/null; OLD_STTY=''; printf '\e[0m\e[?25h\e[?1049l'; }
cooked() { [[ -n $OLD_STTY ]] && stty "$OLD_STTY" 2>/dev/null; printf '\e[?25h'; }
raw()    { stty -echo -icanon min 0 time 1 2>/dev/null; printf '\e[?25l'; }

readbyte() { BYTE=$(dd bs=1 count=1 2>/dev/null | od -An -tx1 | tr -d ' \n'); }
getkey() {
    KEY=''
    readbyte; [[ -z $BYTE ]] && return 1
    case $BYTE in
        1b) readbyte; local b1=$BYTE; readbyte; local b2=$BYTE
            case "$b1$b2" in
                5b41|4f41) KEY=up ;;   5b42|4f42) KEY=down ;;  5b43|4f43) KEY=right ;; 5b44|4f44) KEY=left ;;
                5b48|4f48) KEY=home ;; 5b46|4f46) KEY=end ;;
                5b35) readbyte; KEY=pgup ;; 5b36) readbyte; KEY=pgdn ;;
                '') KEY=esc ;; *) KEY=other ;;
            esac ;;
        0a|0d) KEY=enter ;;
        20) KEY=space ;;
        7f|08) KEY=backspace ;;
        *) printf -v KEY "\\x$BYTE" ;;
    esac
    return 0
}
wait_key() { until getkey; do :; done; }

title() {
    cls; term_size; pad_for "$BLOCK_W"; P=$PAD
    grad '◆ VOID'; local left="$GRAD$C_DIM  ›  $R$BOLD$C_TEXT$1$R"
    local right="$C_DIM$(date +%H:%M)  ·  $USER$R" l line
    vislen "$left"; l=$VL; vislen "$right"; spaces "$(( BLOCK_W - 4 - l - VL ))"
    box '' "$BLOCK_W" "$left$SP$right"
    echo; for line in "${BOX[@]}"; do printf '%s%s\n' "$P" "$line"; done; echo
}
wait_back() { echo; keys 'any key' back; printf '%s  %s\n' "$P" "$KEYS"; wait_key; }
confirm() {
    keys y yes n no
    printf '%s  %s?%s %s%s%s   %s' "$P" "$C_WARN" "$R" "$C_TEXT" "$1" "$R" "$KEYS"
    while true; do wait_key; case $KEY in y|Y) echo; return 0 ;; n|N|esc) echo; return 1 ;; esac; done
}
read_line() {
    printf '%s  %s%s ▸%s ' "$P" "$C_ACC" "$1" "$R"; printf '\e[?25h'; LINE=''
    while true; do
        wait_key
        case $KEY in
            enter) echo; printf '\e[?25l'; return 0 ;;
            esc) echo; printf '\e[?25l'; return 1 ;;
            backspace) if [[ -n $LINE ]]; then LINE=${LINE%?}; printf '\b \b'; fi ;;
            space) LINE+=' '; printf ' ' ;;
            up|down|left|right|pgup|pgdn|home|end|other) ;;
            *) LINE+=$KEY; printf '%s' "$KEY" ;;
        esac
    done
}

picker() {
    local ttl=$1 hint=$2 mode=$3 footer=$4
    local n=${#IT_TEXT[@]} pos=0 off=0 i row=5 view end mark kb above below all
    PICK=-1
    (( n == 0 )) && return 1
    title "$ttl"
    if [[ -n $hint ]]; then note "$hint"; echo; row=7; fi
    if [[ $mode == single ]]; then keys '↑↓' move enter open esc back
    else keys '↑↓' move space select a all enter go esc back; fi
    kb=$KEYS
    while true; do
        term_size
        view=$(( ROWS - row - 6 )); (( view < 3 )) && view=3
        (( pos < off )) && off=$pos
        (( pos >= off + view )) && off=$(( pos - view + 1 ))
        end=$(( off + view )); (( end > n )) && end=$n
        at_row "$row"
        above=''; (( off > 0 )) && above="▲ $off more"
        printf '%s%s      %s%s\e[K\n' "$P" "$C_DIM" "$above" "$R"
        for (( i = off; i < end; i++ )); do
            if [[ $mode == single ]]; then mark=''
            elif (( IT_ON[i] )); then mark="${C_GOOD}●$R  "; else mark="${C_DIM}○$R  "; fi
            if (( i == pos )); then
                selrow " $mark${IT_TEXT[i]}" "$(( BLOCK_W - 2 ))"
                printf '%s %s▌%s%s\e[K\n' "$P" "$C_ACC" "$R" "$SELROW"
            else
                printf '%s   %s%s\e[K\n' "$P" "$mark" "${IT_TEXT[i]}"
            fi
        done
        below=''; (( n - end > 0 )) && below="▼ $(( n - end )) more"
        printf '%s%s      %s%s\e[K\n' "$P" "$C_DIM" "$below" "$R"
        FOOT=''; [[ -n $footer ]] && $footer "$pos"
        printf '%s  %s%s%s\e[K\n' "$P" "$C_TEXT" "$FOOT" "$R"
        printf '%s  %s\e[K\e[J' "$P" "$kb"
        wait_key
        case $KEY in
            up|k)   pos=$(( (pos - 1 + n) % n )) ;;
            down|j) pos=$(( (pos + 1) % n )) ;;
            pgup)   pos=$(( pos - view )); (( pos < 0 )) && pos=0 ;;
            pgdn)   pos=$(( pos + view )); (( pos >= n )) && pos=$(( n - 1 )) ;;
            home)   pos=0 ;;
            end)    pos=$(( n - 1 )) ;;
            space)  [[ $mode != single ]] && IT_ON[pos]=$(( 1 - IT_ON[pos] )) ;;
            a|A)    if [[ $mode != single ]]; then
                        all=0; for (( i = 0; i < n; i++ )); do (( IT_ON[i] )) || all=1; done
                        for (( i = 0; i < n; i++ )); do IT_ON[i]=$all; done
                    fi ;;
            enter)  echo; PICK=$pos; return 0 ;;
            esc)    echo; return 1 ;;
        esac
    done
}
footer_size() {
    local i t=0; for (( i = 0; i < ${#IT_ON[@]}; i++ )); do (( IT_ON[i] )) && t=$(( t + IT_KB[i] )); done
    fmt_kb "$t"; FOOT="selected: $SIZE"
}

to_trash() {
    local p=$1 q dest
    q=${p//\\/\\\\}; q=${q//\"/\\\"}
    osascript -e "tell application \"Finder\" to delete POSIX file \"$q\"" >/dev/null 2>&1
    [[ -e $p || -L $p ]] || return 0
    if [[ $p == "$HOME"/* && -d $HOME/.Trash ]]; then
        dest="$HOME/.Trash/${p##*/}"
        [[ -e $dest || -L $dest ]] && dest="$dest $(date +%H.%M.%S)"
        mv "$p" "$dest" 2>/dev/null
    fi
    [[ ! -e $p && ! -L $p ]]
}
disposable() {
    case $1 in
        "$HOME/Library/Caches/"*|"$HOME/Library/Logs/"*|"$HOME/Library/HTTPStorages/"*|"$HOME/Library/WebKit/"*) return 0 ;;
        "$HOME/Library/Saved Application State/"*|/var/folders/*|/private/var/folders/*) return 0 ;;
    esac
    return 1
}

sys_info() {
    local v major codename
    v=$(sw_vers -productVersion 2>/dev/null); major=${v%%.*}
    case $major in
        26) codename=Tahoe ;; 15) codename=Sequoia ;; 14) codename=Sonoma ;; 13) codename=Ventura ;;
        12) codename=Monterey ;; 11) codename='Big Sur' ;; *) codename='' ;;
    esac
    SYS_OS="macOS $codename $v"; SYS_OS=${SYS_OS//  / }
    SYS_CPU=$(sysctl -n machdep.cpu.brand_string 2>/dev/null)
    SYS_CPU=${SYS_CPU//(R)/}; SYS_CPU=${SYS_CPU//(TM)/}; SYS_CPU=${SYS_CPU%% @*}
    SYS_CORES=$(sysctl -n hw.ncpu 2>/dev/null); [[ $SYS_CORES =~ ^[0-9]+$ ]] || SYS_CORES=1
    SYS_RAM=$(sysctl -n hw.memsize 2>/dev/null); [[ $SYS_RAM =~ ^[0-9]+$ ]] || SYS_RAM=0
    SYS_RAM=$(( SYS_RAM / 1073741824 ))
    SYS_MODEL=$(sysctl -n hw.model 2>/dev/null)
}

drive_info() {
    DRV_NAME=(); DRV_SIZE=(); DRV_FREE=()
    local dev size usedk avail cap mnt name
    while read -r dev size usedk avail cap mnt name; do
        [[ $size =~ ^[0-9]+$ && $avail =~ ^[0-9]+$ ]] || continue
        DRV_NAME+=("${name:-disk}"); DRV_SIZE+=("$size"); DRV_FREE+=("$avail")
    done < <(df -kP "$(data_volume)" 2>/dev/null | awk 'NR==2 {print $1, $2, $3, $4, $5, "-", "Macintosh HD"}'
             df -kP 2>/dev/null | awk '{ i = index($0, "/Volumes/"); if (i) { print $1, $2, $3, $4, $5, "-", substr($0, i + 9); exit } }')
}

J_NAME=("App caches" "Logs" "Xcode DerivedData" "Xcode device support" "Simulator caches" "npm cache" "Discord cache" "Trash")
J_PATHS=("$HOME/Library/Caches" "$HOME/Library/Logs" "$HOME/Library/Developer/Xcode/DerivedData"
         "$HOME/Library/Developer/Xcode/iOS DeviceSupport" "$HOME/Library/Developer/CoreSimulator/Caches" "$HOME/.npm/_cacache"
         "$HOME/Library/Application Support/discord/Cache|$HOME/Library/Application Support/discord/Code Cache|$HOME/Library/Application Support/discord/GPUCache"
         "$HOME/.Trash")
J_HINT=("apps rebuild these" "" "rebuilds on next build" "re-downloads per device" "" "redownloaded if needed" "" "empties it for good")
J_DEF=(1 1 1 0 1 1 1 0)
J_PROC=('' '' Xcode '' Simulator '' Discord '')
J_KB=()
KEEP_CACHES=' com.apple.bird com.apple.cloudd cloudkit com.apple.nsurlsessiond com.apple.akd com.apple.containermanagerd com.apple.icloudhelper com.apple.homed '

open_apps() {
    local line
    OPEN_APPS=$'\n'
    while IFS= read -r line; do lower "$line"; OPEN_APPS+="$LOWER"$'\n'; done < <(lsappinfo list 2>/dev/null |
        sed -n -e 's/^ *[0-9]*) "\(.*\)" ASN:.*/\1/p' -e 's/.*bundleID="\([^"]*\)".*/\1/p')
}
app_open() { [[ $OPEN_APPS == *$'\n'"$1"$'\n'* ]]; }
keep_cache() {
    [[ $KEEP_CACHES == *" $1 "* ]] && return 0
    app_open "$1" && return 0
    case $1 in
        google)          app_open 'google chrome' ;;
        bravesoftware)   app_open 'brave browser' ;;
        firefox|mozilla) app_open firefox ;;
        *)               return 1 ;;
    esac
}
cache_entries() {
    local e
    CACHE_ENTRIES=()
    for e in "$1"/* "$1"/.[!.]*; do lower "${e##*/}"; keep_cache "$LOWER" || CACHE_ENTRIES+=("$e"); done
}
spot_busy() { [[ -n ${J_PROC[$1]} ]] && pgrep -x "${J_PROC[$1]}" >/dev/null 2>&1; }

measure_spot() {
    local IFS='|'; local paths=(${J_PATHS[$1]}); IFS=$' \t\n'
    if (( $1 == 0 )); then
        open_apps; cache_entries "${paths[0]}"
        KB=0; (( ${#CACHE_ENTRIES[@]} )) && KB=$(du -sk "${CACHE_ENTRIES[@]}" 2>/dev/null | awk '{s += $1} END {print s + 0}')
    else
        du_kb "${paths[@]}"
    fi
    J_KB[$1]=$KB
}
junk_total() { local i t=0; for (( i = 0; i < ${#J_NAME[@]}; i++ )); do (( J_DEF[i] )) && t=$(( t + ${J_KB[i]:-0} )); done; JUNK_KB=$t; }

write_logo() {
    local row=$1 shine=${2:--99} i s
    pad_for "$LOGO_W"
    for (( i = 0; i < ${#LOGO[@]}; i++ )); do
        s=-99; (( shine > -99 )) && s=$(( shine - i * 3 / 2 ))
        grad "${LOGO[i]}" 0 0 "$s"; at_row "$(( row + i ))"; printf '%s%s\e[K' "$PAD" "$GRAD"
    done
}
show_portal() {
    local row=$1 half line
    pad_for 60
    for (( half = 1; half <= 30; half += 3 )); do
        spaces "$(( 30 - half ))"; rep '━' "$(( half * 2 ))"
        grad "$SP$REP" 0 60 30; at_row "$row"; printf '%s%s\e[K' "$PAD" "$GRAD"; sleep 0.014
    done
}
show_decrypt() {
    local row=$1 f i j ch s line frames=18
    pad_for "$LOGO_W"
    for (( f = 0; f <= frames; f++ )); do
        for (( i = 0; i < ${#LOGO[@]}; i++ )); do
            line=${LOGO[i]}; s=''
            for (( j = 0; j < ${#line}; j++ )); do
                ch=${line:j:1}
                if [[ $ch == ' ' ]] || (( RANDOM % frames < f )); then s+=$ch; else s+=${NOISE_CHARS:$(( RANDOM % 8 )):1}; fi
            done
            grad "$s" 0 0 "$(( f * 39 / frames - 5 - i ))"; at_row "$(( row + i ))"; printf '%s%s\e[K' "$PAD" "$GRAD"
        done
        sleep 0.03
    done
}
show_dissolve() {
    local row=$1 f i j ch s line roll frames=14
    pad_for "$LOGO_W"
    for (( f = 0; f <= frames; f++ )); do
        for (( i = 0; i < ${#LOGO[@]}; i++ )); do
            line=${LOGO[i]}; s=''
            for (( j = 0; j < ${#line}; j++ )); do
                ch=${line:j:1}; roll=$(( RANDOM % 100 ))
                if [[ $ch == ' ' ]] || (( roll < f * 80 / frames )); then s+=' '
                elif (( roll < f * 130 / frames )); then s+=${NOISE_CHARS:$(( RANDOM % 8 )):1}
                else s+=$ch; fi
            done
            grad "$s"; at_row "$(( row + i ))"; printf '%s%s\e[K' "$PAD" "$GRAD"
        done
        sleep 0.035
    done
}
show_type() {
    local i ch
    pad_for "${#1}"; printf '%s%s' "$PAD" "$2"
    for (( i = 0; i < ${#1}; i++ )); do ch=${1:i:1}; printf '%s' "$ch"; [[ $ch != ' ' ]] && sleep 0.007; done
    printf '%s\n' "$R"
}
show_bar() {
    local w=44 fill spin lab
    fill=$(( w * $1 / 100 ))
    rep '━' "$fill"; grad "$REP" 0 "$w" "$(( ($3 * 2) % (w + 24) - 6 ))"; local bar=$GRAD
    rep '━' "$(( w - fill ))"; bar+="$TRACK$REP$R"
    spin=${SPIN_CHARS:$(( $3 % 10 )):1}
    pad_for "$(( w + 5 ))"; at_row "$BAR_ROW"; printf '%s%s %s%3d%%%s\e[K' "$PAD" "$bar" "$C_TEXT" "$1" "$R"
    lab="$spin $2"; pad_for "${#lab}"; at_row "$(( BAR_ROW + 1 ))"; printf '%s%s%s%s %s%s%s\e[K' "$PAD" "$C_ACC" "$spin" "$R" "$C_DIM" "$2" "$R"
}
show_intro() {
    local top=3 i steps done_pct=0 target frame=0 x lab
    cls; term_size
    show_portal "$(( top + 3 ))"
    show_decrypt "$top"
    write_logo "$top"
    at_row "$(( top + ${#LOGO[@]} + 1 ))"; show_type "$TAGLINE" "$C_DIM"
    BAR_ROW=$(( top + ${#LOGO[@]} + 4 ))
    steps=$(( 3 + ${#J_NAME[@]} ))
    for (( i = 0; i < steps; i++ )); do
        case $i in
            0) lab='reading your hardware'; show_bar "$done_pct" "$lab" "$((frame++))"; sys_info ;;
            1) lab='measuring drives'; show_bar "$done_pct" "$lab" "$((frame++))"; drive_info ;;
            2) lab='counting apps'; show_bar "$done_pct" "$lab" "$((frame++))"; APP_COUNT=$(ls -d /Applications/*.app 2>/dev/null | wc -l | tr -d ' ') ;;
            *) x=$(( i - 3 )); lab="sniffing: $(printf '%s' "${J_NAME[x]}" | tr 'A-Z' 'a-z')"; show_bar "$done_pct" "$lab" "$((frame++))"; measure_spot "$x" ;;
        esac
        target=$(( (i + 1) * 100 / steps ))
        while (( done_pct < target )); do
            done_pct=$(( done_pct + 3 )); (( done_pct > target )) && done_pct=$target
            show_bar "$done_pct" "$lab" "$((frame++))"; sleep 0.008
        done
    done
    for (( x = 0; x < 18; x++ )); do show_bar 100 ready "$((frame++))"; sleep 0.018; done
    junk_total
}
show_outro() {
    cls; term_size; write_logo 3; sleep 0.15; show_dissolve 3
    at_row 6; show_type 'see you in the void.' "$C_ACC"; sleep 0.45
}

MENU_KEYS=(1 2 3 4 5 6 7 8 9 t s v h '?' 0)
MENU_NAMES=("Clean junk" "Uninstall apps" "Fix launch items" "Old installers" "Dev junk" "Live status" "Disk space"
            "Optimize" "Update everything" "Toolbox" "Suspicious scan" "Virus check" "History" "Commands" "Speed test")
MENU_FN=(do_clean do_uninstall do_fix do_installers do_purge do_status do_disk do_optimize do_update do_tools do_scan do_virus do_history do_commands do_speed)
MENU_CMD=(clean uninstall fix installers purge status disk optimize update tools scan virus history '' speed)
MENU_DESC=("app caches, logs, Xcode leftovers, npm + Discord caches, the Trash"
           "search, pick, trash - then sweep what they left in ~/Library"
           "remove launch agents that point at apps you already deleted"
           "dmg / pkg / iso files rotting in Downloads and Desktop"
           "node_modules, venvs, __pycache__ and build caches in your projects"
           "real-time CPU, memory, disk, network, battery + a health score"
           "what's eating your storage - press D inside to explore with dua"
           "flush DNS, free memory, refresh Quick Look, tidy Homebrew"
           "update every Homebrew app and tool at once"
           "GitHub power tools: btop, dua, Stats, Pearcleaner, Mole..."
           "sketchy launch agents, daemons and login items"
           "a second opinion next to XProtect - Malwarebytes or KnockKnock"
           "everything VOID has cleaned, removed and fixed"
           'shortcuts like "void status" you can type in any terminal'
           "how fast is your internet? - Cloudflare speed test with live graphs")
LEFT=(CLEAN 1 2 3 4 5 '' SAFETY s v '')
RIGHT=(SYSTEM 6 7 8 9 0 '' EXTRA t h '?')
NAV_SIDE=(); NAV_ROW=(); NAV_KEY=()
for (( i = 0; i < ${#LEFT[@]}; i++ )); do
    for side in 0 1; do
        if (( side == 0 )); then id=${LEFT[i]}; else id=${RIGHT[i]}; fi
        if [[ -n $id && ! $id =~ ^[A-Z][A-Z]+$ ]]; then NAV_SIDE+=("$side"); NAV_ROW+=("$i"); NAV_KEY+=("$id"); fi
    done
done
SEL=0

menu_index() { local i; MI=-1; for i in "${!MENU_KEYS[@]}"; do [[ ${MENU_KEYS[i]} == "$1" ]] && MI=$i; done; }

move_sel() {
    local cur_side=${NAV_SIDE[SEL]} cur_row=${NAV_ROW[SEL]} i best=-1 bestd=999 d
    case $1 in
        up)   for (( i = ${#NAV_KEY[@]} - 1; i >= 0; i-- )); do
                  (( NAV_SIDE[i] == cur_side && NAV_ROW[i] < cur_row )) && { best=$i; break; }; done
              if (( best < 0 )); then for (( i = ${#NAV_KEY[@]} - 1; i >= 0; i-- )); do (( NAV_SIDE[i] == cur_side )) && { best=$i; break; }; done; fi ;;
        down) for (( i = 0; i < ${#NAV_KEY[@]}; i++ )); do
                  (( NAV_SIDE[i] == cur_side && NAV_ROW[i] > cur_row )) && { best=$i; break; }; done
              if (( best < 0 )); then for (( i = 0; i < ${#NAV_KEY[@]}; i++ )); do (( NAV_SIDE[i] == cur_side )) && { best=$i; break; }; done; fi ;;
        *)    for (( i = 0; i < ${#NAV_KEY[@]}; i++ )); do
                  (( NAV_SIDE[i] == cur_side )) && continue
                  d=$(( NAV_ROW[i] - cur_row )); (( d < 0 )) && d=$(( -d ))
                  (( d < bestd )) && { bestd=$d; best=$i; }
              done ;;
    esac
    (( best >= 0 )) && SEL=$best
}

menu_cell() {
    local id=$1 w=35 up
    if [[ -z $id ]]; then spaces "$w"; CELL=$SP; return; fi
    if [[ $id =~ ^[A-Z][A-Z]+$ ]]; then rep '─' "$(( w - 5 - ${#id} ))"; CELL="  $BOLD$C_PUR$id$R $TRACK$REP$R  "; return; fi
    menu_index "$id"; up=$(printf '%s' "$id" | tr 'a-z' 'A-Z')
    if (( $2 )); then
        selrow "  $BOLD$C_ACC$up$R  $BOLD$C_WHITE${MENU_NAMES[MI]}$R" "$(( w - 1 ))"; CELL="${C_ACC}▌$R$SELROW"
    else
        limit "${MENU_NAMES[MI]}" "$(( w - 6 ))"; CELL="   $C_ACC$up$R  $C_TEXT$LIMIT$R"
    fi
}

main_lines() {
    local i line lp k used
    MAIN=('')
    pad_for "$LOGO_W"; lp=$PAD
    for (( i = 0; i < ${#LOGO[@]}; i++ )); do grad "${LOGO[i]}"; MAIN+=("$lp$GRAD"); done
    pad_for "${#TAGLINE}"; MAIN+=("$PAD$C_DIM$TAGLINE$R" '')
    limit "$SYS_OS" 31; local s1="$BOLD$C_TEXT$LIMIT$R"
    limit "${SYS_CPU:-$SYS_MODEL}" 31; local s2="$C_TEXT$LIMIT$R"
    limit "$SYS_CORES cores · $SYS_RAM GB RAM" 31; local s3="$C_DIM$LIMIT$R"
    local sto=()
    for (( k = 0; k < ${#DRV_NAME[@]} && k < 2; k++ )); do
        used=0; (( DRV_SIZE[k] > 0 )) && used=$(( 100 - DRV_FREE[k] * 100 / DRV_SIZE[k] ))
        meter "$used" 12; fmt_kb "${DRV_FREE[k]}"
        if (( k == 0 )); then limit HD 4; else limit "${DRV_NAME[k]}" 4; fi
        sto+=("$C_TEXT$LIMIT$R $METER $C_DIM$SIZE free$R")
    done
    if (( JUNK_KB > 204800 )); then fmt_kb "$JUNK_KB"; sto+=("$C_WARN$SIZE of junk$R ${C_DIM}· press 1$R")
    else sto+=("${C_GOOD}◆$R ${C_DIM}no junk worth cleaning$R"); fi
    while (( ${#sto[@]} < 3 )); do sto+=(''); done
    (( ${#sto[@]} > 3 )) && sto=("${sto[@]:0:3}")
    box SYSTEM 35 "$s1" "$s2" "$s3"; local bl=("${BOX[@]}")
    box STORAGE 35 "${sto[@]}"; local br=("${BOX[@]}")
    for (( i = 0; i < ${#bl[@]}; i++ )); do MAIN+=("$P${bl[i]}  ${br[i]}"); done
    MAIN+=('')
    local l r
    for (( i = 0; i < ${#LEFT[@]}; i++ )); do
        menu_cell "${LEFT[i]}"  "$(( NAV_SIDE[SEL] == 0 && NAV_ROW[SEL] == i ))"; l=$CELL
        menu_cell "${RIGHT[i]}" "$(( NAV_SIDE[SEL] == 1 && NAV_ROW[SEL] == i ))"; r=$CELL
        MAIN+=("$P$l  $r")
    done
    rep '─' "$BLOCK_W"; MAIN+=("$P$TRACK$REP$R")
    menu_index "${NAV_KEY[SEL]}"; MAIN+=("$P  ${C_ACC}▸$R $C_TEXT${MENU_DESC[MI]}$R")
    keys '↑↓←→' move enter open c "theme: $THEME" q quit; MAIN+=("$P  $KEYS")
}

show_main() {
    local i
    term_size; pad_for "$BLOCK_W"; P=$PAD
    main_lines
    printf '\e[H'
    for (( i = 0; i < ${#MAIN[@]} - 1; i++ )); do printf '%s\e[K\n' "${MAIN[i]}"; done
    printf '%s\e[K\e[J' "${MAIN[${#MAIN[@]}-1]}"
}

read_main_key() {
    local shine=-10
    while true; do
        getkey && return 0
        (( shine <= LOGO_W + 12 )) && write_logo 1 "$shine"
        shine=$(( shine + 3 )); (( shine > 90 )) && shine=-10
    done
}

do_commands() {
    local i
    title Commands; note 'type these in any terminal to jump straight to a tool'; echo
    printf '%s  %s%-18s%s%s%s%s\n' "$P" "$C_ACC" void "$R" "$C_TEXT" "open the menu" "$R"
    for i in "${!COMMANDS[@]}"; do printf '%s  %s%-18s%s%s%s%s\n' "$P" "$C_ACC" "void ${COMMANDS[i]}" "$R" "$C_TEXT" "${COMMAND_DESC[i]}" "$R"; done
    wait_back
}

do_clean() {
    local i before after IFS_OLD p hint
    title 'Clean junk'; info 'measuring...'
    IT_TEXT=(); IT_ON=(); IT_KB=()
    for i in "${!J_NAME[@]}"; do
        measure_spot "$i"; fmt_kb "${J_KB[i]}"; limit "${J_NAME[i]}" 28; spaces "$(( 9 - ${#SIZE} ))"
        if spot_busy "$i"; then
            IT_TEXT+=("$C_TEXT$LIMIT$R$C_DIM$SP$SIZE  $C_WARN${J_PROC[i]} is open - skipped$R"); IT_ON+=(0)
        else
            hint=${J_HINT[i]}; (( i == 0 )) && hint='apps rebuild these · open apps are left alone'
            IT_TEXT+=("$C_TEXT$LIMIT$R$C_DIM$SP$SIZE  $hint$R"); IT_ON+=("${J_DEF[i]}")
        fi
        IT_KB+=("${J_KB[i]}")
    done
    picker 'Clean junk' 'pick what to clean - sizes are what VOID found just now' multi footer_size || return
    title 'Clean junk'
    before=$(free_kb)
    for i in "${!J_NAME[@]}"; do
        (( IT_ON[i] )) || continue
        if spot_busy "$i"; then warn "${J_NAME[i]} skipped: ${J_PROC[i]} is open"; continue; fi
        printf '%s  %s▸%s %scleaning %s...%s' "$P" "$C_ACC" "$R" "$C_TEXT" "${J_NAME[i]}" "$R"
        if [[ ${J_NAME[i]} == Trash ]]; then
            osascript -e 'tell application "Finder" to empty trash' >/dev/null 2>&1
        elif (( i == 0 )); then
            open_apps; cache_entries "${J_PATHS[i]}"
            (( ${#CACHE_ENTRIES[@]} )) && rm -rf "${CACHE_ENTRIES[@]}" 2>/dev/null
        else
            IFS_OLD=$IFS; IFS='|'; local paths=(${J_PATHS[i]}); IFS=$IFS_OLD
            for p in "${paths[@]}"; do
                [[ -d $p ]] && find "$p" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
            done
        fi
        printf '\r\e[K'; ok "${J_NAME[i]} cleaned"
    done
    after=$(free_kb); fmt_kb "$(( after > before ? after - before : 0 ))"
    echo; ok "freed $SIZE  (anything in use or protected by macOS was skipped)"
    log_it "clean: freed $SIZE"
    for i in "${!J_NAME[@]}"; do measure_spot "$i"; done; junk_total; drive_info
    wait_back
}

lower() { LOWER=$(printf '%s' "$1" | tr 'A-Z' 'a-z'); }

collect_apps() {
    local a list=() v i k line meta
    for a in /Applications/*.app /Applications/*/*.app "$HOME/Applications"/*.app "$HOME/Applications"/*/*.app; do list+=("$a"); done
    while IFS= read -r a; do
        case $a in /System/*|/Library/*|/private/*|/usr/*|/opt/*|/Volumes/*|"$HOME/Library/"*|"$HOME/.Trash/"*) continue ;; esac
        list+=("$a")
    done < <(mdfind "kMDItemContentType == 'com.apple.application-bundle'" 2>/dev/null)
    APP_PATH=(); APP_NAME=(); APP_BID=(); APP_EXEC=(); APP_CFNAME=(); APP_KB=(); APP_USED=()
    while IFS= read -r a; do
        [[ -d $a/Contents ]] || continue
        [[ ${a%/*} == *.app* ]] && continue
        [[ $(stat -f %Sf "$a" 2>/dev/null) == *restricted* ]] && continue
        meta=$(/usr/libexec/PlistBuddy -c Print "$a/Contents/Info.plist" 2>/dev/null | awk -F' = ' '
            /^    CFBundleIdentifier = / {b=$2} /^    CFBundleExecutable = / {x=$2} /^    CFBundleName = / {n=$2}
            END {printf "%s\t%s\t%s", b, x, n}')
        IFS=$'\t' read -r v k line <<< "$meta"
        APP_PATH+=("$a"); APP_NAME+=("$(basename "$a" .app)"); APP_BID+=("$v"); APP_EXEC+=("$k"); APP_CFNAME+=("$line")
    done < <(printf '%s\n' "${list[@]}" | sort -u)
    (( ${#APP_PATH[@]} )) || return 0
    while IFS= read -r -d '' v || [[ -n $v ]]; do
        if [[ $v =~ ^[0-9]+$ ]]; then APP_KB+=("$(( v / 1024 ))"); else APP_KB+=(-1); fi
    done < <(mdls -raw -name kMDItemPhysicalSize "${APP_PATH[@]}" 2>/dev/null)
    local tmp waited=0; tmp=$(mktemp -d 2>/dev/null || echo "/tmp/void.$$"); mkdir -p "$tmp"
    for i in "${!APP_PATH[@]}"; do
        (( ${APP_KB[i]:--1} >= 0 )) && continue
        du -sk "${APP_PATH[i]}" > "$tmp/$i" 2>/dev/null &
    done
    while (( waited < 50 )) && [[ -n $(jobs -rp) ]]; do sleep 0.1; waited=$(( waited + 1 )); done
    kill $(jobs -rp) 2>/dev/null; wait 2>/dev/null
    for i in "${!APP_PATH[@]}"; do
        (( ${APP_KB[i]:--1} >= 0 )) && continue
        k=-1; [[ -s $tmp/$i ]] && read -r k v < "$tmp/$i"
        [[ $k =~ ^[0-9]+$ ]] || k=-1
        APP_KB[i]=$k
    done
    rm -rf "$tmp"
    while IFS= read -r -d '' v || [[ -n $v ]]; do
        k=0; [[ $v == 20* ]] && k=$(date -j -f '%Y-%m-%d %H:%M:%S %z' "$v" +%s 2>/dev/null || echo 0)
        APP_USED+=("$k")
    done < <(mdls -raw -name kMDItemLastUsedDate "${APP_PATH[@]}" 2>/dev/null)
    local order=() p=() n=() b=() x=() c=() s=() u=()
    while IFS=$'\t' read -r v i; do order+=("$i"); done < <(for i in "${!APP_PATH[@]}"; do printf '%s\t%s\n' "${APP_USED[i]:-0}" "$i"; done | sort -n)
    for i in "${order[@]}"; do
        p+=("${APP_PATH[i]}"); n+=("${APP_NAME[i]}"); b+=("${APP_BID[i]}"); x+=("${APP_EXEC[i]}")
        c+=("${APP_CFNAME[i]}"); s+=("${APP_KB[i]:--1}"); u+=("${APP_USED[i]:-0}")
    done
    APP_PATH=("${p[@]}"); APP_NAME=("${n[@]}"); APP_BID=("${b[@]}"); APP_EXEC=("${x[@]}")
    APP_CFNAME=("${c[@]}"); APP_KB=("${s[@]}"); APP_USED=("${u[@]}")
}

prune_apps() {
    local i p=() n=() b=() x=() c=() s=() u=()
    for i in "${!APP_PATH[@]}"; do
        [[ -e ${APP_PATH[i]} ]] || continue
        p+=("${APP_PATH[i]}"); n+=("${APP_NAME[i]}"); b+=("${APP_BID[i]}"); x+=("${APP_EXEC[i]}")
        c+=("${APP_CFNAME[i]}"); s+=("${APP_KB[i]}"); u+=("${APP_USED[i]}")
    done
    APP_PATH=("${p[@]}"); APP_NAME=("${n[@]}"); APP_BID=("${b[@]}"); APP_EXEC=("${x[@]}")
    APP_CFNAME=("${c[@]}"); APP_KB=("${s[@]}"); APP_USED=("${u[@]}")
}

LEFTOVER_DIRS=(
    "$HOME/Library/Application Support" "$HOME/Library/Caches" "$HOME/Library/Preferences" "$HOME/Library/Preferences/ByHost"
    "$HOME/Library/Saved Application State" "$HOME/Library/Containers" "$HOME/Library/Group Containers"
    "$HOME/Library/Logs" "$HOME/Library/Logs/DiagnosticReports" "$HOME/Library/HTTPStorages" "$HOME/Library/WebKit"
    "$HOME/Library/Cookies" "$HOME/Library/LaunchAgents" "$HOME/Library/Application Scripts"
    "$HOME/Library/Autosave Information" "$HOME/Library/Application Support/CrashReporter"
    "$HOME/Library/PreferencePanes" "$HOME/Library/Services" "$HOME/Library/Internet Plug-Ins" "$HOME/Library/Input Methods"
    "/Library/Application Support" "/Library/Caches" "/Library/Preferences" "/Library/LaunchAgents" "/Library/LaunchDaemons"
    "/Library/PrivilegedHelperTools" "/Library/Logs" "/Library/Logs/DiagnosticReports" "/Library/Internet Plug-Ins"
    "/Library/PreferencePanes" "/Library/Audio/Plug-Ins/HAL" "/Library/Audio/Plug-Ins/Components" "/Users/Shared"
)
GENERIC_NAMES=' music data app apps cache caches logs log support helper helpers update updater launcher electron main java python node shared temp config settings '

bid_match() { [[ $1 == "$2" || $1 == "$2".* || $1 == *."$2" || $1 == *."$2".* ]]; }
owned_by_other() { local o; for o in "${OTHER_BIDS[@]}"; do bid_match "$1" "$o" && return 0; done; return 1; }
other_copy() {
    local j; OTHER_COPY=''
    lower "${APP_BID[$1]}"; local bid=$LOWER
    [[ -n $bid ]] || return 1
    for j in "${!APP_PATH[@]}"; do
        (( j == $1 )) && continue
        lower "${APP_BID[j]}"
        [[ $LOWER == "$bid" && -e ${APP_PATH[j]} ]] && { OTHER_COPY=${APP_PATH[j]}; return 0; }
    done
    return 1
}

lo_add() {
    local p=$1 x
    if [[ ${3:-file} == file ]]; then
        [[ -e $p || -L $p ]] || return 0
        [[ $p == "$HOME/.Trash"* || $p == "$VOID_HOME"* ]] && return 0
        for x in "${LO_PATH[@]}"; do [[ $p == "$x" || $p == "$x"/* ]] && return 0; done
        du_kb "$p"
    else
        KB=0
    fi
    LO_PATH+=("$p"); LO_KB+=("$KB"); LO_WHY+=("$2"); LO_KIND+=("${3:-file}")
}

find_leftovers() {
    local i=$1 name=${APP_NAME[$1]} bid lname cand x dup d orig low v sub is_crash m variants=() dirs=("${LEFTOVER_DIRS[@]}")
    lower "${APP_BID[i]}"; bid=$LOWER
    lower "$name"; lname=$LOWER
    OTHER_BIDS=()
    for x in "${!APP_BID[@]}"; do
        (( x == i )) && continue
        lower "${APP_BID[x]}"
        [[ -n $bid && $LOWER == "$bid".* && -e ${APP_PATH[x]} ]] && OTHER_BIDS+=("$LOWER")
    done
    for cand in "$lname" "${lname// /}" "${APP_CFNAME[i]}" "${APP_EXEC[i]}"; do
        lower "$cand"; cand=$LOWER
        (( ${#cand} >= 4 )) || continue
        [[ $GENERIC_NAMES == *" $cand "* ]] && continue
        [[ $lname == *"$cand"* || ${lname// /} == *"$cand"* ]] || continue
        dup=0; for x in "${variants[@]}"; do [[ $x == "$cand" ]] && dup=1; done
        (( dup )) || variants+=("$cand")
    done
    x=$(getconf DARWIN_USER_CACHE_DIR 2>/dev/null); [[ -n $x ]] && dirs+=("${x%/}")
    x=$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null);  [[ -n $x ]] && dirs+=("${x%/}")
    for d in "${dirs[@]}"; do
        [[ -d $d ]] || continue
        is_crash=0; [[ $d == */DiagnosticReports || $d == */CrashReporter ]] && is_crash=1
        while IFS=$'\t' read -r orig low; do
            [[ -z $orig ]] && continue
            WHY=''
            owned_by_other "$low" && continue
            if (( ${#bid} >= 6 )) && bid_match "$low" "$bid"; then WHY='bundle id'
            else
                for v in "${variants[@]}"; do
                    if [[ $low == "$v" || ${low%.*} == "$v" ]]; then WHY='app name'; break; fi
                    if (( is_crash )) && [[ $low == "$v"_* || $low == "$v"-* ]]; then WHY='crash report'; break; fi
                done
            fi
            [[ -n $WHY ]] && lo_add "$d/$orig" "$WHY"
        done < <(ls -1A "$d" 2>/dev/null | awk '{ print $0 "\t" tolower($0) }')
        if [[ $d == *"/Application Support" ]]; then
            shopt -s nocaseglob
            for sub in "$d"/*/; do
                for v in "${variants[@]}"; do
                    m=("$sub"[${v:0:1}]"${v:1}")
                    (( ${#m[@]} )) && lo_add "${m[0]%/}" 'vendor folder'
                done
            done
            shopt -u nocaseglob
        fi
    done
    shopt -s nocaseglob
    for v in "${variants[@]}"; do
        m=("$HOME"/.[${v:0:1}]"${v:1}" "$HOME"/.config/[${v:0:1}]"${v:1}")
        for x in "${m[@]}"; do lo_add "$x" 'config folder'; done
    done
    shopt -u nocaseglob
    if (( ${#bid} >= 8 )); then
        while IFS= read -r x; do
            case $x in "$HOME/Library/Mobile Documents"/*|*.app|*.app/*) continue ;; esac
            [[ $x == "$HOME"/* || $x == /Library/* ]] || continue
            lower "${x##*/}"; bid_match "$LOWER" "$bid" && ! owned_by_other "$LOWER" && lo_add "$x" spotlight
        done < <(mdfind -name "${APP_BID[i]}" 2>/dev/null)
    fi
    if (( ${#bid} >= 6 )); then
        while IFS= read -r x; do
            lower "$x"; bid_match "$LOWER" "$bid" && ! owned_by_other "$LOWER" && lo_add "$x" 'pkg receipt' receipt
        done < <(pkgutil --pkgs 2>/dev/null | grep -iF "$bid")
    fi
    while IFS= read -r x; do
        x=${x# }; [[ $x == "$name" ]] && lo_add "$x" 'login item' login
    done < <(osascript -e 'tell application "System Events" to get the name of every login item' 2>/dev/null | tr ',' '\n')
}

lo_display() {
    local p=${LO_PATH[$1]}
    case ${LO_KIND[$1]} in
        receipt) DISP="receipt: $p" ;;
        login)   DISP="login item: $p" ;;
        *)       DISP=${p/#$HOME/\~}
                 [[ $p == /var/folders/* || $p == /private/var/folders/* ]] && DISP="macOS temp: ${p##*/}" ;;
    esac
}

remove_leftovers() {
    local i n=0 p need_sudo=0
    for i in "${!LO_PATH[@]}"; do
        (( IT_ON[i] )) || continue
        [[ ${LO_KIND[i]} == receipt || ${LO_PATH[i]} == /Library/Launch* ]] && need_sudo=1
    done
    title Leftovers
    if (( need_sudo )); then note 'a few of these need your Mac password:'; cooked; sudo -v; raw; fi
    for i in "${!LO_PATH[@]}"; do
        (( IT_ON[i] )) || continue
        p=${LO_PATH[i]}; lo_display "$i"
        case ${LO_KIND[i]} in
            receipt)
                cooked; sudo pkgutil --forget "$p" >/dev/null 2>&1; raw
                ok "forgot installer receipt $p"; n=$(( n + 1 )) ;;
            login)
                if osascript -e "tell application \"System Events\" to delete login item \"$p\"" >/dev/null 2>&1; then ok "removed login item $p"; n=$(( n + 1 ))
                else fail "couldn't remove login item $p"; fi ;;
            *)
                case $p in
                    "$HOME/Library/LaunchAgents/"*) launchctl bootout "gui/$(id -u)" "$p" >/dev/null 2>&1 ;;
                    /Library/LaunchAgents/*|/Library/LaunchDaemons/*) cooked; sudo launchctl bootout system "$p" >/dev/null 2>&1; raw ;;
                esac
                if to_trash "$p"; then
                    ok "trashed $DISP"; n=$(( n + 1 ))
                elif disposable "$p" && rm -rf "$p" 2>/dev/null && [[ ! -e $p ]]; then
                    ok "deleted $DISP (cache or temp, nothing to restore)"; n=$(( n + 1 ))
                else
                    fail "couldn't move $DISP to the Trash - left it where it is"
                fi ;;
        esac
    done
    log_it "leftovers: cleared $n item(s)"
}

footer_app() {
    local i=${APP_IDX[$1]}
    footer_size; limit "${APP_BID[i]:-no bundle id}  ${APP_PATH[i]/#$HOME/\~}" 44
    FOOT+="   ${C_DIM}${LIMIT}${R}"
}
footer_leftover() {
    local p=${LO_PATH[$1]}
    footer_size
    [[ $p == /Library/* ]] && FOOT+="   ${C_WARN}needs your password${R}"
    [[ ${LO_WHY[$1]} == spotlight ]] && FOOT+="   ${C_WARN}found by Spotlight - double-check it${R}"
}

do_uninstall() {
    local i k n q lq chosen=() idx=() sz
    title 'Uninstall apps'; info 'finding every app (your Applications folders + Spotlight)...'
    collect_apps
    while true; do
        title 'Uninstall apps'
        note 'type part of a name to search, Enter to list everything, Esc to go back'
        note "sorted by last used, oldest first · macOS's protected apps aren't listed"; echo
        read_line search || return
        q=$LINE; lower "$q"; lq=$LOWER
        IT_TEXT=(); IT_ON=(); IT_KB=(); idx=()
        for i in "${!APP_PATH[@]}"; do
            if [[ -n $lq ]]; then lower "${APP_NAME[i]} ${APP_BID[i]}"; [[ $LOWER == *"$lq"* ]] || continue; fi
            if (( ${APP_KB[i]:--1} >= 0 )); then fmt_kb "${APP_KB[i]}"; sz=$SIZE; else sz='?'; fi
            if (( ${APP_USED[i]:-0} > 0 )); then fmt_age "${APP_USED[i]}"; else AGE='never used'; fi
            limit "${APP_NAME[i]}" 32; spaces "$(( 10 - ${#sz} ))"
            IT_TEXT+=("${C_TEXT}${LIMIT}${R}${C_DIM}${SP}${sz}   ${AGE}${R}"); IT_ON+=(0); IT_KB+=("$(( ${APP_KB[i]:-0} > 0 ? ${APP_KB[i]:-0} : 0 ))"); idx+=("$i")
        done
        if (( ${#idx[@]} == 0 )); then echo; warn "nothing matches '$q'"; wait_back; continue; fi
        APP_IDX=("${idx[@]}")
        picker 'Uninstall apps' 'pick apps - they go to the Trash, then VOID hunts their leftovers' multi footer_app || continue
        chosen=(); for k in "${!APP_IDX[@]}"; do (( IT_ON[k] )) && chosen+=("${APP_IDX[k]}"); done
        (( ${#chosen[@]} )) || continue
        title 'Uninstall apps'
        for i in "${chosen[@]}"; do note "  - ${APP_NAME[i]}   ${APP_PATH[i]/#$HOME/\~}"; done; echo
        confirm "move these ${#chosen[@]} to the Trash?" || continue
        echo
        LO_PATH=(); LO_KB=(); LO_WHY=(); LO_KIND=()
        for i in "${chosen[@]}"; do
            info "removing ${APP_NAME[i]}"
            [[ -n ${APP_BID[i]} ]] && osascript -e "quit app id \"${APP_BID[i]}\"" >/dev/null 2>&1
            if to_trash "${APP_PATH[i]}"; then
                ok "${APP_NAME[i]} moved to the Trash"; log_it "uninstalled ${APP_NAME[i]}"
                if other_copy "$i"; then
                    note "another copy is still installed (${OTHER_COPY/#$HOME/\~}) - its settings stay"
                else
                    printf '%s  %sdeep-scanning for leftovers...%s' "$P" "$C_DIM" "$R"
                    find_leftovers "$i"
                    printf '\r\e[K'
                fi
            else
                fail "${APP_NAME[i]}: couldn't move it (Terminal may need permission to control Finder)"
            fi
        done
        if (( ${#LO_PATH[@]} )); then
            echo; info "found ${#LO_PATH[@]} leftover item(s)..."; sleep 0.9
            IT_TEXT=(); IT_ON=(); IT_KB=()
            for i in "${!LO_PATH[@]}"; do
                lo_display "$i"; fmt_kb "${LO_KB[i]}"; sz=$SIZE; [[ ${LO_KIND[i]} != file ]] && sz=''
                limit "$DISP" 40; local d=$LIMIT; spaces "$(( 9 - ${#sz} ))"
                IT_TEXT+=("${C_TEXT}${d}${R}${C_DIM}${SP}${sz}  ${LO_WHY[i]}${R}"); IT_KB+=("${LO_KB[i]}")
                if [[ ${LO_WHY[i]} == spotlight ]]; then IT_ON+=(0); else IT_ON+=(1); fi
            done
            if picker Leftovers "what the apps left behind - files go to the Trash" multi footer_leftover; then
                remove_leftovers
            fi
        else
            ok 'no leftovers found - clean uninstall'
        fi
        prune_apps
        wait_back
    done
}

plist_program() {
    PROG=$(/usr/libexec/PlistBuddy -c 'Print :Program' "$1" 2>/dev/null)
    [[ -z $PROG ]] && PROG=$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$1" 2>/dev/null)
}
launch_dirs() { LAUNCH_DIRS=("$HOME/Library/LaunchAgents" /Library/LaunchAgents /Library/LaunchDaemons); }

remove_launch_item() {
    local f=$1 copy
    mkdir -p "$BACKUP_DIR"; copy="$BACKUP_DIR/$(date +%Y%m%d-%H%M%S)-${f##*/}"
    cp "$f" "$copy" 2>/dev/null && [[ -s $copy ]] || { BACKUP_FAILED=1; return 1; }
    BACKUP_FAILED=0
    if [[ $f == "$HOME"/* ]]; then
        launchctl bootout "gui/$(id -u)" "$f" >/dev/null 2>&1
        rm -f "$f"
    else
        cooked
        sudo launchctl bootout system "$f" >/dev/null 2>&1
        sudo rm -f "$f"
        raw
    fi
    [[ ! -e $f ]]
}

do_fix() {
    local d f found=() why=() i
    title 'Fix launch items'; info 'checking launch agents and daemons...'
    launch_dirs
    for d in "${LAUNCH_DIRS[@]}"; do
        for f in "$d"/*.plist; do
            plist_program "$f"
            [[ $PROG == /Volumes/* ]] && continue
            if [[ $PROG == /* && ! -e $PROG ]]; then found+=("$f"); why+=("app gone: ${PROG##*/}"); fi
        done
    done
    if (( ${#found[@]} == 0 )); then title 'Fix launch items'; ok 'every launch item points at something real'; wait_back; return; fi
    IT_TEXT=(); IT_ON=()
    for i in "${!found[@]}"; do
        limit "$(basename "${found[i]}" .plist)" 34; IT_TEXT+=("$C_TEXT$LIMIT$R  $C_DIM${why[i]}$R"); IT_ON+=(1)
    done
    picker 'Fix launch items' 'startup items whose app is already deleted - backed up first' multi || return
    title 'Fix launch items'
    for i in "${!found[@]}"; do
        (( IT_ON[i] )) || continue
        if remove_launch_item "${found[i]}"; then ok "removed $(basename "${found[i]}")"; log_it "removed launch item $(basename "${found[i]}")"
        elif (( BACKUP_FAILED )); then fail "couldn't back up ${found[i]##*/}, so it was left alone"
        else fail "couldn't remove ${found[i]}"; fi
    done
    echo; note "backups: $BACKUP_DIR"
    wait_back
}

do_installers() {
    local files=() f i now ext mt sz
    title 'Old installers'; info 'looking in Downloads and Desktop...'
    while IFS= read -r f; do files+=("$f"); done < <(find "$HOME/Downloads" "$HOME/Desktop" -maxdepth 2 -type f \
        \( -iname '*.dmg' -o -iname '*.pkg' -o -iname '*.mpkg' -o -iname '*.iso' -o -iname '*.xip' -o -iname '*.zip' \) 2>/dev/null)
    if (( ${#files[@]} == 0 )); then title 'Old installers'; ok 'no installers lying around'; wait_back; return; fi
    IT_TEXT=(); IT_ON=(); IT_KB=(); now=$(date +%s)
    local mounted tag; mounted=$(hdiutil info 2>/dev/null | sed -n 's/^image-path[[:space:]]*:[[:space:]]*//p')
    for f in "${files[@]}"; do
        sz=$(stat -f %z "$f" 2>/dev/null || echo 0); mt=$(stat -f %m "$f" 2>/dev/null || echo "$now")
        fmt_kb "$(( sz / 1024 ))"; fmt_age "$mt"; limit "${f##*/}" 34; spaces "$(( 9 - ${#SIZE} ))"
        tag=''; [[ -n $mounted && $'\n'$mounted$'\n' == *$'\n'"$f"$'\n'* ]] && tag="  ${C_WARN}mounted$R"
        IT_TEXT+=("$C_TEXT$LIMIT$R$C_DIM$SP$SIZE  $AGE$R$tag"); IT_KB+=("$(( sz / 1024 ))")
        ext=$(printf '%s' "${f##*.}" | tr 'A-Z' 'a-z')
        if [[ $ext != zip && $ext != iso && -z $tag ]] && (( now - mt >= 86400 )); then IT_ON+=(1); else IT_ON+=(0); fi
    done
    picker 'Old installers' 'setup files you already ran - picked ones go to the Trash' multi footer_size || return
    title 'Old installers'; local n=0
    for i in "${!files[@]}"; do
        (( IT_ON[i] )) || continue
        if to_trash "${files[i]}"; then ok "trashed ${files[i]##*/}"; n=$(( n + 1 )); else fail "${files[i]##*/}"; fi
    done
    log_it "installers: trashed $n file(s)"
    wait_back
}

do_purge() {
    local roots=() r d found=() name parent mt now i risky recent
    title 'Dev junk'
    for r in "$HOME/Desktop" "$HOME/Documents" "$HOME/Developer" "$HOME/Projects" "$HOME/projects" "$HOME/code" \
             "$HOME/Code" "$HOME/dev" "$HOME/src" "$HOME/GitHub" "$HOME/repos" "$HOME/workspace"; do
        [[ -d $r ]] && roots+=("$r")
    done
    for r in "${roots[@]}"; do
        printf '\r%s  %s▸%s %sscanning %s%s\e[K' "$P" "$C_ACC" "$R" "$C_TEXT" "${r/#$HOME/\~}" "$R"
        while IFS= read -r d; do
            name=${d##*/}; parent=${d%/*}
            case $name in
                .venv|venv|env) [[ -f $d/pyvenv.cfg ]] || continue ;;
                target)         [[ -f $parent/Cargo.toml ]] || continue ;;
                dist|build)     [[ -f $parent/package.json ]] || continue ;;
            esac
            found+=("$d")
        done < <(find "$r" -mindepth 1 -maxdepth 8 -type d \( \
                    \( -name node_modules -o -name __pycache__ -o -name .pytest_cache -o -name .mypy_cache -o -name .ruff_cache \
                       -o -name .next -o -name .nuxt -o -name .turbo -o -name .parcel-cache -o -name .svelte-kit \
                       -o -name .venv -o -name venv -o -name env -o -name target -o -name dist -o -name build \) -print -prune \
                    -o \( -name '.*' -o -name Library \) -prune \) 2>/dev/null)
    done
    printf '\r\e[K'
    if (( ${#found[@]} == 0 )); then ok 'no node_modules, venvs or build caches found'; wait_back; return; fi
    IT_TEXT=(); IT_ON=(); IT_KB=(); NOTES=(); now=$(date +%s)
    for i in "${!found[@]}"; do
        d=${found[i]}
        printf '\r%s  %s%s%s %smeasuring %d/%d...%s\e[K' "$P" "$C_ACC" "${SPIN_CHARS:$(( i % 10 )):1}" "$R" "$C_TEXT" "$(( i + 1 ))" "${#found[@]}" "$R"
        du_kb "$d"; mt=$(stat -f %m "${d%/*}" 2>/dev/null || echo "$now")
        fmt_kb "$KB"; fmt_age "$mt"; limit "${d/#$HOME/\~}" 38; spaces "$(( 9 - ${#SIZE} ))"
        IT_TEXT+=("$C_TEXT$LIMIT$R$C_DIM$SP$SIZE  $AGE$R"); IT_KB+=("$KB")
        risky=0; case ${d##*/} in dist|build|target|.venv|venv|env) risky=1 ;; esac
        recent=0; (( now - mt < 604800 )) && recent=1
        if (( risky )); then NOTES+=('something may run from this - rebuild after'); elif (( recent )); then NOTES+=('project touched this week'); else NOTES+=(''); fi
        (( risky || recent )) && IT_ON+=(0) || IT_ON+=(1)
    done
    printf '\r\e[K'
    picker 'Dev junk' 'rebuildable (npm/pip install brings it back) - deleted for good' multi footer_purge || return
    title 'Dev junk'; local n=0
    for i in "${!found[@]}"; do
        (( IT_ON[i] )) || continue
        rm -rf "${found[i]}" 2>/dev/null
        if [[ -e ${found[i]} ]]; then warn "partly removed: ${found[i]/#$HOME/\~}"; else ok "deleted ${found[i]/#$HOME/\~}"; n=$(( n + 1 )); fi
    done
    log_it "dev junk: deleted $n folder(s)"
    wait_back
}
footer_purge() { footer_size; FOOT+="   $C_WARN${NOTES[$1]}$R"; }

NET_PREV_RX=0; NET_PREV_TX=0; NET_PREV_T=0; CPU_PREV=''; CPU_PREV_T=0
now_ms() {
    NOW_MS=$(perl -MTime::HiRes=time -e 'printf "%d", time * 1000' 2>/dev/null)
    [[ $NOW_MS =~ ^[0-9]+$ ]] || NOW_MS=$(( $(date +%s) * 1000 ))
}
cpu_sample() {
    local cur dt line
    cur=$(ps -Aceo pid=,time=,rss=,comm= 2>/dev/null); now_ms; dt=$(( NOW_MS - CPU_PREV_T ))
    ST_CPU=0; ST_TOP=()
    if [[ -n $CPU_PREV ]] && (( dt > 0 )); then
        while IFS= read -r line; do ST_TOP+=("$line"); done < <({ printf '%s\n' "$CPU_PREV"; echo '--'; printf '%s\n' "$cur"; } |
            awk -v dt="$dt" -v cores="$SYS_CORES" '
            function secs(t,   n, a, d, x) {
                d = 0; if (index(t, "-")) { split(t, x, "-"); d = x[1]; t = x[2] }
                n = split(t, a, ":")
                if (n == 3) return d * 86400 + a[1] * 3600 + a[2] * 60 + a[3]
                if (n == 2) return d * 86400 + a[1] * 60 + a[2]
                return d * 86400 + a[1]
            }
            $0 == "--" { now = 1; next }
            !now { was[$1] = secs($2); next }
            {
                pid = $1; t = secs($2); rss = $3; $1 = ""; $2 = ""; $3 = ""; sub(/^ +/, "")
                d = (pid in was) ? t - was[pid] : t; if (d < 0) d = 0
                total += d; c[$0] += d; m[$0] += rss; k[$0]++
            }
            END {
                span = dt / 1000 * (cores > 0 ? cores : 1); v = span > 0 ? 100 * total / span : 0; if (v > 100) v = 100
                printf "%d\n", v
                for (x in c) printf "%.1f\t%d\t%d\t%s\n", (span > 0 ? 100 * c[x] / span : 0), m[x], k[x], x
            }' | { IFS= read -r line; echo "$line"; sort -t$'\t' -k1,1nr -k2,2nr | head -6; })
        ST_CPU=${ST_TOP[0]:-0}; ST_TOP=("${ST_TOP[@]:1}")
        [[ $ST_CPU =~ ^[0-9]+$ ]] || ST_CPU=0
    fi
    CPU_PREV=$cur; CPU_PREV_T=$NOW_MS
}
gpu_stats() {
    local s
    s=$(ioreg -r -d 1 -w 0 -c IOAccelerator 2>/dev/null | grep -oE '"(Device Utilization %|GPU Activity\(%\)|In use system memory)"=[0-9]+')
    ST_GPU=$(printf '%s\n' "$s" | sed -n -e 's/^"Device Utilization %"=//p' -e 's/^"GPU Activity(%)"=//p' | sort -n | tail -1)
    ST_GPU_MEM=$(printf '%s\n' "$s" | sed -n 's/^"In use system memory"=//p' | sort -n | tail -1)
    [[ $ST_GPU =~ ^[0-9]+$ ]] || ST_GPU=''
    [[ $ST_GPU_MEM =~ ^[0-9]+$ ]] || ST_GPU_MEM=''
}
status_stats() {
    local vm now rx tx dt line boot
    cpu_sample
    gpu_stats
    vm=$(vm_stat 2>/dev/null)
    ST_MEM_USED=$(printf '%s\n' "$vm" | awk '/page size of/ {ps=$8} /Pages active/ {a=$3} /Pages wired down/ {w=$4}
                  /Pages occupied by compressor/ {c=$5} END {gsub(/\./,"",a); gsub(/\./,"",w); gsub(/\./,"",c); printf "%d", (a+w+c)*ps/1024}')
    ST_MEM_TOTAL=$(sysctl -n hw.memsize 2>/dev/null); [[ $ST_MEM_TOTAL =~ ^[0-9]+$ ]] || ST_MEM_TOTAL=1024
    ST_MEM_TOTAL=$(( ST_MEM_TOTAL / 1024 ))
    ST_MEM_PCT=$(( ST_MEM_USED * 100 / (ST_MEM_TOTAL > 0 ? ST_MEM_TOTAL : 1) ))
    local dsize davail
    read -r dsize davail <<< "$(df -kP "$(data_volume)" 2>/dev/null | awk 'NR==2 {print $2, $4}')"
    [[ $dsize =~ ^[0-9]+$ && $davail =~ ^[0-9]+$ ]] && (( dsize > 0 )) || { dsize=1; davail=1; }
    ST_DISK_FREE_PCT=$(( davail * 100 / dsize ))
    line=$(netstat -ibn 2>/dev/null | awk '$1 ~ /^en/ && $3 ~ /Link/ {rx+=$7; tx+=$10} END {printf "%d %d", rx, tx}'); set -- $line
    rx=${1:-0}; tx=${2:-0}; now_ms; now=$NOW_MS; dt=$(( now - NET_PREV_T )); (( dt < 1 )) && dt=1
    if (( NET_PREV_T > 0 )); then ST_DOWN=$(( (rx - NET_PREV_RX) * 1000 / dt )); ST_UP=$(( (tx - NET_PREV_TX) * 1000 / dt )); else ST_DOWN=0; ST_UP=0; fi
    (( ST_DOWN < 0 )) && ST_DOWN=0; (( ST_UP < 0 )) && ST_UP=0
    NET_PREV_RX=$rx; NET_PREV_TX=$tx; NET_PREV_T=$now
    ST_LOAD=$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2, $3, $4}')
    boot=$(sysctl -n kern.boottime 2>/dev/null | awk -F'[ ,]+' '{print $4}')
    [[ $boot =~ ^[0-9]+$ ]] || boot=$(date +%s)
    ST_UP_S=$(( $(date +%s) - boot ))
    line=$(pmset -g batt 2>/dev/null | grep -Eo '[0-9]+%;[^;]+' | head -1)
    ST_BATT=${line%%\%*}; ST_BATT_STATE=${line#*; }
    [[ $ST_BATT =~ ^[0-9]+$ ]] || { ST_BATT=''; ST_BATT_STATE=''; }
}

health() {
    HEALTH=100; HEALTH_NOTES=()
    (( ST_CPU >= 90 )) && { HEALTH=$(( HEALTH - 15 )); HEALTH_NOTES+=('CPU is maxed out'); }
    if (( ST_MEM_PCT >= 90 )); then HEALTH=$(( HEALTH - 20 )); HEALTH_NOTES+=('memory is almost full - close some apps')
    elif (( ST_MEM_PCT >= 75 )); then HEALTH=$(( HEALTH - 8 )); fi
    if (( ST_DISK_FREE_PCT < 10 )); then HEALTH=$(( HEALTH - 20 )); HEALTH_NOTES+=('your disk is almost full')
    elif (( ST_DISK_FREE_PCT < 20 )); then HEALTH=$(( HEALTH - 8 )); HEALTH_NOTES+=('your disk is getting full'); fi
    (( ST_UP_S >= 604800 )) && { HEALTH=$(( HEALTH - 10 )); HEALTH_NOTES+=("no restart in $(( ST_UP_S / 86400 )) days - a restart helps"); }
    if [[ -n $ST_BATT && $ST_BATT_STATE == discharging* ]] && (( ST_BATT < 20 )); then HEALTH=$(( HEALTH - 10 )); HEALTH_NOTES+=('battery is low'); fi
    (( JUNK_KB >= 5242880 )) && { fmt_kb "$JUNK_KB"; HEALTH=$(( HEALTH - 5 )); HEALTH_NOTES+=("$SIZE of junk - run Clean"); }
    (( HEALTH < 0 )) && HEALTH=0
}

stat_row() {
    local pct=${2%.*}; meter "$pct" 22 "${4:-0}"; limit "$3" 32
    printf -v ROW '%s%s%-5s%s%4d%%  %s  %s%s%s' "$BOLD" "$C_TEXT" "$1" "$R" "$pct" "$METER" "$C_DIM" "$LIMIT" "$R"
}

status_lines() {
    local hc hw live=() apps=() n t cpu rss cnt name up hist=("$@")
    if (( HEALTH >= 80 )); then hc=$C_GOOD; hw=good; elif (( HEALTH >= 60 )); then hc=$C_WARN; hw=okay; else hc=$C_BAD; hw='needs attention'; fi
    if (( ST_UP_S >= 86400 )); then up="$(( ST_UP_S / 86400 ))d $(( ST_UP_S % 86400 / 3600 ))h"; else up="$(( ST_UP_S / 3600 ))h $(( ST_UP_S % 3600 / 60 ))m"; fi
    meter "$HEALTH" 22 1
    live+=("$(printf '%s%sHEALTH%s%s%s%4d%s  %s  %s%s%s · up %s%s' "$BOLD" "$C_TEXT" "$R" "$BOLD" "$hc" "$HEALTH" "$R" "$METER" "$hc" "$hw" "$C_DIM" "$up" "$R")")
    for n in "${HEALTH_NOTES[@]}"; do live+=("            $C_DIM· $n$R"); done
    live+=('')
    stat_row CPU "$ST_CPU" "$SYS_CORES cores · load ${ST_LOAD%% *}"; live+=("$ROW")
    if (( ${#hist[@]} > 1 )); then
        (( ${#hist[@]} > 54 )) && hist=("${hist[@]:$(( ${#hist[@]} - 54 ))}")
        spark "${hist[@]}"; live+=("$C_DIM   history$R  $SPARK")
    fi
    if [[ -n $ST_GPU ]]; then
        t=''; [[ -n $ST_GPU_MEM ]] && { fmt_kb "$(( ST_GPU_MEM / 1024 ))"; t="$SIZE in use"; }
        stat_row GPU "$ST_GPU" "$t"; live+=("$ROW")
    fi
    fmt_kb "$ST_MEM_USED"; local mu=$SIZE; fmt_kb "$ST_MEM_TOTAL"
    stat_row MEM "$ST_MEM_PCT" "$mu / $SIZE"; live+=("$ROW")
    stat_row DISK "$(( 100 - ST_DISK_FREE_PCT ))" "$ST_DISK_FREE_PCT% free"; live+=("$ROW")
    if [[ -n $ST_BATT ]]; then stat_row BATT "$ST_BATT" "$ST_BATT_STATE" 1; live+=("$ROW"); fi
    fmt_rate "$ST_DOWN"; local down=$RATE; fmt_rate "$ST_UP"; limit "$down" 12
    live+=("${BOLD}${C_TEXT}NET$R         ${C_ACC}▼$R $LIMIT ${C_PUR}▲$R $RATE")
    printf -v t '%-40s%8s%11s' APP CPU RAM; apps+=("$C_DIM$t$R")
    for t in "${ST_TOP[@]}"; do
        IFS=$'\t' read -r cpu rss cnt name <<< "$t"
        (( cnt > 1 )) && name="$name ×$cnt"
        limit "$name" 40; fmt_kb "$rss"
        apps+=("$C_TEXT$LIMIT$R$C_ACC$(printf '%7s%%' "$cpu")$R$C_DIM$(printf '%11s' "$SIZE")$R")
    done
    STATUS=()
    box LIVE "$BLOCK_W" "${live[@]}"; STATUS+=("${BOX[@]}")
    box 'TOP APPS' "$BLOCK_W" "${apps[@]}"; STATUS+=("${BOX[@]}")
}

do_status() {
    local hist=() tick line leave
    title 'Live status'; info 'warming up sensors...'
    NET_PREV_T=0; CPU_PREV=''; status_stats; sleep 1
    title 'Live status'
    while true; do
        status_stats; health
        hist+=("$ST_CPU"); (( ${#hist[@]} > 40 )) && hist=("${hist[@]:1}")
        status_lines "${hist[@]}"
        at_row 5
        for line in "${STATUS[@]}"; do printf '%s%s\e[K\n' "$P" "$line"; done
        keys q back b 'open btop'
        printf '\e[K\n%s  %s%s%s live%s\e[K\e[J' "$P" "$KEYS" "$C_DIM" "${SPIN_CHARS:$(( ${#hist[@]} % 10 )):1}" "$R"
        leave=''
        for (( tick = 0; tick < 8; tick++ )); do
            if getkey; then
                case $KEY in q|Q|esc) return ;; b|B) leave=btop; break ;; esac
            fi
        done
        if [[ $leave == btop ]]; then run_tool 0; title 'Live status'; fi
    done
}

do_disk() {
    local body=() line kb path k used
    title 'Disk space'; drive_info
    for (( k = 0; k < ${#DRV_NAME[@]}; k++ )); do
        used=0; (( DRV_SIZE[k] > 0 )) && used=$(( 100 - DRV_FREE[k] * 100 / DRV_SIZE[k] ))
        meter "$used" 30; fmt_kb "${DRV_FREE[k]}"; local fr=$SIZE; fmt_kb "${DRV_SIZE[k]}"; limit "${DRV_NAME[k]}" 12
        body+=("$BOLD$C_TEXT$LIMIT$R $METER  $C_TEXT$fr free$R$C_DIM / $SIZE$R")
    done
    box DRIVES "$BLOCK_W" "${body[@]}"; for line in "${BOX[@]}"; do printf '%s%s\n' "$P" "$line"; done
    printf '%s  %smeasuring apps...%s\r' "$P" "$C_DIM" "$R"
    body=()
    while read -r kb path; do
        fmt_kb "$kb"; limit "$(basename "$path" .app)" 52; body+=("$C_TEXT$LIMIT$R$C_DIM$(printf '%12s' "$SIZE")$R")
    done < <(du -sk /Applications/*.app 2>/dev/null | sort -rn | head -8)
    printf '\e[K'; box 'BIGGEST APPS' "$BLOCK_W" "${body[@]}"; for line in "${BOX[@]}"; do printf '%s%s\n' "$P" "$line"; done
    printf '%s  %smeasuring your home folder...%s\r' "$P" "$C_DIM" "$R"
    body=()
    while read -r kb path; do
        fmt_kb "$kb"; limit "~/${path##*/}" 52; body+=("$C_TEXT$LIMIT$R$C_DIM$(printf '%12s' "$SIZE")$R")
    done < <(du -sk "$HOME"/* 2>/dev/null | sort -rn | head -6)
    printf '\e[K'; box 'HOME FOLDER' "$BLOCK_W" "${body[@]}"; for line in "${BOX[@]}"; do printf '%s%s\n' "$P" "$line"; done
    (( JUNK_KB > 204800 )) && { fmt_kb "$JUNK_KB"; warn "$SIZE of junk - press 1 on the main menu to clean it"; }
    echo; keys d 'explore with dua' 'any key' back; printf '%s  %s\n' "$P" "$KEYS"
    wait_key; [[ $KEY == d || $KEY == D ]] && run_tool 2
}

O_NAME=("Flush DNS cache" "Free inactive memory" "Refresh Quick Look" "Homebrew cleanup" "Restart Dock & Finder" "Rebuild Spotlight index" "Rebuild 'Open With' menu")
O_HINT=("fixes sites that won't load" "sudo purge" "fixes stale file previews" "old versions + downloads" "fixes a glitchy Dock" "search is slow for a while" "removes duplicate entries")
O_DEF=(1 1 1 1 0 0 0)
O_SUDO=(1 1 0 0 0 1 0)

run_optimize() {
    case $1 in
        0) sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder ;;
        1) sudo purge ;;
        2) qlmanage -r >/dev/null 2>&1; qlmanage -r cache >/dev/null 2>&1 ;;
        3) command -v brew >/dev/null && { brew cleanup -s; brew autoremove; } ;;
        4) killall Dock Finder ;;
        5) sudo mdutil -E / ;;
        6) /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -kill -r -domain local -domain system -domain user ;;
    esac
}

do_optimize() {
    local i need_sudo=0
    IT_TEXT=(); IT_ON=()
    for i in "${!O_NAME[@]}"; do limit "${O_NAME[i]}" 28; IT_TEXT+=("$C_TEXT$LIMIT$R$C_DIM${O_HINT[i]}$R"); IT_ON+=("${O_DEF[i]}"); done
    command -v brew >/dev/null || IT_ON[3]=0
    picker Optimize 'safe maintenance - pick what to run (some ask for your password)' multi || return
    title Optimize
    for i in "${!O_NAME[@]}"; do (( IT_ON[i] && O_SUDO[i] )) && need_sudo=1; done
    cooked
    (( need_sudo )) && { note 'a few of these need your Mac password:'; sudo -v; }
    for i in "${!O_NAME[@]}"; do
        (( IT_ON[i] )) || continue
        info "${O_NAME[i]}..."
        if run_optimize "$i" >/dev/null 2>&1; then ok "${O_NAME[i]} done"; else warn "${O_NAME[i]} didn't finish cleanly"; fi
    done
    raw
    log_it "optimize ran"
    wait_back
}

ensure_brew() {
    command -v brew >/dev/null && return 0
    warn "Homebrew isn't installed - it's how VOID updates apps and installs tools"
    note 'brew.sh - the standard package manager for macOS'; echo
    confirm 'install Homebrew now?' || return 1
    cooked; /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; raw
    export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
    command -v brew >/dev/null
}

do_update() {
    title 'Update everything'
    ensure_brew || { wait_back; return; }
    info 'checking for updates...'; echo
    cooked; brew update >/dev/null 2>&1; brew outdated; raw
    echo
    if confirm 'update everything listed above?'; then
        echo; cooked; brew upgrade; command -v mas >/dev/null && mas upgrade; raw
        echo; ok done; log_it 'updated everything with Homebrew'
    fi
    note 'macOS itself updates in System Settings > General > Software Update'
    wait_back
}

T_NAME=(btop bottom dua fastfetch Stats Pearcleaner dupeGuru KnockKnock Mole)
T_REPO=(aristocratos/btop ClementTsang/bottom Byron/dua-cli fastfetch-cli/fastfetch exelban/stats
        alienator88/Pearcleaner arsenetar/dupeguru objective-see/KnockKnock tw93/Mole)
T_BREW=(btop bottom dua-cli fastfetch "--cask stats" "--cask pearcleaner" "--cask dupeguru" "--cask knockknock" mole)
T_BIN=(btop btm dua fastfetch '' '' '' '' mo)
T_APP=('' '' '' '' Stats Pearcleaner dupeGuru KnockKnock '')
T_KIND=(tui tui tui cli app app app app tui)
T_DESC=("the prettiest full-screen system monitor there is" "graphs for CPU, memory, network, disks and temps"
        "explore folders by size and delete from inside" "your specs as a screenshot-worthy card"
        "system stats right in your menu bar" "drag an app in, it finds every leftover"
        "find duplicate files, music and photos" "see everything that auto-starts (malware check)"
        "the Mac cleaner that inspired VOID")

tool_ready() {
    if [[ -n ${T_BIN[$1]} ]]; then command -v "${T_BIN[$1]}" >/dev/null
    else [[ -d "/Applications/${T_APP[$1]}.app" || -d "$HOME/Applications/${T_APP[$1]}.app" ]]; fi
}

run_tool() {
    local i=$1
    if ! tool_ready "$i"; then
        title "${T_NAME[i]}"
        info "${T_NAME[i]} isn't installed yet"; note "github.com/${T_REPO[i]}"; note "installs with: brew install ${T_BREW[i]}"; echo
        ensure_brew || { wait_back; return; }
        confirm "install ${T_NAME[i]}?" || return
        echo; cooked; brew install ${T_BREW[i]}; raw
        tool_ready "$i" || { fail "couldn't find ${T_NAME[i]} after installing"; wait_back; return; }
        log_it "installed ${T_NAME[i]}"
    fi
    case ${T_KIND[i]} in
        app) open -a "${T_APP[i]}" ;;
        cli) cls; cooked; echo; "${T_BIN[i]}"; raw; wait_back ;;
        *)   cls; cooked
             if [[ ${T_NAME[i]} == dua ]]; then dua i "$HOME"; else "${T_BIN[i]}"; fi
             raw ;;
    esac
}

do_tools() {
    local i state
    while true; do
        IT_TEXT=(); IT_ON=()
        for i in "${!T_NAME[@]}"; do
            if tool_ready "$i"; then state="${C_GOOD}● ready$R"; else state="${C_DIM}○ get$R"; fi
            limit "${T_NAME[i]}" 14; local nm=$LIMIT; limit "${T_REPO[i]}" 32
            IT_TEXT+=("$BOLD$C_TEXT$nm$R$C_DIM$LIMIT$R  $state"); IT_ON+=(0)
        done
        picker Toolbox 'open-source tools from GitHub - picked ones install via Homebrew' single footer_tools || return
        run_tool "$PICK"
    done
}
footer_tools() { FOOT="${C_ACC}▸$R $C_TEXT${T_DESC[$1]}$R"; }

do_speed() {
    local line
    if ! command -v cloudflare-speed-cli >/dev/null; then
        title 'Speed test'
        info "the speed test runs cloudflare-speed-cli - open source, tests against Cloudflare's network"
        note 'github.com/kavehtehrani/cloudflare-speed-cli'; note 'installs with: brew install cloudflare-speed-cli'; echo
        ensure_brew || { wait_back; return; }
        confirm 'install it?' || return
        echo; cooked; brew install cloudflare-speed-cli; raw
        command -v cloudflare-speed-cli >/dev/null || { fail "couldn't find cloudflare-speed-cli after installing"; wait_back; return; }
        log_it 'installed cloudflare-speed-cli'
    fi
    title 'Speed test'
    info "download, upload, latency and jitter against Cloudflare's network"
    note 'the live dashboard has graphs and history - press q inside it to come back'; echo
    keys enter 'live dashboard' t 'quick text result' esc back; printf '%s  %s\n' "$P" "$KEYS"
    wait_key
    case $KEY in
        enter) cls; cooked; cloudflare-speed-cli; raw; log_it 'ran a speed test' ;;
        t|T)   echo; info 'testing... (takes about 20 seconds)'; echo; cooked
               cloudflare-speed-cli --text 2>&1 | while IFS= read -r line; do printf '%s  %s\n' "$P" "$line"; done
               raw; log_it 'ran a speed test'; wait_back ;;
    esac
}

is_random() {
    local s=$1 letters vowels flips
    [[ ${#s} -ge 7 && $s =~ ^[A-Za-z0-9]+$ ]] || return 1
    letters=${s//[^A-Za-z]/}; (( ${#letters} >= 5 )) || return 1
    vowels=${s//[^aeiouAEIOU]/}
    flips=$(printf '%s\n' "$s" | grep -oE '[a-z][A-Z]|[A-Z]{2,}[a-z]' | wc -l | tr -d ' ')
    (( flips >= 2 && ${#vowels} * 100 / ${#letters} < 25 ))
}

do_scan() {
    local d f label part why args i hits=() whys=() kinds=() details=() li
    title 'Suspicious scan'; info 'checking launch agents, daemons and login items...'
    launch_dirs
    for d in "${LAUNCH_DIRS[@]}"; do
        for f in "$d"/*.plist; do
            label=$(basename "$f" .plist); why=''
            for part in ${label//./ }; do is_random "$part" && why='random-looking name'; done
            args=$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments' "$f" 2>/dev/null | sed '1d;$d' | tr -s ' \n' ' ')
            plist_program "$f"; args="$PROG $args"
            [[ $args == */tmp/* || $args == */Users/Shared/* || $args == */Downloads/* || $args =~ /\.[A-Za-z0-9] ]] && why="${why:+$why, }runs from a hidden or temp folder"
            [[ $args =~ (curl|wget).*(sh|bash) || $args == *osascript* || $args == *base64* || $args == *python*" -c"* ]] && why="${why:+$why, }launches a hidden script"
            [[ -n $why ]] && { hits+=("$f"); whys+=("$why"); kinds+=(agent); details+=("$args"); }
        done
    done
    while IFS= read -r li; do
        li=${li# }; [[ -z $li ]] && continue
        is_random "${li// /}" && { hits+=("$li"); whys+=('random-looking name'); kinds+=(login); details+=('login item'); }
    done < <(osascript -e 'tell application "System Events" to get the name of every login item' 2>/dev/null | tr ',' '\n')
    if (( ${#hits[@]} == 0 )); then
        title 'Suspicious scan'; ok 'nothing sketchy found'
        note "a quick sniff test, not an antivirus - press V on the menu for a real check"; wait_back; return
    fi
    IT_TEXT=(); IT_ON=(); SCAN_DETAILS=("${details[@]}")
    for i in "${!hits[@]}"; do
        limit "$(basename "${hits[i]}" .plist)" 22; local nm=$LIMIT; limit "${whys[i]}" 30
        IT_TEXT+=("$C_DIM$(printf '%-8s' "${kinds[i]}")$R$C_TEXT$nm$R  $C_WARN$LIMIT$R"); IT_ON+=(0)
    done
    picker 'Suspicious scan' 'not proof of malware - google it first before removing anything' multi footer_scan || return
    title 'Suspicious scan'
    for i in "${!hits[@]}"; do
        (( IT_ON[i] )) || continue
        if [[ ${kinds[i]} == login ]]; then
            osascript -e "tell application \"System Events\" to delete login item \"${hits[i]}\"" >/dev/null 2>&1 \
                && { ok "removed login item ${hits[i]}"; log_it "removed login item ${hits[i]}"; } || fail "couldn't remove ${hits[i]}"
        elif remove_launch_item "${hits[i]}"; then ok "removed $(basename "${hits[i]}") (backed up)"; log_it "removed launch item $(basename "${hits[i]}")"
        elif (( BACKUP_FAILED )); then fail "couldn't back up ${hits[i]##*/}, so it was left alone"
        else fail "couldn't remove ${hits[i]}"; fi
    done
    wait_back
}
footer_scan() { limit "${SCAN_DETAILS[$1]}" 64; FOOT="$C_DIM$LIMIT$R"; }

do_virus() {
    title 'Virus check'
    note 'macOS already checks every app you open with XProtect - this is a second opinion'; echo
    if [[ -d /Applications/Malwarebytes.app ]]; then
        info 'opening Malwarebytes - hit "Scan" there'; open -a Malwarebytes; wait_back
    else
        info 'KnockKnock (by Objective-See) lists everything that starts automatically -'
        info 'which is where Mac malware hides'
        echo; run_tool 7
    fi
}

do_history() {
    local line
    title History
    if [[ ! -s $HISTORY_FILE ]]; then note 'nothing yet - VOID logs everything it cleans, removes and fixes here'; wait_back; return; fi
    while IFS= read -r line; do
        printf '%s  %s%s%s  %s%s%s\n' "$P" "$C_DIM" "${line:0:16}" "$R" "$C_TEXT" "${line:18}" "$R"
    done < <(tail -n 40 "$HISTORY_FILE" | tail -r 2>/dev/null || tail -n 40 "$HISTORY_FILE")
    echo; note "full log: $HISTORY_FILE"
    wait_back
}

do_remove() {
    local link
    local saved="$HOME/Documents/VOID backups" backups=("$BACKUP_DIR"/*)
    title 'Remove VOID'; note 'deletes VOID, the void command, the desktop launcher and its history'
    (( ${#backups[@]} )) && note "your ${#backups[@]} backup(s) are kept: they move to ~/Documents/VOID backups"
    echo
    confirm 'remove VOID from this Mac?' || return
    if (( ${#backups[@]} )); then
        mkdir -p "$saved" && cp -R "${backups[@]}" "$saved/" 2>/dev/null || {
            fail "couldn't copy your backups to $saved - VOID was left installed"; wait_back; return; }
    fi
    for link in /opt/homebrew/bin/void /usr/local/bin/void "$HOME/.local/bin/void"; do
        [[ -L $link && $(readlink "$link") == "$VOID_HOME"/* ]] && rm -f "$link"
    done
    rm -f "$HOME/Desktop/VOID.command"
    [[ ${VOID_HOME##*/} == .void ]] && rm -rf "$VOID_HOME"
    echo; ok 'VOID removed - see you in the void.'
    (( ${#backups[@]} )) && note "backups: ~/Documents/VOID backups"
    sleep 2
}

if [[ $CMD == __render ]]; then
    COLS=100; ROWS=40; pad_for "$BLOCK_W"; P=$PAD
    SYS_OS='macOS Sequoia 15.4'; SYS_CPU='Apple M3 Pro'; SYS_CORES=12; SYS_RAM=36
    DRV_NAME=('Macintosh HD'); DRV_SIZE=(976490576); DRV_FREE=(401234567); JUNK_KB=9437184
    echo '=== mac-main ==='; SEL=1; main_lines; printf '%s\n' "${MAIN[@]}"
    ST_CPU=18; ST_MEM_USED=22020096; ST_MEM_TOTAL=37748736; ST_MEM_PCT=58; ST_DISK_FREE_PCT=41; ST_DOWN=2400000; ST_UP=180000
    ST_LOAD='2.41 2.10 1.98'; ST_UP_S=273600; ST_BATT=84; ST_BATT_STATE='charging'; ST_GPU=21; ST_GPU_MEM=2254857830
    ST_TOP=($'7.9\t2411724\t31\tGoogle Chrome Helper' $'4.2\t812300\t1\tWindowServer' $'2.6\t1623400\t9\tCode Helper'
            $'1.1\t905220\t6\tDiscord Helper' $'0.6\t402112\t1\tSpotify' $'0.3\t198004\t1\tFinder')
    health; status_lines 8 12 10 18 25 22 30 41 38 29 24 33 47 52 44 36 28 31 26 23 19 24 35 61 77 58 42 33 27 18
    echo '=== mac-status ==='
    for line in "${STATUS[@]}"; do printf '%s%s\n' "$P" "$line"; done
    exit 0
fi

if [[ $CMD == __selftest ]]; then
    COLS=100; ROWS=40; pad_for "$BLOCK_W"; P=$PAD
    echo "bash:   $BASH_VERSION"
    sys_info;   echo "sys:    $SYS_OS | $SYS_CPU | $SYS_CORES cores | $SYS_RAM GB | $SYS_MODEL"
    drive_info; for k in "${!DRV_NAME[@]}"; do fmt_kb "${DRV_FREE[k]}"; f=$SIZE; fmt_kb "${DRV_SIZE[k]}"; echo "drive:  ${DRV_NAME[k]} - $f free of $SIZE"; done
    for i in "${!J_NAME[@]}"; do measure_spot "$i"; fmt_kb "${J_KB[i]}"; echo "junk:   ${J_NAME[i]} = $SIZE"; done
    junk_total
    status_stats; sleep 1; status_stats; health
    echo "status: cpu $ST_CPU% · mem $ST_MEM_PCT% · disk free $ST_DISK_FREE_PCT% · up ${ST_UP_S}s · load $ST_LOAD · battery '${ST_BATT}' · gpu '${ST_GPU}' · net $ST_DOWN/$ST_UP B/s · health $HEALTH"
    [[ $ST_CPU =~ ^[0-9]+$ ]] && (( ST_CPU <= 100 && ${#ST_TOP[@]} > 0 )) || { echo "FAIL: cpu sampling (cpu '$ST_CPU', ${#ST_TOP[@]} top apps)"; exit 1; }
    for line in "${ST_TOP[@]}"; do echo "top:    ${line//$'\t'/ | }"; done
    launch_dirs; n=0; for d in "${LAUNCH_DIRS[@]}"; do for f in "$d"/*.plist; do plist_program "$f"; n=$(( n + 1 )); done; done
    echo "launch: read $n launch items"
    for i in "${!T_NAME[@]}"; do if tool_ready "$i"; then s=ready; else s=get; fi; echo "tool:   ${T_NAME[i]} $s"; done
    is_random GIuychYBxsQ && echo "random: GIuychYBxsQ -> flagged"; is_random GitHubDesktop || echo "random: GitHubDesktop -> fine"
    t0=$SECONDS; collect_apps
    echo "apps:   found ${#APP_PATH[@]} apps in $(( SECONDS - t0 ))s"
    for (( i = 0; i < ${#APP_PATH[@]} && i < 4; i++ )); do
        if (( ${APP_KB[i]:--1} >= 0 )); then fmt_kb "${APP_KB[i]}"; else SIZE='? (still counting)'; fi
        if (( ${APP_USED[i]:-0} > 0 )); then fmt_age "${APP_USED[i]}"; else AGE='never used'; fi
        echo "app:    ${APP_NAME[i]} | ${APP_BID[i]:-no id} | $SIZE | $AGE | ${APP_PATH[i]}"
    done
    fb=io.github.voidselftest.fakeapp; fn='Fake Void Test'; L="$HOME/Library"
    mkdir -p "$VOID_HOME/$fn.app/Contents" "$L/Application Support/$fn" "$L/Caches/$fb" "$L/Saved Application State/$fb.savedState" \
             "$L/Application Support/FakeVendorVoid/$fn" "$L/Group Containers/ABCDE12345.$fb" "$L/Preferences" "$L/Logs/DiagnosticReports" \
             "$L/Caches/${fb}canary" "$L/Application Support/$fn Canary" "$L/Caches/$fb.beta" "$VOID_HOME/$fn Beta.app/Contents"
    touch "$L/Preferences/$fb.plist" "$L/Logs/DiagnosticReports/${fn}_2026-01-01-000000_mac.ips"
    APP_PATH=("$VOID_HOME/$fn.app" "$VOID_HOME/$fn Beta.app"); APP_NAME=("$fn" "$fn Beta"); APP_BID=("$fb" "$fb.beta")
    APP_EXEC=(FakeVoidTest FakeVoidTest); APP_CFNAME=("$fn" "$fn Beta")
    LO_PATH=(); LO_KB=(); LO_WHY=(); LO_KIND=(); find_leftovers 0
    for i in "${!LO_PATH[@]}"; do echo "leftover: [${LO_WHY[i]}] ${LO_PATH[i]/#$HOME/~}"; done
    bad=0; for x in "${LO_PATH[@]}"; do [[ $x == *canary* || $x == *Canary* || $x == *.beta* ]] && bad=1; done
    rm -rf "$VOID_HOME/$fn Beta.app" "$L/Caches/$fb.beta" "$VOID_HOME/$fn.app" "$L/Application Support/$fn" "$L/Caches/$fb" "$L/Saved Application State/$fb.savedState" \
           "$L/Application Support/FakeVendorVoid" "$L/Group Containers/ABCDE12345.$fb" "$L/Caches/${fb}canary" \
           "$L/Application Support/$fn Canary" "$L/Preferences/$fb.plist" "$L/Logs/DiagnosticReports/${fn}_2026-01-01-000000_mac.ips"
    (( bad )) && { echo "FAIL: matched a look-alike app's data"; exit 1; }
    (( ${#LO_PATH[@]} == 7 )) || { echo "FAIL: expected 7 leftovers, found ${#LO_PATH[@]}"; exit 1; }
    echo "deep scan: found all 7 leftovers, ignored both look-alikes and the installed beta"
    d=$(mktemp -d); mkdir -p "$d/home/.Trash" "$d/home/keep" "$d/elsewhere"; HOME_SAVE=$HOME; HOME=$d/home
    osascript() { return 1; }
    to_trash "$d/home/keep" && [[ -d $d/home/.Trash/keep ]] || { HOME=$HOME_SAVE; echo "FAIL: Trash fallback didn't move the folder"; exit 1; }
    to_trash "$d/elsewhere" && { HOME=$HOME_SAVE; echo "FAIL: to_trash claimed success outside home"; exit 1; }
    unset -f osascript; HOME=$HOME_SAVE
    [[ -d $d/elsewhere ]] || { echo "FAIL: to_trash deleted a folder it couldn't trash"; exit 1; }
    disposable "$HOME/Library/Application Support/x" && { echo "FAIL: app data marked disposable"; exit 1; }
    disposable "$HOME/Library/Caches/x" || { echo "FAIL: caches not disposable"; exit 1; }
    rm -rf "$d"; echo "trash: nothing is deleted outright unless it's a cache or temp file"
    main_lines; status_lines 10 20 30
    echo "render: ${#MAIN[@]} main lines, ${#STATUS[@]} status lines"
    for line in "${MAIN[@]}" "${STATUS[@]}"; do vislen "$line"; (( VL > COLS )) && { echo "FAIL: line wider than the screen ($VL)"; exit 1; }; done
    echo "selftest ok"
    exit 0
fi

if [[ $CMD == remove ]]; then screen_on; trap screen_off EXIT; do_remove; exit 0; fi
screen_on
trap 'screen_off' EXIT
trap 'exit 130' INT TERM
show_intro
if [[ -n $CMD ]]; then
    for i in "${!MENU_CMD[@]}"; do [[ ${MENU_CMD[i]} == "$CMD" ]] && "${MENU_FN[i]}"; done
    exit 0
fi
cls; show_main
while true; do
    read_main_key
    case $KEY in
        q|Q|esc) break ;;
        up|down|left|right) move_sel "$KEY"; show_main ;;
        c|C)
            for i in "${!THEME_NAMES[@]}"; do [[ ${THEME_NAMES[i]} == "$THEME" ]] && k=$i; done
            set_theme "${THEME_NAMES[$(( (k + 1) % ${#THEME_NAMES[@]} ))]}"
            printf '%s' "$THEME" > "$THEME_FILE"; show_main ;;
        *)
            want=$KEY; [[ $KEY == enter ]] && want=${NAV_KEY[SEL]}
            want=$(printf '%s' "$want" | tr 'A-Z' 'a-z')
            menu_index "$want"
            if (( MI >= 0 )); then
                for i in "${!NAV_KEY[@]}"; do [[ ${NAV_KEY[i]} == "$want" ]] && SEL=$i; done
                "${MENU_FN[MI]}"
                cls; show_main
            fi ;;
    esac
done
show_outro
