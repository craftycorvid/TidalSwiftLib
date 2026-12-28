//
//  Extensions.swift
//  TidalSwift
//
//  Created by Melvin Gundlach on 21.03.20.
//  Copyright © 2020 Melvin Gundlach. All rights reserved.
//

import Foundation

// MARK: Sorting
/// Secondary sorting is always by title

extension Array {
	// Only reversed if b is true
	public func reversed(_ b: Bool) -> [Element] {
		b ? self.reversed() : self
	}
	
	/// Sorts by title, ignoring case.
	///
	/// Computes the keys once per element, and sorts indices, as moving large elements like tracks around takes most of the time otherwise.
	func sorted(byTitle title: (Element) -> String) -> [Element] {
		let keys = map { title($0).lowercased() }
		return indices.sorted { keys[$0] < keys[$1] }.map { self[$0] }
	}
	
	/// Sorts by a key, and by title among equal ones, ignoring the title's case
	func sorted<Key: Comparable>(by key: (Element) -> Key, thenByTitle title: (Element) -> String) -> [Element] {
		let keys = map { (key($0), title($0).lowercased()) }
		return indices.sorted { keys[$0] < keys[$1] }.map { self[$0] }
	}
}
