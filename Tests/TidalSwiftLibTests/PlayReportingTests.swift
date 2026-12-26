//
//  PlayReportingTests.swift
//  TidalSwiftLibTests
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import TidalSwiftLib

@MainActor
private func track(id: Int = 1, duration: Int = 200) throws -> Track {
	let json = """
		{"id":\(id),"title":"Track","duration":\(duration),"replayGain":0,"allowStreaming":true,"streamReady":true,"trackNumber":1,"volumeNumber":1,
		"popularity":0,"editable":false,"explicit":false,"artists":[],"album":{"id":2,"title":"Album"}}
		"""
	return try JSONDecoder.custom.decode(Track.self, from: Data(json.utf8))
}

private let stream = AudioStream(url: URL(filePath: "/track.flac"), pathExtension: "flac", isDolbyAtmos: false, audioQuality: .max)

@MainActor
struct PlayTrackerTests {
	/// Seconds after the start, for a computer that was asleep for some of them
	func moment(_ seconds: TimeInterval, asleep: TimeInterval = 0) -> PlayTracker.Moment {
		PlayTracker.Moment(date: Date(timeIntervalSince1970: 1_000_000 + seconds), uptime: 500 + seconds - asleep)
	}
	
	func tracker(duration: Int = 200, stream: AudioStream = stream, source: PlaySource? = nil) throws -> PlayTracker {
		PlayTracker(track: try track(duration: duration), stream: stream, source: source)
	}
	
	@Test func measuresWholeTrack() throws {
		var tracker = try tracker(source: .album(2))
		tracker.resume(at: moment(0))
		let finishedPlay = tracker.finish(at: moment(200.3))
		let play = try #require(finishedPlay)
		#expect(play.trackId == 1)
		#expect(play.source == .album(2))
		#expect(play.startDate == moment(0).date)
		#expect(play.endDate == moment(200.3).date)
		#expect(play.startPosition == 0)
		// Not past the end
		#expect(play.endPosition == 200)
		#expect(play.actions.isEmpty)
		#expect(play.audioQuality == .max)
		#expect(play.audioMode == .stereo)
	}
	
	@Test func recordsPauses() throws {
		var tracker = try tracker()
		tracker.resume(at: moment(0))
		tracker.pause(at: moment(20))
		tracker.pause(at: moment(21))
		tracker.resume(at: moment(60))
		tracker.resume(at: moment(61))
		let finishedPlay = tracker.finish(at: moment(80))
		let play = try #require(finishedPlay)
		#expect(play.actions == [
			Play.Action(kind: .stop, date: moment(20).date, position: 20),
			Play.Action(kind: .start, date: moment(60).date, position: 20)
		])
		#expect(play.endPosition == 40)
	}
	
	@Test func recordsSeeks() throws {
		var tracker = try tracker()
		tracker.resume(at: moment(0))
		tracker.seek(to: 150, at: moment(10))
		tracker.pause(at: moment(20))
		// Only the position it goes on from matters
		tracker.seek(to: 500, at: moment(21))
		tracker.seek(to: 5, at: moment(22))
		tracker.resume(at: moment(30))
		let finishedPlay = tracker.finish(at: moment(60))
		let play = try #require(finishedPlay)
		#expect(play.actions == [
			Play.Action(kind: .stop, date: moment(10).date, position: 10),
			Play.Action(kind: .start, date: moment(10).date, position: 150),
			Play.Action(kind: .stop, date: moment(20).date, position: 160),
			Play.Action(kind: .start, date: moment(30).date, position: 5)
		])
		#expect(play.endPosition == 35)
	}
	
	/// Loading before the first sound isn't part of the play
	@Test func startsWithTheFirstSound() throws {
		var tracker = try tracker()
		tracker.pause(at: moment(0))
		tracker.seek(to: 30, at: moment(1))
		tracker.resume(at: moment(5))
		let finishedPlay = tracker.finish(at: moment(40))
		let play = try #require(finishedPlay)
		#expect(play.startDate == moment(5).date)
		#expect(play.startPosition == 30)
		#expect(play.actions.isEmpty)
	}
	
	@Test func ignoresShortPlays() throws {
		var tracker = try tracker()
		let neverStarted = tracker.finish(at: moment(100))
		#expect(neverStarted == nil)
		
		tracker.resume(at: moment(0))
		let tooShort = tracker.finish(at: moment(29.9))
		#expect(tooShort == nil)
		
		// Neither pauses nor skipped parts are listened to
		tracker.resume(at: moment(100))
		tracker.pause(at: moment(110))
		tracker.resume(at: moment(200))
		tracker.seek(to: 190, at: moment(210))
		let mostlySkipped = tracker.finish(at: moment(219))
		#expect(mostlySkipped == nil)
		
		tracker.resume(at: moment(300))
		let longEnough = tracker.finish(at: moment(330))
		#expect(longEnough != nil)
	}
	
	@Test func countsWholeShortTracks() throws {
		var tracker = try tracker(duration: 20)
		tracker.resume(at: moment(0))
		let partly = tracker.finish(at: moment(15))
		#expect(partly == nil)
		tracker.resume(at: moment(20))
		let whole = tracker.finish(at: moment(39.6))
		#expect(whole != nil)
	}
	
	@Test func doesNotCountSleep() throws {
		var tracker = try tracker()
		tracker.resume(at: moment(0))
		let mostlyAsleep = tracker.finish(at: moment(3610, asleep: 3600))
		#expect(mostlyAsleep == nil)
		
		tracker.resume(at: moment(0))
		let finishedPlay = tracker.finish(at: moment(3640, asleep: 3600))
		let play = try #require(finishedPlay)
		#expect(play.endPosition == 40)
		#expect(play.endDate == moment(3640).date)
	}
	
	/// Tidal matches the first play to the stream. Repeating the track is another play.
	@Test func givesEachPlayItsOwnId() throws {
		var stream = stream
		let playbackSessionId = UUID()
		stream.playbackSessionId = playbackSessionId
		var tracker = try tracker(stream: stream)
		tracker.resume(at: moment(0))
		tracker.pause(at: moment(100))
		tracker.resume(at: moment(101))
		let finishedFirst = tracker.finish(at: moment(201))
		let first = try #require(finishedFirst)
		#expect(first.id == playbackSessionId)
		
		tracker.resume(at: moment(202))
		let finishedSecond = tracker.finish(at: moment(402))
		let second = try #require(finishedSecond)
		#expect(second.id != first.id)
		#expect(second.eventId != first.eventId)
		#expect(second.startDate == moment(202).date)
		#expect(second.startPosition == 0)
		#expect(second.actions.isEmpty)
	}
	
	@Test(arguments: [nil, .album(2), .playlist("p"), .mix("m"), .artist(3)] as [PlaySource?])
	func canBeStored(source: PlaySource?) throws {
		var tracker = try tracker(source: source)
		tracker.resume(at: moment(0))
		tracker.seek(to: 90, at: moment(10))
		let finishedPlay = tracker.finish(at: moment(60))
		let play = try #require(finishedPlay)
		let stored = try JSONDecoder().decode(Play.self, from: try JSONEncoder().encode(play))
		#expect(stored == play)
	}
}

@MainActor
struct PlayReportingTests {
	/// Made up, with user 7, client 42 and session "s-1"
	static let accessToken = "eyJhbGciOiJub25lIn0.eyJ1aWQiOjcsImNpZCI6NDIsInNpZCI6InMtMSJ9.c2lnbmF0dXJl"
	
	let fake = FakeTransport()
	let session: Session
	
	init() {
		session = Session(config: Config(accessToken: "Bearer \(Self.accessToken)", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.countryCode = "DE"
		session.userId = 1
		session.transport = fake.transport
	}
	
	func play(trackId: Int = 1, source: PlaySource? = nil) throws -> Play {
		var tracker = PlayTracker(track: try track(id: trackId), stream: stream, source: source)
		let start = PlayTracker.Moment(date: Date(timeIntervalSince1970: 1_000_000), uptime: 0)
		tracker.resume(at: start)
		tracker.seek(to: 100.5, at: PlayTracker.Moment(date: start.date + 40, uptime: 40))
		let play = tracker.finish(at: PlayTracker.Moment(date: start.date + 50.25, uptime: 50.25))
		return try #require(play)
	}
	
	func json(_ string: String?) throws -> [String: Any] {
		let string = try #require(string)
		return try #require(try JSONSerialization.jsonObject(with: Data(string.utf8)) as? [String: Any])
	}
	
	/// The fields of a request's form
	nonisolated static func form(_ request: URLRequest) -> [String: String] {
		var components = URLComponents()
		components.percentEncodedQuery = request.httpBody.map { String(decoding: $0, as: UTF8.self) }
		return Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
	}
	
	nonisolated static func ids(_ request: URLRequest) -> [String] {
		let form = form(request)
		return (1...10).compactMap { form["SendMessageBatchRequestEntry.\($0).Id"] }
	}
	
	nonisolated static func reply(accepted: [String] = [], rejected: [String] = [], failed: [String] = []) -> FakeTransport.Answer {
		var entries = accepted.map { "<SendMessageBatchResultEntry><Id>\($0)</Id><MessageId>\(UUID())</MessageId><MD5OfMessageBody>0</MD5OfMessageBody></SendMessageBatchResultEntry>" }
		entries += rejected.map { "<BatchResultErrorEntry><Id>\($0)</Id><Code>InvalidMessageContents</Code><SenderFault>true</SenderFault></BatchResultErrorEntry>" }
		entries += failed.map { "<BatchResultErrorEntry><Id>\($0)</Id><Code>InternalError</Code><SenderFault>false</SenderFault></BatchResultErrorEntry>" }
		return FakeTransport.Answer(statusCode: 200, body: """
			<?xml version="1.0"?>
			<SendMessageBatchResponse xmlns="http://queue.amazonaws.com/doc/2012-11-05/">
			<SendMessageBatchResult>\(entries.joined(separator: "\n"))</SendMessageBatchResult>
			<ResponseMetadata><RequestId>1</RequestId></ResponseMetadata>
			</SendMessageBatchResponse>
			""")
	}
	
	@Test func sendsTidalsEvent() async throws {
		fake.answer { Self.reply(accepted: Self.ids($0)) }
		let play = try play(source: .playlist("list"))
		let report = await session.report([play], appName: "Player", appVersion: "1.2")
		#expect(report.accepted == [play])
		#expect(report.rejected.isEmpty && report.unsent.isEmpty)
		
		let request = try #require(fake.requests.first)
		#expect(fake.requests.count == 1)
		#expect(request.url?.absoluteString == "https://ec.tidal.com/api/event-batch")
		#expect(request.httpMethod == "POST")
		#expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer \(Self.accessToken)")
		
		let form = Self.form(request)
		let entry = "SendMessageBatchRequestEntry.1"
		#expect(form.count == 8)
		#expect(form["\(entry).Id"] == play.eventId.uuidString.lowercased())
		#expect(form["\(entry).MessageAttribute.1.Name"] == "Name")
		#expect(form["\(entry).MessageAttribute.1.Value.DataType"] == "String")
		#expect(form["\(entry).MessageAttribute.1.Value.StringValue"] == "playback_session")
		#expect(form["\(entry).MessageAttribute.2.Name"] == "Headers")
		#expect(form["\(entry).MessageAttribute.2.Value.DataType"] == "String")
		
		let headers = try #require(try json(form["\(entry).MessageAttribute.2.Value.StringValue"]) as? [String: String])
		#expect(headers["app-name"] == "Player")
		#expect(headers["app-version"] == "1.2")
		#expect(headers["authorization"] == Self.accessToken)
		#expect(headers["client-id"] == "client")
		#expect(headers["consent-category"] == "NECESSARY")
		#expect(headers["requested-sent-timestamp"].flatMap(Int.init) != nil)
		
		let event = try json(form["\(entry).MessageBody"])
		#expect(event["group"] as? String == "play_log")
		#expect(event["version"] as? Int == 2)
		#expect(event["ts"] as? Int == 1_000_050_250)
		#expect(event["uuid"] as? String == play.eventId.uuidString.lowercased())
		let user = try #require(event["user"] as? [String: Any])
		#expect(user["id"] as? Int == 7)
		#expect(user["clientId"] as? Int == 42)
		#expect(user["sessionId"] as? String == "s-1")
		let client = try #require(event["client"] as? [String: String])
		#expect(client["token"] == "42")
		#expect(client["version"] == "1.2")
		
		let payload = try #require(event["payload"] as? [String: Any])
		#expect(payload["playbackSessionId"] as? String == play.id.uuidString.lowercased())
		#expect(payload["startTimestamp"] as? Int == 1_000_000_000)
		#expect(payload["startAssetPosition"] as? Double == 0)
		#expect(payload["endTimestamp"] as? Int == 1_000_050_250)
		#expect(payload["endAssetPosition"] as? Double == 110.75)
		#expect(payload["isPostPaywall"] as? Bool == true)
		#expect(payload["productType"] as? String == "TRACK")
		#expect(payload["requestedProductId"] as? String == "1")
		#expect(payload["actualProductId"] as? String == "1")
		#expect(payload["actualAssetPresentation"] as? String == "FULL")
		#expect(payload["actualAudioMode"] as? String == "STEREO")
		#expect(payload["actualQuality"] as? String == "HI_RES_LOSSLESS")
		#expect(payload["sourceType"] as? String == "PLAYLIST")
		#expect(payload["sourceId"] as? String == "list")
		let actions = try #require(payload["actions"] as? [[String: Any]])
		#expect(actions.map { $0["actionType"] as? String } == ["PLAYBACK_STOP", "PLAYBACK_START"])
		#expect(actions.map { $0["assetPosition"] as? Double } == [40, 100.5])
		#expect(actions.map { $0["timestamp"] as? Int } == [1_000_040_000, 1_000_040_000])
	}
	
	@Test(arguments: [
		(.album(2), "ALBUM", "2"), (.mix("m"), "MIX", "m"), (.artist(3), "ARTIST", "3"),
		// On its own
		(nil, "ITEM", "1")
	] as [(PlaySource?, String, String)])
	func namesTheSource(source: PlaySource?, type: String, id: String) throws {
		let payload = PlayEvent.Payload(try play(source: source))
		#expect(payload.sourceType == type)
		#expect(payload.sourceId == id)
	}
	
	/// The token isn't a JWT in some setups, e.g. in tests
	@Test func sendsUserWithoutClaims() throws {
		session.config.accessToken = "Bearer token"
		let parameters = try session.playReportParameters(for: [try play()], appName: "Player", appVersion: "1.2")
		let event = try json(parameters["SendMessageBatchRequestEntry.1.MessageBody"])
		#expect((event["user"] as? [String: Any])?["id"] as? Int == 1)
	}
	
	@Test func sendsTenPlaysAtOnce() async throws {
		fake.answer { Self.reply(accepted: Self.ids($0)) }
		let plays = try (1...23).map { try play(trackId: $0) }
		let report = await session.report(plays, appName: "Player", appVersion: "1.2")
		#expect(fake.requests.map { Self.ids($0).count } == [10, 10, 3])
		#expect(report.accepted == plays)
		
		#expect(await session.report([], appName: "Player", appVersion: "1.2").accepted.isEmpty)
		#expect(fake.requests.count == 3)
	}
	
	@Test func sortsPlaysByTheReply() async throws {
		let plays = try (1...4).map { try play(trackId: $0) }
		let ids = plays.map { $0.eventId.uuidString.lowercased() }
		// The last one is missing
		let reply = Self.reply(accepted: [ids[1]], rejected: [ids[0]], failed: [ids[2]])
		fake.answer { _ in reply }
		let report = await session.report(plays, appName: "Player", appVersion: "1.2")
		#expect(report.accepted == [plays[1]])
		#expect(report.rejected == [plays[0]])
		#expect(report.unsent == [plays[2], plays[3]])
	}
	
	/// E.g. the login page of a Wi-Fi
	@Test(arguments: ["", "<html><body><p>Welcome<br></body></html>", "{}"])
	func keepsPlaysWithoutConfirmation(body: String) async throws {
		fake.answer("POST", 200, body: body)
		let play = try play()
		#expect(await session.report([play], appName: "Player", appVersion: "1.2").unsent == [play])
	}
	
	@Test func stopsAtTheFirstFailure() async throws {
		let plays = try (1...25).map { try play(trackId: $0) }
		let firstId = plays[0].eventId.uuidString.lowercased()
		fake.answer { request in
			let ids = Self.ids(request)
			return ids.contains(firstId) ? Self.reply(accepted: ids) : FakeTransport.Answer(statusCode: 503, body: "")
		}
		let report = await session.report(plays, appName: "Player", appVersion: "1.2")
		#expect(fake.requests.count == 2)
		#expect(report.accepted == Array(plays[..<10]))
		#expect(report.unsent == Array(plays[10...]))
	}
	
	/// Tidal's own apps request the stream and report the play with the same ID
	@Test func requestsStreamsWithTheirPlayId() async throws {
		session.config = Config(accessToken: "token", refreshToken: "refresh", clientID: AuthInformation.PKCEClientID, tokenExpirationDate: .distantFuture)
		let manifest = Data(#"{"codecs":"flac","encryptionType":"NONE","urls":["https://example.com/track.flac"]}"#.utf8).base64EncodedString()
		fake.answer("GET", 200, body: #"{"audioMode":"STEREO","audioQuality":"LOSSLESS","manifestMimeType":"application/vnd.tidal.bts","manifest":"\#(manifest)"}"#)
		let track = try track()
		let stream = try #require(await track.audioStream(session: session, audioQuality: .max, preferDolbyAtmos: false))
		let id = try #require(stream.playbackSessionId)
		#expect(fake.requests.last?.value(forHTTPHeaderField: "x-tidal-streamingsessionid") == id.uuidString.lowercased())
		
		let other = try #require(await track.audioStream(session: session, audioQuality: .max, preferDolbyAtmos: false))
		#expect(other.playbackSessionId != id)
	}
	
	#if DEBUG
	/// The log has the bodies of requests in debug builds
	@Test func redactsTheTokenInTheEvent() async throws {
		_ = await session.report([try play()], appName: "Player", appVersion: "1.2")
		let body = String(decoding: try #require(fake.requests.first?.httpBody), as: UTF8.self)
		#expect(body.contains(Self.accessToken))
		let redacted = Network.redactingSecrets(body)
		#expect(!redacted.contains("eyJ"))
		#expect(redacted.contains("playback_session"))
	}
	#endif
}
