package com.blackpirateapps.musii;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

final class YouTubeMusicSession {
    static final String ORIGIN = "https://music.youtube.com";
    private static final String SID = "SAPISID=";
    private static final String SECURE_SID = "__Secure-3PAPISID=";

    private final String cookie;
    private final String sid;

    private YouTubeMusicSession(String cookie, String sid) {
        this.cookie = cookie;
        this.sid = sid;
    }

    static YouTubeMusicSession fromCookie(String cookie) {
        if (cookie == null || cookie.indexOf('\r') >= 0 || cookie.indexOf('\n') >= 0) {
            return null;
        }
        String sid = null;
        for (String part : cookie.split(";")) {
            String entry = part.trim();
            if (entry.startsWith(SID) && entry.length() > SID.length()) {
                return new YouTubeMusicSession(cookie, entry.substring(SID.length()));
            }
            if (entry.startsWith(SECURE_SID)) sid = entry.substring(SECURE_SID.length());
        }
        return sid == null || sid.isEmpty() ? null : new YouTubeMusicSession(cookie, sid);
    }

    void authorize(Map<String, List<String>> headers) {
        long time = TimeUnit.MILLISECONDS.toSeconds(System.currentTimeMillis());
        byte[] digest;
        try {
            // YouTube's web session protocol uses SHA-1 over the timestamp, SID and origin.
            digest = MessageDigest.getInstance("SHA-1").digest(
                (time + " " + sid + " " + ORIGIN).getBytes(StandardCharsets.UTF_8)
            );
        } catch (NoSuchAlgorithmException error) {
            throw new IllegalStateException("SHA-1 is unavailable", error);
        }
        StringBuilder hash = new StringBuilder(digest.length * 2);
        for (byte part : digest) {
            hash.append(Character.forDigit((part & 0xff) >>> 4, 16));
            hash.append(Character.forDigit(part & 0xf, 16));
        }
        headers.put("Cookie", List.of(cookie));
        headers.put("Authorization", List.of("SAPISIDHASH " + time + "_" + hash));
        headers.put("X-Origin", List.of(ORIGIN));
        headers.put("X-Goog-AuthUser", List.of("0"));
        headers.put("X-Goog-Api-Format-Version", List.of("1"));
    }

    static final class Rejected extends RuntimeException {
        private static final long serialVersionUID = 1L;
    }
}
