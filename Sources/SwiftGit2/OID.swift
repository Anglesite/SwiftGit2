//
//  OID.swift
//  SwiftGit2
//
//  Created by Matt Diephouse on 11/17/14.
//  Copyright (c) 2014 GitHub, Inc. All rights reserved.
//

import Clibgit2

/// An identifier for a Git object.
public struct OID {

	// MARK: - Initializers

	/// Create an instance from a hex formatted string.
	///
	/// string - A 40-byte hex formatted string.
	public init?(string: String) {
		// libgit2 doesn't enforce a maximum length
		if string.lengthOfBytes(using: String.Encoding.ascii) > 40 {
			return nil
		}

		let pointer = UnsafeMutablePointer<git_oid>.allocate(capacity: 1)
		let result = git_oid_fromstr(pointer, string)

		if result < GIT_OK.rawValue {
			pointer.deallocate()
			return nil
		}

		oid = pointer.pointee
		pointer.deallocate()
	}

	/// Create an instance from a libgit2 `git_oid`.
	public init(_ oid: git_oid) {
		self.oid = oid
	}

	// MARK: - Properties

	public let oid: git_oid
}

extension OID: CustomStringConvertible {
	public var description: String {
		// Sized for SHA-256 too: a remote can list such IDs, and libgit2 writes as many digits as
		// the ID's own type has.
		var buffer = [CChar](repeating: 0, count: Int(GIT_OID_SHA256_SIZE) * 2 + 1)
		var oid = self.oid
		git_oid_tostr(&buffer, buffer.count, &oid)
		return String(cString: buffer)
	}
}

extension OID: Hashable {
	public func hash(into hasher: inout Hasher) {
		withUnsafeBytes(of: oid.id) {
			hasher.combine(bytes: $0)
		}
	}

	public static func == (lhs: OID, rhs: OID) -> Bool {
		var left = lhs.oid
		var right = rhs.oid
		return git_oid_cmp(&left, &right) == 0
	}
}
