import BSON

/// How read operations choose the member that serves them.
///
/// OP_MSG carries the mode in the command document as `$readPreference`;
/// OP_QUERY used the `SecondaryOk` flag (then named `SlaveOk`). Drivers send the
/// field with every read that is not `primary`, which is what makes the mode
/// visible to the server and to a `mongos`, which routes by it.
///
/// ```swift
/// // Reads may be served by a secondary, writes always use the primary
/// let cluster = try await MongoCluster(
///     connectingTo: ConnectionSettings("mongodb://host1,host2/?readPreference=secondaryPreferred"))
/// ```
///
/// - Note: Choosing the member is the driver's job and only partly implemented
///   here: a cluster that is not `primary`-only accepts secondaries into its
///   pool instead of ordering the members by preference.
public enum ReadPreference: String, Codable, Sendable, Hashable, CaseIterable {
    /// Only the primary serves the read.
    case primary

    /// The primary if it is available, otherwise a secondary.
    case primaryPreferred

    /// Only a secondary serves the read.
    case secondary

    /// A secondary if one is available, otherwise the primary.
    case secondaryPreferred

    /// The member with the lowest measured latency.
    case nearest

    /// Whether a secondary may serve a read with this preference.
    public var allowsSecondaryReads: Bool {
        self != .primary
    }

    /// The `$readPreference` document sent with a read command.
    public var document: Document {
        ["mode": rawValue]
    }

    /// Parses the `readPreference` value of a MongoDB connection string.
    ///
    /// The connection string specification treats the value as case-insensitive.
    ///
    /// - Returns: `nil` for an unknown value, which callers treat as ``primary``.
    public init?(connectionStringValue value: String) {
        guard let preference = ReadPreference.allCases.first(where: {
            $0.rawValue.lowercased() == value.lowercased()
        }) else { return nil }

        self = preference
    }
}

// MARK: - Commands

extension ReadPreference {

    /// Commands that may be served by a secondary.
    ///
    /// `$readPreference` belongs to read commands only: sending it with a write
    /// is invalid, and with `getMore` it is wrong as well, because a cursor
    /// continues on the member that created it.
    ///
    /// `aggregate` is included. A pipeline that writes (`$out`, `$merge`) is
    /// rejected by the server when the mode is not `primary`, which is the
    /// documented behaviour and safer than writing from a secondary.
    static let readCommands: Set<String> = [
        "aggregate",
        "collStats",
        "count",
        "dbStats",
        "distinct",
        "explain",
        "find",
        "geoNear",
        "listCollections",
        "listIndexes",
    ]

    /// Whether `command` is served from a secondary under this preference.
    func supportsSecondaryRead(command: String) -> Bool {
        allowsSecondaryReads && ReadPreference.readCommands.contains(command)
    }
}

extension Document {

    /// Appends `$readPreference` to a command document when the command is a
    /// read and the preference allows a secondary.
    ///
    /// OP_MSG carries the read preference as a field in the command instead of
    /// the `SecondaryOk` bit that OP_QUERY used.
    public mutating func applyReadPreference(_ readPreference: ReadPreference) {
        guard let command = keys.first,
              readPreference.supportsSecondaryRead(command: command)
        else { return }

        appendValue(readPreference.document, forKey: "$readPreference")
    }
}
