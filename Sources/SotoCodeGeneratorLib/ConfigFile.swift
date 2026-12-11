//===----------------------------------------------------------------------===//
//
// This source file is part of the Soto for AWS open source project
//
// Copyright (c) 2017-2022 the Soto project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of Soto project authors
//
// SPDX-License-Identifier: Apache-2.0
//
//===----------------------------------------------------------------------===//

struct ConfigFile: Decodable {
    struct ServiceConfig: Decodable {
        let operations: [String]?
    }

    enum AccessControl: String, Decodable {
        case `public`
        case `internal`
        case `package`
    }

    let services: [String: ServiceConfig]?
    let access: AccessControl?
    /// Arguments of the `@available` attribute on generated API that needs macOS 15. For example `Soto 8.0, *`
    /// when the generated code is in a package that defines the `Soto 8.0` availability macro.
    let availability: String?

    /// Availability of generated API when the configuration does not set one
    static let defaultAvailability = "macOS 15, iOS 18, tvOS 18, watchOS 11, *"
}
