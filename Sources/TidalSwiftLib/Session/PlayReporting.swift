//
//  PlayReporting.swift
//  TidalSwiftLib
//

import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
#if canImport(OSLog)
import OSLog
#endif

private let logger = Logger(category: "PlayReporting")

extension Session {
	/// The most plays Tidal takes in one request
	static let maximumPlaysPerRequest = 10
	
	/// Tells Tidal what was played, so it shows up in Recently played and counts for recommendations.
	/// Fetching a stream alone doesn't count as a play.
	///
	/// - Parameter plays: Measured with a ``PlayTracker``, each one reported only once
	/// - Parameter appName: The name of the app that played them
	/// - Parameter appVersion: Its version, e.g. "1.0"
	public func report(_ plays: [Play], appName: String, appVersion: String) async -> PlayReport {
		var report = PlayReport()
		var remaining = plays[...]
		while !remaining.isEmpty {
			let batch = Array(remaining.prefix(Self.maximumPlaysPerRequest))
			do {
				let reply = try await send(batch, appName: appName, appVersion: appVersion)
				for play in batch {
					if reply.acceptedIds.contains(play.eventId) {
						report.accepted.append(play)
					} else if reply.rejectedIds.contains(play.eventId) {
						logger.error("Tidal rejected the play of track \(play.trackId)")
						report.rejected.append(play)
					} else {
						report.unsent.append(play)
					}
				}
				remaining = remaining.dropFirst(batch.count)
			} catch {
				// The next ones wouldn't get through either
				logger.error("Couldn't report \(remaining.count) plays: \(String(describing: error), privacy: .public)")
				report.unsent += remaining
				break
			}
		}
		return report
	}
	
	private func send(_ plays: [Play], appName: String, appVersion: String) async throws -> PlayReportReply {
		// The events have the access token in them too, so it has to be a current one
		try? await refreshAccessTokenIfNeeded()
		let parameters = try playReportParameters(for: plays, appName: appName, appVersion: appVersion)
		let response = try await post(url: URL(string: AuthInformation.EventLocation)!, parameters: parameters)
		return PlayReportReply(response.data)
	}
	
	/// The format of Amazon SQS' `SendMessageBatch`, with an event for each play
	func playReportParameters(for plays: [Play], appName: String, appVersion: String, sentDate: Date = Date()) throws -> [String: String] {
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		let accessToken = config.accessToken.replacingOccurrences(of: "Bearer ", with: "")
		let claims = AccessTokenClaims(accessToken)
		let headers = [
			"app-name": appName,
			"app-version": appVersion,
			"authorization": accessToken,
			"client-id": config.clientID,
			"consent-category": "NECESSARY",
			"os-name": PlayEvent.Client.osName,
			"os-version": PlayEvent.Client.osVersion,
			"requested-sent-timestamp": "\(sentDate.millisecondsSince1970)"
		]
		let encodedHeaders = String(decoding: try encoder.encode(headers), as: UTF8.self)
		
		var parameters: [String: String] = [:]
		for (index, play) in plays.enumerated() {
			let event = PlayEvent(
				ts: play.endDate.millisecondsSince1970,
				uuid: play.eventId.lowercasedString,
				user: PlayEvent.User(id: claims?.uid ?? userId, clientId: claims?.cid, sessionId: claims?.sid),
				client: PlayEvent.Client(token: claims?.cid.map(String.init) ?? "", version: appVersion),
				payload: PlayEvent.Payload(play)
			)
			let entry = "SendMessageBatchRequestEntry.\(index + 1)"
			parameters["\(entry).Id"] = play.eventId.lowercasedString
			parameters["\(entry).MessageBody"] = String(decoding: try encoder.encode(event), as: UTF8.self)
			for (index, attribute) in [("Name", "playback_session"), ("Headers", encodedHeaders)].enumerated() {
				parameters["\(entry).MessageAttribute.\(index + 1).Name"] = attribute.0
				parameters["\(entry).MessageAttribute.\(index + 1).Value.DataType"] = "String"
				parameters["\(entry).MessageAttribute.\(index + 1).Value.StringValue"] = attribute.1
			}
		}
		return parameters
	}
}

/// The event Tidal's own apps send for a play
struct PlayEvent: Encodable {
	struct User: Encodable {
		let id: Int?
		let clientId: Int?
		let sessionId: String?
	}
	
	/// Says what really played the track, without details about the device
	struct Client: Encodable {
		let token: String
		let version: String
		let deviceType = Self.deviceType
		let platform = Self.osName.lowercased()
		
		#if os(macOS) || os(Linux) || os(Windows)
		static let deviceType = "desktop"
		#else
		static let deviceType = "mobile"
		#endif
		
		#if os(macOS)
		static let osName = "macOS"
		#elseif os(iOS)
		static let osName = "iOS"
		#elseif os(visionOS)
		static let osName = "visionOS"
		#elseif os(Windows)
		static let osName = "Windows"
		#else
		static let osName = "Linux"
		#endif
		
		static var osVersion: String {
			let version = ProcessInfo.processInfo.operatingSystemVersion
			return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
		}
	}
	
	struct Payload: Encodable {
		struct Action: Encodable {
			let actionType: String
			let assetPosition: TimeInterval
			let timestamp: Int
		}
		
		let playbackSessionId: String
		let startTimestamp: Int
		let startAssetPosition: TimeInterval
		let endTimestamp: Int
		let endAssetPosition: TimeInterval
		let isPostPaywall = true
		let productType = "TRACK"
		let requestedProductId: String
		let actualProductId: String
		let actualAssetPresentation = "FULL"
		let actualAudioMode: String
		let actualQuality: String
		let sourceType: String
		let sourceId: String
		let actions: [Action]
		
		init(_ play: Play) {
			playbackSessionId = play.id.lowercasedString
			startTimestamp = play.startDate.millisecondsSince1970
			startAssetPosition = play.startPosition
			endTimestamp = play.endDate.millisecondsSince1970
			endAssetPosition = play.endPosition
			requestedProductId = "\(play.trackId)"
			actualProductId = "\(play.trackId)"
			actualAudioMode = play.audioMode.rawValue
			actualQuality = play.audioQuality.rawValue
			switch play.source {
			case .album(let id):
				(sourceType, sourceId) = ("ALBUM", "\(id)")
			case .playlist(let id):
				(sourceType, sourceId) = ("PLAYLIST", id)
			case .mix(let id):
				(sourceType, sourceId) = ("MIX", id)
			case .artist(let id):
				(sourceType, sourceId) = ("ARTIST", "\(id)")
			case nil:
				(sourceType, sourceId) = ("ITEM", "\(play.trackId)")
			}
			actions = play.actions.map {
				Action(actionType: $0.kind.rawValue, assetPosition: $0.position, timestamp: $0.date.millisecondsSince1970)
			}
		}
	}
	
	let group = "play_log"
	let version = 2
	let ts: Int
	let uuid: String
	let user: User
	let client: Client
	let payload: Payload
}

/// What an access token says about its login. It's a JWT, whose signature only matters to Tidal.
struct AccessTokenClaims: Decodable {
	/// The user
	let uid: Int?
	/// The client, as a number instead of the client ID
	let cid: Int?
	/// The session
	let sid: String?
	
	init?(_ accessToken: String) {
		let parts = accessToken.split(separator: ".")
		guard parts.count == 3 else { return nil }
		var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
		payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
		guard let data = Data(base64Encoded: payload),
			  let claims = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
		self = claims
	}
}

/// Tidal's XML answer. A play that isn't in it wasn't confirmed, whatever the answer is, e.g. the login page of a Wi-Fi.
struct PlayReportReply {
	let acceptedIds: Set<UUID>
	let rejectedIds: Set<UUID>
	
	init(_ data: Data) {
		let delegate = ParserDelegate()
		let parser = XMLParser(data: data)
		parser.delegate = delegate
		parser.parse()
		acceptedIds = delegate.acceptedIds
		rejectedIds = delegate.rejectedIds
	}
}

private nonisolated final class ParserDelegate: NSObject, XMLParserDelegate {
	var acceptedIds: Set<UUID> = []
	var rejectedIds: Set<UUID> = []
	private var text = ""
	private var id: UUID?
	private var isSenderFault = false
	
	func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
		text = ""
		if elementName == "SendMessageBatchResultEntry" || elementName == "BatchResultErrorEntry" {
			id = nil
			isSenderFault = false
		}
	}
	
	func parser(_ parser: XMLParser, foundCharacters string: String) {
		text += string
	}
	
	func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
		switch elementName {
		case "Id":
			id = UUID(uuidString: text.trimmingCharacters(in: .whitespacesAndNewlines))
		case "SenderFault":
			isSenderFault = text.trimmingCharacters(in: .whitespacesAndNewlines) == "true"
		case "SendMessageBatchResultEntry":
			if let id {
				acceptedIds.insert(id)
			}
		case "BatchResultErrorEntry":
			// Other errors are Tidal's, so the play is worth another try
			if let id, isSenderFault {
				rejectedIds.insert(id)
			}
		default:
			break
		}
	}
}

private extension Date {
	var millisecondsSince1970: Int {
		Int(timeIntervalSince1970 * 1000)
	}
}

private extension UUID {
	/// As Tidal's own apps write them
	var lowercasedString: String {
		uuidString.lowercased()
	}
}
