//
//  FeedTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

/// The feed against a fake Tidal
@MainActor
struct FeedTests {
	let fake = FakeTransport()
	let session: Session
	
	init() {
		session = Session(config: Config(accessToken: "token", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.countryCode = "DE"
		session.userId = 1
		session.transport = fake.transport
	}
	
	/// A new release as the feed lists it, without a `url`
	nonisolated static func release(_ id: Int, type: String = "ALBUM", occurredAt: String = "2026-12-18T00:00:00.000Z", seen: Bool = true) -> String {
		#"""
		{"followableActivity":{"activityType":"NEW_ALBUM_RELEASE","occurredAt":"\#(occurredAt)","album":{"id":\#(id),"title":"Album \#(id)","type":"\#(type)","cover":"cover","videoCover":null,
		"artists":[{"id":7,"name":"Artist","handle":null,"picture":"picture","main":true,"userId":null}],"mainArtists":[{"id":7,"name":"Artist"}],"audioQuality":"LOSSLESS","audioModes":["STEREO"],
		"mediaMetadata":{"tags":["LOSSLESS","HIRES_LOSSLESS"]},"releaseDate":"2026-12-18","streamStartDate":"2026-12-18T05:00:00.000Z","numberOfTracks":10,"numberOfVideos":0,"numberOfVolumes":1,
		"explicit":false,"allowStreaming":true,"streamReady":true,"upload":false}},"seen":\#(seen)}
		"""#
	}
	
	func answer(_ activities: [String]) {
		fake.answer { request in
			guard request.url?.path() == "/v2/feed/activities" else {
				return .init(statusCode: 404, body: "")
			}
			return .init(statusCode: 200, body: #"{"activities":[\#(activities.joined(separator: ","))],"stats":{"totalNotSeenActivities":1}}"#)
		}
	}
	
	@Test func listsReleases() async throws {
		answer([Self.release(2, type: "SINGLE", seen: false), Self.release(1, occurredAt: "2026-10-01T00:00:00.000Z")])
		
		let activities = try #require(await session.feed())
		
		#expect(activities.map(\.album.id) == [2, 1])
		#expect(activities.map(\.album.type) == ["SINGLE", "ALBUM"])
		#expect(activities.map(\.isSeen) == [false, true])
		#expect(activities.map(\.date) == [Date(timeIntervalSince1970: 1_797_552_000), Date(timeIntervalSince1970: 1_790_812_800)])
		let album = try #require(activities.first?.album)
		#expect(album.title == "Album 2")
		#expect(album.artists?.first?.name == "Artist")
		#expect(album.hasHiRes)
		#expect(album.releaseDate == Date(timeIntervalSince1970: 1_797_552_000))
	}
	
	/// Tidal could add other kinds, which have no album
	@Test func leavesOutOtherActivities() async throws {
		answer([#"{"followableActivity":{"activityType":"NEW_SOMETHING","occurredAt":"2026-12-18T00:00:00.000Z","something":{"id":3}},"seen":false}"#, #"{"seen":true}"#, Self.release(1)])
		
		#expect(await session.feed()?.map(\.album.id) == [1])
	}
	
	@Test func canBeEmpty() async {
		answer([])
		#expect(await session.feed() == [])
	}
	
	@Test func failsWithoutAnswer() async {
		fake.answer { _ in .init(statusCode: 500, body: "") }
		#expect(await session.feed() == nil)
	}
}
