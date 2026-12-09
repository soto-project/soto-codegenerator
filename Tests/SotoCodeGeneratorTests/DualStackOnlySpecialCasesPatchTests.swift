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

import Foundation
import SotoSmithy
import SotoSmithyAWS
import Testing

@testable import SotoCodeGeneratorLib

@Suite("BCMDataExports dual stack patch")
struct DualStackOnlySpecialCasesPatchTests {
    /// Register the traits the patch reads
    private static var registered: Void { SmithyRegistration.registered }

    static let serviceId: ShapeId = "com.amazonaws.bcmdataexports#AWSBillingAndCostManagementDataExports"

    /// The BCMDataExports patch from `Model.patches`
    static var patch: ShapePatch {
        get throws { try #require(Model.patches["BCMDataExports"]?[Self.serviceId]) }
    }

    /// Smithy JSON AST for a dual stack only service with one iso partition special case
    static func model(specialCaseDualStack: String?) throws -> Model {
        _ = Self.registered
        let dualStack = specialCaseDualStack.map { #", "dualStack": \#($0)"# } ?? ""
        let json = """
            {
              "smithy": "2.0",
              "shapes": {
                "\(Self.serviceId)": {
                  "type": "service",
                  "version": "2023-11-26",
                  "traits": {
                    "aws.api#service": {"sdkId": "BCM Data Exports", "endpointPrefix": "bcm-data-exports"},
                    "aws.endpoints#dualStackOnlyEndpoints": {},
                    "aws.endpoints#standardPartitionalEndpoints": {
                      "endpointPatternType": "service_region_dnsSuffix",
                      "partitionEndpointSpecialCases": {
                        "aws-iso": [{"endpoint": "https://bcm-data-exports.us-iso-east-1.c2s.ic.gov", "region": "us-iso-east-1"\(dualStack)}]
                      }
                    }
                  }
                }
              }
            }
            """
        return try Smithy().decodeAST(from: Data(json.utf8))
    }

    @Test func marksSpecialCasesDualStack() throws {
        let model = try Self.model(specialCaseDualStack: "false")
        try model.apply(patch: Self.patch, to: Self.serviceId)
        let shape = try #require(model.shape(for: Self.serviceId))
        let trait = try #require(shape.trait(type: AwsStandardPartitionalEndpointsTrait.self))
        let specialCase = try #require(trait.partitionEndpointSpecialCases?["aws-iso"]?.first)
        #expect(trait.endpointPatternType == "service_region_dnsSuffix")
        #expect(specialCase.dualStack == true)
        #expect(specialCase.endpoint == "https://bcm-data-exports.us-iso-east-1.c2s.ic.gov")
        #expect(specialCase.region == "us-iso-east-1")
        #expect(specialCase.fips == nil)
    }

    @Test(arguments: ["true", nil])
    func failsOnceModelIsFixed(specialCaseDualStack: String?) throws {
        let model = try Self.model(specialCaseDualStack: specialCaseDualStack)
        #expect(throws: PatchError.self) {
            try model.apply(patch: Self.patch, to: Self.serviceId)
        }
    }
}
