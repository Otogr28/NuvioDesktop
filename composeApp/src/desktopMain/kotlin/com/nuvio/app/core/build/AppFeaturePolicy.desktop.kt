package com.nuvio.app.core.build

actual object AppFeaturePolicy {
    actual val pluginsEnabled: Boolean = true
    actual val downloadsEnabled: Boolean = true
    actual val notificationsEnabled: Boolean = false
    actual val supportersContributorsPageEnabled: Boolean = true
    actual val accountDeletionEnabled: Boolean = false
    actual val personalMediaAddonCopyEnabled: Boolean = false
    // NO-P2P FORK: hides every P2P entry point (settings toggle, stream badges,
    // autoplay candidates) and makes P2pSettingsRepository.isVisible false, so
    // the player never reaches P2pStreamingEngine.startStream.
    actual val p2pEnabled: Boolean = false
    // NO-P2P FORK: upstream ships a native mpv bridge only for macOS/Windows
    // (src/desktopMain/native/{macos,windows}); on Linux there is no
    // libplayer_bridge.so to load, so the in-app player can never start.
    // ExternalPlayerPlatform.desktop.kt is fully implemented and hands the
    // stream to xdg-open, so enable it or Linux cannot play anything at all.
    actual val externalPlayerSupported: Boolean = true
    actual val trailerPlaybackMode: TrailerPlaybackMode = TrailerPlaybackMode.EXTERNAL
    actual val heroTrailerPlaybackSupported: Boolean = false
    actual val inAppUpdaterEnabled: Boolean = true
    actual val imdbRatingLogoEnabled: Boolean = true
    actual val mediaPlaybackForegroundServiceEnabled: Boolean = false
}
