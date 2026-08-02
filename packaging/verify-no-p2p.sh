#!/usr/bin/env bash
# Assert that the de-torrent patches still hold after a rebase onto a new
# upstream tag. A silent failure here would mean shipping a build that can join
# a BitTorrent swarm, so every check is fatal.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

policy="composeApp/src/desktopMain/kotlin/com/nuvio/app/core/build/AppFeaturePolicy.desktop.kt"
engine="composeApp/src/desktopMain/kotlin/com/nuvio/app/features/p2p/P2pStreamingEngine.desktop.kt"
manifest="packaging/p2p-manifest.sha256"

fail=0
ok()   { printf '  \033[32mok\033[0m   %s\n' "$1"; }
bad()  { printf '  \033[31mFAIL\033[0m %s\n' "$1"; fail=1; }
warn() { printf '  \033[33mwarn\033[0m %s\n' "$1"; }

echo "verifying no-p2p invariants"

# 1. Build-time feature flag off.
if grep -qE '^\s*actual val p2pEnabled: Boolean = false' "$policy"; then
    ok "p2pEnabled = false"
else
    bad "p2pEnabled is not false in $policy"
fi

# 2. External player still on (Linux has no native bridge; without this the
#    build cannot play anything).
if grep -qE '^\s*actual val externalPlayerSupported: Boolean = true' "$policy"; then
    ok "externalPlayerSupported = true"
else
    bad "externalPlayerSupported is not true in $policy"
fi

# 3. Both engine guards present.
for guard in 'P2P streaming is disabled in this build' 'TorrServer is not available in this build'; do
    if grep -qF "$guard" "$engine"; then
        ok "guard present: $guard"
    else
        bad "missing engine guard: $guard"
    fi
done

# 4. Each guard must be the first statement of its function. Textual position is
#    not enough: resolveBinaryFile() is declared after the ProcessBuilder call
#    site but runs before it, so what matters is that the throw executes before
#    anything else in the body. Allow comments and blank lines in between.
guard_is_first() {
    local signature="$1" message="$2" label="$3" start body
    start=$(grep -nF "$signature" "$engine" | head -1 | cut -d: -f1)
    if [[ -z "$start" ]]; then
        bad "$label: signature not found (upstream renamed it?)"
        return
    fi
    body=$(tail -n +$((start + 1)) "$engine" \
        | grep -vE '^\s*(//|\*|/\*|$)' | head -1)
    if [[ "$body" == *"throw"* && "$body" == *"$message"* ]]; then
        ok "$label throws first (line $start)"
    else
        bad "$label does not throw first, got: ${body:-<empty>}"
    fi
}
guard_is_first 'actual suspend fun startStream(' \
    'P2P streaming is disabled in this build' 'startStream'
guard_is_first 'private fun resolveBinaryFile(): File {' \
    'TorrServer is not available in this build' 'resolveBinaryFile'

# 5. Upstream may add new P2P code we have not reviewed. Track the shape of the
#    p2p surface and force a human look when it changes.
current=$(find composeApp/src -path '*features/p2p/*' -name '*.kt' -print0 2>/dev/null \
    | sort -z | xargs -0 sha256sum 2>/dev/null | sha256sum | cut -d' ' -f1)
if [[ -f "$manifest" ]]; then
    recorded=$(cut -d' ' -f1 <"$manifest")
    if [[ "$current" == "$recorded" ]]; then
        ok "p2p sources unchanged since last review"
    else
        warn "p2p sources changed upstream - review before trusting this build"
        warn "  recorded $recorded"
        warn "  current  $current"
        warn "  after reviewing: echo '$current' > $manifest"
        fail=1
    fi
else
    warn "no manifest yet, recording current p2p source state"
    echo "$current" >"$manifest"
fi

# 6. Nothing outside the p2p package should spawn a torrent daemon.
stray=$(grep -rln 'TorrServer' --include='*.kt' composeApp/src 2>/dev/null \
    | grep -v 'features/p2p/' || true)
if [[ -z "$stray" ]]; then
    ok "no TorrServer references outside features/p2p"
else
    bad "TorrServer referenced outside features/p2p:"
    printf '       %s\n' $stray
fi

if [[ "$fail" -eq 0 ]]; then
    printf '\n\033[32mall invariants hold\033[0m\n'
else
    printf '\n\033[31mverification failed - do not install this build\033[0m\n'
fi
exit "$fail"
