//
//  HomeFeedTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

/// The home page against a fake Tidal
@MainActor
struct HomeFeedTests {
	let fake = FakeTransport()
	let session: Session
	
	init() {
		session = Session(config: Config(accessToken: "token", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.countryCode = "DE"
		session.userId = 1
		session.transport = fake.transport
	}
	
	/// A track as the home page lists it, without a `url`
	nonisolated static let track = #"""
		{"type":"TRACK","following":false,"data":{"id":5,"title":"Track","duration":200,"replayGain":-8.1,"peak":0.98,"allowStreaming":true,"streamReady":true,"streamStartDate":"2021-04-09T00",
		"payToStream":false,"trackNumber":3,"volumeNumber":1,"version":null,"popularity":20,"copyright":"(P) 2021","isrc":"X","editable":false,"explicit":false,"audioQuality":"LOSSLESS",
		"audioModes":["STEREO"],"mediaMetadata":{"tags":["LOSSLESS"]},"artists":[{"id":7,"name":"Artist","handle":null,"picture":"picture","main":true,"userId":null}],
		"album":{"id":1,"title":"Album","cover":"cover","vibrantColor":"#dbd8ab","videoCover":null,"releaseDate":"2021-04-09"},"mixes":{"TRACK_MIX":"mix"}}}
		"""#
	
	nonisolated static func mix(type: String) -> String {
		#"""
		{"type":"MIX","following":false,"data":{"id":"mix-\#(type)","type":"\#(type)","titleTextInfo":{"text":"Mix","color":"#FFFFFF"},"subtitleTextInfo":{"text":"Artists","color":"#FFFFFF"},
		"shortSubtitleTextInfo":{"text":"Short","color":"#FFFFFF"},"description":{"text":null,"color":null},"sortType":"X","updated":1766700000000,"isStableId":true,
		"mixImages":[{"size":"SMALL","width":320,"height":320,"url":"https://example.com/320.jpg"},{"size":"LARGE","width":1500,"height":1500,"url":"https://example.com/1500.jpg"}],
		"detailMixImages":[]}}
		"""#
	}
	
	nonisolated static func module(_ id: String, header: String = "null", viewAll: String? = nil, _ items: [String]) -> String {
		#"{"type":"HORIZONTAL_LIST","moduleId":"\#(id)","title":"Title of \#(id)","subtitle":null,"header":\#(header),"viewAll":\#(viewAll.map { #""\#($0)""# } ?? "null"),"items":[\#(items.joined(separator: ","))]}"#
	}
	
	/// Answers with a part of the home page for each cursor, with nil for the first one
	/// - Parameter list: The items of a whole list for the parameters of the request
	func answer(_ parts: [String?: (modules: [String], next: String?)], list: @escaping @Sendable ([String: String]) -> [String] = { _ in [] }) {
		fake.answer { request in
			if request.url?.path().hasSuffix("/view-all") == true {
				let items = list(ArtistPageTests.query(of: request)).joined(separator: ",")
				return .init(statusCode: 200, body: #"{"title":"A","itemLayout":"GRID","filters":[],"items":[\#(items)]}"#)
			}
			guard let part = parts[ArtistPageTests.query(of: request)["cursor"]] else {
				return .init(statusCode: 400, body: "")
			}
			let cursor = part.next.map { #""\#($0)""# } ?? "null"
			return .init(statusCode: 200, body: #"{"uuid":"x","header":null,"page":{"cursor":\#(cursor)},"items":[\#(part.modules.joined(separator: ","))]}"#)
		}
	}
	
	@Test func readsAllParts() async throws {
		answer([
			nil: ([Self.module("A", [ArtistPageTests.album(1)])], "next"),
			"next": ([Self.module("B", [ArtistPageTests.artist(2)])], nil),
		])
		let modules = try #require(await session.homeFeed())
		
		#expect(modules.map(\.id) == ["A", "B"])
		#expect(modules.first?.title == "Title of A")
		#expect(fake.requests.count == 2)
		#expect(fake.requests.allSatisfy { $0.url?.path() == "/v2/home/feed/static" })
		// Tidal rejects the request without it
		#expect(fake.requests.allSatisfy { $0.value(forHTTPHeaderField: "x-tidal-client-version") != nil })
	}
	
	@Test(arguments: [(HomeFeed.forYou, "static"), (.staffPicks, "editorial"), (.uploads, "uploads")])
	func loadsFeed(feed: HomeFeed, path: String) async throws {
		answer([nil: ([], nil)])
		#expect(await session.homeFeed(feed) == [])
		#expect(fake.requests.first?.url?.path() == "/v2/home/feed/\(path)")
	}
	
	@Test func readsAllKindsOfItems() async throws {
		answer([nil: ([Self.module("A", [ArtistPageTests.album(1), ArtistPageTests.artist(2), ArtistPageTests.playlist(3), Self.track, Self.mix(type: "DAILY_MIX")])], nil)])
		let items = try #require(await session.homeFeed()?.first?.items)
		
		#expect(items.map(\.id) == ["album-1", "artist-2", "playlist-playlist-3", "track-5", "mix-mix-DAILY_MIX"])
		let track = try #require(items[3].track)
		#expect(track.url.absoluteString == "http://www.tidal.com/track/5")
		#expect(track.album.title == "Album")
		let mix = try #require(items[4].mix)
		#expect(mix.title == "Mix")
		#expect(mix.subTitle == "Artists")
		#expect(mix.imageUrl(resolution: 480)?.absoluteString == "https://example.com/1500.jpg")
	}
	
	@Test(arguments: [("DAILY_MIX", MixType.audio), ("NEW_RELEASE_MIX", .newArrivals), ("ARTIST_MIX", .artist), ("SOMETHING_NEW", .other)])
	func readsKindOfMix(name: String, type: MixType) async throws {
		answer([nil: ([Self.module("A", [Self.mix(type: name)])], nil)])
		#expect(await session.homeFeed()?.first?.items.first?.mix?.mixType == type)
	}
	
	@Test func readsContext() async throws {
		answer([nil: ([Self.module("A", header: ArtistPageTests.album(9), [ArtistPageTests.album(1)])], nil)])
		#expect(await session.homeFeed()?.first?.context?.album?.id == 9)
	}
	
	@Test func skipsUnreadableItemsAndEmptyLists() async throws {
		let unreadable = [#"{"type":"SOMETHING_NEW","data":{"id":"x"}}"#, #"{"type":"ALBUM","data":{"id":2}}"#]
		answer([nil: ([Self.module("A", unreadable + [ArtistPageTests.album(1)]), Self.module("B", unreadable), Self.module("C", [])], nil)])
		let modules = try #require(await session.homeFeed())
		
		#expect(modules.map(\.id) == ["A"])
		#expect(modules.first?.items.map(\.id) == ["album-1"])
	}
	
	@Test func failsIfRejected() async {
		// Also for a later part
		answer([nil: ([Self.module("A", [ArtistPageTests.album(1)])], "unknown")])
		#expect(await session.homeFeed() == nil)
	}
	
	@Test func loadsAllItems() async throws {
		answer([nil: ([Self.module("A", viewAll: "home/pages/A/view-all?itemId=space%20punk&rankingToken=a%2Fb", [ArtistPageTests.album(1)]), Self.module("B", [ArtistPageTests.album(2)])], nil)]) { _ in
			[ArtistPageTests.album(1), ArtistPageTests.album(3)]
		}
		let modules = try #require(await session.homeFeed())
		try #require(modules.count == 2)
		#expect(modules.map(\.isComplete) == [false, true])
		
		#expect(await session.homeFeedItems(of: modules[0])?.map(\.id) == ["album-1", "album-3"])
		let request = try #require(fake.requests.last)
		#expect(request.url?.path() == "/v2/home/pages/A/view-all")
		#expect(ArtistPageTests.query(of: request)["itemId"] == "space punk")
		#expect(ArtistPageTests.query(of: request)["rankingToken"] == "a/b")
		#expect(ArtistPageTests.query(of: request)["limit"] == nil)
		
		// There's nothing more to load
		let count = fake.requests.count
		#expect(await session.homeFeedItems(of: modules[1])?.map(\.id) == ["album-2"])
		#expect(fake.requests.count == count)
	}
	
	/// Some lists are empty without a limit
	@Test func asksAgainWithLimit() async throws {
		answer([nil: ([Self.module("A", viewAll: "home/pages/A/view-all", [ArtistPageTests.album(1)])], nil)]) { query in
			query["limit"] == "50" ? [ArtistPageTests.album(1)] : []
		}
		let module = try #require(await session.homeFeed()?.first)
		#expect(await session.homeFeedItems(of: module)?.map(\.id) == ["album-1"])
	}
}
