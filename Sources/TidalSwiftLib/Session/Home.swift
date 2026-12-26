//
//  Home.swift
//  TidalSwiftLib
//

import Foundation

extension Session {
	/// The home page of Tidal's own apps, without lists that have nothing the library can show
	public func homeFeed(_ feed: HomeFeed = .forYou) async -> [HomeFeedModule]? {
		let url = URL(string: "\(AuthInformation.APIv2Location)/home/feed/\(feed.rawValue)")!
		var parameters = pageParameters
		var modules: [HomeFeedModule] = []
		do {
			while true {
				let response: HomeFeedPage = try await get(url: url, parameters: parameters, headers: Network.clientVersionHeader, decoder: .v2)
				modules += response.items.filter { !$0.items.isEmpty }
				guard let cursor = response.page?.cursor, cursor != parameters["cursor"] else {
					return modules
				}
				parameters["cursor"] = cursor
			}
		} catch {
			return nil
		}
	}
	
	/// All items of a list on the home page. Tidal gives up to 200, and can choose other recommendations than on the home page itself.
	public func homeFeedItems(of module: HomeFeedModule) async -> [PageItem]? {
		guard let viewAll = module.viewAll else {
			return module.items
		}
		guard let components = URLComponents(string: viewAll),
			  let url = URL(string: "\(AuthInformation.APIv2Location)/\(components.path)") else {
			return nil
		}
		var parameters = pageParameters
		for item in components.queryItems ?? [] {
			parameters[item.name] = item.value
		}
		do {
			// Tidal leaves out items with a limit, but a few lists are empty without one
			for limit in [nil, "50"] {
				parameters["limit"] = limit
				let list: HomeFeedModule = try await get(url: url, parameters: parameters, headers: Network.clientVersionHeader, decoder: .v2)
				if !list.items.isEmpty {
					return list.items
				}
			}
			return []
		} catch {
			return nil
		}
	}
}
