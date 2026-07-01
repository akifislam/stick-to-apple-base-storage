#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# Mac Space Cleaner v1.0
# Double-click this file on your Desktop to run.
# ─────────────────────────────────────────────────────────────────────────────

trap 'echo ""; echo "────────────────────────────────────────"; echo "Press RETURN to close this window."; read -r' EXIT

LOG="$HOME/Desktop/SpaceCleaner_$(date +%Y%m%d_%H%M%S).log"
FREED=0

# ── Colors ────────────────────────────────────────────────────────────────────
BO='\033[1m' GR='\033[0;32m' YL='\033[1;33m' CY='\033[0;36m' NC='\033[0m'

# ── Utilities ─────────────────────────────────────────────────────────────────
bytes_of() {
    local v
    v=$(du -sk "$1" 2>/dev/null | awk '{printf "%d", $1*1024}')
    printf '%s' "${v:-0}"
}

human() {
    awk -v b="${1:-0}" 'BEGIN{
        split("B KB MB GB TB", u, " ")
        i=1; v=b+0
        while (v >= 1024 && i < 5) { v /= 1024; i++ }
        printf "%.1f %s", v, u[i]
    }'
}

log_it() { echo "$*" | tee -a "$LOG"; }

ask() {
    printf "${YL}  %s [y/N]: ${NC}" "$1"
    read -r _ans </dev/tty
    [[ "$_ans" =~ ^[Yy]$ ]]
}

zap() {
    local p="$1" s
    s=$(bytes_of "$p")
    s=${s:-0}
    rm -rf "$p" 2>/dev/null
    FREED=$((FREED + s))
    log_it "  DELETED ($(human $s)): $p"
}

section() { echo -e "\n${BO}${CY}▶  $*${NC}\n"; }

disk_free() {
    df -H / 2>/dev/null | awk 'NR==2{print $4}'
}

# ── Banner ────────────────────────────────────────────────────────────────────
clear
echo -e "${BO}"
echo "  ╔══════════════════════════════════════════════╗"
echo "  ║          Mac Space Cleaner  v1.0             ║"
echo "  ║     Freeing your disk one click at a time    ║"
echo "  ╚══════════════════════════════════════════════╝"
echo -e "${NC}"
echo "  Log file  → $LOG"
echo "  Free now  → $(disk_free) available"
echo ""
echo "  This script will ask before each step:"
echo ""
echo "   [1]  Delete Final Cut Pro project bundles"
echo "   [2]  Remove duplicate PDFs (keeps latest 5 versions)"
echo "   [3]  Delete .mp4 files with 'Short' in the filename"
echo "   [4]  Delete loose .app files in Downloads & Desktop"
echo "   [5]  Delete files in Downloads not touched in 1+ year"
echo "   [6]  Clear user caches  (~/Library/Caches)"
echo "   [7]  Clear user logs    (~/Library/Logs)"
echo "   [8]  Clear browser caches (Chrome/Firefox/Brave/Edge/Safari)"
echo "   [9]  Delete iOS / iPadOS device backups"
echo "  [10]  Delete Xcode DerivedData (if present)"
echo "  [11]  Clear developer tool caches (npm / yarn / pip / CocoaPods)"
echo "  [12]  Empty Trash"
echo ""
ask "Start cleaning?" || exit 0

# ══════════════════════════════════════════════════════════════════════════════
# 1 ─ FINAL CUT PRO BUNDLES
# ══════════════════════════════════════════════════════════════════════════════
section "Final Cut Pro Project Bundles"

fcp_items=()
for search_dir in "$HOME/Movies" "$HOME/Desktop" "$HOME/Documents"; do
    [[ -d "$search_dir" ]] || continue
    while IFS= read -r -d '' f; do
        fcp_items+=("$f")
    done < <(find "$search_dir" -maxdepth 5 \( -name "*.fcpbundle" -o -name "*.fcpproject" \) -print0 2>/dev/null)
done

if [[ ${#fcp_items[@]} -eq 0 ]]; then
    echo "  Nothing found."
else
    fcp_total=0
    for f in "${fcp_items[@]}"; do
        s=$(bytes_of "$f"); fcp_total=$((fcp_total + s))
        printf "  %8s  %s\n" "$(human $s)" "$f"
    done
    echo "  ── Total: $(human $fcp_total)"
    if ask "Delete all Final Cut Pro bundles?"; then
        for f in "${fcp_items[@]}"; do zap "$f"; done
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 2 ─ DUPLICATE PDFs  (keep latest 5 versions)
# ══════════════════════════════════════════════════════════════════════════════
section "Duplicate PDFs — keeping latest 5 versions per filename"

pdf_to_delete=$(python3 - <<'PYEOF'
import os, re
from collections import defaultdict

DIRS = [
    os.path.expanduser("~/Desktop"),
    os.path.expanduser("~/Documents"),
    os.path.expanduser("~/Downloads"),
]
KEEP = 5
pat = re.compile(r'^(.+?)\s*\((\d+)\)\.pdf$', re.IGNORECASE)
groups = defaultdict(list)

for base_dir in DIRS:
    if not os.path.isdir(base_dir):
        continue
    for root, dirs, files in os.walk(base_dir):
        dirs[:] = [d for d in dirs if not d.startswith('.')]
        for fn in files:
            m = pat.match(fn)
            if m:
                key = os.path.join(root, m.group(1).strip().lower())
                groups[key].append((int(m.group(2)), os.path.join(root, fn)))

for versions in groups.values():
    versions.sort(key=lambda x: x[0], reverse=True)
    for _, path in versions[KEEP:]:
        if os.path.exists(path):
            print(path)
PYEOF
)

if [[ -z "$pdf_to_delete" ]]; then
    echo "  No excess duplicates found."
else
    pdf_total=0
    while IFS= read -r f; do
        s=$(bytes_of "$f"); pdf_total=$((pdf_total + s))
        printf "  %8s  %s\n" "$(human $s)" "$f"
    done <<< "$pdf_to_delete"
    echo "  ── Total: $(human $pdf_total)"
    if ask "Delete excess PDF versions?"; then
        while IFS= read -r f; do zap "$f"; done <<< "$pdf_to_delete"
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 3 ─ *Short* .mp4 FILES
# ══════════════════════════════════════════════════════════════════════════════
section ".mp4 Files Containing 'Short' in the Filename"

short_mp4=()
for d in "$HOME/Desktop" "$HOME/Downloads" "$HOME/Documents" "$HOME/Movies"; do
    [[ -d "$d" ]] || continue
    while IFS= read -r -d '' f; do
        short_mp4+=("$f")
    done < <(find "$d" -iname "*Short*.mp4" -print0 2>/dev/null)
done

if [[ ${#short_mp4[@]} -eq 0 ]]; then
    echo "  No 'Short' .mp4 files found."
else
    mp4_total=0
    for f in "${short_mp4[@]}"; do
        s=$(bytes_of "$f"); mp4_total=$((mp4_total + s))
        printf "  %8s  %s\n" "$(human $s)" "$f"
    done
    echo "  ── Total: $(human $mp4_total)"
    if ask "Delete all 'Short' .mp4 files?"; then
        for f in "${short_mp4[@]}"; do zap "$f"; done
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 4 ─ LOOSE .app BUNDLES  (Downloads & Desktop only — /Applications untouched)
# ══════════════════════════════════════════════════════════════════════════════
section "Loose .app Bundles in Downloads & Desktop"
echo "  (/Applications is NOT touched — only Downloads & Desktop)"

loose_apps=()
for d in "$HOME/Downloads" "$HOME/Desktop"; do
    [[ -d "$d" ]] || continue
    while IFS= read -r -d '' f; do
        loose_apps+=("$f")
    done < <(find "$d" -maxdepth 2 -name "*.app" -print0 2>/dev/null)
done

if [[ ${#loose_apps[@]} -eq 0 ]]; then
    echo "  No loose .app bundles found."
else
    app_total=0
    for f in "${loose_apps[@]}"; do
        s=$(bytes_of "$f"); app_total=$((app_total + s))
        printf "  %8s  %s\n" "$(human $s)" "$f"
    done
    echo "  ── Total: $(human $app_total)"
    if ask "Delete these loose .app bundles?"; then
        for f in "${loose_apps[@]}"; do zap "$f"; done
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 5 ─ OLD FILES IN DOWNLOADS (not modified in 1+ year)
# ══════════════════════════════════════════════════════════════════════════════
section "Files in Downloads Not Modified for 1+ Year"

old_files=()
while IFS= read -r -d '' f; do
    old_files+=("$f")
done < <(find "$HOME/Downloads" -maxdepth 4 -not -name ".*" -type f -mtime +365 -print0 2>/dev/null)

if [[ ${#old_files[@]} -eq 0 ]]; then
    echo "  No files older than 1 year found in Downloads."
else
    old_total=0
    for f in "${old_files[@]}"; do
        s=$(bytes_of "$f"); old_total=$((old_total + s))
    done
    echo "  Found ${#old_files[@]} file(s) untouched for 1+ year"
    echo "  Total size: $(human $old_total)"
    echo ""
    echo "  (Showing first 20 files)"
    count=0
    for f in "${old_files[@]}"; do
        [[ $count -ge 20 ]] && break
        printf "  %s\n" "$f"
        ((count++))
    done
    [[ ${#old_files[@]} -gt 20 ]] && echo "  … and $((${#old_files[@]} - 20)) more (all logged)"
    if ask "Delete all old files from Downloads?"; then
        for f in "${old_files[@]}"; do zap "$f"; done
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 6 ─ USER CACHES
# ══════════════════════════════════════════════════════════════════════════════
section "User Application Caches  (~Library/Caches)"

cache_dir="$HOME/Library/Caches"
cs=$(bytes_of "$cache_dir")
echo "  Size: $(human $cs)"
if ask "Clear user caches?"; then
    find "$cache_dir" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
    FREED=$((FREED + cs))
    log_it "  CLEARED: ~/Library/Caches  ($(human $cs))"
fi

# ══════════════════════════════════════════════════════════════════════════════
# 7 ─ USER LOGS
# ══════════════════════════════════════════════════════════════════════════════
section "User Log Files  (~Library/Logs)"

logs_dir="$HOME/Library/Logs"
ls=$(bytes_of "$logs_dir")
echo "  Size: $(human $ls)"
if ask "Clear user logs?"; then
    find "$logs_dir" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
    FREED=$((FREED + ls))
    log_it "  CLEARED: ~/Library/Logs  ($(human $ls))"
fi

# ══════════════════════════════════════════════════════════════════════════════
# 8 ─ BROWSER CACHES
# ══════════════════════════════════════════════════════════════════════════════
section "Browser Caches"

declare -a BN BD
BN=("Chrome"    "Firefox"    "Brave"                                              "Edge"            "Opera"                        "Safari"                      "Chromium")
BD=(
    "$HOME/Library/Caches/Google/Chrome"
    "$HOME/Library/Caches/Firefox"
    "$HOME/Library/Application Support/BraveSoftware/Brave-Browser/Default/Cache"
    "$HOME/Library/Caches/Microsoft Edge"
    "$HOME/Library/Caches/com.operasoftware.Opera"
    "$HOME/Library/Caches/com.apple.Safari"
    "$HOME/Library/Caches/Chromium"
)

b_total=0; b_found=0
declare -a b_sizes=()
for i in "${!BN[@]}"; do
    d="${BD[$i]}"
    if [[ -d "$d" ]]; then
        s=$(bytes_of "$d")
        b_sizes[$i]=$s
        b_total=$((b_total + s))
        b_found=$((b_found + 1))
        printf "  %-12s: %s\n" "${BN[$i]}" "$(human $s)"
    else
        b_sizes[$i]=0
    fi
done

if [[ $b_found -eq 0 ]]; then
    echo "  No browser caches found."
else
    echo "  ── Total: $(human $b_total)"
    if ask "Clear all browser caches?"; then
        for i in "${!BN[@]}"; do
            d="${BD[$i]}"
            [[ -d "$d" ]] || continue
            s=${b_sizes[$i]:-0}
            find "$d" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
            FREED=$((FREED + s))
            log_it "  CLEARED: ${BN[$i]} cache  ($(human $s))"
        done
    fi
fi

# ══════════════════════════════════════════════════════════════════════════════
# 9 ─ iOS / iPadOS BACKUPS
# ══════════════════════════════════════════════════════════════════════════════
section "iOS / iPadOS Device Backups"

ios_dir="$HOME/Library/Application Support/MobileSync/Backup"
if [[ -d "$ios_dir" ]] && [[ -n "$(ls -A "$ios_dir" 2>/dev/null)" ]]; then
    ios_s=$(bytes_of "$ios_dir")
    ios_count=$(ls "$ios_dir" 2>/dev/null | wc -l | tr -d ' ')
    echo "  $ios_count backup(s) found — $(human $ios_s)"
    echo "  (Your device can create a fresh backup via Finder any time)"
    if ask "Delete iOS device backups?"; then
        find "$ios_dir" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
        FREED=$((FREED + ios_s))
        log_it "  CLEARED: iOS Backups  ($(human $ios_s))"
    fi
else
    echo "  No iOS backups found."
fi

# ══════════════════════════════════════════════════════════════════════════════
# 10 ─ XCODE DERIVED DATA
# ══════════════════════════════════════════════════════════════════════════════
section "Xcode DerivedData"

xcode_dd="$HOME/Library/Developer/Xcode/DerivedData"
xcode_arch="$HOME/Library/Developer/Xcode/Archives"
xcode_sim="$HOME/Library/Developer/CoreSimulator/Caches"

for xd_label in "DerivedData:$xcode_dd" "Archives:$xcode_arch" "SimulatorCaches:$xcode_sim"; do
    label="${xd_label%%:*}"
    path="${xd_label#*:}"
    if [[ -d "$path" ]] && [[ -n "$(ls -A "$path" 2>/dev/null)" ]]; then
        xs=$(bytes_of "$path")
        echo "  Xcode $label: $(human $xs)"
        if ask "Delete Xcode $label?"; then
            find "$path" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
            FREED=$((FREED + xs))
            log_it "  CLEARED: Xcode $label  ($(human $xs))"
        fi
    fi
done

if [[ ! -d "$xcode_dd" ]] && [[ ! -d "$xcode_arch" ]]; then
    echo "  No Xcode data found."
fi

# ══════════════════════════════════════════════════════════════════════════════
# 11 ─ DEVELOPER TOOL CACHES
# ══════════════════════════════════════════════════════════════════════════════
section "Developer Tool Caches (npm / yarn / pip / CocoaPods)"

declare -a DV_LABEL DV_PATH
DV_LABEL=("npm cache"       "yarn cache"              "pip cache"                          "CocoaPods cache"              "Gradle cache"       "Maven cache"      "Rust cargo"   )
DV_PATH=(
    "$HOME/.npm"
    "$HOME/Library/Caches/Yarn"
    "$HOME/Library/Caches/pip"
    "$HOME/Library/Caches/CocoaPods"
    "$HOME/.gradle/caches"
    "$HOME/.m2/repository"
    "$HOME/.cargo/registry/cache"
)

dv_found=0
for i in "${!DV_LABEL[@]}"; do
    p="${DV_PATH[$i]}"
    [[ -d "$p" ]] || continue
    s=$(bytes_of "$p")
    [[ $s -lt 1024 ]] && continue
    dv_found=$((dv_found + 1))
    printf "  %-22s: %s\n" "${DV_LABEL[$i]}" "$(human $s)"
    if ask "Clear ${DV_LABEL[$i]}?"; then
        find "$p" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
        FREED=$((FREED + s))
        log_it "  CLEARED: ${DV_LABEL[$i]}  ($(human $s))"
    fi
done

if [[ $dv_found -eq 0 ]]; then
    echo "  No developer caches found."
fi

# ══════════════════════════════════════════════════════════════════════════════
# 12 ─ TRASH
# ══════════════════════════════════════════════════════════════════════════════
section "Trash"

trash_s=$(bytes_of "$HOME/.Trash")
if [[ ${trash_s:-0} -gt 0 ]]; then
    echo "  Trash size: $(human $trash_s)"
    if ask "Empty the Trash?"; then
        osascript -e 'tell application "Finder" to empty trash' 2>/dev/null
        FREED=$((FREED + trash_s))
        log_it "  EMPTIED: Trash  ($(human $trash_s))"
    fi
else
    echo "  Trash is already empty."
fi

# ══════════════════════════════════════════════════════════════════════════════
# SUMMARY
# ══════════════════════════════════════════════════════════════════════════════
echo ""
echo -e "${BO}${GR}"
echo "  ╔══════════════════════════════════════════════╗"
printf "  ║  Total space freed  :  %-21s║\n" "$(human $FREED)"
printf "  ║  Disk free now      :  %-21s║\n" "$(disk_free)"
echo "  ╚══════════════════════════════════════════════╝"
echo -e "${NC}"
echo "  Full log saved to:"
echo "  $LOG"
echo ""
