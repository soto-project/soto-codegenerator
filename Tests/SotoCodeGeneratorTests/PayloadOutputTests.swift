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
import Logging
import Mustache
import SotoSmithy
import SotoSmithyAWS
import Testing

@testable import SotoCodeGeneratorLib

/// Requests and responses with payload members (raw and eventstream).
///
/// In RPC protocols the event stream is the response body and
/// the other members come in an initial-response message. In REST protocols the event stream is the
/// http payload and the other members are headers.
@Suite("Payload outputs")
struct PayloadOutputTests {
    private static var registered: Void { SmithyRegistration.registered }

    /// Smithy JSON AST for a service with one operation returning an event stream and a session id.
    /// `httpBindings` adds an httpPayload trait to the stream and an httpHeader trait to the session id.
    private static func eventStreamModelJSON(protocolTrait: String, httpBindings: Bool) -> String {
        let streamTraits = httpBindings ? #""smithy.api#httpPayload": {}"# : ""
        let sessionTraits = httpBindings ? #""smithy.api#httpHeader": "X-Session-Id""# : ""
        return """
            {
              "smithy": "2.0",
              "shapes": {
                "example.stream#StreamTest": {
                  "type": "service",
                  "version": "2020-01-01",
                  "operations": [{"target": "example.stream#Chat"}],
                  "traits": {
                    "\(protocolTrait)": {},
                    "aws.api#service": {"sdkId": "Stream Test", "endpointPrefix": "streamtest"},
                    "aws.auth#sigv4": {"name": "streamtest"}
                  }
                },
                "example.stream#Chat": {
                  "type": "operation",
                  "input": {"target": "example.stream#ChatInput"},
                  "output": {"target": "example.stream#ChatOutput"},
                  "traits": {"smithy.api#http": {"method": "POST", "uri": "/chat", "code": 200}}
                },
                "example.stream#ChatInput": {
                  "type": "structure",
                  "members": {
                    "message": {"target": "smithy.api#String"}
                  }
                },
                "example.stream#ChatOutput": {
                  "type": "structure",
                  "members": {
                    "eventStream": {
                      "target": "example.stream#ChatEvents",
                      "traits": {"smithy.api#required": {} \(httpBindings ? ", " : "")\(streamTraits)}
                    },
                    "sessionId": {
                      "target": "smithy.api#String",
                      "traits": {"smithy.api#required": {} \(httpBindings ? ", " : "")\(sessionTraits)}
                    }
                  }
                },
                "example.stream#ChatEvents": {
                  "type": "union",
                  "members": {
                    "chunk": {"target": "example.stream#ChunkEvent"}
                  },
                  "traits": {"smithy.api#streaming": {}}
                },
                "example.stream#ChunkEvent": {
                  "type": "structure",
                  "members": {
                    "text": {"target": "smithy.api#String"}
                  }
                }
              }
            }
            """
    }

    /// Process JSON AST
    private func generateServiceShapes(fromAST ast: String) throws -> String {
        _ = Self.registered
        let model = try Smithy().decodeAST(from: Data(ast.utf8))
        try model.validate()
        let service = try AwsService(
            model,
            endpoints: .init(partitions: []),
            filter: nil,
            outputHTMLComments: false,
            logger: Logger(label: "EventStreamOutputTests")
        )
        let library = try Templates.createLibrary()
        let shapes = try #require(library.render(try service.generateShapesContext(), withTemplate: "shapes"))
        return shapes
    }

    /// Generated source of the `ChatOutput` structure
    private func chatOutput(protocolTrait: String, httpBindings: Bool = false) throws -> String {
        let shapes = try generateServiceShapes(fromAST: Self.eventStreamModelJSON(protocolTrait: protocolTrait, httpBindings: httpBindings))
        return try output(forType: "ChatOutput", in: shapes)
    }

    private func output(forType type: String, in service: String) throws -> String {
        let start = try #require(service.range(of: "public struct \(type):"))
        let rest = service[start.lowerBound...].dropFirst()
        let end = rest.range(of: "public struct ")?.lowerBound ?? rest.endIndex
        return String(service[start.lowerBound..<end])

    }

    @Test(
        "RPC protocols decode the event stream from the body and the other members from the initial response",
        arguments: ["aws.protocols#awsJson1_0", "aws.protocols#awsJson1_1", "smithy.protocols#rpcv2Cbor"]
    )
    func rpcEventStreamOutput(protocolTrait: String) throws {
        let output = try self.chatOutput(protocolTrait: protocolTrait)
        #expect(output.contains("public static let _options: AWSShapeOptions = [.rawPayload, .eventStreamInitialResponse]"))
        #expect(output.contains("let container = try decoder.container(keyedBy: CodingKeys.self)"))
        #expect(output.contains("self.eventStream = try AWSEventStream<ChatEvents>(from: decoder)"))
        #expect(output.contains("self.sessionId = try container.decode(String.self, forKey: .sessionId)"))
        #expect(!output.contains("singleValueContainer"))
        #expect(!output.contains("awsResponseContainer"))
    }

    @Test("REST protocols decode the event stream as the http payload and the other members from headers")
    func restEventStreamOutput() throws {
        let output = try self.chatOutput(protocolTrait: "aws.protocols#restJson1", httpBindings: true)
        #expect(output.contains("public static let _options: AWSShapeOptions = [.rawPayload]"))
        #expect(output.contains("let container = try decoder.singleValueContainer()"))
        #expect(output.contains("self.eventStream = try container.decode(AWSEventStream<ChatEvents>.self)"))
        #expect(output.contains("self.sessionId = try response.decodeHeader(String.self, key: \"X-Session-Id\")"))
    }

    @Test("Test correct types is used for request payloads")
    func requestPayload() throws {
        /// Smithy JSON AST for a service with one operation expecting a streaming payload as input.
        var payloadModelJSON: String {
            """
            {
              "smithy": "2.0",
              "shapes": {
                "example.stream#StreamTest": {
                  "type": "service",
                  "version": "2020-01-01",
                  "operations": [
                    {"target": "example.stream#Put"},
                  ],
                  "traits": {
                    "aws.protocols#restJson1": {},
                    "aws.api#service": {"sdkId": "Payload Test", "endpointPrefix": "payload"},
                    "aws.auth#sigv4": {"name": "payloadtest"}
                  }
                },
                "example.stream#Put": {
                  "type": "operation",
                  "input": {"target": "example.stream#PutInput"},
                  "output": {"target": "example.stream#PutOutput"},
                  "traits": {"smithy.api#http": {"method": "PUT", "uri": "/object", "code": 200}}
                },
                "example.stream#PutInput": {
                  "type": "structure",
                  "members": {
                    "object": {
                      "target": "example.stream#blob", 
                      "traits": {"smithy.api#required": {}, "smithy.api#httpPayload": {}}
                    },
                  }
                },
                "example.stream#PutOutput": {
                  "type": "structure",
                  "members": {}
                },
                "example.stream#blob": {
                  "type": "blob",
                  "traits": {
                    "smithy.api#streaming": {}
                  }
                }
              }
            }
            """
        }

        let serviceShapes = try self.generateServiceShapes(fromAST: payloadModelJSON)
        let putInput = try self.output(forType: "PutInput", in: serviceShapes)
        #expect(putInput.contains("public static let _options: AWSShapeOptions = [.allowStreaming]"))
        #expect(putInput.contains("let object: AWSHTTPRequestBody"))
        #expect(putInput.contains("var container = encoder.singleValueContainer()"))
        #expect(putInput.contains("try container.encode(self.object)"))
    }
    @Test("Test correct types is used for response payloads")
    func responsePayload() throws {
        /// Smithy JSON AST for a service with one operation returning a streaming payload in its response.
        var payloadModelJSON: String {
            """
            {
              "smithy": "2.0",
              "shapes": {
                "example.stream#StreamTest": {
                  "type": "service",
                  "version": "2020-01-01",
                  "operations": [
                    {"target": "example.stream#Get"},
                  ],
                  "traits": {
                    "aws.protocols#restJson1": {},
                    "aws.api#service": {"sdkId": "Payload Test", "endpointPrefix": "payload"},
                    "aws.auth#sigv4": {"name": "payloadtest"}
                  }
                },
                "example.stream#Get": {
                  "type": "operation",
                  "input": {"target": "example.stream#GetInput"},
                  "output": {"target": "example.stream#GetOutput"},
                  "traits": {"smithy.api#http": {"method": "GET", "uri": "/object", "code": 200}}
                },
                "example.stream#GetInput": {
                  "type": "structure",
                  "members": {}
                },
                "example.stream#GetOutput": {
                  "type": "structure",
                  "members": {
                    "object": {
                      "target": "example.stream#blob", 
                      "traits": {"smithy.api#required": {}, "smithy.api#httpPayload": {}}
                    },
                  }
                },
                "example.stream#blob": {
                  "type": "blob",
                  "traits": {
                    "smithy.api#streaming": {}
                  }
                }
              }
            }
            """
        }

        let serviceShapes = try self.generateServiceShapes(fromAST: payloadModelJSON)
        let getOutput = try self.output(forType: "GetOutput", in: serviceShapes)
        #expect(getOutput.contains("public static let _options: AWSShapeOptions = [.rawPayload]"))
        #expect(getOutput.contains("let object: AWSHTTPResponseBody"))
        #expect(getOutput.contains("let container = try decoder.singleValueContainer()"))
        #expect(getOutput.contains("self.object = try container.decode(AWSHTTPResponseBody.self)"))
    }
}
