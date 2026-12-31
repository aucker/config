# ~/.config/fish/functions/fish_greeting.fish
# Compact startup summary. Run fish_greeting full for the cached detailed view.
function __dotfiles_greeting_usage --argument-names label used total mode
    if not string match -qr '^[0-9]+$' -- "$total"; or test "$total" -le 0
        test "$mode" = compact; or printf '(unavailable)'
        return
    end
    set -l percent (math -s0 "round(100 * $used / $total)")
    set -l precision 1
    if test "$mode" = compact
        test "$label" = Disk; and test "$total" -ge 104857600; and set precision 0
        printf '%s %s%% %.*f/%.*f' "$label" "$percent" "$precision" (math "$used / 1048576") "$precision" (math "$total / 1048576")
    else
        test "$label" = RAM; and set precision 2
        printf '%.*f / %.*f GiB (%s%%)' "$precision" (math "$used / 1048576") "$precision" (math "$total / 1048576") "$percent"
    end
end

function __dotfiles_greeting_macos_memory
    set -l total (sysctl -n hw.memsize 2>/dev/null)
    set -l usage (vm_stat 2>/dev/null | awk -v total="$total" '
        /page size of/ { size = $8 }
        /^Pages free:/ { free = $NF + 0; found = 1 }
        /^Pages speculative:/ { spec = $NF + 0 }
        /^File-backed pages:/ { file = $NF + 0 }
        END {
            if (!found || !size || !total) exit
            used = total - (free + spec + file) * size
            printf "%.0f\n%.0f", (used > 0 ? used : 0) / 1024, total / 1024
        }
    ')
    __dotfiles_greeting_usage RAM "$usage[1]" "$usage[2]" "$argv[1]"
end

# --- Helper: disk info (accurate APFS container) ---
function __dotfiles_greeting_macos_disk
    set -l container (diskutil info -plist / 2>/dev/null | plutil -extract APFSContainerReference raw -o - - 2>/dev/null)
    if test -z "$container"
        printf "(unavailable)"
        return
    end

    set -l total_bytes (diskutil apfs list -plist $container 2>/dev/null | plutil -extract Containers.0.CapacityCeiling raw -o - - 2>/dev/null)
    set -l free_bytes  (diskutil apfs list -plist $container 2>/dev/null | plutil -extract Containers.0.CapacityFree    raw -o - - 2>/dev/null)

    if test -z "$total_bytes"; or test -z "$free_bytes"
        printf "(unavailable)"
        return
    end

    __dotfiles_greeting_usage Disk (math -s0 "($total_bytes - $free_bytes) / 1024") (math -s0 "$total_bytes / 1024")
end

# Only expose validated system battery readings to the renderer.
function __dotfiles_greeting_battery_value --argument-names percent state mode
    if not string match -qr '^(100|[0-9]{1,2})$' -- "$percent"
        printf '(n/a)'
        return
    end
    if test "$mode" = full
        switch (string lower -- "$state")
            case charging discharging full 'not charging' 'plugged in'
                printf '%s (%s%%)' (string upper -- (string sub -s 1 -l 1 -- "$state"))(string sub -s 2 -- "$state") "$percent"
                return
            case charged
                printf 'Full (%s%%)' "$percent"
                return
        end
    end
    printf '%s%%' "$percent"
end

function __dotfiles_greeting_macos_battery
    set -l line (pmset -g batt 2>/dev/null | string match -ir '.*InternalBattery.*' | head -n1)
    set -l percent (string match -rg '([0-9]+)%' -- "$line")
    set -l state (string match -rg '%; *([^;]+)' -- "$line")
    __dotfiles_greeting_battery_value "$percent" "$state" "$argv[1]"
end

# --- Helper: CPU model ---
function __dotfiles_greeting_macos_cpu
    set -l cpu (sysctl -n machdep.cpu.brand_string 2>/dev/null)
    test -n "$cpu"; and echo $cpu; or echo "(unknown CPU)"
end

function __dotfiles_greeting_address --argument-names address interface ssid
    test -n "$address"; or set address 'No IPv4'
    printf '%s  ·  %s' "$address" "$interface"
    if test -n "$ssid"; and test "$ssid" != '<redacted>'
        printf '  ·  %s' "$ssid"
    end
end

function __dotfiles_greeting_macos_network
    # Numeric routing avoids reverse DNS delays on VPNs.
    set -l primary (route -n get default 2>/dev/null | awk '/interface:/{print $2; exit}')
    if test -z "$primary"
        printf '(offline)'
        return
    end
    set -l address (ipconfig getifaddr "$primary" 2>/dev/null)
    set -l ssid (ipconfig getsummary "$primary" 2>/dev/null | string match -rgm1 '^\s*SSID : (.+)$')
    __dotfiles_greeting_address "$address" "$primary" "$ssid"
end

# Query only the local node, never peers or a public IP service.
function __dotfiles_greeting_tailscale
    command -q tailscale; and command -q jq; or return
    set -l client tailscale
    if command -q timeout
        set -p client timeout 1
    else if command -q gtimeout
        set -p client gtimeout 1
    end
    command $client status --json --peers=false 2>/dev/null | command jq -r '
        select(.BackendState == "Running" and .Self.Online == true)
        | first((.Self.TailscaleIPs // .TailscaleIPs)[] | select(test("^[0-9]+([.][0-9]+){3}$"))) as $ip
        | ((.Self.DNSName // "") | split(".")[0]) as $name
        | [$ip, ($name // .Self.HostName)] | join("  ·  ")
    ' 2>/dev/null
end

# Accept an optional file so the /proc parser can be checked offline.
function __dotfiles_greeting_linux_memory
    set -l meminfo /proc/meminfo
    if set -q argv[1]
        set meminfo "$argv[1]"
    end
    if not test -r "$meminfo"
        printf '(unavailable)'
        return
    end
    # On modern Linux the first three entries normally contain all we need.
    set -l total
    set -l available
    set -l fallback 0
    while read -l key value unit
        string match -qr '^[0-9]+$' -- "$value"; or continue
        switch "$key"
            case MemTotal:
                set total "$value"
            case MemAvailable:
                set available "$value"
            case MemFree: Buffers: Cached:
                set fallback (math "$fallback + $value")
        end
        if test -n "$total"; and test -n "$available"
            break
        end
    end <"$meminfo"
    test -n "$available"; or set available "$fallback"
    if test -z "$total"
        printf '(unavailable)'
        return
    end
    __dotfiles_greeting_usage RAM (math "max(0, $total - $available)") "$total" "$argv[2]"
end

# Avoid diskutil at startup. APFS volumes share the container's free space.
function __dotfiles_greeting_disk --argument-names system mode
    set -l fields (command df -Pk / 2>/dev/null | string match -rg '\s+(\d+)\s+(\d+)\s+(\d+)\s+\d+%\s+/$')
    if not set -q fields[3]
        printf '(unavailable)'
        return
    end
    set -l used $fields[2]
    if test "$system" = Darwin
        set used (math "$fields[1] - $fields[3]")
    end
    __dotfiles_greeting_usage Disk "$used" "$fields[1]" "$mode"
end

function __dotfiles_greeting_linux_battery --argument-names supply_root mode
    test -n "$supply_root"; or set supply_root /sys/class/power_supply
    for dir in "$supply_root"/*
        test -r "$dir/capacity"; and test -r "$dir/type"; or continue
        string match -q Battery <"$dir/type"; or continue
        if test -r "$dir/scope"; and string match -q Device <"$dir/scope"
            continue
        end
        if test -r "$dir/present"; and not string match -q 1 <"$dir/present"
            continue
        end
        set -l percent (string trim <"$dir/capacity" 2>/dev/null)
        string match -qr '^(100|[0-9]{1,2})$' -- "$percent"; or continue
        set -l state
        if test "$mode" = full; and test -r "$dir/status"
            set state (string trim <"$dir/status" 2>/dev/null)
        end
        __dotfiles_greeting_battery_value "$percent" "$state" "$mode"
        return
    end
    printf '(n/a)'
end

# WSL often exposes no power supplies. Ask Windows for its system battery only.
function __dotfiles_greeting_windows_power --argument-names cache powershell
    set -l result (command timeout 3 "$powershell" -NoLogo -NoProfile -NonInteractive -Command '
        Add-Type -AssemblyName System.Windows.Forms
        $p = [System.Windows.Forms.SystemInformation]::PowerStatus
        $flags = [int]$p.BatteryChargeStatus
        if ($flags -eq 255) { exit 1 }
        if ($flags -band 128) { "none"; exit }
        $level = [math]::Round(100 * $p.BatteryLifePercent)
        if ($level -lt 0 -or $level -gt 100) { exit 1 }
        $state = if ($flags -band 8) { "Charging" }
                 elseif ($p.PowerLineStatus -eq "Offline") { "Discharging" }
                 elseif ($level -eq 100) { "Full" }
                 elseif ($p.PowerLineStatus -eq "Online") { "Plugged in" }
        "$level $state"
    ' 2>/dev/null | string trim)
    test -n "$result"; or set result unknown
    set -l tmp (command mktemp "$cache.XXXXXX" 2>/dev/null)
    if test -n "$tmp"
        printf '%s\n' "$result" >"$tmp"; and command mv -f "$tmp" "$cache" 2>/dev/null
    end
    printf '%s' "$result"
end

function __dotfiles_greeting_wsl_battery --argument-names mode powershell
    set -l root "$HOME/.cache"
    test -n "$XDG_CACHE_HOME"; and set root "$XDG_CACHE_HOME"
    set -l cache "$root/fish/dotfiles-wsl-battery"
    set -l reading
    set -l age 0
    set -l ttl 60
    if test -r "$cache"
        read reading <"$cache"
        set age (path mtime -R "$cache")
        test "$reading" = none; and set ttl 21600
    end
    if test -z "$reading"; or test "$age" -lt 0; or test "$age" -ge "$ttl"
        if test -x "$powershell"; and command -q timeout
            command mkdir -p -m 700 "$root/fish" 2>/dev/null
            # Refresh independently of the ten-second metrics cache in both views.
            set -l shell (status fish-path)
            "$shell" -N -c '
                source "$argv[1]"
                __dotfiles_greeting_windows_power "$argv[2]" "$argv[3]"
            ' (status filename) "$cache" "$powershell" </dev/null &>/dev/null &
            disown $last_pid 2>/dev/null
        end
        if test "$age" -lt 0; or test "$age" -ge 300
            set reading ''
        end
    end
    set -l fields (string split -m1 ' ' -- "$reading")
    __dotfiles_greeting_battery_value "$fields[1]" "$fields[2]" "$mode"
end

function __dotfiles_greeting_system_battery --argument-names mode reading
    if not set -q argv[2]
        set reading (__dotfiles_greeting_linux_battery /sys/class/power_supply "$mode")
    end
    if test "$reading" = '(n/a)'; and test -n "$WSL_INTEROP$WSL_DISTRO_NAME"
        __dotfiles_greeting_wsl_battery "$mode" /mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
    else
        printf '%s' "$reading"
    end
end

function __dotfiles_greeting_linux_network
    if not command -q ip
        printf '(unavailable)'
        return
    end
    set -l primary (command ip -o -4 route show default 2>/dev/null | command awk '{ for (i=1; i<NF; i++) if ($i == "dev") { print $(i+1); exit } }')
    if test -z "$primary"
        printf '(offline)'
        return
    end
    set -l address (command ip -o -4 addr show dev "$primary" scope global 2>/dev/null | command awk '{ split($4, address, "/"); print address[1]; exit }')
    # WSL's virtual Ethernet adapter cannot report the host Wi-Fi name.
    if test -n "$WSL_DISTRO_NAME$WSL_INTEROP"; and string match -qr '^eth[0-9]+$' -- "$primary"
        __dotfiles_greeting_address "$address" "$primary"
        return
    end
    set -l ssid
    if command -q iw
        set ssid (command iw dev "$primary" link 2>/dev/null | string match -rgm1 '^\s*SSID: (.+)$')
    else if command -q iwgetid
        set ssid (command iwgetid "$primary" -r 2>/dev/null)
    end
    __dotfiles_greeting_address "$address" "$primary" "$ssid"
end

function __dotfiles_greeting_uptime
    if test "$argv[1]" = Linux
        set -l friendly (command uptime -p 2>/dev/null | string replace -r '^up ' '')
        if test -n "$friendly"
            printf '%s' "$friendly"
            return
        end
    end
    command uptime 2>/dev/null | command sed -E 's/.* up (.*), [0-9]+ users?.*/\1/'
end

function __dotfiles_greeting_network_rows --argument-names system
    set -l network '(unavailable)'
    switch "$system"
        case Linux
            if test -n "$WSL_DISTRO_NAME$WSL_INTEROP"
                # Skip Windows drives only for these network commands and their children.
                set -fx PATH (string match -rv '^/mnt/[A-Za-z](/|$)' -- $PATH)
            end
            set network (__dotfiles_greeting_linux_network)
        case Darwin
            set network (__dotfiles_greeting_macos_network)
    end
    printf 'Network\t%s\n' (string replace -ra '[[:cntrl:]]' '' -- "$network")
    set -l tailnet (__dotfiles_greeting_tailscale)
    if test -n "$tailnet"
        printf 'Tailscale\t%s\n' (string replace -ra '[[:cntrl:]]' '' -- "$tailnet")
    end
end

# Cache plain measurements so every pane can choose its own width and colors.
function __dotfiles_greeting_metrics
    set -l system "$argv[1]"
    set -l memory '(unavailable)'
    set -l disk '(unavailable)'
    set -l battery '(n/a)'
    switch "$system"
        case Darwin
            set memory (__dotfiles_greeting_macos_memory)
            set disk (__dotfiles_greeting_macos_disk)
            set battery (__dotfiles_greeting_macos_battery full)
        case Linux
            set memory (__dotfiles_greeting_linux_memory)
            set disk (__dotfiles_greeting_disk Linux)
            set battery (__dotfiles_greeting_linux_battery /sys/class/power_supply full)
    end

    printf 'Kernel\t%s\n' (uname -r)
    printf 'Uptime\t%s\n' (__dotfiles_greeting_uptime "$system")
    __dotfiles_greeting_network_rows "$system"
    printf 'Memory\t%s\nDisk\t%s\nBattery\t%s\n' "$memory" "$disk" "$battery"
end

function __dotfiles_greeting_cached_metrics --argument-names system
    set -l cache_root "$HOME/.cache"
    if set -q XDG_CACHE_HOME; and test -n "$XDG_CACHE_HOME"
        set cache_root "$XDG_CACHE_HOME"
    end
    set -l cache_dir "$cache_root/fish"
    set -l cache "$cache_dir/dotfiles-greeting-metrics-$system"

    if test -r "$cache"
        set -l modified
        switch "$system"
            case Darwin
                set modified (command stat -f %m "$cache" 2>/dev/null)
            case Linux
                set modified (command stat -c %Y "$cache" 2>/dev/null)
        end
        if string match -qr '^[0-9]+$' -- "$modified"
            set -l age (math (date +%s) - "$modified")
            if test "$age" -ge 0; and test "$age" -lt 10
                command cat "$cache"
                return
            end
        end
    end

    # Cache atomically in a private per-user directory. A read-only home is OK.
    if command mkdir -p -m 700 "$cache_dir" 2>/dev/null
        set -l temporary (command mktemp "$cache_dir/.greeting.XXXXXX" 2>/dev/null)
        if test -n "$temporary"
            __dotfiles_greeting_metrics "$system" | command tee "$temporary"
            command mv -f "$temporary" "$cache"
            return
        end
    end
    __dotfiles_greeting_metrics "$system"
end

# Wrap plain text at a word or kernel version boundary, counting terminal cells.
function __dotfiles_greeting_wrap --argument-names width value
    while test (string length -V -- "$value") -gt "$width"
        set -l piece (string shorten -c '' -m "$width" -- "$value")
        test -n "$piece"; or return
        set -l boundary (string replace -r '([ -])[^ -]*$' '$1' -- "$piece")
        if test -n "$boundary"
            set piece "$boundary"
        end
        string trim -r -- "$piece"
        set value (string sub -s (math (string length -- "$piece") + 1) -- "$value" | string trim -l)
    end
    printf '%s\n' "$value"
end

function __dotfiles_greeting_full
    set -l system (uname -s)
    set -l width (math "max(1, $COLUMNS - 1)")
    set -l accent ''
    set -l muted ''
    set -l reset ''
    if test -z "$NO_COLOR"; and test "$TERM" != dumb
        set accent (set_color --bold cyan)
        set muted (set_color brblack)
        set reset (set_color normal)
    end

    set -l host (hostname 2>/dev/null)
    test -n "$host"; or set host "$hostname"
    set -l platform (__dotfiles_greeting_platform "$system")
    if test (string length -V -- "$host  ·  $platform") -le "$width"
        printf '%s%s%s  %s·%s  %s\n' "$accent" "$host" "$reset" "$muted" "$reset" "$platform"
    else
        printf '%s%s%s\n' "$accent" (string shorten -m "$width" -- "$host") "$reset"
        __dotfiles_greeting_wrap "$width" "$platform"
    end

    set -l indent 11
    test "$width" -lt 35; and set indent 10
    test "$width" -lt 26; and set indent 0
    set -l space (math "$width - $indent")
    set -l previous system
    for row in (__dotfiles_greeting_cached_metrics "$system")
        set -l fields (string split -m1 \t -- "$row")
        set -l label "$fields[1]"
        set -l value "$fields[2]"
        if test "$label" = Battery; and test "$system" = Linux; and test -n "$WSL_DISTRO_NAME$WSL_INTEROP"
            set value (__dotfiles_greeting_system_battery full "$value")
        end
        switch "$value"
            case '' '(n/a)' '(unavailable)'
                continue
            case '(offline)'
                set value Offline
        end
        set -l group system
        switch "$label"
            case Network Tailscale
                set group network
            case Memory Disk Battery
                set group resources
        end
        if test "$group" != "$previous"
            echo
            set previous "$group"
        end
        if test "$indent" = 0
            printf '%s%s%s\n' "$muted" (string shorten -m "$width" -- "$label") "$reset"
        else
            printf '%s%-*s%s' "$muted" "$indent" "$label" "$reset"
        end

        set -l lines
        if test "$group" = network; and test (string length -V -- "$value") -gt "$space"
            set -l parts (string split '  ·  ' -- "$value")
            set -l tight (string join ' · ' -- $parts)
            if test (string length -V -- "$tight") -le "$space"
                set lines "$tight"
            else
                # Keep the address intact when the interface or node name wraps.
                for part in $parts
                    set -a lines (__dotfiles_greeting_wrap "$space" "$part")
                end
            end
        else if test "$group" = resources
            # Memory and disk carry a capacity followed by (NN%). Battery may include the charging state.
            set -l parts (string match -rg '^(.*?) ?\(?([0-9]+)%\)?$' -- "$value")
            if set -q parts[2]
                set -l detail "$parts[1]"
                set -l pct "$parts[2]"
                set -l meter (printf '%s%3d%%%s' "$accent" "$pct" "$reset")
                if test "$space" -ge 42
                    set -l filled (math -s0 "round($pct * 12 / 100)")
                    set -l solid (string repeat -n "$filled" '━')
                    set -l empty (string repeat -n (math "12 - $filled") '·')
                    set meter "$accent$solid$muted$empty$reset  $meter"
                end
                set lines "$meter"
                if test -n "$detail"
                    set -l gap '   '
                    if test (string length -V -- "$meter$gap$detail") -gt "$space"
                        set detail (string replace ' / ' / -- "$detail")
                        set gap ' '
                    end
                    if test (string length -V -- "$meter$gap$detail") -le "$space"
                        set lines "$meter$gap$detail"
                    else
                        set -a lines (__dotfiles_greeting_wrap "$space" "$detail")
                    end
                end
            end
        end
        if not set -q lines[1]
            if test "$label" = Uptime; and test (string length -V -- "$value") -gt "$space"
                set value (string replace -ra ' ([dhmw])(?:ay|our|inute|eek)s?\b,?' '$1' -- "$value")
            end
            set lines (__dotfiles_greeting_wrap "$space" "$value")
        end
        printf '%s\n' "$lines[1]"
        for continuation in $lines[2..]
            printf '%*s%s\n' "$indent" '' "$continuation"
        end
    end
    echo
end

# Prefer the distribution name to a long kernel release in small panes.
function __dotfiles_greeting_platform
    switch "$argv[1]"
        case Linux
            set -l label Linux
            if test -r /etc/os-release
                set -l distro (string match -rg '^NAME="?([^"]+)' </etc/os-release)
                set -l release (string match -rg '^VERSION_ID="?([^"]+)' </etc/os-release)
                if test -n "$distro"
                    set label (string join ' ' -- $distro $release)
                end
            end
            if test -n "$WSL_DISTRO_NAME"; or test -n "$WSL_INTEROP"
                if string match -qi '*WSL2*' </proc/sys/kernel/osrelease
                    set label "$label on WSL2"
                else
                    set label "$label on WSL"
                end
            end
            echo "$label"
        case Darwin
            echo macOS
        case '*'
            echo "$argv[1]"
    end
end

function __dotfiles_greeting_age
    set -l seconds
    switch "$argv[1]"
        case Linux
            test -r /proc/uptime; or return
            read -l uptime idle </proc/uptime
            set seconds (string split . -- "$uptime")[1]
        case Darwin
            set -l boot (sysctl -n kern.boottime 2>/dev/null | string match -rg '\bsec = ([0-9]+)')
            test -n "$boot"; or return
            set seconds (math (date +%s) - "$boot")
        case '*'
            return
    end
    string match -qr '^[0-9]+$' -- "$seconds"; or return
    set -l hours (math -s0 "$seconds / 3600")
    if test "$hours" -ge 24
        printf 'up %dd %dh' (math -s0 "$hours / 24") (math "$hours % 24")
    else if test "$hours" -gt 0
        printf 'up %dh %dm' "$hours" (math -s0 "$seconds % 3600 / 60")
    else
        printf 'up %dm' (math -s0 "$seconds / 60")
    end
end

function __dotfiles_greeting_compact
    set -l system "$argv[1]"
    set -l width (math "max(1, $COLUMNS - 1)")
    set -l accent
    set -l muted
    set -l reset
    if test -z "$NO_COLOR"; and test "$TERM" != dumb
        set accent (set_color --bold cyan)
        set muted (set_color brblack)
        set reset (set_color normal)
    end
    set -l host (string shorten -m "$width" -- "$hostname")
    set -l title "$accent$host$reset"
    set -l platform (__dotfiles_greeting_platform "$system")
    set -l age (__dotfiles_greeting_age "$system")
    for detail in $platform $age
        set -l candidate "$title  $muted·$reset  $detail"
        if test (string length -V -- "$candidate") -le "$width"
            set title "$candidate"
        end
    end
    printf '%s\n' "$title"

    set -l metrics
    set -l battery
    switch "$system"
        case Linux
            set metrics (__dotfiles_greeting_linux_memory /proc/meminfo compact) (__dotfiles_greeting_disk Linux compact)
            set battery (__dotfiles_greeting_system_battery compact)
        case Darwin
            set metrics (__dotfiles_greeting_macos_memory compact) (__dotfiles_greeting_disk Darwin compact)
            set battery (__dotfiles_greeting_macos_battery)
    end
    if string match -qr '^[0-9]+%$' -- "$battery"
        set -a metrics "Battery $battery"
    end

    # Use one line for resources. Drop capacity details before dropping a metric.
    set -l brief
    set -l expanded
    for metric in $metrics
        set -l parts (string split ' ' -- "$metric")
        set -q parts[2]; or continue
        set -l value "$parts[1] $accent$parts[2]$reset"
        set -a brief "$value"
        if set -q parts[3]
            set value "$value  $muted$parts[3] GiB$reset"
        end
        set -a expanded "$value"
    end
    set -l line (string join '    ' -- $expanded)
    if test (string length -V -- "$line") -gt "$width"
        set line (string join '    ' -- $brief)
    end
    if test (string length -V -- "$line") -gt "$width"
        set line (string join '  ' -- $brief | string replace 'Battery ' 'Bat ')
    end
    if set -q brief[3]; and test (string length -V -- "$line") -gt "$width"
        set line (string join '  ' -- $brief[1..2])
    end
    if test -n "$line"; and test (string length -V -- "$line") -le "$width"
        printf '%s\n' "$line"
    end
    echo
end

function fish_greeting
    set -l mode "$DOTFILES_GREETING"
    if set -q argv[1]
        set mode "$argv[1]"
    end
    switch "$mode"
        case off
            return 0
        case full
            __dotfiles_greeting_full
        case '*'
            __dotfiles_greeting_compact (uname -s)
    end
end
