# Lenovo's charging modes. Installed root-owned; "set" is run through pkexec or sudo.
#   charge-mode get                              current mode, then the modes this laptop has
#   charge-mode set conservation|normal|quick    stop at 80% / charge to 100% / charge to 100%, faster
# The laptop's firmware remembers the mode, also while it is off.
SUPPLIES=${SUPPLIES:-/sys/class/power_supply}
IDEAPAD=${IDEAPAD:-/sys/bus/platform/drivers/ideapad_acpi}

file=
for b in "$SUPPLIES"/BAT*; do
    if [ -e "$b/charge_types" ]; then file=$b/charge_types; break; fi
done
if [ -z "$file" ]; then echo "This laptop has no charging modes." >&2; exit 4; fi

get() {
    if types=$(cat "$file" 2>/dev/null); then
        case "$types" in
            *"[Long_Life]"*) mode=conservation ;;
            *"[Fast]"*)      mode=quick ;;
            *)               mode=normal ;;
        esac
    else
        # Conservation and quick charge can both be left on, for example by Windows. Linux then refuses to
        # name a mode. Conservation is the one that counts: the battery stops at 80%.
        types="Long_Life Standard Fast"; mode=conservation
        if ! grep -qs 1 "$IDEAPAD"/*/conservation_mode; then exit 5; fi
    fi
    all=
    case "$types" in *Long_Life*) all="$all conservation" ;; esac
    all="$all normal"
    case "$types" in *Fast*) all="$all quick" ;; esac
    echo "$mode$all"
}

case "${1:-}" in
    get) get ;;
    set)
        case "${2:-}" in
            conservation) type=Long_Life ;;
            normal)       type=Standard ;;
            quick)        type=Fast ;;
            *) echo "usage: charge-mode set conservation|normal|quick" >&2; exit 2 ;;
        esac
        echo "$type" > "$file"
        now=$(get)
        if [ "${now%% *}" != "$2" ]; then echo "The laptop stayed in ${now%% *} mode." >&2; exit 3; fi ;;
    *) echo "usage: charge-mode get | set conservation|normal|quick" >&2; exit 2 ;;
esac
