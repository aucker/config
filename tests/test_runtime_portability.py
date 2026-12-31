"""Offline runtime checks for greetings, clipboard selection, and formatting."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parents[1]
GREETING = ROOT / 'packages/fish/.config/fish/functions/fish_greeting.fish'
CLIPBOARD = ROOT / 'packages/tmux/.local/bin/dotfiles-clipboard'


class RuntimeFixture(unittest.TestCase):
    def setUp(self):
        self.scratch = tempfile.TemporaryDirectory(prefix='dotfiles-runtime-')
        self.addCleanup(self.scratch.cleanup)
        self.tmp = Path(self.scratch.name)
        self.bin = self.tmp / 'bin'
        self.bin.mkdir()
        self.env = dict(os.environ, XDG_CACHE_HOME=str(self.tmp / 'cache'),
                        XDG_STATE_HOME=str(self.tmp / 'state'), XDG_DATA_HOME=str(self.tmp / 'data'),
                        NVIM_LOG_FILE=str(self.tmp / 'nvim.log'), DOTFILES_TEST_REPO=str(ROOT), TERM='xterm-256color')
        self.env.pop('BASH_ENV', None)
        self.env.pop('ENV', None)

    def tool(self, name, body):
        path = self.bin / name
        path.write_text('#!/bin/sh\n' + body, encoding='utf-8')
        path.chmod(0o755)
        return path

    def fish(self, body, *args):
        result = subprocess.run([shutil.which('fish'), '--no-config', '-c',
                                 'source "$argv[1]"; ' + body, str(GREETING), *map(str, args)],
                                env=self.env, text=True, capture_output=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, '')
        return result.stdout


class FishConfigTests(RuntimeFixture):
    def setUp(self):
        super().setUp()
        self.env.update(HOME=str(self.tmp), XDG_CONFIG_HOME=str(self.tmp / 'config'),
                        PATH=str(self.bin), TMUX='fixture')
        self.env.pop('ANTHROPIC_AUTH_TOKEN', None)
        self.config = ROOT / 'packages/fish/.config/fish'

    def test_autoload_helpers_from_symlink_and_preserve_arguments(self):
        self.tool('uname', 'echo Linux')
        self.tool('git', """[ "$*" = "rev-parse --show-toplevel" ] || exit 2
            [ -n "$TOP" ] || exit 1
            echo "$TOP" """)
        link = self.tmp / 'config.fish'
        link.symlink_to(self.config / 'config.fish')
        root = self.tmp / 'work tree'
        root.mkdir()
        output = self.fish(r"""
            source "$argv[2]"
            set -gx TOP "$argv[3]"
            d; or exit 1
            set -e TOP
            d; and exit 2
            pwd
            countdown 0 printf '<%s>\n' --option 'one two' 'x; echo unexpected'
            countdown bad echo 2>/dev/null; and exit 3
            countdown 0 false; and exit 4
            true
        """, link, root)
        self.assertEqual(output, f'{root}\n<--option>\n<one two>\n<x; echo unexpected>\n')

    def test_claude_scopes_default_lookup_to_child(self):
        self.tool('uname', 'echo Linux')
        self.tool('security', """
            echo lookup >> "$HOME/lookups"
            [ "$5" = codex-deepseek-anthropic-token ] || exit 2
            echo fixture
            [ "$MODE" != locked ]
        """)
        self.tool('claude', """
            [ "$#" = 2 ] && [ "$1" = --model ] && [ "$2" = "two words" ] || exit 2
            [ "$ANTHROPIC_AUTH_TOKEN" = "$EXPECTED" ] || exit 3
            exit 17
        """)
        result = self.fish("""
            source "$argv[2]/config.fish"
            test ! -e "$HOME/lookups"; or exit 4
            set -gx EXPECTED fixture
            claude --model 'two words'
            test $status -eq 17; or exit 5
            set -q ANTHROPIC_AUTH_TOKEN; and exit 6
            set -gx MODE locked
            set -gx EXPECTED ''
            claude --model 'two words'
            test $status -eq 17; or exit 7
            set -gx ANTHROPIC_AUTH_TOKEN inherited
            set -gx EXPECTED inherited
            claude --model 'two words'
            test $status -eq 17; or exit 8
        """, self.config)
        self.assertEqual(result, '')
        self.assertEqual((self.tmp / 'lookups').read_text(), 'lookup\nlookup\n')

    def test_noninteractive_environment_and_interactive_shortcuts(self):
        self.tool('uname', 'echo Linux')
        self.tool('zoxide', 'echo "echo zoxide-loaded"')
        body = """
            source "$argv[2]/config.fish"
            echo "$EDITOR"
            if abbr -q gah
                abbr --show | string match '*gah *'
            end
        """
        self.assertEqual(self.fish(body, self.config), 'nvim\n')
        # In a non-tty CI session exercise the interactive guard without starting tmux.
        result = subprocess.run([shutil.which('fish'), '-N', '-i', '-c', body, '', str(self.config)],
                                env=self.env, capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('zoxide-loaded', result.stdout)
        self.assertIn('git pull --rebase --autostash', result.stdout)

    def test_prompt_reports_failures_and_slow_commands(self):
        self.tool('date', 'echo 12:34')
        output = self.fish("""
            source "$argv[2]/functions/fish_prompt.fish"
            cd "$HOME/bin"
            set -e SSH_CONNECTION
            set -e SSH_TTY
            function fish_is_root_user; return 1; end
            function fish_git_prompt; echo ' (test)'; end
            function set_color; end
            set CMD_DURATION 2300
            false
            fish_prompt
            echo
            set CMD_DURATION 1
            true
            fish_prompt
        """, self.config)
        slow, fast = output.splitlines()
        self.assertEqual(slow, '[12:34] bin (test) ✗ 1 2.3s | ')
        self.assertEqual(fast, '[12:34] bin (test) | ')

    def test_prompt_identity_at_home(self):
        self.tool('date', 'echo 12:34')
        output = self.fish("""
            source "$argv[2]/functions/fish_prompt.fish"
            cd "$HOME"
            set -e SSH_CONNECTION
            set -e SSH_TTY
            function fish_git_prompt; end
            function prompt_hostname; echo server; end
            function fish_is_root_user; return 1; end
            function set_color
                if test "$argv[1]" = --bold
                    printf '<%s>' "$argv[2]"
                end
            end
            fish_prompt; echo
            set -g SSH_CONNECTION fixture
            fish_prompt; echo
            set -e SSH_CONNECTION
            set -g SSH_TTY /dev/pts/1
            fish_prompt; echo
            function fish_is_root_user; return 0; end
            fish_prompt; echo
            set -e SSH_TTY
            fish_prompt
        """, self.config)
        self.assertEqual(output.splitlines(), [
            '[12:34] ~ | ',
            '[12:34] <brmagenta>@server ~ | ',
            '[12:34] <brmagenta>@server ~ | ',
            '[12:34] <red>root@server ~ | ',
            '[12:34] <red>root@server ~ | ',
        ])

    def test_bindings_with_and_without_fzf(self):
        body = r"""
            source "$argv[2]/functions/fish_user_key_bindings.fish"
            bind \cr history-pager
            fish_user_key_bindings
            bind \cr
            bind \cz
        """
        for mode in ('missing', 'legacy', 'modern'):
            with self.subTest(mode=mode):
                if mode == 'legacy':
                    self.tool('fzf', 'echo "unknown flag" >&2; exit 1')
                if mode == 'modern':
                    self.tool('fzf', r"""[ "$1" = --fish ] && printf '%s\n' 'bind \cr fzf-history-widget'""")
                output = self.fish(body, self.config)
                self.assertIn('fzf-history-widget' if mode == 'modern' else 'history-pager', output)
                self.assertIn('fg &>/dev/null', output)


class GreetingTests(RuntimeFixture):
    def test_linux_memory_available_fallback_and_missing_data(self):
        meminfo = self.tmp / 'meminfo'
        meminfo.write_text('MemTotal: 16777216 kB\nMemAvailable: 8388608 kB\nMemFree: 1024 kB\n')
        result = self.fish('__dotfiles_greeting_linux_memory "$argv[2]"', meminfo)
        self.assertIn('8.00 / 16.00 GiB (50%)', result)
        meminfo.write_text('MemTotal: 16777216 kB\nMemFree: 4194304 kB\nBuffers: 2097152 kB\nCached: 2097152 kB\n')
        self.assertIn('8.00 / 16.00 GiB (50%)', self.fish('__dotfiles_greeting_linux_memory "$argv[2]"', meminfo))
        meminfo.write_text('MemTotal: 16777216 kB\nMemAvailable: 33554432 kB\n')
        self.assertIn('0.00 / 16.00 GiB (0%)', self.fish('__dotfiles_greeting_linux_memory "$argv[2]"', meminfo))
        self.assertEqual(self.fish('__dotfiles_greeting_linux_memory "$argv[2]"', self.tmp / 'missing'), '(unavailable)')

    def test_linux_battery_and_absent_battery(self):
        batteries = self.tmp / 'power'
        batteries.mkdir()
        self.assertEqual(self.fish('__dotfiles_greeting_linux_battery "$argv[2]"', batteries), '(n/a)')
        for device, kind, scope, present, capacity in (
            ('AC', 'Mains', 'System', '1', '100'),
            ('Mouse', 'Battery', 'Device', '1', '55'),
            ('BAT0', 'Battery', 'System', '0', '90'),
            ('BAT1', 'Battery', 'System', '1', '101'),
        ):
            supply = batteries / device
            supply.mkdir()
            for name, data in dict(type=kind, scope=scope, present=present, capacity=capacity).items():
                (supply / name).write_text(data + '\n')
        self.assertEqual(self.fish('__dotfiles_greeting_linux_battery "$argv[2]"', batteries), '(n/a)')
        (batteries / 'BAT1/capacity').write_text('73\n')
        (batteries / 'BAT1/status').write_text('Charging\n')
        self.assertEqual(self.fish('__dotfiles_greeting_linux_battery "$argv[2]"', batteries), '73%')
        self.assertEqual(self.fish('__dotfiles_greeting_linux_battery "$argv[2]" full', batteries), 'Charging (73%)')
        (batteries / 'BAT1/capacity').write_text('0\n')
        self.assertEqual(self.fish('__dotfiles_greeting_linux_battery "$argv[2]"', batteries), '0%')

    def test_mac_internal_battery_only(self):
        self.linux_tools()
        self.tool('pmset', 'echo "External UPS 85%; charging;"')
        self.assertEqual(self.fish('__dotfiles_greeting_macos_battery full'), '(n/a)')
        self.tool('pmset', 'echo " -InternalBattery-0 (id=42) 73%; discharging; 3:11 remaining"')
        self.assertEqual(self.fish('__dotfiles_greeting_macos_battery full'), 'Discharging (73%)')

    def test_wsl_battery_cache_and_desktop(self):
        self.linux_tools()
        self.tool('timeout', 'shift; exec "$@"')
        self.tool('powershell.exe', 'echo "73 Charging"')
        shell = self.bin / 'powershell.exe'
        cache = self.tmp / 'cache/fish/dotfiles-wsl-battery'

        def wait_for_reading(expected):
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                if cache.exists() and cache.read_text().strip() == expected:
                    return
                time.sleep(0.02)
            self.fail(f'background battery refresh did not produce {expected}')

        # A cold full view returns without waiting for Windows.
        self.assertEqual(self.fish('__dotfiles_greeting_wsl_battery full "$argv[2]"', shell), '(n/a)')
        wait_for_reading('73 Charging')
        self.assertEqual(cache.stat().st_mode & 0o777, 0o600)
        self.tool('powershell.exe', 'echo none')
        self.assertEqual(self.fish('__dotfiles_greeting_wsl_battery compact "$argv[2]"', shell), '73%')
        stale = time.time() - 90
        os.utime(cache, (stale, stale))
        self.assertEqual(self.fish('__dotfiles_greeting_wsl_battery full "$argv[2]"', shell), 'Charging (73%)')
        wait_for_reading('none')
        self.assertEqual(self.fish('__dotfiles_greeting_wsl_battery compact "$argv[2]"', shell), '(n/a)')

    def test_wsl_full_reads_new_battery_without_expiring_other_metrics(self):
        self.linux_tools()
        self.env.update(WSL_DISTRO_NAME='Ubuntu', NO_COLOR='1')
        cache = self.tmp / 'cache/fish/dotfiles-wsl-battery'
        cache.parent.mkdir(parents=True)
        cache.write_text('none\n')
        body = """
            function __dotfiles_greeting_linux_battery; echo '(n/a)'; end
            fish_greeting full
        """
        self.assertNotIn('Battery', self.fish(body))
        cache.write_text('73 Charging\n')
        self.assertIn('73%   Charging', self.fish(body))
        self.assertEqual(len((self.tmp / 'ip.calls').read_text().splitlines()), 2)

    def test_battery_visibility_in_both_layouts(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        # A headless laptop can report a battery even on AC with charging paused.
        battery = self.tmp / 'power/BAT0'
        battery.mkdir(parents=True)
        (battery / 'type').write_text('Battery\n')
        (battery / 'capacity').write_text('78\n')
        (battery / 'status').write_text('Not charging\n')
        result = self.fish("""
            set -l root "$argv[2]"
            functions -c __dotfiles_greeting_linux_battery read_battery
            function __dotfiles_greeting_linux_battery --inherit-variable root
                read_battery "$root" "$argv[2]"
            end
            set COLUMNS 80
            fish_greeting compact
            set COLUMNS 32
            fish_greeting compact
            set COLUMNS 80
            fish_greeting full
        """, battery.parent)
        self.assertIn('Battery 78%', result)
        self.assertIn('Bat 78%', result)
        self.assertIn('78%   Not charging', result)
        (self.tmp / 'cache/fish/dotfiles-greeting-metrics-Linux').unlink()
        desktop = self.fish("""
            function __dotfiles_greeting_linux_battery; echo '(n/a)'; end
            fish_greeting compact
            fish_greeting full
        """)
        self.assertNotIn('Battery', desktop)
        self.assertNotIn('(n/a)', desktop)

    def linux_tools(self):
        self.env.pop('WSL_DISTRO_NAME', None)
        self.env.pop('WSL_INTEROP', None)
        self.env['PATH'] = str(self.bin) + os.pathsep + os.environ['PATH']
        self.tool('uname', 'if [ "$1" = -s ]; then printf "Linux\\n"; else printf "Linux fixture\\n"; fi\n')
        self.tool('iw', 'exit 1')
        self.tool('tailscale', 'echo called >> "$XDG_STATE_HOME.tailscale"; exit 1')
        self.tool('hostname', 'printf "fixture-host\\n"\n')
        self.tool('uptime', 'printf "up 1 hour\\n"\n')
        self.tool('date', 'printf "1700000000\\n"\n')
        self.tool('stat', '[ "$1" = -c ] && [ "$2" = %Y ] || exit 98\nprintf "1700000000\\n"\n')
        self.tool('df', 'printf "Filesystem 1024-blocks Used Available Capacity Mounted on\\nfixture 10485760 5242880 5242880 50%% /\\n"\n')
        self.env['DOTFILES_TEST_IP_LOG'] = str(self.tmp / 'ip.calls')
        self.tool('ip', 'printf "call\\n" >> "$DOTFILES_TEST_IP_LOG"\ncase "$*" in\n*route*) printf "default via 192.0.2.1 dev eth0\\n" ;;\n*addr*) printf "2: eth0 inet 192.0.2.10/24 scope global eth0\\n" ;;\nesac\n')
        self.env['DOTFILES_TEST_FORBIDDEN_LOG'] = str(self.tmp / 'forbidden.calls')
        for name in ('sysctl', 'vm_stat', 'diskutil', 'plutil', 'pmset', 'ipconfig', 'route'):
            self.tool(name, 'printf "forbidden\\n" >> "$DOTFILES_TEST_FORBIDDEN_LOG"\nexit 99\n')

    def test_compact_startup_skips_network_and_fits_panes(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        for width in (100, 34, 12):
            with self.subTest(width=width):
                result = self.fish(f'set COLUMNS {width}; fish_greeting')
                lines = result.strip().splitlines()
                self.assertTrue(1 <= len(lines) <= 2)
                self.assertTrue(all(len(line) < width for line in lines))
                self.assertNotIn('\x1b', result)
                self.assertNotIn('(n/a)', result)
                if width >= 34:
                    self.assertIn('Disk 50%', result)
                if width == 100:
                    self.assertIn('5.0/10.0 GiB', result)
                else:
                    self.assertNotIn('GiB', result)
        self.assertFalse((self.tmp / 'ip.calls').exists())
        self.assertFalse((self.tmp / 'forbidden.calls').exists())
        self.assertFalse(list((self.tmp / 'cache/fish').glob('dotfiles-greeting*')))
        self.assertFalse((self.tmp / 'state.tailscale').exists())

    def test_missing_metrics_and_color_do_not_break_layout(self):
        self.linux_tools()
        self.env.pop('NO_COLOR', None)
        self.tool('df', 'exit 1')
        result = self.fish("""
            function __dotfiles_greeting_linux_memory; echo '(unavailable)'; end
            function __dotfiles_greeting_linux_battery; echo '(n/a)'; end
            set COLUMNS 12
            fish_greeting | string length -V
        """)
        self.assertTrue(all(int(width) < 12 for width in result.splitlines()))
        self.assertNotIn('unavailable', self.fish('fish_greeting'))

    def test_quiet_mode_and_explicit_override(self):
        self.linux_tools()
        self.env['DOTFILES_GREETING'] = 'off'
        self.assertEqual(self.fish('fish_greeting'), '')
        self.assertFalse((self.tmp / 'ip.calls').exists())
        self.assertIn('fixture-host', self.fish('fish_greeting full'))

    def test_mac_compact_uses_one_vm_snapshot_and_skips_network_and_diskutil(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        self.tool('uname', 'echo Darwin')
        self.tool('sysctl', 'case "$2" in hw.memsize) echo 17179869184;; esac')
        self.tool('vm_stat', """echo sample >> "$XDG_STATE_HOME.samples"
            echo 'Mach Virtual Memory Statistics: (page size of 16384 bytes)'
            echo 'Pages free: 262144.'
            echo 'Pages speculative: 65536.'
            echo 'File-backed pages: 196608.'""")
        self.tool('pmset', 'echo " -InternalBattery-0 (id=42) 85%; charging;"')
        result = self.fish('set COLUMNS 100; fish_greeting')
        self.assertIn('macOS', result)
        self.assertIn('RAM 50%  8.0/16.0 GiB', result)
        self.assertIn('Battery 85%', result)
        self.assertEqual((self.tmp / 'state.samples').read_text(), 'sample\n')
        self.assertFalse((self.tmp / 'forbidden.calls').exists())

    def test_linux_greeting_avoids_mac_commands_and_reuses_private_cache(self):
        self.linux_tools()
        first = self.fish('fish_greeting full')
        self.assertIn('fixture-host', first)
        self.assertIn('192.0.2.10  ·  eth0', first)
        self.assertNotIn('Tailscale', first)
        self.assertIn('5.0 / 10.0', first)
        self.assertEqual(len((self.tmp / 'ip.calls').read_text().splitlines()), 2)
        second = self.fish('fish_greeting full')
        self.assertEqual(first, second)
        self.assertEqual(len((self.tmp / 'ip.calls').read_text().splitlines()), 2)
        self.assertFalse((self.tmp / 'forbidden.calls').exists())
        self.assertTrue((self.tmp / 'cache/fish/dotfiles-greeting-metrics-Linux').is_file())
        self.assertEqual((self.tmp / 'cache/fish/dotfiles-greeting-metrics-Linux').stat().st_mode & 0o777, 0o600)

    def test_full_redraws_cached_metrics_at_current_width_and_color(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        wide = self.fish('set COLUMNS 90; fish_greeting full')
        self.assertIn('━━━━━━······', wide)
        self.assertIn('50%   5.0 / 10.0 GiB', wide)
        self.assertNotIn('\x1b', wide)
        self.assertNotIn('(n/a)', wide)
        for width in (50, 32, 20, 13):
            with self.subTest(width=width):
                narrow = self.fish(f'set COLUMNS {width}; fish_greeting full')
                self.assertNotIn('━', narrow)
                self.assertIn('50%', narrow)
                self.assertIn('192.0.2.10', narrow)
                self.assertTrue(all(len(line) < width for line in narrow.splitlines()))
        self.assertEqual(len((self.tmp / 'ip.calls').read_text().splitlines()), 2)
        cache = (self.tmp / 'cache/fish/dotfiles-greeting-metrics-Linux').read_text()
        self.assertNotIn('━', cache)
        self.assertNotIn('\x1b', cache)

    def test_full_meter_extremes_and_optional_battery(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        result = self.fish(r"""
            function __dotfiles_greeting_linux_memory; echo '0 / 8 GiB (0%)'; end
            function __dotfiles_greeting_disk; echo '10 / 10 GiB (100%)'; end
            function __dotfiles_greeting_linux_battery; echo '75%'; end
            set COLUMNS 90
            fish_greeting full
        """)
        self.assertIn('Memory     ············    0%', result)
        self.assertIn('Disk       ━━━━━━━━━━━━  100%', result)
        self.assertIn('Battery    ━━━━━━━━━···   75%', result)

    def test_readonly_cache_and_unknown_platform_degrade_gracefully(self):
        self.linux_tools()
        blocked = self.tmp / 'not-a-directory'
        blocked.write_text('fixture')
        self.env['XDG_CACHE_HOME'] = str(blocked)
        self.assertIn('fixture-host', self.fish('fish_greeting full'))
        self.tool('uname', 'echo OtherOS')
        other = self.fish('fish_greeting full')
        self.assertIn('OtherOS', other)
        self.assertNotIn('(unavailable)', other)
        self.assertFalse((self.tmp / 'forbidden.calls').exists())

    def test_only_wsl_network_helpers_skip_windows_drives_and_ethernet_wifi(self):
        self.linux_tools()
        self.tool('iw', 'echo "  SSID: Home Wi-Fi"')
        body = """
            set -px PATH '/mnt/c/Program Files/bin' /mnt/D/Tools /mnt/data/bin
            set original "$PATH"
            function __dotfiles_greeting_tailscale
                /bin/sh -c 'echo "$PATH"'
            end
            function __dotfiles_greeting_macos_network; echo en0; end
            __dotfiles_greeting_network_rows "$argv[2]"
            test "$original" = "$PATH"
        """
        native = self.fish(body, 'Linux')
        self.assertIn('Home Wi-Fi', native)
        self.assertIn('/mnt/c/Program Files/bin', native)
        self.env['WSL_INTEROP'] = '/run/WSL/test'
        wsl = self.fish(body, 'Linux')
        self.assertIn('192.0.2.10  ·  eth0', wsl)
        self.assertNotIn('Home Wi-Fi', wsl)
        self.assertNotIn('/mnt/c/', wsl)
        self.assertNotIn('/mnt/D/', wsl)
        self.assertIn('/mnt/data/bin', wsl)
        self.assertIn('/mnt/c/Program Files/bin', self.fish(body, 'Darwin'))

    @unittest.skipUnless(shutil.which('jq'), 'Tailscale output requires jq')
    def test_full_network_uses_only_local_tailscale_node_and_caches_it(self):
        self.linux_tools()
        self.env['NO_COLOR'] = '1'
        self.tool('tailscale', """
            echo "$*" >> "$XDG_STATE_HOME.tailscale"
            echo '{"BackendState":"Running","Self":{"Online":true,
                   "DNSName":"laptop.example.ts.net.","TailscaleIPs":["fd7a::1","100.64.1.2"]},
                   "Peer":{"other":{"TailscaleIPs":["100.64.1.3"]}}}'
        """)
        self.tool('iw', 'echo "  SSID: Home Office"')
        wide = self.fish('set COLUMNS 90; fish_greeting full')
        self.assertIn('Network    192.0.2.10  ·  eth0  ·  Home Office', wide)
        self.assertIn('Tailscale  100.64.1.2  ·  laptop', wide)
        for hidden in ('100.64.1.3', 'fd7a', 'example.ts.net'):
            self.assertNotIn(hidden, wide)
        narrow = self.fish('set COLUMNS 32; fish_greeting full')
        for item in ('192.0.2.10', '100.64.1.2', 'Home Office', 'laptop'):
            self.assertIn(item, narrow)
        self.assertTrue(all(len(line) < 32 for line in narrow.splitlines()))
        self.assertEqual((self.tmp / 'state.tailscale').read_text().splitlines(),
                         ['status --json --peers=false'])

    @unittest.skipUnless(shutil.which('jq'), 'Tailscale output requires jq')
    def test_tailscale_omits_offline_ipv6_only_and_invalid_status(self):
        self.linux_tools()
        for reply in (
            '{"BackendState":"Stopped","Self":{"Online":true,"TailscaleIPs":["100.64.1.2"]}}',
            '{"BackendState":"Running","Self":{"Online":false,"TailscaleIPs":["100.64.1.2"]}}',
            '{"BackendState":"Running","Self":{"Online":true,"TailscaleIPs":["fd7a::1"]}}',
            'invalid',
        ):
            self.tool('tailscale', f"echo '{reply}'")
            self.assertEqual(self.fish('__dotfiles_greeting_tailscale; true'), '')

    def test_mac_network_hides_redacted_ssid_and_preserves_visible_names(self):
        self.linux_tools()
        self.tool('route', '[ "$*" = "-n get default" ] && echo "interface: en0"')
        for ssid in ('<redacted>', 'Cafe Wi-Fi'):
            self.tool('ipconfig', f"""
                case "$1" in
                    getifaddr) echo "192.0.2.20" ;;
                    getsummary) echo "  SSID : {ssid}" ;;
                esac
            """)
            expected = '192.0.2.20  ·  en0'
            if ssid != '<redacted>':
                expected += '  ·  ' + ssid
            self.assertEqual(self.fish('__dotfiles_greeting_macos_network'), expected)

    def test_linux_network_handles_no_route_and_missing_ip_tool(self):
        self.linux_tools()
        self.tool('ip', 'exit 0\n')
        self.assertEqual(self.fish('__dotfiles_greeting_linux_network'), '(offline)')
        (self.bin / 'ip').unlink()
        self.env['PATH'] = str(self.bin)
        self.assertEqual(self.fish('__dotfiles_greeting_linux_network'), '(unavailable)')

    def test_macos_dispatch_retains_macos_metrics(self):
        self.linux_tools()
        body = '''
function __dotfiles_greeting_macos_memory; printf 'mac-memory'; end
function __dotfiles_greeting_macos_disk; printf 'mac-disk'; end
function __dotfiles_greeting_macos_network; printf 'mac-network'; end
function __dotfiles_greeting_macos_battery; printf 'mac-battery'; end
function uname; echo Darwin; end
function __dotfiles_greeting_uptime; echo '1 hour'; end
fish_greeting full
'''
        result = self.fish(body)
        for value in ('mac-memory', 'mac-disk', 'mac-network', 'mac-battery'):
            self.assertIn(value, result)
        self.assertFalse((self.tmp / 'forbidden.calls').exists())


class ClipboardTests(RuntimeFixture):
    def clipboard(self, system, available, *, wayland='', display='', failure=0):
        self.env.update(PATH=str(self.bin), WAYLAND_DISPLAY=wayland, DISPLAY=display,
                        DOTFILES_TEST_BACKEND=str(self.tmp / 'backend'), DOTFILES_TEST_ARGS=str(self.tmp / 'args'))
        self.tool('uname', 'printf "%s\\n" ' + system + '\n')
        for name in available:
            self.tool(name, 'printf "%s\\n" "${0##*/}" > "$DOTFILES_TEST_BACKEND"\nprintf "%s\\n" "$@" > "$DOTFILES_TEST_ARGS"\n/bin/cat\nexit ' + str(failure) + '\n')
        return subprocess.run([str(CLIPBOARD)], env=self.env, input='fixture clipboard\nβeta\n',
                              text=True, capture_output=True, timeout=10)

    def test_mac_wayland_and_x11_selection_preserves_input(self):
        cases = [
            ('Darwin', ['pbcopy', 'wl-copy'], '', '', 'pbcopy', []),
            ('Linux', ['pbcopy', 'wl-copy', 'xclip'], 'wayland-0', ':0', 'wl-copy', []),
            ('Linux', ['pbcopy', 'xclip'], '', ':0', 'xclip', ['-in', '-selection', 'clipboard']),
            ('Linux', ['xsel'], '', ':0', 'xsel', ['--clipboard', '--input']),
        ]
        for system, tools, wayland, display, expected, args in cases:
            with self.subTest(system=system, backend=expected):
                for old in self.bin.iterdir():
                    old.unlink()
                result = self.clipboard(system, tools, wayland=wayland, display=display)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout, 'fixture clipboard\nβeta\n')
                self.assertEqual((self.tmp / 'backend').read_text().strip(), expected)
                self.assertEqual((self.tmp / 'args').read_text().split(), args)

    def test_headless_session_is_reported_and_backend_errors_propagate(self):
        result = self.clipboard('Linux', ['xclip'])
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, '')
        self.assertIn('Text remains in the tmux buffer', result.stderr)
        self.assertFalse((self.tmp / 'backend').exists())
        result = self.clipboard('Linux', ['wl-copy'], wayland='wayland-0', failure=7)
        self.assertEqual(result.returncode, 7)

    def test_neovim_native_provider_without_plugins_or_desktop(self):
        self.env['DOTFILES_TEST_LUA'] = str(ROOT / 'tests/test_runtime_clipboard.lua')
        check = "lua local ok, err = pcall(dofile, vim.env.DOTFILES_TEST_LUA); if not ok then io.stderr:write(tostring(err)); vim.cmd('cquit 1') end"
        result = subprocess.run(['nvim', '--headless', '-u', 'NONE', '-i', 'NONE', '-n', '--noplugin',
                                 '-c', check, '-c', 'qa!'], env=self.env, capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_tmux_config_loads_on_a_private_server(self):
        socket = str(self.tmp / 'tmux.sock')
        prefix = ['tmux', '-S', socket]
        config = str(ROOT / 'packages/tmux/.tmux.conf')
        try:
            result = subprocess.run(prefix + ['-f', config, 'new-session', '-d', '-s', 'fixture', '/bin/sleep 30'],
                                    env=self.env, capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            result = subprocess.run(prefix + ['source-file', config], env=self.env, capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            for table, key in [('copy-mode-vi', 'y'), ('root', 'C-y')]:
                result = subprocess.run(prefix + ['list-keys', '-T', table, key],
                                        env=self.env, capture_output=True, text=True, timeout=10)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn('dotfiles-clipboard', result.stdout)
        finally:
            subprocess.run(prefix + ['kill-server'], env=self.env, capture_output=True, timeout=10)


class NeovimCompatibilityTests(RuntimeFixture):
    def test_yank_highlight_and_treesitter_capture_lists(self):
        self.run_lua('test_runtime_nvim_compat.lua')

    def test_editor_startup_without_plugin_downloads(self):
        self.run_lua('test_runtime_nvim_init.lua')

    def run_lua(self, name):
        self.env['XDG_CONFIG_HOME'] = str(self.tmp / 'config')
        script = ROOT / 'tests' / name
        result = subprocess.run(['nvim', '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                                 '-l', str(script)], env=self.env, capture_output=True,
                                text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, '')


class VimFormattingTests(RuntimeFixture):
    def vim_home(self):
        home = self.tmp / 'home'
        home.mkdir()
        for name in ('.vim', '.vimrc', '.vimrc_mac', '.vimrc_linux'):
            (home / name).symlink_to(ROOT / 'packages/vim' / name)
        self.env['HOME'] = str(home)
        return home

    def test_clean_home_starts_without_plugins_and_browses_files(self):
        home = self.vim_home()
        nested = self.tmp / 'nested'
        nested.mkdir()
        note = nested / 'note.txt'
        note.write_text('fixture\n')
        self.env.update(DOTFILES_TEST_FILE=str(note),
                        DOTFILES_TEST_ERROR_LOG=str(self.tmp / 'vim.errors'))
        for name in ('.vimrc', '.vimrc_mac', '.vimrc_linux'):
            with self.subTest(config=name):
                result = subprocess.run(['vim', '-N', '-u', str(home / name), '-i', 'NONE', '-n', '-es',
                                         '-S', str(ROOT / 'tests/test_vim_startup.vim')],
                                        env=self.env, text=True, capture_output=True, timeout=15)
                errors = self.tmp / 'vim.errors'
                self.assertEqual(result.returncode, 0, result.stderr + (errors.read_text() if errors.exists() else ''))

    def test_formatter_uses_path_preserves_buffers_and_reloads_cleanly(self):
        self.vim_home()
        self.env.update(PATH=str(self.bin) + os.pathsep + os.environ['PATH'],
                        DOTFILES_TEST_FILE=str(self.tmp / "file with spaces'quote.cpp"),
                        DOTFILES_FORMAT_ARGS=str(self.tmp / 'format.args'),
                        DOTFILES_FORMAT_INPUT=str(self.tmp / 'format.input'),
                        DOTFILES_FORMAT_CALLS=str(self.tmp / 'format.calls'),
                        DOTFILES_TEST_ERROR_LOG=str(self.tmp / 'vim.errors'),
                        DOTFILES_TEST_EMPTY_BIN=str(self.tmp / 'empty-bin'))
        (self.tmp / 'empty-bin').mkdir()
        self.tool('clang-format', '''printf '%s\\n' "$@" > "$DOTFILES_FORMAT_ARGS"
printf 'call\\n' >> "$DOTFILES_FORMAT_CALLS"
/bin/cat > "$DOTFILES_FORMAT_INPUT"
case "$DOTFILES_FORMAT_MODE" in
  fail) printf 'not formatted\\n'; exit 1 ;;
  empty) exit 0 ;;
  shrink) printf 'int main() {}\\n' ;;
  *) printf 'int main() {\\n  return 0;\\n}\\n' ;;
esac
''')
        result = subprocess.run(['vim', '-Nu', 'NONE', '-i', 'NONE', '-n', '-es', '-S', str(ROOT / 'tests/test_runtime_format.vim')],
                                env=self.env, text=True, capture_output=True, timeout=15)
        errors = self.tmp / 'vim.errors'
        self.assertEqual(result.returncode, 0, result.stderr + (errors.read_text() if errors.exists() else ''))


if __name__ == '__main__':
    unittest.main()
