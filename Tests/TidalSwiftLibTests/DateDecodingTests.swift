//
//  DateDecodingTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

struct DateDecodingTests {
	/// The expected dates are exact, as the milliseconds mustn't get lost when a date is stored and compared again
	@Test(arguments: [
		("2019-03-12T10:21:33.123+0000", 1552386093.123),
		("2019-03-12T10:21:33.123+0100", 1552382493.123),
		("2019-03-12T10:21:33.123Z", 1552386093.123),
		("2019-03-12T00:00:00.000+0000", 1552348800),
		("2019-03-12", 1552348800),
		("1959-08-17", -327456000),
	])
	func parsesV1Dates(_ string: String, _ secondsSince1970: Double) throws {
		let json = Data("[\"\(string)\"]".utf8)
		#expect(try JSONDecoder.custom.decode([Date].self, from: json) == [Date(timeIntervalSince1970: secondsSince1970)])
	}
	
	@Test(arguments: ["", "2019", "yesterday", "2019-13-45", "2019-03-12T10:21:33.123", "2019-03-12 10:21"])
	func rejectsOtherV1Dates(_ string: String) {
		let json = Data("[\"\(string)\"]".utf8)
		#expect(throws: DecodingError.self) {
			try JSONDecoder.custom.decode([Date].self, from: json)
		}
	}
}
