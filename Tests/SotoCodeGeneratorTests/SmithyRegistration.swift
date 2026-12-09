//===----------------------------------------------------------------------===//
//
// This source file is part of the Soto for AWS open source project
//
// Copyright (c) 2026 the Soto project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of Soto project authors
//
// SPDX-License-Identifier: Apache-2.0
//
//===----------------------------------------------------------------------===//

import SotoSmithy
import SotoSmithyAWS

@testable import SotoCodeGeneratorLib

/// Registers the Smithy shapes and traits the tests need.
///
/// Registration writes to global state that is not thread safe, and test suites run in parallel,
/// so every suite goes through this single `static let`, which runs once.
enum SmithyRegistration {
    static let registered: Void = {
        Smithy.registerShapesAndTraits()
        Smithy.registerAWSTraits()
        Smithy.registerTraitTypes(
            SotoInputShapeTrait.self,
            SotoOutputShapeTrait.self,
            SmithyProtocolsRPCv2CBORTrait.self
        )
    }()
}
