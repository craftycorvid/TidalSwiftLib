//
//  AlbumPage.swift
//  TidalSwiftLib
//

import Foundation

/// A list on an album's page in Tidal's own apps
enum AlbumPageList: String {
	case moreByArtist = "ALBUM_MORE_BY_ARTIST"
	case otherVersions = "ALBUM_OTHER_VERSIONS"
	case relatedAlbums = "ALBUM_RELATED_ALBUMS"
	case relatedArtists = "ALBUM_RELATED_ARTISTS"
}

extension Session {
	/// The other versions of the album on its page, like the clean one, the one in Dolby Atmos or a deluxe edition. Lossless versions of an album in Hi-Res are left out.
	/// - Note: Tidal leaves out the albums' `url` here
	public func albumOtherVersions(albumId: Int) async -> [Album]? {
		try? await albumPageItems(.otherVersions, albumId: albumId).compactMap(\.item?.album)
	}
	
	/// "More Albums by" the album's first artist, newest first. It's ``artistPageAlbums(artistId:)`` without the album itself.
	/// - Note: Tidal leaves out the albums' `url` here
	public func albumMoreByArtist(albumId: Int, limit: Int = 999) async -> [Album]? {
		try? await albumPageItems(.moreByArtist, albumId: albumId, limit: limit).compactMap(\.item?.album)
	}
	
	/// The albums Tidal shows as "Related Albums" on the album's page, 100 at most
	public func albumRelatedAlbums(albumId: Int, limit: Int = 100) async -> [Album]? {
		do {
			// Tidal lists them with nothing but their IDs, so they have to be loaded
			let references: [PageItemReference] = try await pageItems("album/\(AlbumPageList.relatedAlbums.rawValue)", parameters: ["albumId": "\(albumId)"], limit: limit)
			guard !references.isEmpty else { return [] }
			
			var parameters = sessionParameters
			parameters["ids"] = references.map { "\($0.data.id)" }.joined(separator: ",")
			return try await get(url: URL(string: "\(AuthInformation.APILocation)/albums")!, parameters: parameters)
		} catch {
			return nil
		}
	}
	
	/// The artists Tidal shows as "Related Artists" on the album's page
	/// - Note: Tidal leaves out the artists' `url` here
	public func albumRelatedArtists(albumId: Int, limit: Int = 999) async -> [Artist]? {
		try? await albumPageItems(.relatedArtists, albumId: albumId, limit: limit).compactMap(\.item?.artist)
	}
	
	private func albumPageItems(_ list: AlbumPageList, albumId: Int, limit: Int = 999) async throws -> [PageEntry] {
		try await pageItems("album/\(list.rawValue)", parameters: ["albumId": "\(albumId)"], limit: limit)
	}
}
