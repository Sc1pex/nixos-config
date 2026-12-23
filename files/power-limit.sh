# Set the CPU+GPU long-term power limit. Installed root-owned; run through pkexec, systemd or sudo.
#   power-limit set plugged WATTS   remember the plugged-in limit, and apply it if plugged in
#   power-limit set battery WATTS   the same for battery
#   power-limit apply               apply whichever limit fits the current power source
LIMIT=/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw
SUPPLIES=/sys/class/power_supply
CONF=/etc/power-limit.conf
DEFAULT=25
MIN=8
MAX=70   # this laptop's firmware holds its own 70 W long-term limit, so more would do nothing

valid() {
    case "$1" in ''|*[!0-9]*|0*|????*) return 1 ;; esac
    [ "$1" -ge "$MIN" ] && [ "$1" -le "$MAX" ]
}
source_now() {
    for s in "$SUPPLIES"/*; do
        if [ "$(cat "$s/type" 2>/dev/null)" = Mains ] && [ "$(cat "$s/online" 2>/dev/null)" = 1 ]; then echo plugged; return; fi
    done
    echo battery
}
saved() {   # the first version stored one bare number, for plugged in
    v=
    if [ -r "$CONF" ]; then
        v=$(sed -n "s/^$1=//p" "$CONF" | head -n 1)
        if [ -z "$v" ] && [ "$1" = plugged ]; then v=$(head -n 1 "$CONF"); fi
    fi
    if valid "$v"; then echo "$v"; else echo "$DEFAULT"; fi
}
apply() {
    watts=$(saved "$(source_now)")
    echo "${watts}000000" > "$LIMIT"
    now=$(cat "$LIMIT")
    if [ "$now" != "${watts}000000" ]; then
        echo "The firmware refused ${watts} W; the limit is $((now / 1000000)) W." >&2
        exit 3
    fi
}
usage() { echo "usage: power-limit set plugged|battery WATTS ($MIN to $MAX) | apply" >&2; exit 2; }

case "${1:-}" in
    set)
        if [ $# -eq 2 ]; then set -- set plugged "$2"; fi   # first version's form
        if [ $# -ne 3 ] || ! valid "$3"; then usage; fi
        plugged=$(saved plugged); battery=$(saved battery)
        case "$2" in plugged) plugged=$3 ;; battery) battery=$3 ;; *) usage ;; esac
        umask 022
        printf 'plugged=%s\nbattery=%s\n' "$plugged" "$battery" > "$CONF.new"
        mv -f "$CONF.new" "$CONF"
        apply ;;
    apply) apply ;;
    *) usage ;;
esac
