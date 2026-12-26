# Reporting Plays to Tidal

How Tidal learns what was played, for `PlayTracker` and `Session.report(_:appName:appVersion:)`. The format comes from Tidal's own open source SDKs ([Android](https://github.com/tidal-music/tidal-sdk-android), modules `eventproducer` and `player/events`, and [iOS](https://github.com/tidal-music/tidal-sdk-ios)), and was tested with the library's device login in December 2026.

Fetching a stream doesn't count as a play. Tidal's apps report each play as an event when it ends, and only those show up in Recently played ([`CONTINUE_LISTEN_TO`](home-feed-api.md)).

## Request

`POST https://ec.tidal.com/api/event-batch` with the bearer token, as `application/x-www-form-urlencoded` in the format of Amazon SQS' `SendMessageBatch`. It takes up to 10 events, numbered from 1:

| Field | Value |
|---|---|
| `SendMessageBatchRequestEntry.<n>.Id` | The event's UUID |
| `….MessageBody` | The event as JSON, see below |
| `….MessageAttribute.1.Name`, `.Value.DataType`, `.Value.StringValue` | `Name`, `String`, `playback_session` |
| `….MessageAttribute.2.Name`, `.Value.DataType`, `.Value.StringValue` | `Headers`, `String`, JSON with `app-name`, `app-version`, `os-name`, `os-version`, `client-id`, `consent-category` (`NECESSARY`), `requested-sent-timestamp` (milliseconds, as a string) and `authorization` (the access token without `Bearer`) |

Tidal's apps also send the device's vendor and model. The library doesn't, and it isn't needed.

**The body has the access token in it**, so it must not be logged. `Network.redactingSecrets` blanks it.

## Event

```json
{
  "group": "play_log", "version": 2, "ts": 1766714400000, "uuid": "<event>",
  "user": { "id": 1, "clientId": 2, "sessionId": "<session>" },
  "client": { "token": "2", "deviceType": "desktop", "platform": "macos", "version": "1.0" },
  "payload": {
    "playbackSessionId": "<play>", "productType": "TRACK", "isPostPaywall": true,
    "requestedProductId": "1267841", "actualProductId": "1267841",
    "actualAssetPresentation": "FULL", "actualAudioMode": "STEREO", "actualQuality": "LOSSLESS",
    "sourceType": "ALBUM", "sourceId": "1267840",
    "startTimestamp": 1766714100000, "startAssetPosition": 0,
    "endTimestamp": 1766714400000, "endAssetPosition": 280,
    "actions": [
      { "actionType": "PLAYBACK_STOP", "assetPosition": 120, "timestamp": 1766714220000 },
      { "actionType": "PLAYBACK_START", "assetPosition": 120, "timestamp": 1766714240000 }
    ]
  }
}
```

- The user, client and session IDs are the claims `uid`, `cid` and `sid` of the access token, which is a JWT.
- `playbackSessionId` is different for each play. Tidal's apps send the same ID as the header `x-tidal-streamingsessionid` when they request the stream, and so does the library. Plays of stored files and repeated tracks have no request of their own, so they get a new ID.
- A play starts with the first sound and ends with the last one. In between, a pause, seek or stall is a `PLAYBACK_STOP`, and going on is a `PLAYBACK_START`. A seek has both, at the old and the new position.
- Tidal's apps report every play and leave it to Tidal which ones count. That's said to be from 30 seconds on, so the library doesn't report shorter ones, except for tracks that are shorter themselves.

## Sources

Recently played lists the source of a play, not the track. All of these were tested:

| `sourceType` | `sourceId` | Recently played lists |
|---|---|---|
| `ALBUM` | Album ID | The album |
| `PLAYLIST` | UUID | The playlist |
| `MIX` | Mix ID | The mix |
| `ARTIST` | Artist ID | The artist |
| `ITEM` | The track's own ID | The track |

A play is at the top of the list within seconds. After an accepted event, it took 3 and 5 seconds.

## Answer

XML in the format of SQS. `SendMessageBatchResultEntry` has the `Id` of each event Tidal took. `BatchResultErrorEntry` has those it didn't: with `SenderFault` `true` the event itself is wrong, otherwise it can be sent again. Tidal's SDKs keep every event the answer doesn't list as sent and try again every 30 seconds, with the same IDs.

## Open questions

- Up to when Tidal accepts plays that were kept while offline.
- Videos have an event of their own with the `productType` `VIDEO`, which the library doesn't send.
