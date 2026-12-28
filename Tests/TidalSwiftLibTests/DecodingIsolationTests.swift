//
//  DecodingIsolationTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

@MainActor
struct DecodingIsolationTests {
	/// Remembers whether it was decoded on the main thread
	nonisolated struct Probe: Decodable, Sendable {
		let wasOnMainThread: Bool
		
		init(from decoder: any Decoder) throws {
			wasOnMainThread = Thread.isMainThread
		}
	}
	
	/// Decoding a large list takes long enough to freeze an app
	@Test func decodesOffTheMainThread() async throws {
		let session = Session(config: Config(accessToken: "token", refreshToken: "", clientID: "client"), keychainService: "de.melgu.TidalSwiftLib.unit-tests")
		session.transport = FakeTransport().transport
		let probe: Probe = try await session.get(url: URL(string: "https://api.tidal.com/v1/probe")!, parameters: [:])
		#expect(!probe.wasOnMainThread)
	}
}
