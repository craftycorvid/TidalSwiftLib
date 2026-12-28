//
//  ArtistPage.swift
//  TidalSwiftLib
//

import Foundation

/// A list on an artist's page in Tidal's own apps
enum ArtistPageList: String {
	case albums = "ARTIST_ALBUMS"
	/// "Appears On"
	case appearances = "ARTIST_APPEARS_ON"
	case compilations = "ARTIST_COMPILATIONS"
	case epsAndSingles = "ARTIST_TOP_SINGLES"
	/// "Fans Also Like"
	case fansAlsoLike = "ARTIST_SIMILAR_ARTISTS"
	case liveAlbums = "ARTIST_LIVE_ALBUMS"
	case playlists = "ARTIST_PLAYLIST"
}

/// Tidal answers `400` for more items of a page's list at once
private let maximumPageSize = 50

extension Session {
	/// The albums of the artist's page, without the live albums and compilations, newest first. It has one version of each release, usually the explicit one in the best stereo quality, while ``artistAlbums(artistId:filter:order:orderDirection:limit:offset:)`` has all of them.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistPageAlbums(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.albums, artistId: artistId).compactMap(\.item?.album)
	}
	
	/// The EPs and singles of the artist's page, newest first. Like ``artistPageAlbums(artistId:)``, it has one version of each release, unlike ``ArtistAlbumFilter/epsAndSingles``.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistPageEpsAndSingles(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.epsAndSingles, artistId: artistId).compactMap(\.item?.album)
	}
	
	/// The other artists' albums the artist appears on, newest first. Like ``artistPageAlbums(artistId:)``, it has one version of each release, unlike ``ArtistAlbumFilter/appearances``.
	///
	/// Some artists have hundreds, which takes a few seconds as Tidal gives 50 at a time.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistPageAppearances(artistId: Int, limit: Int = 999) async -> [Album]? {
		try? await artistPageItems(.appearances, artistId: artistId, limit: limit).compactMap(\.item?.album)
	}
	
	/// The live albums, in the order of the artist's page. ``artistAlbums(artistId:filter:order:orderDirection:limit:offset:)`` has them among the other albums, without telling which ones are live.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistLiveAlbums(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.liveAlbums, artistId: artistId).compactMap(\.item?.album)
	}
	
	/// The artist's own compilations, like a best-of, in the order of the artist's page. ``artistAlbums(artistId:filter:order:orderDirection:limit:offset:)`` has them among the other albums, and compilations of several artists as ``ArtistAlbumFilter/appearances``.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistCompilations(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.compilations, artistId: artistId).compactMap(\.item?.album)
	}
	
	/// The artists Tidal shows as "Fans Also Like" on the artist's page. ``artistSimilar(artistId:)`` is an older list with other artists.
	/// - Note: Tidal leaves out the artists' `url` here
	public func artistFansAlsoLike(artistId: Int, limit: Int = 999) async -> [Artist]? {
		try? await artistPageItems(.fansAlsoLike, artistId: artistId, limit: limit).compactMap(\.item?.artist)
	}
	
	/// The playlists on the artist's page, mostly Tidal's own, which feature the artist. Tidal gives 50 at most.
	/// - Note: Tidal leaves out their popularity here, so it's 0
	public func artistPlaylists(artistId: Int) async -> [Playlist]? {
		// Tidal ignores the offset for this list, so a second page would be the first one again
		try? await artistPageItems(.playlists, artistId: artistId, limit: maximumPageSize).compactMap(\.item?.playlist)
	}
	
	/// The other versions of the album on its page, like the clean one, the one in Dolby Atmos or a deluxe edition. Lossless versions of an album in Hi-Res are left out.
	/// - Note: Tidal leaves out the albums' `url` here
	public func albumOtherVersions(albumId: Int) async -> [Album]? {
		try? await pageItems("album/ALBUM_OTHER_VERSIONS", parameters: ["albumId": "\(albumId)"]).compactMap(\.item?.album)
	}
	
	/// What the pages of Tidal's own apps need besides `Network.clientVersionHeader`
	var pageParameters: [String: String] {
		var parameters = ["locale": "en_US", "deviceType": "BROWSER", "platform": "WEB"]
		parameters["countryCode"] = countryCode
		return parameters
	}
	
	private func artistPageItems(_ list: ArtistPageList, artistId: Int, limit: Int = 999) async throws -> [PageEntry] {
		try await pageItems("artist/\(list.rawValue)", parameters: ["artistId": "\(artistId)"], limit: limit)
	}
	
	/// Reads a list page by page. Tidal gives no total, so a page that isn't full is the last one.
	private func pageItems(_ list: String, parameters listParameters: [String: String], limit: Int = 999) async throws -> [PageEntry] {
		let url = URL(string: "\(AuthInformation.APIv2Location)/\(list)/view-all")!
		var parameters = pageParameters.merging(listParameters) { $1 }
		
		var items: [PageEntry] = []
		while items.count < limit {
			let pageSize = min(limit - items.count, maximumPageSize)
			parameters["limit"] = "\(pageSize)"
			parameters["offset"] = "\(items.count)"
			let page: PageList = try await get(url: url, parameters: parameters, headers: Network.clientVersionHeader, decoder: .v2)
			items += page.items
			if page.items.count < pageSize {
				break
			}
		}
		return items
	}
}
