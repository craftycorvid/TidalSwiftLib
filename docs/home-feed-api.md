# Tidal's Home Feed: Mixes, Recently Played and Recommendations

Findings from probing Tidal's endpoints for the personal home page (November and December 2026) with the library's login, read-only. They are the background for showing Daily Discovery, New Arrivals and recently played in an app, and for reporting plays to Tidal.

## Where the mixes are

| Endpoint | Has |
|---|---|
| `GET v1/pages/my_collection_my_mixes` | My Mix 1–8 only (`DAILY_MIX`). This is what `Session.mixes()` loads |
| `GET v1/pages/for_you?countryCode=&deviceType=DESKTOP&locale=` | `MIX_LIST` modules: My Daily Discovery (`DISCOVERY_MIX`) and My New Arrivals (`NEW_RELEASE_MIX`), My Mix 1–6, "Radio stations for you" (`ARTIST_MIX`), plus an `ALBUM_LIST` "Because you listened to …" |
| `GET v1/pages/home` | Editorial content only (hits, new albums, editors' playlists), nothing personal |
| `GET v2/home/feed/static` | The whole personal home page, see below |

The items of v1's `MIX_LIST` modules have the shape of `MixesItem`, but `MixType` only knew `MIX_HEADER`, `DAILY_MIX`, `VIDEO_DAILY_MIX` and `DISCOVERY_MIX`. `NEW_RELEASE_MIX`, `ARTIST_MIX` and `TRACK_MIX` failed to decode, which is why `MixType` has cases for them and a fallback for unknown ones.

## v2 home feed (`api.tidal.com/v2/home/feed/static`)

`GET https://api.tidal.com/v2/home/feed/static?countryCode=DE&locale=en_US&deviceType=BROWSER&platform=WEB`

- **It needs the header `x-tidal-client-version`.** Without it, every combination of parameters answers `400` with `subStatus 1002`. Its value isn't checked: `1`, `2025.10.29` and `2.150.0` all work.
- `deviceType`/`platform`: `BROWSER`/`WEB` and `PHONE`/`ANDROID` both work. `timeOffset` (`%2B01%3A00`) is optional.
- The response has `header.vibes` (For you `STATIC`, Staff Picks `EDITORIAL`, Uploads `UPLOADS`), `items` with the modules, and `page.cursor` for the next modules, which `cursor` as a parameter returns. It's `null` for the last ones.
- `home/feed/editorial` and `home/feed/uploads` are the other two vibes, in the same format.
- Each module has `type`, `moduleId`, `title`, `viewAll` (a path like `home/pages/CONTINUE_LISTEN_TO/view-all`) and `items`. Each item is `{type, data, …}` with `type` `ALBUM`, `TRACK`, `PLAYLIST`, `ARTIST` or `MIX`.
- The module `type` depends on the client version: the same module is `HORIZONTAL_LIST` for one version and `COMPACT_GRID_CARD`, `TRACK_LIST` or `VERTICAL_LIST_CARD` for another. Pick modules by `moduleId`, not by `type`. Android gets fewer items per module.

Modules for the library's login:

| `moduleId` | Title | Items |
|---|---|---|
| `CONTINUE_LISTEN_TO` | Recently played | Albums, tracks and playlists, newest first |
| `DAILY_MIXES` | Custom mixes | My Daily Discovery, My Mix 1–8, My New Arrivals |
| `SHORTCUT_LIST` | Shortcuts | Albums, artists and others, without `viewAll` |
| `BECAUSE_YOU_LISTENED_TO_ALBUM`, `BECAUSE_YOU_ADDED_ALBUM` | Because you listened to, Because you liked (`HORIZONTAL_LIST_WITH_CONTEXT`) | Albums. `header` has the album they are based on, in the shape of an item |
| `ALBUM_RECOMMENDATIONS`, `NEW_ALBUM_SUGGESTIONS` | Albums you'll enjoy, Suggested new albums for you | Albums |
| `NEW_TRACK_SUGGESTIONS` | Recommended new tracks | Tracks |
| `RECOMMENDED_USERS_PLAYLISTS`, `SUGGESTED_ESSENTIAL_PLAYLISTS`, `POPULAR_PLAYLISTS` | User playlists you'll love, Essentials to explore, Popular playlists on TIDAL | Playlists |
| `YOUR_FAVORITE_ARTISTS` | Your favorite artists | Artists |
| `SUGGESTED_RADIOS_MIXES` | Personal radio stations | Mixes (`TRACK_MIX`, `ARTIST_MIX`) |
| `HISTORY_MIXES` | Your listening history | Mixes (`HISTORY_MONTHLY_MIX`) |
| `BASED_ON_YOUR_INTERESTS_1`, `…_2` | "<genre> & more" | Artists, albums and playlists mixed |

`GET v2/home/pages/{moduleId}/view-all?countryCode=&locale=&deviceType=BROWSER&platform=WEB` with the same header returns one module in full: `title`, `itemLayout`, `filters` and `items`. The feed has up to 15 items per module, this one up to 200.

- **`limit` isn't needed and leaves out items:** without it, the answer has everything. With `limit=50`, a list of 163 items had 43, and most lists had nothing at `offset=50`.
- `viewAll` can have parameters of its own (`itemId`, `rankingToken`), which have to be sent too.
- Recommendations can be others, or in another order, than in the feed a moment before.
- `LATEST_SPOTLIGHTED_TRACKS` is the exception: it's empty without `limit` or with `limit=200`, but has 48 tracks with `limit=50`.

### Item shapes

- **Albums and tracks** have v1's fields (`id`, `title`, `artists`, `cover`, `audioQuality`, `mediaMetadata`, …) plus a few more, so the existing `Album` and `Track` decode them. They have no `url`, which `Track` fills in. Album items also have `following` and `latestRelease` beside `data`.
- **Mixes don't have v1's shape:** the title is in `titleTextInfo.text`, the subtitle in `subtitleTextInfo`, the images in `mixImages`/`detailMixImages` (`[{size, url, width, height}]`), the kind in `type` (`DISCOVERY_MIX`, …). There are also `sortType`, `updated` (milliseconds) and `isStableId`. The `id` is the same mix ID that `pages/mix?mixId=` plays, so `Session.mixPlaylistTracks(mixId:)` works for them.

`Session.homeFeed(_:)` and `homeFeedItems(of:)` wrap the feed.

## Recently played reflects only reported plays

`CONTINUE_LISTEN_TO` lists what was played in Tidal's own apps. Fetching a stream doesn't count as a play: the official apps report each play as an event, and a client that doesn't won't show up there. Reported by other clients (Seaglass, High Tide 1.7.0, the open python-tidal PR #415), not yet tested with this library:

- `POST https://ec.tidal.com/api/event-batch` with the bearer token, as `application/x-www-form-urlencoded` in the format of SQS `SendMessageBatch`: up to 10 `SendMessageBatchRequestEntry.<n>.Id`/`.MessageBody`/`.MessageAttribute.*` entries. The answer is SQS-style XML, listing the accepted entries in `SendMessageBatchResultEntry` and malformed ones in `BatchResultErrorEntry`.
- The event is group `play_log`, name `playback_session`, version 2, with `playbackSessionId`, start and end timestamps and positions, `productType` `TRACK`, the product IDs, audio mode and quality, `sourceType`/`sourceId` (album, playlist, …) and `actions` (`PLAYBACK_START`/`PLAYBACK_STOP`).
- The `playbackSessionId` has to be sent as the header `x-tidal-streamingsessionid` when fetching `playbackinfopostpaywall`, which the library doesn't do yet.
- An accepted event only means the collector took it. Whether the play counts shows only once it appears in recently played.

## Other endpoints looked at

- `GET v1/users/{userId}/activity` lists favorites being added (`activityType` `ADDED_TO_FAVORITES`, `UPDATED`), with `time`, not plays.
- `GET v2/my-activity/home?currentZonedDateTime=…` with the same header has listening statistics: the top artists with their number of streams, per month. Not a history of plays.
- `GET openapi.tidal.com/v2/userRecommendations/me` and `…/{userId}` answer `404`.
