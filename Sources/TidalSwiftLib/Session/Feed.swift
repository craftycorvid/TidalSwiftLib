//
//  Feed.swift
//  TidalSwiftLib
//

import Foundation

extension Session {
	/// The feed of Tidal's own apps: the new releases of the favorite artists, newest first.
	/// It goes back about three months, has one version of each release, and only those with a favorite as the first artist.
	/// - Note: Tidal leaves out the albums' `url` here
	public func feed() async -> [FeedActivity]? {
		let url = URL(string: "\(AuthInformation.APIv2Location)/feed/activities")!
		do {
			let response: FeedResponse = try await get(url: url, parameters: sessionParameters, decoder: .v2)
			return response.activities.compactMap(\.activity)
		} catch {
			return nil
		}
	}
}
