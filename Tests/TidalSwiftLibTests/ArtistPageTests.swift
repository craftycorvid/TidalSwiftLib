//
//  ArtistPageTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

/// The lists of an artist's and an album's page against a fake Tidal
@MainActor
struct ArtistPageTests {
	let fake = FakeTransport()
	let session: Session
	
	init() {
		session = Session(config: Config(accessToken: "token", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.countryCode = "DE"
		session.userId = 1
		session.transport = fake.transport
	}
	
	/// An album as the artist's page lists it
	nonisolated static func album(_ id: Int) -> String {
		#"""
		{"type":"ALBUM","following":false,"data":{"id":\#(id),"title":"Album \#(id)","artists":[{"id":7,"name":"Artist","handle":null,"picture":"picture","main":true,"userId":null}],
		"duration":4113,"cover":"cover","vibrantColor":"#dbd8ab","videoCover":null,"copyright":"(P) 2005","numberOfVolumes":1,"numberOfTracks":17,"numberOfVideos":0,"popularity":24,
		"doublePopularity":0.24,"version":null,"releaseDate":"2006-02-14","type":"ALBUM","explicit":true,"upc":"0","audioQuality":"LOSSLESS",
		"masterAlbum":{"id":"master","releaseDate":"2006-02-14","categories":["LIVE"]},"allowStreaming":true,"streamStartDate":"2021-04-09T00","streamReady":true,"payToStream":false,
		"audioModes":["STEREO"],"adSupportedStreamReady":true,"mediaMetadata":{"tags":["LOSSLESS"]},"djReady":true,"stemReady":false,"upload":false,"accessType":"PUBLIC"}}
		"""#
	}
	
	/// An artist as the artist's page lists it
	nonisolated static func artist(_ id: Int) -> String {
		#"""
		{"type":"ARTIST","following":false,"data":{"id":\#(id),"name":"Artist \#(id)","picture":"picture","popularity":39,"doublePopularity":0.39,"artistTypes":["ARTIST","CONTRIBUTOR"],
		"artistRoles":[{"categoryId":-1,"category":"Artist"}],"mixes":{"ARTIST_MIX":"mix"},"vibrantColor":"#FFFFFF","selectedAlbumCoverFallback":null,"handle":null,"userId":null,
		"artworkId":null,"spotlighted":false,"contributionsEnabled":false,"cashAppOnboarded":false}}
		"""#
	}
	
	/// A playlist as the artist's page lists it
	nonisolated static func playlist(_ id: Int) -> String {
		#"""
		{"type":"PLAYLIST","following":false,"numberOfFollowers":0,"data":{"id":\#(id),"uuid":"playlist-\#(id)","trn":"trn:playlist:playlist-\#(id)","type":"EDITORIAL","title":"Playlist \#(id)",
		"creator":{"id":0,"name":null,"picture":null,"type":"TIDAL"},"sharingLevel":"PUBLIC","description":"Description","image":"image","squareImage":"square","popularity":null,
		"url":"http://www.tidal.com/playlist/playlist-\#(id)","created":"2017-07-10T17:48:21.683+0000","lastUpdated":"2026-05-05T13:57:46.206+0000","duration":7320,"numberOfTracks":26,
		"numberOfVideos":0,"promotedArtists":[{"id":7,"name":"Artist","type":"MAIN"}],"status":"READY","userId":1}}
		"""#
	}
	
	/// Answers with these items, in pages as large as requested
	func answer(_ items: [String]) {
		fake.answer { request in
			let query = Self.query(of: request)
			guard let limit = query["limit"].flatMap(Int.init), let offset = query["offset"].flatMap(Int.init) else {
				return .init(statusCode: 400, body: "")
			}
			return .init(statusCode: 200, body: #"{"title":"List","items":[\#(items.dropFirst(offset).prefix(limit).joined(separator: ","))]}"#)
		}
	}
	
	nonisolated static func query(of request: URLRequest) -> [String: String] {
		let items = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems } ?? []
		return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
	}
	
	@Test func listsAlbums() async throws {
		answer([Self.album(1), Self.album(2)])
		let albums = try #require(await session.artistPageAlbums(artistId: 7))
		
		#expect(albums.map(\.id) == [1, 2])
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_ALBUMS/view-all")
	}
	
	@Test func listsEpsAndSingles() async throws {
		answer([Self.album(1)])
		let albums = try #require(await session.artistPageEpsAndSingles(artistId: 7))
		
		#expect(albums.map(\.id) == [1])
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_TOP_SINGLES/view-all")
	}
	
	@Test func listsAppearances() async throws {
		answer((0..<120).map(Self.album))
		let albums = try #require(await session.artistPageAppearances(artistId: 7, limit: 60))
		
		#expect(albums.map(\.id) == Array(0..<60))
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_APPEARS_ON/view-all")
	}
	
	@Test func listsLiveAlbums() async throws {
		answer([Self.album(1), Self.album(2)])
		let albums = try #require(await session.artistLiveAlbums(artistId: 7))
		
		#expect(albums.map(\.id) == [1, 2])
		#expect(albums.first?.title == "Album 1")
		#expect(albums.first?.artists?.map(\.id) == [7])
		#expect(albums.first?.releaseDate == Date(timeIntervalSince1970: 1_139_875_200))
		
		let request = try #require(fake.requests.first)
		#expect(fake.requests.count == 1)
		#expect(request.url?.path() == "/v2/artist/ARTIST_LIVE_ALBUMS/view-all")
		#expect(Self.query(of: request)["artistId"] == "7")
		// Tidal rejects the request without it
		#expect(request.value(forHTTPHeaderField: "x-tidal-client-version") != nil)
	}
	
	@Test func listsCompilations() async throws {
		answer([Self.album(1)])
		let albums = try #require(await session.artistCompilations(artistId: 7))
		
		#expect(albums.map(\.id) == [1])
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_COMPILATIONS/view-all")
	}
	
	@Test func listsFansAlsoLike() async throws {
		answer([Self.artist(1), Self.artist(2)])
		let artists = try #require(await session.artistFansAlsoLike(artistId: 7))
		
		#expect(artists.map(\.id) == [1, 2])
		#expect(artists.first?.name == "Artist 1")
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_SIMILAR_ARTISTS/view-all")
	}
	
	@Test func stopsAtLimit() async throws {
		answer((0..<120).map(Self.artist))
		let artists = try #require(await session.artistFansAlsoLike(artistId: 7, limit: 60))
		
		#expect(artists.map(\.id) == Array(0..<60))
		#expect(fake.requests.map { Self.query(of: $0)["limit"] } == ["50", "10"])
	}
	
	@Test func listsPlaylists() async throws {
		answer([Self.playlist(1), Self.playlist(2)])
		let playlists = try #require(await session.artistPlaylists(artistId: 7))
		
		#expect(playlists.map(\.uuid) == ["playlist-1", "playlist-2"])
		#expect(playlists.first?.title == "Playlist 1")
		#expect(playlists.first?.type == .editorial)
		#expect(fake.requests.first?.url?.path() == "/v2/artist/ARTIST_PLAYLIST/view-all")
	}
	
	/// Tidal answers every offset with the first playlists
	@Test func readsPlaylistsOnce() async throws {
		let items = (0..<50).map(Self.playlist).joined(separator: ",")
		fake.answer("GET", 200, body: #"{"items":[\#(items)]}"#)
		let playlists = try #require(await session.artistPlaylists(artistId: 7))
		
		#expect(playlists.count == 50)
		#expect(fake.requests.count == 1)
	}
	
	@Test(arguments: [0, 49, 50, 51, 120])
	func readsAllPages(count: Int) async throws {
		answer((0..<count).map(Self.album))
		let albums = try #require(await session.artistLiveAlbums(artistId: 7))
		
		#expect(albums.map(\.id) == Array(0..<count))
		#expect(fake.requests.count == count / 50 + 1)
		// Tidal rejects more
		#expect(fake.requests.allSatisfy { Self.query(of: $0)["limit"] == "50" })
	}
	
	@Test func listsOtherVersionsOfAlbum() async throws {
		answer([Self.album(1), Self.album(2)])
		let albums = try #require(await session.albumOtherVersions(albumId: 5))
		
		#expect(albums.map(\.id) == [1, 2])
		let request = try #require(fake.requests.first)
		#expect(fake.requests.count == 1)
		#expect(request.url?.path() == "/v2/album/ALBUM_OTHER_VERSIONS/view-all")
		#expect(Self.query(of: request)["albumId"] == "5")
		#expect(Self.query(of: request)["artistId"] == nil)
		#expect(request.value(forHTTPHeaderField: "x-tidal-client-version") != nil)
	}
	
	@Test func failsIfOtherVersionsAreRejected() async {
		fake.answer("GET", 400)
		#expect(await session.albumOtherVersions(albumId: 5) == nil)
	}
	
	@Test func listsMoreAlbumsByArtist() async throws {
		answer((0..<120).map(Self.album))
		let albums = try #require(await session.albumMoreByArtist(albumId: 5, limit: 60))
		
		#expect(albums.map(\.id) == Array(0..<60))
		#expect(fake.requests.first?.url?.path() == "/v2/album/ALBUM_MORE_BY_ARTIST/view-all")
		#expect(fake.requests.allSatisfy { Self.query(of: $0)["albumId"] == "5" })
	}
	
	@Test func listsRelatedArtists() async throws {
		answer([Self.artist(1), Self.artist(2)])
		let artists = try #require(await session.albumRelatedArtists(albumId: 5))
		
		#expect(artists.map(\.id) == [1, 2])
		#expect(fake.requests.first?.url?.path() == "/v2/album/ALBUM_RELATED_ARTISTS/view-all")
	}
	
	/// An album as the related ones are listed
	nonisolated static func emptyAlbum(_ id: Int) -> String {
		#"""
		{"type":"ALBUM","following":false,"latestRelease":false,"data":{"id":\#(id),"title":null,"artists":null,"duration":0,"cover":null,"numberOfTracks":0,"popularity":0,"releaseDate":null,
		"type":null,"explicit":false,"audioQuality":null,"allowStreaming":false,"streamStartDate":null,"streamReady":false,"audioModes":null,"mediaMetadata":null}}
		"""#
	}
	
	/// Tidal lists them with nothing but their IDs, so they're loaded in a second request
	@Test func listsRelatedAlbums() async throws {
		fake.answer { request in
			if request.url?.path() == "/v1/albums" {
				// Without the album that isn't available anymore
				return .init(statusCode: 200, body: #"[{"id":3,"title":"Three"},{"id":1,"title":"One"}]"#)
			}
			return .init(statusCode: 200, body: #"{"items":[\#([3, 2, 1].map(Self.emptyAlbum).joined(separator: ","))]}"#)
		}
		let albums = try #require(await session.albumRelatedAlbums(albumId: 5, limit: 50))
		
		#expect(albums.map(\.title) == ["Three", "One"])
		#expect(fake.requests.map { $0.url?.path() } == ["/v2/album/ALBUM_RELATED_ALBUMS/view-all", "/v1/albums"])
		#expect(fake.requests.last.map(Self.query)?["ids"] == "3,2,1")
	}
	
	@Test func listsNoRelatedAlbums() async throws {
		answer([])
		#expect(await session.albumRelatedAlbums(albumId: 5) == [])
		#expect(fake.requests.count == 1)
	}
	
	/// An empty list would look as if there were no related albums
	@Test func failsIfRelatedAlbumsCannotBeLoaded() async {
		fake.answer { request in
			request.url?.path() == "/v1/albums" ? .init(statusCode: 500, body: "") : .init(statusCode: 200, body: #"{"items":[\#(Self.emptyAlbum(1))]}"#)
		}
		#expect(await session.albumRelatedAlbums(albumId: 5) == nil)
	}
	
	@Test func skipsItemsOfOtherTypes() async throws {
		answer([#"{"type":"SOMETHING_NEW","data":{"id":"x"}}"#, Self.album(1)])
		let albums = try #require(await session.artistLiveAlbums(artistId: 7))
		#expect(albums.map(\.id) == [1])
	}
	
	/// An empty list would look as if there were no live albums
	@Test func failsForUnreadableAlbum() async {
		answer([Self.album(1), #"{"type":"ALBUM","data":{"id":2}}"#])
		#expect(await session.artistLiveAlbums(artistId: 7) == nil)
	}
	
	@Test func failsIfRejected() async {
		fake.answer("GET", 400)
		#expect(await session.artistLiveAlbums(artistId: 7) == nil)
	}
}
