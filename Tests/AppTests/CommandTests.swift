import Configuration
import Testing

@testable import App

struct CommandTests {
    @Test
    func serverReadsOnlyNamespacedAddressSettings() throws {
        let command = try ServeCommand.parse([])
        let app = try command.makeApplication(
            provider: .init(environmentVariables: [
                "VAPOR_ENV": "production", "API_HOSTNAME": "127.0.0.1", "API_PORT": "8082",
                "HOSTNAME": "host", "PORT": "9999",
            ])
        )
        #expect(app.environment == .production)
        #expect(app.configReader.string(forKey: "hostname") == "127.0.0.1")
        #expect(app.configReader.int(forKey: "port") == 8082)

        let defaults = try command.makeApplication(provider: .init(environmentVariables: ["HOSTNAME": "host"]))
        #expect(defaults.environment == .development)
        #expect(defaults.configReader.string(forKey: "hostname") == nil)
    }

    @Test
    func invalidAddressSettingsAreRejected() throws {
        let command = try ServeCommand.parse([])
        for variables in [
            ["API_BIND": "localhost:8082"], ["API_UNIX_SOCKET": "/tmp/geocoding.sock"],
            ["API_HOSTNAME": ""], ["API_PORT": "invalid"], ["API_PORT": "0"], ["API_PORT": "65536"],
        ] {
            #expect(throws: (any Error).self) {
                try command.makeApplication(provider: .init(environmentVariables: variables))
            }
        }
    }
}
