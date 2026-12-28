# Tidal's Artist and Album Pages

Findings from probing the artist page of Tidal's own apps (December 2026) with the library's login, read-only. It has lists that v1 lacks or mixes up:

- `GET v1/artists/{id}/albums` has live albums and compilations among the other albums, all with the `type` `ALBUM`. Its filter `COMPILATIONS` are the appearances on other artists' albums.
- `GET v1/artists/{id}/albums` has all versions of a release, like the clean and the explicit one, each in lossless, Hi-Res and Dolby Atmos. The page has only one of them.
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
- Every album tried is in v1's lists too, see [below](#one-version-of-each-release).
- Tidal's sorting isn't always right: some live albums are in Albums, and an album with a deluxe edition was in Compilations.

## One version of each release

Compared for seven artists with many versions (The Weeknd, Taylor Swift, Pink Floyd, The Beatles, Opeth, Billie Eilish, Metallica):

| | v1 | Page |
|---|---|---|
| Albums, live albums and compilations | 493 | 247 |
| EPs and singles | 629 | 311 |

- It's mostly the explicit version in the best stereo quality. For "After Hours", v1 has five: explicit and clean in Hi-Res, both in lossless, and explicit in Dolby Atmos. The page has the explicit one in Hi-Res.
- A version in Dolby Atmos is only there if no stereo version matches it, for example because the number of tracks differs.
- Editions with other tracks stay separate, like a deluxe edition. Remasters can replace each other: "Abbey Road" is there as the 2019 Mix in Hi-Res, not as the more popular remaster of 2009 in lossless.
- `deviceType` and `platform` don't change the versions.
- v1 answers with up to 999 albums at once, the page needs a request for each 50. The 1000 appearances of David Guetta took 2.7 seconds instead of 0.8.
- v1's search has one version of each release already.

## Other versions of an album

An album's page (`GET https://api.tidal.com/v2/album/{id}`) works like the artist's. Its modules are `ALBUM_ITEMS`, `ALBUM_MORE_BY_ARTIST`, `ALBUM_OTHER_VERSIONS`, `ALBUM_RELATED_ALBUMS` and `ALBUM_RELATED_ARTISTS`. All but the first have a `view-all` with the parameter `albumId`.

`GET https://api.tidal.com/v2/album/ALBUM_OTHER_VERSIONS/view-all?albumId=134858516&limit=50&offset=0…` has the clean versions, the ones in Dolby Atmos and other editions, without the album itself. For "After Hours":

| Title | Quality | Explicit | Tracks |
|---|---|---|---|
| After Hours (Deluxe) | Hi-Res | Yes | 17 |
| After Hours | Dolby Atmos | Yes | 14 |
| After Hours (Deluxe Video Album) | Lossless | Yes | 14 |
| After Hours | Hi-Res | No | 14 |
| After Hours (Deluxe) | Hi-Res | No | 17 |

- The lossless versions of the ones in Hi-Res are left out.
- It respects `offset`, and an album without other versions gets an empty list.
- All 15 albums tried that are in v1's lists, but whose title isn't on the artist's page, have an album of the page among their other versions. So the page and this list together lead to every release.

## More albums, related albums and related artists

- `ALBUM_MORE_BY_ARTIST` ("More Albums by Artist") is `ARTIST_ALBUMS` of the first artist without the album itself, so it has no live albums or compilations. For an album of two artists, it has only the albums of the first one. For "Various Artists", it has any compilations of the last weeks.
- **`ALBUM_RELATED_ALBUMS` has only the IDs**, 100 at most. Everything else is `null`, `0` or `false`, also on the page itself. `GET https://api.tidal.com/v1/albums?ids=1,2,3&countryCode=DE` loads many albums at once, tried with 99. The answer is an array in the order of the IDs, without the ones that don't exist.
- `ALBUM_RELATED_ARTISTS` had 199 artists for most albums, but none for the ones of "Various Artists".
- `GET v1/albums/{id}/similar` has only a few other albums, and answers `404` if there are none. The official API's `similarAlbums` are the related albums, but without artists and covers.
- `GET v1/pages/album?albumId=…` has all four lists too, with 20 complete items each and "More Albums by" for each artist. Its lists can only be told apart by their titles.

## In the library

`Session` wraps these lists:

- `artistPageAlbums(artistId:)`
- `artistPageEpsAndSingles(artistId:)`
- `artistPageAppearances(artistId:limit:)`
- `artistLiveAlbums(artistId:)`
- `artistCompilations(artistId:)`
- `artistFansAlsoLike(artistId:limit:)`
- `artistPlaylists(artistId:)`
- `albumOtherVersions(albumId:)`
- `albumMoreByArtist(albumId:limit:)`
- `albumRelatedAlbums(albumId:limit:)`, which loads the albums by their IDs
- `albumRelatedArtists(albumId:limit:)`
