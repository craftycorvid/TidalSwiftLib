# Tidal's Artist Page: Live Albums, Compilations, Playlists and Fans Also Like

Findings from probing the artist page of Tidal's own apps (December 2026) with the library's login, read-only. It has lists that v1 lacks or mixes up:

- `GET v1/artists/{id}/albums` has live albums and compilations among the other albums, all with the `type` `ALBUM`. Its filter `COMPILATIONS` are the appearances on other artists' albums.
- `GET v1/artists/{id}/similar` has other artists than "Fans Also Like" in Tidal's apps.

## The page (`api.tidal.com/v2/artist/{id}`)

`GET https://api.tidal.com/v2/artist/8847?countryCode=DE&locale=en_US&deviceType=BROWSER&platform=WEB`

- **It needs the header `x-tidal-client-version`**, like the [home feed](home-feed-api.md), otherwise it answers `400` with `subStatus 1002`.
- The response has `item` with the artist, `header`, and `items` with the modules. Each module has `moduleId`, `type`, `title`, `viewAll` and its first items. A module without items is left out.

| `moduleId` | Title | Items |
|---|---|---|
| `ARTIST_TOP_TRACKS` | Top Tracks | `TRACK` |
| `ARTIST_ALBUMS` | Albums | `ALBUM`, without the live albums and compilations |
| `ARTIST_TOP_SINGLES` | EP & Singles | `ALBUM` |
| `ARTIST_COMPILATIONS` | Compilations | `ALBUM` |
| `ARTIST_LIVE_ALBUMS` | Live albums | `ALBUM` |
| `ARTIST_PLAYLIST` | Playlists | `PLAYLIST`, mostly Tidal's own |
| `ARTIST_VIDEOS` | Videos | `VIDEO` |
| `ARTIST_SIMILAR_ARTISTS` | Fans Also Like | `ARTIST` |
| `ARTIST_CREDITS` | Credits | `TRACK_CREDITS` |
| `ARTIST_APPEARS_ON` | Appears On | `ALBUM` |
| `ARTIST_LINKS` | Social | Links |

## A whole list (`api.tidal.com/v2/artist/{moduleId}/view-all`)

`GET https://api.tidal.com/v2/artist/ARTIST_LIVE_ALBUMS/view-all?artistId=8847&limit=50&offset=0&countryCode=DE&locale=en_US&deviceType=BROWSER&platform=WEB`, with the same header.

- `limit` is 50 at most, more answers `400`. There's no total, so a page that isn't full is the last one.
- **`ARTIST_PLAYLIST` ignores `offset`** and answers with the first playlists again, so only 50 can be read.
- "Fans Also Like" had 199 artists for both artists tried.
- An artist without such items gets an empty list, an unknown artist or module `400`.
- Each item is `{type, data, following}`. `data` is the album or artist as in v1, but without `url`. A playlist's `data` is as in the [playlist folders](v2-api.md#playlist-folders-apitidalcomv2my-collectionplaylists), with `popularity` `null`.
- `releaseDate` has only the day (`2006-02-14`) and `streamStartDate` the day and hour (`2021-04-09T00`).
- Every live album and compilation tried is in v1's albums too. The page has one version of each release, while v1 has them all, like the clean and the explicit one.
- Tidal's sorting isn't always right: some live albums are in Albums, and an album with a deluxe edition was in Compilations.

`Session` wraps these lists:

- `artistLiveAlbums(artistId:)`
- `artistCompilations(artistId:)`
- `artistFansAlsoLike(artistId:limit:)`
- `artistPlaylists(artistId:)`
