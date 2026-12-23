# Takes the pictures and videos for the capture panel in Dux (Modules/Capture/CapturePanel.qml).
#   dux-capture freeze DIR SCREEN...            pictures of the screens, with and without the pointer
#   dux-capture shot SOURCE CROP ACTION         SOURCE: a picture from freeze, or window:ID
#                                               CROP: x,y,width,height in pixels, or - ; ACTION: save, copy or draw
#   dux-capture record SCREEN AREA POINTER SOUND MIC   until it gets a stop signal; AREA: "x,y WxH" or -
run=${XDG_RUNTIME_DIR:?}/dux-capture

folder() {  # GNOME's folders and names, so old and new ones stay together
    local base
    base=$(xdg-user-dir "$1")
    if [ -z "$base" ] || [ "$base" = "$HOME" ]; then base=$HOME/$3; fi
    mkdir -p "$base/$2"
    echo "$base/$2"
}
stamp() { date +'%Y-%m-%d %H-%M-%S'; }
notify() { setsid -f "$0" notify-saved "$@" >/dev/null 2>&1; }

case "${1:-}" in
freeze)
    dir=$2; shift 2
    rm -rf "$run"/shot-*; mkdir -p "$dir"
    for screen in "$@"; do
        for pointer in on off; do
            dms screenshot output -o "$screen" --cursor="$pointer" -f ppm --no-clipboard --no-notify --dir "$dir" --filename "$screen-$pointer.ppm" >/dev/null &
        done
    done
    wait
    ;;

shot)
    source=$2 crop=$3 action=$4
    picture=$(mktemp "$XDG_RUNTIME_DIR/dux-shot-XXXXXX.ppm")
    if [ "${source#window:}" != "$source" ]; then
        grim -T "${source#window:}" -t ppm "$picture"
    elif [ "$crop" = - ]; then
        cp "$source" "$picture"
    else
        IFS=, read -r x y w h <<<"$crop"
        ffmpeg -v error -y -i "$source" -vf "crop='min($w,iw-$x)':'min($h,ih-$y)':$x:$y:exact=1" -f image2 -update 1 "$picture"
    fi
    dir=$(folder PICTURES Screenshots Pictures)
    name="Screenshot From $(stamp).png"
    case $action in
    draw)
        size=$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$picture")
        dms ipc call screenshot drawImage "$(jq -nc --arg image "$picture" --arg dir "$dir" --arg name "$name" --arg size "$size" \
            '{cursor: false, image: $image, finish: ["--format=png", "--dir=" + $dir, "--filename=" + $name, "--size=" + $size]}')"
        ;;
    copy) dms screenshot finish copy "$picture" ;;
    *) dms screenshot finish confirm "$picture" --format=png --dir "$dir" --filename "$name" ;;
    esac
    ;;

record)
    screen=$2 area=$3 pointer=$4 sound=$5 mic=$6
    mkdir -p "$run"
    file="$(folder VIDEOS Screencasts Videos)/Screencast From $(stamp).mp4"
    args=(-o "$screen" -f "$file" -r 60 -y)
    if [ "$area" != - ]; then args+=(-g "$area"); fi
    if [ "$pointer" = off ]; then export WF_RECORDER_HIDE_POINTER=1; fi

    # The graphics chip encodes if it can. Asking takes a moment, so remember the answer until the next start.
    if [ ! -e "$run/encoder" ]; then
        if ffmpeg -v quiet -vaapi_device /dev/dri/renderD128 -f lavfi -i color=black:s=256x256 -frames:v 1 \
            -vf format=nv12,hwupload -c:v h264_vaapi -f null - ; then echo vaapi; else echo software; fi >"$run/encoder"
    fi
    if [ "$(cat "$run/encoder")" = vaapi ]; then
        args+=(-c h264_vaapi -d /dev/dri/renderD128 -p qp=22)
    else
        args+=(-c libx264 -p preset=veryfast -p crf=21 -x yuv420p)
    fi

    modules=()
    clean_up() { for m in "${modules[@]}"; do pactl unload-module "$m" || true; done; }
    # Ask before adding an output of our own, which could become the default
    speaker=$(pactl get-default-sink) microphone=$(pactl get-default-source)
    case $microphone in ''|@*|*.monitor) mic=off ;; esac # no microphone
    if [ "$sound" = on ] && [ "$mic" = on ]; then
        # one extra output that hears both
        modules+=("$(pactl load-module module-null-sink sink_name=dux_capture sink_properties=device.description=Screencast)")
        for source in "$speaker.monitor" "$microphone"; do
            modules=("$(pactl load-module module-loopback source="$source" sink=dux_capture latency_msec=20)" "${modules[@]}")
        done
        args+=(-a"dux_capture.monitor" -C aac)
    elif [ "$sound" = on ]; then
        args+=(-a"$speaker.monitor" -C aac)
    elif [ "$mic" = on ]; then
        args+=(-a"$microphone" -C aac)
    fi

    wf-recorder "${args[@]}" >"$run/log" 2>&1 &
    recorder=$!
    trap 'kill -INT $recorder 2>/dev/null' INT TERM HUP
    # a signal ends the first wait early, so wait until it is really done writing
    while kill -0 $recorder 2>/dev/null; do wait $recorder || true; done
    clean_up
    if ffprobe -v error "$file" >/dev/null 2>&1; then
        notify "$file"
    else
        rm -f "$file"
        notify-send -a "Screen recording" -i dialog-error "The recording failed" "$(tail -n 3 "$run/log")"
        exit 1
    fi
    ;;

notify-saved)
    file=$2
    preview=$XDG_RUNTIME_DIR/dux-capture/preview.png
    ffmpeg -v quiet -y -i "$file" -frames:v 1 -vf scale=480:-2 "$preview" || true
    uri="file://$(jq -rn --arg p "$file" '$p | split("/") | map(@uri) | join("/")')"
    choice=$(notify-send -a "Screen recording" -h "string:image-path:$preview" -t 12000 \
        -A default=Open -A folder="Show in folder" -A copy=Copy "Recording saved" "$(basename "$file")") || true
    case $choice in
    default) xdg-open "$file" ;;
    folder) gdbus call --session -d org.freedesktop.FileManager1 -o /org/freedesktop/FileManager1 \
        -m org.freedesktop.FileManager1.ShowItems "['$uri']" "" ;;
    copy) printf '%s\r\n' "$uri" | wl-copy -t text/uri-list ;;
    esac
    ;;

*) echo "usage: dux-capture freeze | shot | record" >&2; exit 2 ;;
esac
