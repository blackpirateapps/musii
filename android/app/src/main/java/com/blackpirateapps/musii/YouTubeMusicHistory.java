package com.blackpirateapps.musii;

import com.grack.nanojson.JsonObject;
import org.schabi.newpipe.extractor.services.youtube.YoutubeParsingHelper;

import java.io.IOException;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

final class YouTubeMusicHistory {
    private static final Pattern NONCE = Pattern.compile("[A-Za-z0-9_-]{16}");
    private static final Pattern TIMES = Pattern.compile(
        "\\d{1,10}(?:\\.\\d{1,3})?(?:,\\d{1,10}(?:\\.\\d{1,3})?){0,19}"
    );
    private static final Pattern EXPERIMENTS = Pattern.compile(
        "(?:^|&)(fexp=[0-9]+(?:(?:,|%2[Cc])[0-9]+)*)(?:&|$)"
    );

    static boolean validNonce(String nonce) {
        return nonce != null && NONCE.matcher(nonce).matches();
    }

    static Map<String, String> trackingUrls(JsonObject player) {
        JsonObject tracking = player.getObject("playbackTracking");
        String streamUrl = player.getObject("streamingData").getString("serverAbrStreamingUrl", "");
        var match = EXPERIMENTS.matcher(streamUrl.replaceFirst("^[^?]*\\?", ""));
        String experiments = match.find() ? match.group(1) : null;
        Map<String, String> urls = new HashMap<>();
        addTrackingUrl(urls, tracking, "playback", "videostatsPlaybackUrl", experiments);
        addTrackingUrl(urls, tracking, "watchtime", "videostatsWatchtimeUrl", experiments);
        addTrackingUrl(urls, tracking, "atr", "atrUrl", experiments);
        return urls;
    }

    private static void addTrackingUrl(Map<String, String> urls, JsonObject tracking, String kind,
                                       String key, String experiments) {
        String url = tracking.getObject(key).getString("baseUrl", null);
        URI uri = trackingUri(url, kind);
        if (uri == null) return;
        String query = uri.getRawQuery();
        if (experiments != null && (query == null || !EXPERIMENTS.matcher(query).find())) {
            url += (query == null || query.isEmpty() ? "?" : "&") + experiments;
        }
        urls.put(kind, url);
    }

    private static URI trackingUri(String url, String kind) {
        if (url == null || kind == null || !List.of("playback", "watchtime", "atr").contains(kind)) {
            return null;
        }
        try {
            URI uri = URI.create(url);
            if (!"https".equals(uri.getScheme())
                    || !("s.youtube.com".equals(uri.getRawAuthority())
                        || "music.youtube.com".equals(uri.getRawAuthority()))
                    || !("/api/stats/" + kind).equals(uri.getRawPath())
                    || uri.getRawFragment() != null) {
                return null;
            }
            return uri;
        } catch (IllegalArgumentException ignored) {
            return null;
        }
    }

    static Map<String, Object> report(String url, String kind, String nonce,
                                      String start, String end, YouTubeMusicSession session)
            throws IOException {
        URI uri = trackingUri(url, kind);
        if (uri == null || !validNonce(nonce)) {
            throw new IllegalArgumentException("Invalid YouTube Music tracking request");
        }
        boolean watchtime = kind.equals("watchtime");
        if (watchtime && (start == null || end == null
                || !TIMES.matcher(start).matches() || !TIMES.matcher(end).matches()
                || start.split(",").length != end.split(",").length)) {
            throw new IllegalArgumentException("Invalid YouTube Music watch time");
        }
        boolean atr = kind.equals("atr");
        String query = uri.getRawQuery();
        String address = YouTubeMusicSession.ORIGIN + uri.getRawPath() + "?"
            + (query == null || query.isEmpty() ? "" : query + "&") + "cpn=" + nonce;
        if (!atr) address += "&ver=2&c=WEB_REMIX";
        if (watchtime) address += "&st=" + start + "&et=" + end;

        Map<String, List<String>> headers = YoutubeParsingHelper.getYoutubeMusicHeaders();
        session.authorize(headers);
        String now = Long.toString(System.currentTimeMillis());
        headers.put("X-Goog-Event-Time", List.of(now));
        headers.put("X-Goog-Request-Time", List.of(now));

        // The player can return s.youtube.com URLs. Send credentials only to the Music origin.
        HttpURLConnection connection = (HttpURLConnection) URI.create(address).toURL().openConnection();
        try {
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(8000);
            connection.setReadTimeout(10000);
            connection.setRequestMethod(atr ? "POST" : "GET");
            headers.forEach((name, values) ->
                values.forEach(value -> connection.addRequestProperty(name, value))
            );
            if (atr) {
                connection.setRequestProperty("Content-Type", "application/json");
                connection.setDoOutput(true);
                connection.setFixedLengthStreamingMode(0);
                try (OutputStream output = connection.getOutputStream()) {
                    output.flush();
                }
            }
            int status = connection.getResponseCode();
            if (status == 401) throw new YouTubeMusicSession.Rejected();
            if (status < 200 || status >= 300) throw new IOException("YouTube Music tracking failed");
            return Map.of();
        } finally {
            connection.disconnect();
        }
    }
}
