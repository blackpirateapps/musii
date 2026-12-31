package com.blackpirateapps.musii;

import android.util.Base64;

import com.grack.nanojson.JsonArray;
import com.grack.nanojson.JsonObject;
import com.grack.nanojson.JsonParser;
import com.grack.nanojson.JsonParserException;
import com.grack.nanojson.JsonWriter;
import org.schabi.newpipe.extractor.InfoItem;
import org.schabi.newpipe.extractor.ListExtractor.InfoItemsPage;
import org.schabi.newpipe.extractor.NewPipe;
import org.schabi.newpipe.extractor.Page;
import org.schabi.newpipe.extractor.ServiceList;
import org.schabi.newpipe.extractor.exceptions.ContentNotAvailableException;
import org.schabi.newpipe.extractor.exceptions.ExtractionException;
import org.schabi.newpipe.extractor.exceptions.ParsingException;
import org.schabi.newpipe.extractor.localization.ContentCountry;
import org.schabi.newpipe.extractor.search.SearchExtractor;
import org.schabi.newpipe.extractor.channel.ChannelInfoItem;
import org.schabi.newpipe.extractor.playlist.PlaylistInfoItem;
import org.schabi.newpipe.extractor.services.youtube.YoutubeParsingHelper;
import org.schabi.newpipe.extractor.services.youtube.linkHandler.YoutubeSearchQueryHandlerFactory;

import java.io.IOException;
import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.TimeUnit;
import java.util.regex.Pattern;

final class YouTubeMusicCatalog {
    private static final Pattern VIDEO_ID = Pattern.compile("[A-Za-z0-9_-]{11}");
    private static final Pattern BROWSE_ID = Pattern.compile("(?:UC|VL|MPRE)[A-Za-z0-9_-]{2,180}");
    private static final Pattern MIX_ID = Pattern.compile("RD[A-Za-z0-9_-]{0,178}");
    private static final String SONG_SEARCH_PARAMS = "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D";
    private static final Pattern MOOD_PARAMS = Pattern.compile("[A-Za-z0-9_+/%=-]{1,512}");
    private static final Pattern CHART_COUNTRY =
        Pattern.compile("explore_charts_country_menu_[0-9]+([A-Z]{2}) ");

    Map<String, Object> searchSongs(String query, String nextPage, boolean importEligibleOnly)
            throws IOException, ExtractionException {
        if (query.trim().isEmpty()) return Collections.singletonMap("tracks", List.of());
        JsonObject response = request("search", nextPage == null ? "query" : null,
            query, nextPage, nextPage == null ? SONG_SEARCH_PARAMS : null, null);
        List<Map<?, ?>> tracks = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (Map<String, Object> shelf : readShelves(response)) {
            for (Object value : (List<?>) shelf.get("tracks")) {
                if (value instanceof Map<?, ?> track
                        && (!importEligibleOnly || Boolean.TRUE.equals(track.get("importEligible")))
                        && seen.add((String) track.get("videoId"))) {
                    tracks.add(track);
                }
            }
        }
        Map<String, Object> result = new HashMap<>();
        result.put("tracks", tracks);
        String next = continuation(response);
        if (!next.isEmpty()) result.put("nextPage", next);
        return result;
    }

    Map<String, Object> search(String query, String kind, String nextPage)
            throws IOException, ExtractionException {
        if (query.trim().isEmpty()) {
            return Collections.singletonMap("tracks", Collections.emptyList());
        }

        String filter = switch (kind) {
            case "albums" -> YoutubeSearchQueryHandlerFactory.MUSIC_ALBUMS;
            case "artists" -> YoutubeSearchQueryHandlerFactory.MUSIC_ARTISTS;
            case "playlists" -> YoutubeSearchQueryHandlerFactory.MUSIC_PLAYLISTS;
            default -> throw new IllegalArgumentException("Invalid music filter");
        };
        SearchExtractor search = ServiceList.YouTube.getSearchExtractor(
            query, Collections.singletonList(filter), ""
        );
        search.forceContentCountry(new ContentCountry(country()));
        InfoItemsPage<InfoItem> page;
        if (nextPage == null) {
            search.fetchPage();
            page = search.getInitialPage();
        } else {
            URI uri = URI.create(nextPage);
            if (!"https".equals(uri.getScheme()) || !"music.youtube.com".equals(uri.getAuthority())
                    || !"/youtubei/v1/search".equals(uri.getPath())) {
                throw new IllegalArgumentException("Invalid search continuation");
            }
            page = search.getPage(new Page(nextPage));
        }

        List<Map<String, Object>> collections = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (InfoItem item : page.getItems()) {
            Map<String, Object> collection = searchCollection(item, kind);
            if (collection != null && seen.add((String) collection.get("browseId"))) {
                collections.add(collection);
            }
        }

        Map<String, Object> result = new HashMap<>();
        result.put("collections", collections);
        if (page.hasNextPage()) result.put("nextPage", page.getNextPage().getUrl());
        return result;
    }

    private Map<String, Object> searchCollection(InfoItem item, String kind) {
        URI uri = URI.create(item.getUrl());
        String id;
        String subtitle = null;
        if (item instanceof ChannelInfoItem && "artists".equals(kind)) {
            String path = uri.getPath();
            id = path == null ? "" : path.substring(path.lastIndexOf('/') + 1);
        } else if (item instanceof PlaylistInfoItem playlist) {
            String query = uri.getQuery();
            if (query == null || !query.startsWith("list=")) return null;
            id = "VL" + query.substring(5);
            subtitle = playlist.getUploaderName();
        } else {
            return null;
        }
        return collection(kind, id, item.getName(), subtitle,
            YouTubeMusicResolver.artworkUrl(item.getThumbnails()));
    }

    Map<String, Object> getHome(String feed, String region, String nextPage)
            throws IOException, ExtractionException {
        String id = switch (feed) {
            case "charts" -> "FEmusic_charts";
            case "explore" -> "FEmusic_explore";
            case "home" -> "FEmusic_home";
            default -> throw new IllegalArgumentException("Invalid discovery feed");
        };
        if (region == null || !region.matches("[A-Z]{2}")) region = country();
        JsonObject response = request("browse", "browseId", id, nextPage, null, null,
            region, "charts".equals(feed) && nextPage == null ? region : null);
        // Only use the feed-level continuation here. Shelf-specific tokens travel
        // with their shelf and must not be offered for unrelated categories.
        List<Map<String, Object>> shelves = readShelves(response);
        shelves.removeIf(shelf -> ((List<?>) shelf.get("tracks")).isEmpty()
            && ((List<?>) shelf.get("collections")).isEmpty());
        return page(shelves, homeContinuation(response, nextPage != null));
    }

    Map<String, Object> getCommunityPlaylists(String region, String nextPage,
                                               YouTubeMusicSession session)
            throws IOException, ExtractionException {
        if (region == null || !region.matches("[A-Z]{2}")) region = country();
        if (nextPage != null) {
            // This token comes from the community shelf itself.
            JsonObject response = request("browse", "browseId", "FEmusic_home",
                nextPage, null, session, region, null);
            List<Map<String, Object>> shelves = readShelves(response);
            return page(shelves, continuation(response));
        }

        Set<String> visited = new HashSet<>();
        String token = null;
        // The position of the shelf in signed-in Home varies by account.
        for (int index = 0; index < 4; index++) {
            JsonObject response = request("browse", "browseId", "FEmusic_home",
                token, null, session, region, null);
            for (Map<String, Object> shelf : readShelves(response)) {
                String title = shelf.get("title").toString().trim();
                if (("Trending community playlists".equalsIgnoreCase(title)
                        || "New trending community playlists".equalsIgnoreCase(title))
                        && !((List<?>) shelf.get("collections")).isEmpty()) {
                    return page(List.of(shelf), (String) shelf.getOrDefault("nextPage", ""));
                }
            }
            token = communityHomeContinuation(response);
            if (token.isEmpty() || !visited.add(token)) break;
        }
        return page(List.of(), "");
    }

    private String communityHomeContinuation(JsonObject response) {
        String next = homeContinuation(response, false);
        if (!next.isEmpty()) return next;
        next = nextToken(response.getObject("continuationContents")
            .getObject("sectionListContinuation"));
        if (!next.isEmpty()) return next;
        for (String type : List.of("onResponseReceivedActions", "onResponseReceivedCommands")) {
            for (Object value : response.getArray(type)) {
                if (!(value instanceof JsonObject action)) continue;
                next = directContinuation(action.getObject("appendContinuationItemsAction")
                    .getArray("continuationItems"));
                if (!next.isEmpty()) return next;
            }
        }
        return "";
    }

    Map<String, Object> getExplore(String feed, String region, String params,
                                  YouTubeMusicSession session)
            throws IOException, ExtractionException {
        String id = switch (feed) {
            case "overview" -> "FEmusic_explore";
            case "releases" -> "FEmusic_new_releases";
            case "charts" -> "FEmusic_charts";
            case "moods" -> "FEmusic_moods_and_genres";
            case "mood" -> "FEmusic_moods_and_genres_category";
            default -> throw new IllegalArgumentException("Invalid Explore feed");
        };
        if (params != null && (!"mood".equals(feed) || !MOOD_PARAMS.matcher(params).matches())
                || params == null && "mood".equals(feed)) {
            throw new IllegalArgumentException("Invalid mood category");
        }
        if (region == null || !region.matches("[A-Z]{2}")) region = country();
        boolean charts = "charts".equals(feed);
        JsonObject response = request("browse", "browseId", id, null, params, session,
            charts ? country() : region, charts ? region : null);
        Map<String, Object> result = page(readShelves(response), "");
        if (charts) {
            JsonObject menu = chartCountryMenu(response.getObject("contents"));
            List<Map<String, String>> regions = new ArrayList<>();
            Set<String> seen = new HashSet<>();
            for (Object option : menu.getArray("options")) {
                if (!(option instanceof JsonObject object)) continue;
                JsonObject item = object.getObject("musicMultiSelectMenuItemRenderer");
                String name = text(item.getObject("title"));
                String key = item.getString("formItemEntityKey", "");
                if (name.isEmpty() || key.isEmpty()) continue;
                try {
                    // The provider encodes each country in its form item key, including
                    // the selected item, which has no selection command of its own.
                    String decoded = new String(Base64.decode(
                        URLDecoder.decode(key, "UTF-8"), Base64.URL_SAFE), StandardCharsets.UTF_8);
                    var code = CHART_COUNTRY.matcher(decoded);
                    if (code.find() && seen.add(code.group(1))) {
                        regions.add(Map.of("code", code.group(1), "name", name));
                    }
                } catch (IllegalArgumentException ignored) {
                    // Other form items need not contain a country key.
                }
            }
            result.put("regions", regions);
        }
        return result;
    }

    private static JsonObject chartCountryMenu(Object node) {
        if (node instanceof JsonObject object) {
            JsonObject menu = object.getObject("musicSortFilterButtonRenderer")
                .getObject("menu").getObject("musicMultiSelectMenuRenderer");
            if (!menu.isEmpty()) return menu;
            for (Object value : object.values()) {
                menu = chartCountryMenu(value);
                if (!menu.isEmpty()) return menu;
            }
        } else if (node instanceof JsonArray array) {
            for (Object value : array) {
                JsonObject menu = chartCountryMenu(value);
                if (!menu.isEmpty()) return menu;
            }
        }
        return new JsonObject();
    }

    private String homeContinuation(JsonObject response, boolean paginating) {
        if (paginating) return continuation(response);

        JsonObject contents = response.getObject("contents");
        String next = nextToken(contents.getObject("sectionListRenderer"));
        if (!next.isEmpty()) return next;
        for (String layout : List.of("singleColumnBrowseResultsRenderer",
                "twoColumnBrowseResultsRenderer")) {
            for (Object value : contents.getObject(layout).getArray("tabs")) {
                if (!(value instanceof JsonObject tab)) continue;
                next = nextToken(tab.getObject("tabRenderer").getObject("content")
                    .getObject("sectionListRenderer"));
                if (!next.isEmpty()) return next;
            }
        }
        return "";
    }

    Map<String, String> getAccountProfile(YouTubeMusicSession session)
            throws IOException, ExtractionException {
        JsonObject response = request("account/account_menu", null, null, null, null, session);
        for (Object action : response.getArray("actions")) {
            if (!(action instanceof JsonObject object)) continue;
            JsonObject account = object.getObject("openPopupAction").getObject("popup")
                .getObject("multiPageMenuRenderer").getObject("header")
                .getObject("activeAccountHeaderRenderer");
            String name = text(account.getObject("accountName")).trim();
            if (name.isEmpty()) name = text(account.getObject("channelHandle")).trim();
            if (!name.isEmpty()) {
                Map<String, String> profile = new HashMap<>();
                profile.put("name", name);
                String photoUrl = thumbnail(account.getObject("accountPhoto"));
                if (photoUrl != null) profile.put("photoUrl", photoUrl);
                return profile;
            }
        }
        throw new YouTubeMusicSession.Rejected();
    }

    Map<String, Object> getLibrary(String category, String continuation, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        String id = switch (category) {
            case "songs" -> "FEmusic_liked_videos";
            case "albums" -> "FEmusic_liked_albums";
            case "artists" -> "FEmusic_library_corpus_artists";
            case "playlists" -> "FEmusic_liked_playlists";
            default -> throw new IllegalArgumentException("Invalid library category");
        };
        return browsePage(browse(id, continuation, session));
    }

    Map<String, Object> setSongLiked(String videoId, boolean liked, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        request(liked ? "like/like" : "like/removelike",
            "target", Map.of("videoId", videoId), null, null, session);
        return Collections.emptyMap();
    }

    Map<String, Object> createPrivatePlaylist(String title, String description, List<String> videoIds,
            YouTubeMusicSession session) throws IOException, ExtractionException {
        if (title.trim().isEmpty() || title.contains("<") || title.contains(">")) {
            throw new IllegalArgumentException("Invalid playlist name");
        }
        Map<String, Object> fields = new HashMap<>();
        fields.put("title", title);
        fields.put("description", description == null ? "" : description);
        fields.put("privacyStatus", "PRIVATE");
        if (!videoIds.isEmpty()) fields.put("videoIds", videoIds);
        JsonObject response = request("playlist/create", null, fields, null, null, session);
        String id = response.getString("playlistId", "");
        if (!id.matches("[A-Za-z0-9_-]{2,180}")) {
            throw new ParsingException("YouTube Music did not return a playlist ID");
        }
        return Map.of("playlistId", id);
    }

    Map<String, Object> addToPlaylist(String playlistId, String videoId, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        if (!playlistId.matches("[A-Za-z0-9_-]{2,180}")) {
            throw new IllegalArgumentException("Invalid playlist ID");
        }
        JsonObject response = request("browse/edit_playlist", null, Map.of(
            "playlistId", playlistId,
            "actions", List.of(Map.of(
                "action", "ACTION_ADD_VIDEO", "addedVideoId", videoId,
                "dedupeOption", "DEDUPE_OPTION_SKIP"))
        ), null, null, session);
        if (!"STATUS_SUCCEEDED".equals(response.getString("status", ""))) {
            throw new ParsingException("YouTube Music rejected the playlist edit");
        }
        return Collections.emptyMap();
    }

    Map<String, Object> setCollectionInLibrary(String category, String browseId,
            String albumPlaylistId, boolean saved, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        if (!BROWSE_ID.matcher(browseId).matches()) {
            throw new IllegalArgumentException("Invalid music browse ID");
        }

        if ("artists".equals(category) && browseId.startsWith("UC")) {
            request(saved ? "subscription/subscribe" : "subscription/unsubscribe",
                "channelIds", List.of(browseId), null, null, session);
        } else {
            String playlistId = switch (category) {
                case "playlists" -> browseId.startsWith("VL") ? browseId.substring(2) : "";
                case "albums" -> {
                    if (albumPlaylistId != null) yield albumPlaylistId;
                    if (browseId.startsWith("VLOLAK5uy_")) yield browseId.substring(2);
                    Object id = albumHeader(browse(browseId, null, session)).get("playlistId");
                    yield id instanceof String value ? value : "";
                }
                default -> "";
            };
            if (!playlistId.matches("[A-Za-z0-9_-]{2,180}")
                    || ("albums".equals(category) && !playlistId.startsWith("OLAK5uy_"))) {
                throw new ContentNotAvailableException("This collection cannot be synced");
            }
            request(saved ? "like/like" : "like/removelike",
                "target", Map.of("playlistId", playlistId), null, null, session);
        }
        return Collections.emptyMap();
    }

    Map<String, Object> getMixes(String continuation, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        return browsePage(browse("FEmusic_mixed_for_you", continuation, session));
    }

    Map<String, Object> getCollection(String browseId, String continuation, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        if (!BROWSE_ID.matcher(browseId).matches()) {
            throw new IllegalArgumentException("Invalid music browse ID");
        }
        String playlistId = browseId.startsWith("VL") ? browseId.substring(2) : "";
        boolean isMix = MIX_ID.matcher(playlistId).matches();
        if (isMix && continuation != null && continuation.startsWith("next:")) {
            return getMixQueue(playlistId, continuation.substring(5), session);
        }
        try {
            JsonObject response = browse(browseId, continuation, session);
            Map<String, Object> page = browsePage(response);
            if (continuation == null && (browseId.startsWith("MPRE")
                    || playlistId.startsWith("OLAK5uy_"))) {
                page.put("albumHeader", albumHeader(response));
            }
            if (!isMix || continuation != null || hasTracks(page)) return page;
        } catch (ContentNotAvailableException error) {
            if (!isMix || continuation != null) throw error;
        }
        return getMixQueue(playlistId, null, session);
    }

    private static Map<String, Object> albumHeader(JsonObject response) {
        JsonObject header = response.getObject("header").getObject("musicDetailHeaderRenderer");
        if (header.isEmpty()) {
            JsonObject contents = response.getObject("contents");
            for (String layout : List.of("twoColumnBrowseResultsRenderer",
                    "singleColumnBrowseResultsRenderer")) {
                for (Object value : contents.getObject(layout).getArray("tabs")) {
                    if (!(value instanceof JsonObject tab)) continue;
                    JsonArray sections = tab.getObject("tabRenderer").getObject("content")
                        .getObject("sectionListRenderer").getArray("contents");
                    for (Object entry : sections) {
                        if (!(entry instanceof JsonObject section)) continue;
                        header = section.getObject("musicResponsiveHeaderRenderer");
                        if (!header.isEmpty()) break;
                    }
                    if (!header.isEmpty()) break;
                }
                if (!header.isEmpty()) break;
            }
        }
        Map<String, Object> result = new HashMap<>();
        JsonObject microformat = response.getObject("microformat");
        for (String renderer : List.of("microformatDataRenderer", "musicMicroformatRenderer")) {
            String canonical = microformat.getObject(renderer).getString("urlCanonical", "");
            if (!canonical.isEmpty()) {
                result.put("canonicalUrl", canonical);
                break;
            }
        }
        if (header.isEmpty()) return result;

        result.put("title", text(header.getObject("title")));
        JsonObject cover = header.getObject("thumbnail").getObject("croppedSquareThumbnailRenderer");
        result.put("artworkUrl", thumbnail(cover.isEmpty()
            ? header.getObject("thumbnail") : cover.getObject("thumbnail")));

        JsonObject subtitle = header.getObject("subtitle");
        JsonObject artistText = header.getObject("straplineTextOne");
        for (JsonObject byline : List.of(artistText, subtitle)) {
            for (Object value : byline.getArray("runs")) {
                if (!(value instanceof JsonObject run)) continue;
                JsonObject endpoint = run.getObject("navigationEndpoint").getObject("browseEndpoint");
                String id = endpoint.getString("browseId", "");
                if (!"artists".equals(collectionKind(endpoint, id))) continue;
                String artist = run.getString("text", "").trim();
                if (artist.isEmpty()) continue;
                result.put("artist", artist);
                result.put("artistId", id);
                break;
            }
            if (result.containsKey("artist")) break;
        }
        if (!result.containsKey("artist")) result.put("artist", text(artistText));
        for (String part : text(subtitle).split(" • ")) {
            if (part.trim().matches("(?:18|19|20|21)[0-9]{2}")) {
                result.put("year", Integer.parseInt(part.trim()));
                break;
            }
        }
        for (Object value : header.getArray("buttons")) {
            if (!(value instanceof JsonObject button)) continue;
            JsonObject navigation = button.getObject("musicPlayButtonRenderer")
                .getObject("playNavigationEndpoint");
            String id = navigation.getObject("watchPlaylistEndpoint").getString("playlistId", "");
            if (id.isEmpty()) id = navigation.getObject("watchEndpoint").getString("playlistId", "");
            if (id.startsWith("OLAK5uy_")) {
                result.put("playlistId", id);
                break;
            }
        }
        if (!result.containsKey("playlistId")) {
            for (Object value : header.getObject("menu").getObject("menuRenderer")
                    .getArray("topLevelButtons")) {
                if (!(value instanceof JsonObject item)) continue;
                JsonObject navigation = item.getObject("buttonRenderer")
                    .getObject("navigationEndpoint");
                String id = navigation.getObject("watchPlaylistEndpoint").getString("playlistId", "");
                if (id.isEmpty()) id = navigation.getObject("watchEndpoint").getString("playlistId", "");
                if (id.startsWith("OLAK5uy_")) {
                    result.put("playlistId", id);
                    break;
                }
            }
        }
        return result;
    }

    private static boolean hasTracks(Map<String, Object> page) {
        for (Object entry : (List<?>) page.get("sections")) {
            if (!((List<?>) ((Map<?, ?>) entry).get("tracks")).isEmpty()) return true;
        }
        return false;
    }

    private Map<String, Object> getMixQueue(String playlistId, String continuation,
                                            YouTubeMusicSession session)
            throws IOException, ExtractionException {
        JsonObject response = request("next", "playlistId", playlistId, continuation, null, session);
        JsonObject panel = response.getObject("continuationContents")
            .getObject("playlistPanelContinuation");
        if (panel.isEmpty()) {
            JsonArray tabs = response.getObject("contents")
                .getObject("singleColumnMusicWatchNextResultsRenderer")
                .getObject("tabbedRenderer").getObject("watchNextTabbedResultsRenderer")
                .getArray("tabs");
            for (Object tab : tabs) {
                if (!(tab instanceof JsonObject object)) continue;
                panel = object.getObject("tabRenderer").getObject("content")
                    .getObject("musicQueueRenderer").getObject("content")
                    .getObject("playlistPanelRenderer");
                if (!panel.isEmpty()) break;
            }
        }
        List<Map<String, Object>> sections = new ArrayList<>();
        addShelf("", panel.getArray("contents"), sections);
        String next = continuation(panel);
        return page(sections, next.isEmpty() ? "" : "next:" + next);
    }

    Map<String, String> getAlbumNames(List<String> videoIds) throws IOException, ExtractionException {
        if (videoIds.isEmpty()) return Collections.emptyMap();
        Set<String> requestedIds = new HashSet<>(videoIds);
        Map<String, String> names = new HashMap<>();
        for (Object value : queueData(videoIds)) {
            if (!(value instanceof JsonObject data)) continue;
            List<JsonObject> renditions = queueRenditions(data.getObject("content"));
            // A wrapped queue item can link the video to its official audio counterpart.
            String linkedAlbum = null;
            for (JsonObject rendition : renditions) {
                linkedAlbum = panelAlbumName(rendition);
                if (linkedAlbum != null) break;
            }
            if (linkedAlbum == null) continue;
            for (JsonObject rendition : renditions) {
                String id = rendition.getString("videoId", "");
                if (!requestedIds.contains(id)) continue;
                String album = panelAlbumName(rendition);
                names.put(id, album == null ? linkedAlbum : album);
            }
        }
        return names;
    }

    Map<String, Long> getTrackDurations(List<String> videoIds) throws IOException, ExtractionException {
        if (videoIds.isEmpty()) return Collections.emptyMap();
        Set<String> requestedIds = new HashSet<>(videoIds);
        Map<String, Long> durations = new HashMap<>();
        for (Object value : queueData(videoIds)) {
            if (!(value instanceof JsonObject data)) continue;
            for (JsonObject rendition : queueRenditions(data.getObject("content"))) {
                String id = rendition.getString("videoId", "");
                if (!requestedIds.contains(id)) continue;
                long seconds = durationSeconds(text(rendition.getObject("lengthText")).trim());
                if (seconds > 0 && seconds <= 7200) durations.put(id, seconds * 1000);
            }
        }
        return durations;
    }

    private JsonArray queueData(List<String> videoIds) throws IOException, ExtractionException {
        if (videoIds.size() > 50 || videoIds.stream().anyMatch(id -> !VIDEO_ID.matcher(id).matches())) {
            throw new IllegalArgumentException("Invalid music video IDs");
        }
        return request("music/get_queue", "videoIds", videoIds, null, null, null).getArray("queueDatas");
    }

    Map<String, Object> getTrackCollections(String videoId) throws IOException, ExtractionException {
        JsonObject response = request("music/get_queue", "videoIds", List.of(videoId), null, null, null);
        Map<String, Map<String, Object>> collections = new HashMap<>();
        for (Object value : response.getArray("queueDatas")) {
            if (!(value instanceof JsonObject data)) continue;
            List<JsonObject> renditions = queueRenditions(data.getObject("content"));
            JsonObject exact = renditions.stream()
                .filter(panel -> videoId.equals(panel.getString("videoId", "")))
                .findFirst().orElse(null);
            if (exact == null) continue;

            addTrackCollections(exact, collections);
            for (JsonObject panel : renditions) {
                if (panel != exact) addTrackCollections(panel, collections);
            }
        }
        return Collections.singletonMap("collections", List.copyOf(collections.values()));
    }

    private static List<JsonObject> queueRenditions(JsonObject item) {
        List<JsonObject> renditions = new ArrayList<>();
        renditions.add(playlistPanelVideo(item));
        for (Object alternate : item.getObject("playlistPanelVideoWrapperRenderer")
                .getArray("counterpart")) {
            if (alternate instanceof JsonObject counterpart) {
                renditions.add(playlistPanelVideo(counterpart.getObject("counterpartRenderer")));
            }
        }
        return renditions;
    }

    private static void addTrackCollections(JsonObject panel,
                                            Map<String, Map<String, Object>> collections) {
        for (String byline : List.of("longBylineText", "shortBylineText")) {
            for (Object value : panel.getObject(byline).getArray("runs")) {
                if (!(value instanceof JsonObject run)) continue;
                JsonObject endpoint = run.getObject("navigationEndpoint").getObject("browseEndpoint");
                String id = endpoint.getString("browseId", "");
                String kind = collectionKind(endpoint, id);
                if (!kind.equals("albums") && !kind.equals("artists")) continue;
                Map<String, Object> link = collection(kind, id, run.getString("text", ""), "",
                    kind.equals("albums") ? thumbnail(panel.getObject("thumbnail")) : null);
                if (link != null) collections.putIfAbsent(kind, link);
            }
        }
    }

    private static JsonObject playlistPanelVideo(JsonObject item) {
        JsonObject panel = item.getObject("playlistPanelVideoRenderer");
        return panel.isEmpty()
            ? item.getObject("playlistPanelVideoWrapperRenderer").getObject("primaryRenderer")
                .getObject("playlistPanelVideoRenderer")
            : panel;
    }

    private static String panelAlbumName(JsonObject panel) {
        String album = linkedAlbumName(panel.getObject("longBylineText"));
        return album != null ? album : linkedAlbumName(panel.getObject("shortBylineText"));
    }

    private Map<String, Object> browsePage(JsonObject response) {
        return page(readShelves(response), continuation(response));
    }

    private Map<String, Object> page(List<Map<String, Object>> sections, String next) {
        Map<String, Object> result = new HashMap<>();
        result.put("sections", sections);
        if (!next.isEmpty()) result.put("nextPage", next);
        return result;
    }

    Map<String, Object> getLyrics(String videoId) throws IOException, ExtractionException {
        JsonObject next = request("next", "videoId", videoId, null, null, null);
        JsonArray tabs = next.getObject("contents")
            .getObject("singleColumnMusicWatchNextResultsRenderer")
            .getObject("tabbedRenderer").getObject("watchNextTabbedResultsRenderer")
            .getArray("tabs");
        if (tabs.size() < 2) return Collections.emptyMap();
        JsonObject endpoint = tabs.getObject(1).getObject("tabRenderer")
            .getObject("endpoint").getObject("browseEndpoint");
        String lyricsId = endpoint.getString("browseId", "");
        if (lyricsId.isEmpty()) return Collections.emptyMap();
        JsonArray sections = request("browse", "browseId", lyricsId, null,
            endpoint.getString("params", null), null).getObject("contents")
            .getObject("sectionListRenderer").getArray("contents");
        for (Object value : sections) {
            if (!(value instanceof JsonObject section)) continue;
            String lyrics = text(section.getObject("musicDescriptionShelfRenderer").getObject("description"));
            if (!lyrics.trim().isEmpty()) return Collections.singletonMap("lyrics", lyrics);
        }
        return Collections.emptyMap();
    }

    private JsonObject browse(String browseId, String continuation, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        return request("browse", "browseId", browseId, continuation, null, session);
    }

    private JsonObject request(String endpoint, String key, Object value, String continuation,
                               String params, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        return request(endpoint, key, value, continuation, params, session, country(), null);
    }

    private JsonObject request(String endpoint, String key, Object value, String continuation,
                               String params, YouTubeMusicSession session, String region,
                               String chartRegion) throws IOException, ExtractionException {
        return request(endpoint, key, value, continuation, params, session, region, chartRegion, null);
    }

    Map<String, String> getPlaybackTracking(String videoId, String nonce, YouTubeMusicSession session)
            throws IOException, ExtractionException {
        JsonObject response = request("player", "videoId", videoId, null, null, session,
            country(), null, nonce);
        return YouTubeMusicHistory.trackingUrls(response);
    }

    private JsonObject request(String endpoint, String key, Object value, String continuation,
                               String params, YouTubeMusicSession session, String region,
                               String chartRegion, String playbackNonce) throws IOException, ExtractionException {
        // Keep the signed-in Home shelf label stable across device languages.
        String language = session != null && "FEmusic_home".equals(value)
            ? "en" : Locale.getDefault().getLanguage();
        var body = JsonWriter.string()
            .object()
                .object("context")
                    .object("client")
                        .value("clientName", "WEB_REMIX")
                        .value("clientVersion", YoutubeParsingHelper.getYoutubeMusicClientVersion())
                        .value("hl", language)
                        .value("gl", region)
                        .value("platform", "DESKTOP")
                    .end()
                .end();
        if (key != null && (!"browse".equals(endpoint) || continuation == null)) {
            body.value(key, value);
        } else if (key == null && value instanceof Map<?, ?> fields) {
            fields.forEach((field, fieldValue) -> body.value((String) field, fieldValue));
        }
        if (chartRegion != null) {
            body.object("formData").array("selectedValues").value(chartRegion).end().end();
        }
        if (playbackNonce != null) {
            body.value("cpn", playbackNonce)
                .value("contentCheckOk", true)
                .value("racyCheckOk", true)
                .object("playbackContext").object("contentPlaybackContext")
                    .value("html5Preference", "HTML5_PREF_WANTS")
                    .value("signatureTimestamp", TimeUnit.MILLISECONDS.toDays(System.currentTimeMillis()))
                .end().end();
        }
        if (params != null) body.value("params", params);
        String url = YouTubeMusicSession.ORIGIN + "/youtubei/v1/" + endpoint + "?prettyPrint=false";
        if (continuation != null) {
            body.value("continuation", continuation);
            if ("browse".equals(endpoint) || "search".equals(endpoint)) {
                String encoded = java.net.URLEncoder.encode(continuation, "UTF-8");
                url += "&ctoken=" + encoded + "&continuation=" + encoded + "&type=next";
            }
        }
        Map<String, List<String>> headers = YoutubeParsingHelper.getYoutubeMusicHeaders();
        if (session != null) session.authorize(headers);
        var response = NewPipe.getDownloader().postWithContentTypeJson(
            url, headers, body.end().done().getBytes(StandardCharsets.UTF_8)
        );
        int status = response.responseCode();
        if (session != null && (status == 401 || status == 403 || (status >= 300 && status < 400))) {
            throw new YouTubeMusicSession.Rejected();
        }
        if (status >= 500) throw new IOException("YouTube Music service unavailable");
        boolean libraryWrite = endpoint.startsWith("like/") || endpoint.startsWith("subscription/")
            || endpoint.equals("playlist/create") || endpoint.equals("browse/edit_playlist");
        if (libraryWrite && status == 204) return new JsonObject();
        String json = libraryWrite ? response.responseBody()
            : YoutubeParsingHelper.getValidJsonResponseBody(response);
        try {
            JsonObject parsed = JsonParser.object().from(json);
            if (session != null && parsed.getObject("responseContext")
                    .getObject("mainAppWebResponseContext").getBoolean("loggedOut", false)) {
                throw new YouTubeMusicSession.Rejected();
            }
            if (status >= 400 || !parsed.getObject("error").isEmpty()) {
                throw new ParsingException("YouTube Music rejected " + endpoint);
            }
            return parsed;
        } catch (JsonParserException error) {
            throw new ParsingException("Could not read YouTube Music " + endpoint, error);
        }
    }

    private List<Map<String, Object>> readShelves(JsonObject response) {
        JsonObject contents = response.getObject("contents");
        List<Map<String, Object>> sections = new ArrayList<>();
        collectShelves(contents.getObject("sectionListRenderer").getArray("contents"), sections);
        for (String layout : new String[] {
            "singleColumnBrowseResultsRenderer", "twoColumnBrowseResultsRenderer",
            "tabbedSearchResultsRenderer"
        }) {
            for (Object tab : contents.getObject(layout).getArray("tabs")) {
                if (!(tab instanceof JsonObject object)) continue;
                collectShelves(object.getObject("tabRenderer").getObject("content")
                    .getObject("sectionListRenderer").getArray("contents"), sections);
            }
        }
        collectShelves(contents.getObject("twoColumnBrowseResultsRenderer")
            .getObject("secondaryContents").getObject("sectionListRenderer")
            .getArray("contents"), sections);
        JsonObject continuation = response.getObject("continuationContents");
        collectShelves(continuation.getObject("sectionListContinuation")
            .getArray("contents"), sections);
        for (String type : new String[] {"musicPlaylistShelfContinuation", "musicShelfContinuation",
                "musicCarouselShelfContinuation"}) {
            addShelf("", continuation.getObject(type).getArray("contents"), sections);
        }
        JsonObject grid = continuation.getObject("gridContinuation");
        addShelf(text(grid.getObject("header").getObject("gridHeaderRenderer").getObject("title")),
            grid.getArray("items"), sections);
        for (String type : new String[] {"onResponseReceivedActions", "onResponseReceivedCommands"}) {
            for (Object action : response.getArray(type)) {
                if (!(action instanceof JsonObject object)) continue;
                JsonArray items = object.getObject("appendContinuationItemsAction")
                    .getArray("continuationItems");
                addShelf("", items, sections);
                collectShelves(items, sections);
            }
        }
        return sections;
    }

    private String continuation(Object item) {
        if (item instanceof JsonObject object) {
            String token = object.getObject("nextContinuationData").getString("continuation", "");
            if (token.isEmpty()) token = object.getObject("continuationItemRenderer")
                .getObject("continuationEndpoint").getObject("continuationCommand")
                .getString("token", "");
            if (!token.isEmpty()) return token;
            for (Object value : object.values()) {
                token = continuation(value);
                if (!token.isEmpty()) return token;
            }
        } else if (item instanceof JsonArray array) {
            for (Object value : array) {
                String token = continuation(value);
                if (!token.isEmpty()) return token;
            }
        }
        return "";
    }

    private String nextToken(JsonObject renderer) {
        String next = continuation(renderer.getArray("continuations"));
        return next.isEmpty() ? directContinuation(renderer.getArray("contents")) : next;
    }

    private static String directContinuation(JsonArray items) {
        for (Object value : items) {
            if (!(value instanceof JsonObject item)) continue;
            String token = item.getObject("continuationItemRenderer")
                .getObject("continuationEndpoint").getObject("continuationCommand")
                .getString("token", "");
            if (!token.isEmpty()) return token;
        }
        return "";
    }

    private void collectShelves(JsonArray contents, List<Map<String, Object>> sections) {
        for (Object entry : contents) {
            if (!(entry instanceof JsonObject section)) continue;
            collectShelves(section.getObject("itemSectionRenderer").getArray("contents"), sections);
            JsonObject grid = section.getObject("gridRenderer");
            if (!grid.isEmpty()) {
                addShelf(text(grid.getObject("header").getObject("gridHeaderRenderer")
                    .getObject("title")), grid.getArray("items"), sections, nextToken(grid));
                continue;
            }
            JsonObject shelf = section.getObject("musicCarouselShelfRenderer");
            JsonObject header = shelf.getObject("header")
                .getObject("musicCarouselShelfBasicHeaderRenderer");
            JsonObject title = header.getObject("title");
            if (shelf.isEmpty()) {
                shelf = section.getObject("musicShelfRenderer");
                title = shelf.getObject("title");
            }
            if (shelf.isEmpty()) shelf = section.getObject("musicPlaylistShelfRenderer");
            JsonArray items = shelf.getArray("contents");
            String next = nextToken(shelf);
            JsonArray runs = title.getArray("runs");
            JsonObject endpoint = runs.isEmpty() ? new JsonObject() : runs.getObject(0)
                .getObject("navigationEndpoint").getObject("browseEndpoint");
            addShelf(text(title), items, sections, next, endpoint.getString("browseId", ""));
        }
    }

    private void addShelf(String title, JsonArray items, List<Map<String, Object>> sections) {
        addShelf(title, items, sections, "");
    }

    private void addShelf(String title, JsonArray items, List<Map<String, Object>> sections,
                          String nextPage) {
        addShelf(title, items, sections, nextPage, "");
    }

    private void addShelf(String title, JsonArray items, List<Map<String, Object>> sections,
                          String nextPage, String browseId) {
        List<Map<String, Object>> tracks = new ArrayList<>();
        List<Map<String, Object>> collections = new ArrayList<>();
        List<Map<String, String>> moods = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (Object value : items) {
            if (!(value instanceof JsonObject item)) continue;
            JsonObject button = item.getObject("musicNavigationButtonRenderer");
            if (!button.isEmpty()) {
                JsonObject endpoint = button.getObject("clickCommand").getObject("browseEndpoint");
                String params = endpoint.getString("params", "");
                String name = text(button.getObject("buttonText"));
                if ("FEmusic_moods_and_genres_category".equals(endpoint.getString("browseId", ""))
                        && MOOD_PARAMS.matcher(params).matches() && !name.isEmpty()
                        && seen.add(params)) {
                    moods.add(Map.of("title", name, "params", params));
                }
                continue;
            }
            Map<String, Object> track = shelfSong(item);
            String rank = text(item.getObject("musicResponsiveListItemRenderer")
                .getObject("customIndexColumn").getObject("musicCustomIndexColumnRenderer")
                .getObject("text"));
            if (track != null && seen.add((String) track.get("videoId"))) {
                if (rank.matches("[1-9][0-9]{0,5}")) {
                    track.put("rank", Integer.parseInt(rank));
                }
                tracks.add(track);
            }
            Map<String, Object> collection = shelfCollection(item);
            if (collection != null && seen.add((String) collection.get("browseId"))) {
                if (rank.matches("[1-9][0-9]{0,5}")) {
                    collection.put("rank", Integer.parseInt(rank));
                }
                collections.add(collection);
            }
        }
        if (tracks.isEmpty() && collections.isEmpty() && moods.isEmpty()) return;
        Map<String, Object> result = new HashMap<>();
        result.put("title", title);
        result.put("tracks", tracks);
        result.put("collections", collections);
        if (!moods.isEmpty()) result.put("moods", moods);
        if (!browseId.isEmpty()) result.put("browseId", browseId);
        if (!nextPage.isEmpty()) result.put("nextPage", nextPage);
        sections.add(result);
    }

    private Map<String, Object> shelfCollection(JsonObject item) {
        JsonObject row = item.getObject("musicResponsiveListItemRenderer");
        boolean responsive = !row.isEmpty();
        if (!responsive) row = item.getObject("musicTwoRowItemRenderer");
        JsonObject navigation = row.getObject("navigationEndpoint");
        JsonObject title = responsive ? column(row.getArray("flexColumns"), 0) : row.getObject("title");
        JsonObject titleNavigation = title.getArray("runs").isEmpty() ? new JsonObject()
            : title.getArray("runs").getObject(0).getObject("navigationEndpoint");
        JsonObject endpoint = navigation.getObject("browseEndpoint");
        if (endpoint.isEmpty()) {
            endpoint = titleNavigation.getObject("browseEndpoint");
        }
        String id = endpoint.getString("browseId", "");
        String kind = collectionKind(endpoint, id);
        if (MIX_ID.matcher(id).matches()) {
            id = "VL" + id;
            kind = "playlists";
        } else if (kind.isEmpty()) {
            String mix = mixPlaylist(navigation);
            if (mix.isEmpty()) mix = mixPlaylist(titleNavigation);
            if (!mix.isEmpty()) {
                id = "VL" + mix;
                kind = "playlists";
            }
        }
        if (kind.isEmpty()) return null;
        JsonObject subtitle = responsive ? column(row.getArray("flexColumns"), 1)
            : row.getObject("subtitle");
        return collection(kind, id, text(title), text(subtitle),
            thumbnail(row.getObject(responsive ? "thumbnail" : "thumbnailRenderer")));
    }

    private static String collectionKind(JsonObject endpoint, String id) {
        String pageType = endpoint.getObject("browseEndpointContextSupportedConfigs")
            .getObject("browseEndpointContextMusicConfig").getString("pageType", "");
        return switch (pageType) {
            case "MUSIC_PAGE_TYPE_ALBUM" -> "albums";
            case "MUSIC_PAGE_TYPE_ARTIST", "MUSIC_PAGE_TYPE_USER_CHANNEL" -> "artists";
            case "MUSIC_PAGE_TYPE_PLAYLIST" -> id.startsWith("MPRE") ? "albums" : "playlists";
            default -> id.startsWith("MPRE") ? "albums"
                : id.startsWith("UC") ? "artists"
                : id.startsWith("VL") ? "playlists" : "";
        };
    }

    private static String mixPlaylist(JsonObject navigation) {
        String id = navigation.getObject("watchPlaylistEndpoint").getString("playlistId", "");
        JsonObject watch = navigation.getObject("watchEndpoint");
        if (id.isEmpty() && watch.getString("videoId", "").isEmpty()) {
            id = watch.getString("playlistId", "");
        }
        return MIX_ID.matcher(id).matches() ? id : "";
    }

    private static Map<String, Object> collection(String kind, String id, String name,
                                                  String subtitle, String artwork) {
        if (!BROWSE_ID.matcher(id).matches() || name.trim().isEmpty()) return null;
        Map<String, Object> item = new HashMap<>();
        item.put("kind", kind);
        item.put("browseId", id);
        item.put("title", name);
        item.put("subtitle", subtitle);
        item.put("artworkUrl", artwork);
        return item;
    }

    private Map<String, Object> shelfSong(JsonObject item) {
        JsonObject panel = playlistPanelVideo(item);
        if (!panel.isEmpty()) {
            String id = panel.getString("videoId", "");
            String title = text(panel.getObject("title"));
            if (!VIDEO_ID.matcher(id).matches() || title.trim().isEmpty()) return null;
            JsonObject byline = panel.getObject("longBylineText");
            if (byline.isEmpty()) byline = panel.getObject("shortBylineText");
            return song(id, title, byline, null, thumbnail(panel.getObject("thumbnail")),
                durationSeconds(text(panel.getObject("lengthText"))));
        }
        JsonObject row = item.getObject("musicResponsiveListItemRenderer");
        String id;
        JsonObject title;
        JsonObject subtitle;
        JsonObject thumbnail;
        if (!row.isEmpty()) {
            id = row.getObject("playlistItemData").getString("videoId", "");
            JsonArray columns = row.getArray("flexColumns");
            title = column(columns, 0);
            subtitle = column(columns, 1);
            thumbnail = row.getObject("thumbnail");
        } else {
            row = item.getObject("musicTwoRowItemRenderer");
            id = row.getObject("navigationEndpoint").getObject("watchEndpoint")
                .getString("videoId", "");
            title = row.getObject("title");
            subtitle = row.getObject("subtitle");
            thumbnail = row.getObject("thumbnailRenderer");
        }
        if (id.isEmpty()) {
            for (Object run : title.getArray("runs")) {
                if (!(run instanceof JsonObject)) continue;
                id = ((JsonObject) run).getObject("navigationEndpoint")
                    .getObject("watchEndpoint").getString("videoId", "");
                if (!id.isEmpty()) break;
            }
        }
        if (id.isEmpty() && row.getObject("navigationEndpoint").getObject("browseEndpoint").isEmpty()) {
            JsonObject overlay = row.getObject("overlay");
            if (overlay.isEmpty()) overlay = row.getObject("thumbnailOverlay");
            JsonObject watch = overlay.getObject("musicItemThumbnailOverlayRenderer")
                .getObject("content").getObject("musicPlayButtonRenderer")
                .getObject("playNavigationEndpoint").getObject("watchEndpoint");
            id = watch.getString("videoId", "");
        }
        String name = text(title);
        if (!VIDEO_ID.matcher(id).matches() || name.trim().isEmpty()) return null;
        String artwork = thumbnail(thumbnail);
        String[] subtitleParts = text(subtitle).split(" • ", -1);
        long duration = 0;
        JsonArray fixed = row.getArray("fixedColumns");
        if (!fixed.isEmpty()) {
            duration = durationSeconds(text(fixed.getObject(0)
                .getObject("musicResponsiveListItemFixedColumnRenderer").getObject("text")));
        }
        if (duration == 0) duration = durationSeconds(subtitleParts[subtitleParts.length - 1]);
        String album = albumName(row);
        Map<String, Object> result = song(id, name, subtitle, album, artwork, duration);
        result.put("importEligible", eligibleImportSong(row, title, album));
        for (Object badge : row.getArray("badges")) {
            if (!(badge instanceof JsonObject value)) continue;
            String type = value.getObject("musicInlineBadgeRenderer").getObject("icon")
                .getString("iconType", "");
            if ("MUSIC_EXPLICIT_BADGE".equals(type)) {
                result.put("explicit", true);
                break;
            }
        }
        return result;
    }

    private static boolean eligibleImportSong(JsonObject row, JsonObject title, String album) {
        if ("MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT".equals(row.getString("musicItemRendererDisplayPolicy", ""))
                || !row.getBoolean("isPlayable", true)) return false;

        List<JsonObject> endpoints = new ArrayList<>();
        endpoints.add(row.getObject("navigationEndpoint"));
        JsonObject overlay = row.getObject("overlay");
        if (overlay.isEmpty()) overlay = row.getObject("thumbnailOverlay");
        endpoints.add(overlay.getObject("musicItemThumbnailOverlayRenderer")
            .getObject("content").getObject("musicPlayButtonRenderer").getObject("playNavigationEndpoint"));
        for (Object run : title.getArray("runs")) {
            if (run instanceof JsonObject textRun) endpoints.add(textRun.getObject("navigationEndpoint"));
        }
        for (JsonObject endpoint : endpoints) {
            String type = endpoint.getObject("watchEndpoint").getObject("watchEndpointMusicSupportedConfigs")
                .getObject("watchEndpointMusicConfig").getString("musicVideoType", "");
            if (!type.isEmpty()) return "MUSIC_VIDEO_TYPE_ATV".equals(type);
        }
        return album != null;
    }

    private static String albumName(JsonObject row) {
        JsonArray columns = row.getArray("flexColumns");
        for (int index = 1; index < columns.size(); index++) {
            String album = linkedAlbumName(column(columns, index));
            if (album != null) return album;
        }
        return null;
    }

    private static String linkedAlbumName(JsonObject text) {
        for (Object value : text.getArray("runs")) {
            if (!(value instanceof JsonObject run)) continue;
            JsonObject endpoint = run.getObject("navigationEndpoint").getObject("browseEndpoint");
            String type = endpoint.getObject("browseEndpointContextSupportedConfigs")
                .getObject("browseEndpointContextMusicConfig").getString("pageType", "");
            if ("MUSIC_PAGE_TYPE_ALBUM".equals(type)
                    || endpoint.getString("browseId", "").startsWith("MPRE")) {
                String name = run.getString("text", "").trim();
                if (!name.isEmpty()) return name;
            }
        }
        return null;
    }

    private static String thumbnail(JsonObject thumbnail) {
        JsonObject renderer = thumbnail.getObject("musicThumbnailRenderer");
        JsonArray images = (renderer.isEmpty() ? thumbnail : renderer.getObject("thumbnail"))
            .getArray("thumbnails");
        return images.isEmpty() ? null
            : images.getObject(images.size() - 1).getString("url", null);
    }

    private static JsonObject column(JsonArray columns, int index) {
        return index < columns.size() ? columns.getObject(index)
            .getObject("musicResponsiveListItemFlexColumnRenderer").getObject("text")
            : new JsonObject();
    }

    private static String text(JsonObject text) {
        StringBuilder result = new StringBuilder();
        for (Object run : text.getArray("runs")) {
            if (run instanceof JsonObject) result.append(((JsonObject) run).getString("text", ""));
        }
        return result.length() == 0 ? text.getString("simpleText", "") : result.toString();
    }

    private static long durationSeconds(String text) {
        if (!text.matches("[0-9]{1,3}(?::[0-9]{2}){1,2}")) return 0;
        long seconds = 0;
        for (String part : text.split(":")) seconds = seconds * 60 + Integer.parseInt(part);
        return seconds;
    }

    private static Map<String, Object> song(String id, String title, JsonObject byline,
                                            String album, String artwork, long seconds) {
        String artist = text(byline).split(" • ", 2)[0];
        Map<String, Object> item = new HashMap<>();
        item.put("videoId", id);
        item.put("title", title);
        item.put("artist", artist);
        item.put("albumName", album == null ? linkedAlbumName(byline) : album);
        item.put("artworkUrl", artwork);
        item.put("durationMs", Math.max(0, seconds) * 1000L);
        return item;
    }

    private static String country() {
        String country = Locale.getDefault().getCountry();
        return country.isEmpty() ? "US" : country;
    }
}
