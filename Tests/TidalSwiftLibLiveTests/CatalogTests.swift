//
//  CatalogTests.swift
//  TidalSwiftLibLiveTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

extension LiveTests {
	@Suite struct Tracks {
		@Test func track() async throws {
			let session = try await LiveSession.session()
			let track = try #require(await session.track(trackId: TestItems.trackId))
			
			#expect(track.id == TestItems.trackId)
			#expect(track.title.contains("Get Lucky"))
			#expect(track.album.id == TestItems.albumId)
			#expect(track.duration > 0)
		}
		
		@Test func credits() async throws {
			let session = try await LiveSession.session()
			let credits = try #require(await session.trackCredits(trackId: TestItems.trackId))
			
			#expect(!credits.isEmpty)
			#expect(credits.allSatisfy { !$0.contributors.isEmpty })
		}
		
		@Test func lyrics() async throws {
			let session = try await LiveSession.session()
			let lyrics = try #require(await session.lyrics(trackId: TestItems.lyricsTrackId))
			
			#expect(lyrics.trackId == TestItems.lyricsTrackId)
			#expect(!lyrics.lyrics.isEmpty)
		}
		
		@Test func radio() async throws {
			let session = try await LiveSession.session()
			let tracks = try #require(await session.trackRadio(trackId: TestItems.trackId, limit: 10))
			
			#expect(!tracks.isEmpty)
			#expect(tracks.count <= 10)
		}
	}
	
	@Suite struct Albums {
		@Test func album() async throws {
			let session = try await LiveSession.session()
			let album = try #require(await session.album(albumId: TestItems.albumId))
			
			#expect(album.id == TestItems.albumId)
			#expect(album.title == "Random Access Memories")
			#expect(album.numberOfTracks == TestItems.albumTrackCount)
			#expect(album.releaseDate != nil)
		}
		
		@Test func tracks() async throws {
			let session = try await LiveSession.session()
			let tracks = try #require(await session.albumTracks(albumId: TestItems.albumId))
			
			#expect(tracks.count == TestItems.albumTrackCount)
			#expect(tracks.allSatisfy { $0.album.id == TestItems.albumId })
			#expect(tracks.map(\.trackNumber) == Array(1...TestItems.albumTrackCount))
			#expect(tracks.contains { $0.id == TestItems.trackId })
		}
		
		@Test func otherVersions() async throws {
			let session = try await LiveSession.session()
			let versions = try #require(await session.albumOtherVersions(albumId: TestItems.versionsAlbumId))
			
			#expect(versions.contains { $0.id == TestItems.dolbyAtmosVersionId })
			#expect(!versions.contains { $0.id == TestItems.versionsAlbumId })
		}
		
		@Test func relatedLists() async throws {
			let session = try await LiveSession.session()
			let more = try #require(await session.albumMoreByArtist(albumId: TestItems.albumId))
			let albums = try #require(await session.albumRelatedAlbums(albumId: TestItems.albumId, limit: 50))
			let artists = try #require(await session.albumRelatedArtists(albumId: TestItems.albumId, limit: 50))
			
			#expect(!more.isEmpty)
			#expect(more.allSatisfy { $0.artists?.contains { $0.id == TestItems.artistId } ?? false })
			#expect(!more.contains { $0.id == TestItems.albumId })
			#expect(albums.count > 40)
			#expect(Set(albums.map(\.id)).count == albums.count)
			#expect(albums.allSatisfy { !$0.title.isEmpty && $0.cover != nil })
			#expect(artists.count == 50)
			#expect(!artists.contains { $0.id == TestItems.artistId })
		}
		
		@Test func credits() async throws {
			let session = try await LiveSession.session()
			let credits = try #require(await session.albumCredits(albumId: TestItems.albumId))
			
			#expect(!credits.isEmpty)
		}
	}
	
	@Suite struct Artists {
		@Test func artist() async throws {
			let session = try await LiveSession.session()
			let artist = try #require(await session.artist(artistId: TestItems.artistId))
			
			#expect(artist.id == TestItems.artistId)
			#expect(artist.name == "Daft Punk")
		}
		
		@Test func albums() async throws {
			let session = try await LiveSession.session()
			let albums = try #require(await session.artistAlbums(artistId: TestItems.artistId))
			
			#expect(albums.contains { $0.id == TestItems.albumId })
		}
		
		@Test func singlesAndAppearances() async throws {
			let session = try await LiveSession.session()
			let singles = try #require(await session.artistAlbums(artistId: TestItems.artistId, filter: .epsAndSingles))
			let appearances = try #require(await session.artistAlbums(artistId: TestItems.artistId, filter: .appearances))
			
			#expect(!singles.isEmpty)
			#expect(!singles.contains { $0.id == TestItems.albumId })
			#expect(!appearances.contains { $0.id == TestItems.albumId })
		}
		
		/// The page has one version of each release, the other lists have them all
		@Test func pageAlbums() async throws {
			let session = try await LiveSession.session()
			let albums = try #require(await session.artistAlbums(artistId: TestItems.versionsArtistId))
			let pageAlbums = try #require(await session.artistPageAlbums(artistId: TestItems.versionsArtistId))
			let singles = try #require(await session.artistAlbums(artistId: TestItems.versionsArtistId, filter: .epsAndSingles))
			let pageSingles = try #require(await session.artistPageEpsAndSingles(artistId: TestItems.versionsArtistId))
			
			#expect(pageAlbums.contains { $0.id == TestItems.versionsAlbumId })
			#expect(!pageAlbums.contains { $0.id == TestItems.dolbyAtmosVersionId })
			#expect(albums.contains { $0.id == TestItems.dolbyAtmosVersionId })
			#expect(pageAlbums.count < albums.count)
			#expect(!pageSingles.isEmpty)
			#expect(pageSingles.count < singles.count)
		}
		
		/// More than a page of them
		@Test func pageAppearances() async throws {
			let session = try await LiveSession.session()
			let appearances = try #require(await session.artistPageAppearances(artistId: TestItems.versionsArtistId, limit: 120))
			
			#expect(appearances.count == 120)
			#expect(Set(appearances.map(\.id)).count == 120)
		}
		
		@Test func liveAlbums() async throws {
			let session = try await LiveSession.session()
			let live = try #require(await session.artistLiveAlbums(artistId: TestItems.artistId))
			
			#expect(!live.isEmpty)
			#expect(!live.contains { $0.id == TestItems.albumId })
		}
		
		@Test func compilations() async throws {
			let session = try await LiveSession.session()
			let compilations = try #require(await session.artistCompilations(artistId: TestItems.artistId))
			
			#expect(!compilations.isEmpty)
		}
		
		@Test func playlists() async throws {
			let session = try await LiveSession.session()
			let playlists = try #require(await session.artistPlaylists(artistId: TestItems.artistId))
			
			#expect(playlists.contains { $0.uuid == TestItems.playlistId })
			#expect(Set(playlists.map(\.uuid)).count == playlists.count)
		}
		
		@Test func topTracks() async throws {
			let session = try await LiveSession.session()
			let tracks = try #require(await session.artistTopTracks(artistId: TestItems.artistId, limit: 10))
			
			#expect(!tracks.isEmpty)
			#expect(tracks.count <= 10)
		}
		
		@Test func videos() async throws {
			let session = try await LiveSession.session()
			let videos = try #require(await session.artistVideos(artistId: TestItems.artistId))
			
			#expect(videos.contains { $0.id == TestItems.videoId })
		}
		
		@Test func similar() async throws {
			let session = try await LiveSession.session()
			let artists = try #require(await session.artistSimilar(artistId: TestItems.similarArtistId))
			
			#expect(!artists.isEmpty)
			#expect(!artists.contains { $0.id == TestItems.similarArtistId })
		}
		
		@Test func fansAlsoLike() async throws {
			let session = try await LiveSession.session()
			let artists = try #require(await session.artistFansAlsoLike(artistId: TestItems.similarArtistId, limit: 60))
			
			#expect(artists.count == 60)
			#expect(Set(artists.map(\.id)).count == 60)
			#expect(!artists.contains { $0.id == TestItems.similarArtistId })
		}
		
		@Test func radio() async throws {
			let session = try await LiveSession.session()
			let tracks = try #require(await session.artistRadio(artistId: TestItems.artistId))
			#expect(!tracks.isEmpty)
			
			let page = try #require(await session.artistRadio(artistId: TestItems.artistId, limit: 10, offset: 10))
			#expect(page.count == 10)
		}
	}
	
	@Suite struct Playlists {
		@Test func playlist() async throws {
			let session = try await LiveSession.session()
			let playlist = try #require(await session.playlist(playlistId: TestItems.playlistId))
			
			#expect(playlist.uuid == TestItems.playlistId)
			#expect(playlist.title.contains("Daft Punk"))
			#expect(playlist.numberOfTracks > 0)
		}
		
		@Test func tracks() async throws {
			let session = try await LiveSession.session()
			let playlist = try #require(await session.playlist(playlistId: TestItems.playlistId))
			let tracks = try #require(await session.playlistTracks(playlistId: TestItems.playlistId))
			
			#expect(tracks.count == playlist.numberOfTracks)
		}
		
		@Test func items() async throws {
			let session = try await LiveSession.session()
			let playlist = try #require(await session.playlist(playlistId: TestItems.playlistId))
			let items = try #require(await session.playlistItems(playlistId: TestItems.playlistId))
			
			#expect(items.count == playlist.numberOfTracks + playlist.numberOfVideos)
			#expect(Set(items.map(\.id)).count == items.count)
		}
		
		/// Tidal returns at most 100 items per page
		@Test func itemsOfLargePlaylist() async throws {
			let session = try await LiveSession.session()
			let playlist = try #require(await session.playlist(playlistId: TestItems.largePlaylistId))
			try #require(playlist.numberOfTracks + playlist.numberOfVideos > 100, "The playlist is no longer large enough")
			let items = try #require(await session.playlistItems(playlistId: TestItems.largePlaylistId))
			let tracks = try #require(await session.playlistTracks(playlistId: TestItems.largePlaylistId))
			
			#expect(items.count == playlist.numberOfTracks + playlist.numberOfVideos)
			#expect(tracks.count == items.count)
			#expect(Set(items.map(\.id)).count == items.count)
		}
		
		@Test func export() async throws {
			let session = try await LiveSession.session()
			let export = try #require(await session.exportPlaylist(playlistId: TestItems.playlistId))
			let items = try #require(await session.playlistItems(playlistId: TestItems.playlistId))
			
			#expect(export.uuid == TestItems.playlistId)
			#expect(export.items.map(\.id) == items.map(\.mediaId))
			#expect(export.items.allSatisfy { $0.type == .video || $0.isrc != nil })
			#expect(try PlaylistExport(data: export.data()).items.count == items.count)
		}
		
		/// Finds a track again by its recording
		@Test func tracksByIsrc() async throws {
			let session = try await LiveSession.session()
			let track = try #require(await session.track(trackId: TestItems.trackId))
			let isrc = try #require(track.isrc)
			let tracks = try #require(await session.tracks(isrc: isrc))
			
			#expect(tracks.contains { $0.id == track.id })
			#expect(tracks.allSatisfy { $0.isrc == isrc })
		}
	}
	
	@Suite struct Videos {
		@Test func video() async throws {
			let session = try await LiveSession.session()
			let video = try #require(await session.video(videoId: TestItems.videoId))
			
			#expect(video.id == TestItems.videoId)
			#expect(video.title == "Lose Yourself to Dance")
			#expect(video.duration > 0)
		}
	}
	
	@Suite struct Search {
		@Test func search() async throws {
			let session = try await LiveSession.session()
			let results = try #require(await session.search(for: "Daft Punk Get Lucky", limit: 10))
			
			#expect(results.artists.contains { $0.id == TestItems.artistId })
			#expect(!results.tracks.isEmpty)
			#expect(results.tracks.count <= 10)
			#expect(!results.albums.isEmpty)
		}
		
		@Test func paging() async throws {
			let session = try await LiveSession.session()
			let first = try #require(await session.search(for: "Daft Punk", limit: 5))
			let second = try #require(await session.search(for: "Daft Punk", limit: 5, offset: 5))
			
			#expect(first.tracks.count == 5)
			#expect(Set(first.tracks.map(\.id)).isDisjoint(with: second.tracks.map(\.id)))
		}
	}
}
