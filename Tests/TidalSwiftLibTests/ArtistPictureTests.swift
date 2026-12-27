//
//  ArtistPictureTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

@MainActor
struct ArtistPictureTests {
	let session = Session(config: Config(accessToken: "token", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
	
	private func pictureUrl(_ fields: String) throws -> URL? {
		let artist = try JSONDecoder.custom.decode(Artist.self, from: Data(#"{"id":1,"name":"Artist"\#(fields)}"#.utf8))
		return artist.pictureUrl(session: session, resolution: 320)
	}
	
	@Test func prefersPicture() throws {
		let url = try #require(try pictureUrl(#","picture":"aa-bb","selectedAlbumCoverFallback":"cc-dd""#))
		#expect(url.path().hasSuffix("/aa/bb/320x320.jpg"))
	}
	
	/// The favorites leave out the picture of artists without a photo
	@Test func fallsBackToAlbumCover() throws {
		let url = try #require(try pictureUrl(#","picture":null,"selectedAlbumCoverFallback":"cc-dd""#))
		#expect(url.path().hasSuffix("/cc/dd/320x320.jpg"))
	}
	
	@Test func hasNoPictureWithoutBoth() throws {
		#expect(try pictureUrl(#","picture":null,"selectedAlbumCoverFallback":null"#) == nil)
		#expect(try pictureUrl("") == nil)
	}
}
