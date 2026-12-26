//
//  ArtistPage.swift
//  TidalSwiftLib
//

import Foundation

/// A list on an artist's page in Tidal's own apps
enum ArtistPageList: String {
	case compilations = "ARTIST_COMPILATIONS"
	case liveAlbums = "ARTIST_LIVE_ALBUMS"
	
	/// Tidal answers `400` for more
	static let maximumPageSize = 50
}

extension Session {
	/// The live albums, in the order of the artist's page. ``artistAlbums(artistId:filter:order:orderDirection:limit:offset:)`` has them among the other albums, without telling which ones are live.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistLiveAlbums(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.liveAlbums, artistId: artistId).compactMap(\.album)
	}
	
	/// The artist's own compilations, like a best-of, in the order of the artist's page. ``artistAlbums(artistId:filter:order:orderDirection:limit:offset:)`` has them among the other albums, and compilations of several artists as ``ArtistAlbumFilter/appearances``.
	/// - Note: Tidal leaves out the albums' `url` here
	public func artistCompilations(artistId: Int) async -> [Album]? {
		try? await artistPageItems(.compilations, artistId: artistId).compactMap(\.album)
	}
	
	/// Reads a list page by page. Tidal gives no total, so a page that isn't full is the last one.
	private func artistPageItems(_ list: ArtistPageList, artistId: Int, limit: Int = 999) async throws -> [ArtistPageItem] {
		let url = URL(string: "\(AuthInformation.APIv2Location)/artist/\(list.rawValue)/view-all")!
		var parameters = sessionParameters
		parameters["artistId"] = "\(artistId)"
		parameters["locale"] = "en_US"
		parameters["deviceType"] = "BROWSER"
		parameters["platform"] = "WEB"
		
		var items: [ArtistPageItem] = []
		while items.count < limit {
			let pageSize = min(limit - items.count, ArtistPageList.maximumPageSize)
			parameters["limit"] = "\(pageSize)"
			parameters["offset"] = "\(items.count)"
			let page: ArtistPageItems = try await get(url: url, parameters: parameters, headers: Network.clientVersionHeader, decoder: .v2)
			items += page.items
			if page.items.count < pageSize {
				break
			}
		}
		return items
	}
}
