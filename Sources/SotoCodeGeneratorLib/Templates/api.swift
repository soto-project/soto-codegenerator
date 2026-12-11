//===----------------------------------------------------------------------===//
//
// This source file is part of the Soto for AWS open source project
//
// Copyright (c) 2017-2023 the Soto project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of Soto project authors
//
// SPDX-License-Identifier: Apache-2.0
//
//===----------------------------------------------------------------------===//

extension Templates {
    static let apiTemplate = #"""
        {{%CONTENT_TYPE:TEXT}}
        {{>header}}

        import HTTPTypes
        import Logging
        import NIOCore
        @_exported import SotoCore

        #if canImport(FoundationEssentials)
        import FoundationEssentials
        #else
        import Foundation
        #endif

        {{#middlewareFramework}}
        import {{ . }}

        {{/middlewareFramework}}
        /// Service object for interacting with AWS {{name}} service.
        {{#first(description)}}
        ///
        {{#description}}
        {{>comment}}
        {{/description}}
        {{/first(description)}}
        {{scope}} struct {{ name }}: AWSService {
            // MARK: Member variables

            /// Client used for communication with AWS
            {{scope}} let client: AWSClient
            /// Service configuration
            {{scope}} let config: AWSServiceConfig
        {{#endpointDiscovery}}
            /// endpoint storage
            @usableFromInline 
            let endpointStorage: AWSEndpointStorage
        {{/endpointDiscovery}}

            // MARK: Initialization

            /// Initialize the {{name}} client
            /// - parameters:
            ///     - client: AWSClient used to process requests
            ///     - region: Region of server you want to communicate with. This will override the partition parameter.
            ///     - endpoint: Custom endpoint URL to use instead of environment overrides or standard AWS servers
        {{^middlewareClass}}
            ///     - middleware: Middleware chain used to edit requests before they are sent and responses before they are decoded 
        {{/middlewareClass}}
            ///     - timeout: Timeout value for HTTP requests
            ///     - byteBufferAllocator: Allocator for ByteBuffers
            ///     - options: Service options
            @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
            {{scope}} init(
                client: AWSClient,
                region: SotoCore.Region? = nil,
                endpoint: String? = nil,
        {{^middlewareClass}}
                middleware: AWSMiddlewareProtocol? = nil,
        {{/middlewareClass}}
                timeout: Swift.Duration? = nil,
                byteBufferAllocator: ByteBufferAllocator = ByteBufferAllocator(),
                options: AWSServiceConfig.Options = []
            ) {
                if let endpoint {
                    self = .init(
                        client: client,
                        region: region, 
                        endpointProviders: .init(.static(endpoint)),
        {{#middlewareClass}}
                        middleware: {{.}},
        {{/middlewareClass}}
        {{^middlewareClass}}
                        middleware: middleware,
        {{/middlewareClass}}
                        timeout: timeout,
                        byteBufferAllocator: byteBufferAllocator,
                        options: options
                    )
                } else {
                    self = .init(
                        client: client,
                        region: region, 
                        endpointProviders: .init(
                            .environment(sdkID: "{{sdkId}}"),
                            {{endpointProvider}}
                        ),
        {{#middlewareClass}}
                        middleware: {{.}},
        {{/middlewareClass}}
        {{^middlewareClass}}
                        middleware: middleware,
        {{/middlewareClass}}
                        timeout: timeout,
                        byteBufferAllocator: byteBufferAllocator,
                        options: options
                    )
                }
            }

        {{#middlewareClass}}
            /// Initialize the {{name}} client
            /// - parameters:
            ///     - client: AWSClient used to process requests
            ///     - region: Region of server you want to communicate with. This will override the partition parameter.
            ///     - endpoint: Custom endpoint URL to use instead of environment overrides or standard AWS servers
            ///     - middleware: Middleware chain used to edit requests before they are sent and responses before they are decoded 
            ///     - timeout: Timeout value for HTTP requests
            ///     - byteBufferAllocator: Allocator for ByteBuffers
            ///     - options: Service options
            @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
            {{scope}} init(
                client: AWSClient,
                region: SotoCore.Region? = nil,
                endpoint: String? = nil,
                middleware: some AWSMiddlewareProtocol,
                timeout: Swift.Duration? = nil,
                byteBufferAllocator: ByteBufferAllocator = ByteBufferAllocator(),
                options: AWSServiceConfig.Options = []
            ) {
                if let endpoint {
                    self = .init(
                        client: client,
                        region: region, 
                        endpointProviders: .init(.static(endpoint)),
                        middleware: AWSMiddlewareStack {
                            middleware
                            {{middlewareClass}}
                        },
                        timeout: timeout,
                        byteBufferAllocator: byteBufferAllocator,
                        options: options
                    )
                } else {
                    self = .init(
                        client: client,
                        region: region, 
                        endpointProviders: .init(
                            .environment(sdkID: "{{sdkId}}"),
                            {{endpointProvider}}
                        ),
                        middleware: AWSMiddlewareStack {
                            middleware
                            {{middlewareClass}}
                        },
                        timeout: timeout,
                        byteBufferAllocator: byteBufferAllocator,
                        options: options
                    )
                }
            }
        {{/middlewareClass}}

        {{#first(serviceEndpoints)}}
            /// custom endpoints for regions
            static var serviceEndpoints: [String: String] {[
        {{#serviceEndpoints}}
                {{.}}{{^last()}},{{/last()}}
        {{/serviceEndpoints}}
            ]}
        {{/first(serviceEndpoints)}}

        {{#first(partitionEndpoints)}}
            /// Default endpoint and region to use for each partition
            static var partitionEndpoints: [AWSPartition: (endpoint: String, region: SotoCore.Region)] {[
        {{#partitionEndpoints}}
                {{.}}{{^last()}},{{/last()}}
        {{/partitionEndpoints}}
            ]}
        {{/first(partitionEndpoints)}}

        {{#first(variantEndpoints)}}
            /// FIPS and dualstack endpoints
            static var variantEndpoints: [EndpointVariantType: ClassicEndpointProvider.EndpointVariant] {[
        {{#variantEndpoints}}
                [{{variant}}]: .init(endpoints: [
        {{#endpoints.endpoints}}
                    "{{region}}": "{{hostname}}"{{^last()}},{{/last()}}
        {{/endpoints.endpoints}}
                ]){{^last()}},{{/last()}}
        {{/variantEndpoints}}
            ]}
        {{/first(variantEndpoints)}}

            /// Internal initializer
            @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
            private init<each Provider: EndpointProvider>(
                client: AWSClient,
                region: SotoCore.Region?,
                endpointProviders: EndpointProviderList<repeat each Provider>,
                middleware: AWSMiddlewareProtocol?,
                timeout: Swift.Duration? = nil,
                byteBufferAllocator: ByteBufferAllocator,
                options: AWSServiceConfig.Options
            ) {
                self.client = client
                self.config = AWSServiceConfig(
                    region: region,
        {{#serviceShapeName}}
                    serviceShapeName: "{{.}}",
        {{/serviceShapeName}}
                    serviceName: "{{name}}",
                    serviceIdentifier: "{{endpointPrefix}}",
        {{#signingName}}
                    signingName: "{{.}}",
        {{/signingName}}
                    serviceProtocol: {{protocol}},
                    apiVersion: "{{apiVersion}}",
                    endpointProviders: endpointProviders,
        {{#errorTypes}}
                    errorType: {{.}}.self,
        {{/errorTypes}}
        {{#xmlNamespace}}
                    xmlNamespace: "{{.}}",
        {{/xmlNamespace}}
                    middleware: middleware,
                    timeout: timeout,
                    byteBufferAllocator: byteBufferAllocator,
                    options: options
                )
                {{#endpointDiscovery}}
                self.endpointStorage = .init()
                {{/endpointDiscovery}}
            }

            // MARK: API Calls
        {{#operations}}

        {{#comment}}
            {{>comment}}
        {{/comment}}
        {{#documentationUrl}}
            /// {{.}}
        {{/documentationUrl}}
        {{#deprecated}}
            @available(*, deprecated, message: "{{.}}")
        {{/deprecated}}
        {{#requiresAvailability}}
            @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
        {{/requiresAvailability}}
            @Sendable
            @inlinable
            {{scope}} func {{funcName}}({{#inputShape}}_ input: {{.}}, {{/inputShape}}logger: {{logger}} = AWSClient.loggingDisabled) async throws{{#outputShape}} -> {{.}}{{/outputShape}} {
            {{#taskLocals}}
                try await {{taskLocalName}}.withValue(.init({{#taskLocalParams}}{{key}}: {{value}}{{^last()}}, {{/last()}}{{/taskLocalParams}})) {
                    try await self.client.execute(
                        operation: "{{name}}", 
                        path: "{{path}}", 
                        httpMethod: .{{httpMethod}}, 
                        serviceConfig: self.config{{#endpointRequired}}
                            .with(middleware: EndpointDiscoveryMiddleware(storage: self.endpointStorage, discover: self.getEndpoint, required: {{required}})
                        ){{/endpointRequired}}{{#inputShape}}, 
                        input: input{{/inputShape}}{{#hostPrefix}}, 
                        hostPrefix: "{{{.}}}"{{/hostPrefix}}, 
                        logger: logger
                    )
                }
            {{/taskLocals}}
            {{^taskLocals}}
                try await self.client.execute(
                    operation: "{{name}}", 
                    path: "{{path}}", 
                    httpMethod: .{{httpMethod}}, 
                    serviceConfig: self.config{{#endpointRequired}}
                        .with(middleware: EndpointDiscoveryMiddleware(storage: self.endpointStorage, discover: self.getEndpoint, required: {{required}})
                    ){{/endpointRequired}}{{#inputShape}}, 
                    input: input{{/inputShape}}{{#hostPrefix}}, 
                    hostPrefix: "{{{.}}}"{{/hostPrefix}}, 
                    logger: logger
                )
            {{/taskLocals}}
            }
        {{#inputShape}}
        {{#comment}}
            {{>comment}}
        {{/comment}}
        {{#documentationUrl}}
            /// {{.}}
        {{/documentationUrl}}
            ///
            /// Parameters:
            {{#initParameters}}
            ///   - {{parameter}}: {{first(comment)}}
            {{/initParameters}}
            ///   - logger: Logger use during operation
        {{#deprecated}}
            @available(*, deprecated, message: "{{.}}")
        {{/deprecated}}
        {{#requiresAvailability}}
            @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
        {{/requiresAvailability}}
            @inlinable
            {{scope}} func {{funcName}}(
                {{#initParameters}}
                {{parameter}}: {{type}}{{#default}} = {{.}}{{/default}},
                {{/initParameters}}
                logger: {{logger}} = AWSClient.loggingDisabled        
            ) async throws{{#outputShape}} -> {{.}}{{/outputShape}} {
                let input = {{inputShape}}(
        {{^empty(initParameters)}}
                {{#initParameters}}
                    {{parameter}}: {{variable}}{{^last()}}, {{/last()}}
                {{/initParameters}}
        {{/empty(initParameters)}}
                )
                return try await self.{{funcName}}(input, logger: logger)
            }
        {{/inputShape}}
        {{/operations}}
        {{#endpointDiscovery}}

            @Sendable 
            @usableFromInline 
            func getEndpoint(logger: Logger) async throws -> AWSEndpoints {
                let response = try await self.describeEndpoints(logger: logger)
                return .init(endpoints: response.endpoints.map {
                    .init(address: "https://\($0.address)", cachePeriodInMinutes: $0.cachePeriodInMinutes)
                })
            }
        {{/endpointDiscovery}}
        }

        extension {{ name }} {
            /// Initializer required by `AWSService.with(middlewares:timeout:byteBufferAllocator:options)`. You are not able to use this initializer directly as there are not public
            /// initializers for `AWSServiceConfig.Patch`. Please use `AWSService.with(middlewares:timeout:byteBufferAllocator:options)` instead.
            {{scope}} init(from: Self, patch: AWSServiceConfig.Patch) {
                self.client = from.client
                self.config = from.config.with(patch: patch)
            {{#endpointDiscovery}}
                self.endpointStorage = .init()
            {{/endpointDiscovery}}
            }
        }
        {{#paginators}}

        {{>paginators}}
        {{/paginators}}
        {{#waiters}}

        {{>waiters}}
        {{/waiters}}

        """#
}
