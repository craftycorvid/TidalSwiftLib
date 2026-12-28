//
//  Date.swift
//  TidalSwiftLib
//
//  Created by Melvin Gundlach on 01.08.20.
//  Copyright © 2020 Melvin Gundlach. All rights reserved.
//

import Foundation

extension JSONDecoder {
	/// For the v1 API, whose dates come as `2019-03-12T10:21:33.123+0000` or without a time, `2019-03-12`
	nonisolated static let custom = decoder { Date(v1String: $0) }
	
	/// For the v2 APIs, whose dates come as `2026-02-26T18:28:14.163+0000`, `2026-11-24T20:51:10.937Z` or with microseconds, `2026-11-26T08:47:28.984575Z`. Albums have only the day, `2006-02-14`, or the day and hour, `2021-04-09T00`.
	nonisolated static let v2 = decoder { Date(v2String: $0) }
	
	nonisolated private static func decoder(parsingDates parse: @escaping @Sendable (String) -> Date?) -> JSONDecoder {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .custom { decoder in
			let container = try decoder.singleValueContainer()
			let string = try container.decode(String.self)
			guard let date = parse(string) else {
				throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown date format: \(string)")
			}
			return date
		}
		return decoder
	}
}

extension JSONEncoder {
	/// Dates as ISO 8601 with seconds, as the v2 APIs take them
	nonisolated static let v2: JSONEncoder = {
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .iso8601
		return encoder
	}()
}

nonisolated extension Date {
	private static let v1Day = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()
	private static let v1Time = v1Day.time(includingFractionalSeconds: true).timeZone(separator: .omitted)
	
	/// Large lists have thousands of dates, and a `DateFormatter` takes many times as long for them as all the rest of the decoding
	init?(v1String string: String) {
		let style = string.utf8.count == "yyyy-MM-dd".utf8.count ? Self.v1Day : Self.v1Time
		guard let date = try? style.parse(string) else {
			return nil
		}
		// Parsing the fraction leaves a tiny error, so dates wouldn't equal those from other sources
		self.init(timeIntervalSince1970: (date.timeIntervalSince1970 * 1000).rounded() / 1000)
	}
	
	init?(v2String string: String) {
		// The fraction is cut to milliseconds, which is all ISO8601FormatStyle reads, and a missing time filled up
		let trimmed = string
			.replacing(/(\.\d{3})\d+/) { $0.1 }
			.replacing(/^(\d{4}-\d{2}-\d{2})(T\d{2})?$/) { "\($0.1)\($0.2 ?? "T00"):00:00Z" }
		let styles: [Date.ISO8601FormatStyle] = [
			.iso8601.year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .omitted),
			.iso8601.year().month().day().time(includingFractionalSeconds: false).timeZone(separator: .omitted),
		]
		guard let date = styles.lazy.compactMap({ try? $0.parse(trimmed) }).first else {
			return nil
		}
		self = date
	}
}

extension DateFormatter {
	nonisolated public static let dateOnly: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateStyle = DateFormatter.Style.long
		formatter.timeStyle = DateFormatter.Style.none
		return formatter
	}()
}
