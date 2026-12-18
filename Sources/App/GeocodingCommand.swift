import ArgumentParser
import Configuration
import Foundation
import Logging
import Vapor

public struct GeocodingCommand: AsyncParsableCommand {
    public static let configuration = CommandConfiguration(
        commandName: "geocoding-api",
        abstract: "Serve and manage the geocoding database.",
        subcommands: [ServeCommand.self, BuildDatabaseCommand.self, VerifyDatabaseCommand.self],
        defaultSubcommand: ServeCommand.self
    )

    public init() {}
}

struct ServeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "serve", abstract: "Start the HTTP server.")

    @Option(name: [.customLong("env"), .customShort("e")], help: "Environment (defaults to VAPOR_ENV or development).")
    var environment: String?

    @Option(name: [.long, .customShort("H")])
    var hostname: String?
    @Option(name: .shortAndLong)
    var port: Int?
    @Option(name: [.long, .customShort("b")], help: "Bind to hostname:port.")
    var bind: String?

    func makeApplication(variables: [String: String] = ProcessInfo.processInfo.environment) throws -> Application {
        var server = ServerConfiguration()
        if let bind {
            guard hostname == nil, port == nil else {
                throw ValidationError("Use --bind or --hostname/--port.")
            }
            let parts = bind.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty, let port = Int(parts[1]) else {
                throw ValidationError("Expected --bind hostname:port.")
            }
            server.address = .hostname(String(parts[0]), port: port)
        } else {
            if let hostname { server.hostname = hostname }
            if let port { server.port = port }
        }
        if let port = server.port, !(1...65535).contains(port) {
            throw ValidationError("Port must be between 1 and 65535.")
        }

        // Vapor reapplies address keys at startup. Only expose VAPOR_ENV, never the host's HOSTNAME or PORT.
        let provider = EnvironmentVariablesProvider(environmentVariables: variables.filter { $0.key == "VAPOR_ENV" })
        return try Application(
            environment.flatMap(Environment.init(configString:)),
            configuration: server,
            configReader: .init(provider: provider)
        )
    }

    func run() async throws {
        let app = try makeApplication()
        try await configure(app, database: GeocodingDatabase.open(logger: Logger.current))
        try await app.start()
    }
}
