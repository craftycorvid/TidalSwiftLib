//
//  StreamFormatTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

/// The sample rate and bit depth of streams, from answers shaped like those of `playbackinfopostpaywall`
@MainActor
struct StreamFormatTests {
	let fake = FakeTransport()
	
	private func session(clientID: String) -> Session {
		let config = Config(accessToken: "token", refreshToken: "refresh", clientID: clientID, tokenExpirationDate: .distantFuture)
		let session = Session(config: config, keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.countryCode = "DE"
		session.userId = 1
		session.transport = fake.transport
		return session
	}
	
	private func answer(audioQuality: String, format: String = "", mimeType: String, manifest: Data) {
		fake.answer("GET", 200, body: """
			{"audioMode":"STEREO","audioQuality":"\(audioQuality)",\(format)"manifestMimeType":"\(mimeType)","manifest":"\(manifest.base64EncodedString())"}
			""")
	}
	
	@Test func readsFormatOfDeviceStream() async throws {
		let manifest = Data(#"{"codecs":"flac","encryptionType":"NONE","urls":["https://example.com/a.flac"]}"#.utf8)
		answer(audioQuality: "LOSSLESS", format: #""bitDepth":16,"sampleRate":44100,"#, mimeType: "application/vnd.tidal.bts", manifest: manifest)
		
		let stream = try #require(await session(clientID: "client").audioUrl(trackId: 1, audioQuality: .high))
		
		#expect(stream.sampleRate == 44100)
		#expect(stream.bitDepth == 16)
	}
	
	@Test func readsFormatOfDASHStream() async throws {
		answer(audioQuality: "HI_RES_LOSSLESS", format: #""bitDepth":24,"sampleRate":96000,"#, mimeType: "application/dash+xml", manifest: DASHManifestTests.manifest())
		
		let stream = try #require(await session(clientID: AuthInformation.PKCEClientID).dashStream(trackId: 1, audioQuality: .max))
		
		// Not the 48000 of the manifest
		#expect(stream.sampleRate == 96000)
		#expect(stream.bitDepth == 24)
	}
	
	/// Tidal leaves out both for AAC, but the manifest has the sample rate
	@Test func takesMissingSampleRateFromManifest() async throws {
		answer(audioQuality: "HIGH", mimeType: "application/dash+xml", manifest: DASHManifestTests.manifest(codecs: "mp4a.40.2"))
		
		let stream = try #require(await session(clientID: AuthInformation.PKCEClientID).dashStream(trackId: 1, audioQuality: .medium))
		
		#expect(stream.sampleRate == 48000)
		#expect(stream.bitDepth == nil)
	}
}
