//
//  ArtistPage.swift
//  TidalSwiftLib
//

import Foundation

/// A list on an artist's page in Tidal's own apps
enum ArtistPageList: String {
	case compilations = "ARTIST_COMPILATIONS"
	/// "Fans Also Like"
	case fansAlsoLike = "ARTIST_SIMILAR_ARTISTS"
	case liveAlbums = "ARTIST_LIVE_ALBUMS"
	case playlists = "ARTIST_PLAYLIST"
	
	/// Tidal answers `400` for more
	static let maximumPageSize = 50
}

extension Session {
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
		try? await artistPageItems(.playlists, artistId: artistId, limit: ArtistPageList.maximumPageSize).compactMap(\.item?.playlist)
	}
	
	/// What the pages of Tidal's own apps need besides `Network.clientVersionHeader`
	var pageParameters: [String: String] {
		var parameters = ["locale": "en_US", "deviceType": "BROWSER", "platform": "WEB"]
		parameters["countryCode"] = countryCode
		return parameters
	}
	
	/// Reads a list page by page. Tidal gives no total, so a page that isn't full is the last one.
	private func artistPageItems(_ list: ArtistPageList, artistId: Int, limit: Int = 999) async throws -> [PageEntry] {
		let url = URL(string: "\(AuthInformation.APIv2Location)/artist/\(list.rawValue)/view-all")!
		var parameters = pageParameters
		parameters["artistId"] = "\(artistId)"
		
		var items: [PageEntry] = []
		while items.count < limit {
			let pageSize = min(limit - items.count, ArtistPageList.maximumPageSize)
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
