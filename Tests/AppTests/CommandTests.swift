import ArgumentParser
import Testing

@testable import App

struct CommandTests {
    @Test
    func deploymentArgumentsRemainSupported() throws {
        let service = try ServeCommand.parse(["-b", "127.0.0.1:8082", "--env", "production"])
        let app = try service.makeApplication()
        #expect(app.environment == .production)
        #expect(app.serverConfiguration.address == .hostname("127.0.0.1", port: 8082))

        for arguments in [["--hostname", "0.0.0.0", "--port", "8081"], ["-H", "0.0.0.0", "-p", "8081"]] {
            let docker = try ServeCommand.parse(arguments)
            #expect(try docker.makeApplication().serverConfiguration.address == .hostname("0.0.0.0", port: 8081))
        }
    }

    @Test
    func invalidAddressOptionsAreRejected() {
        for arguments in [
            ["--port", "0"],
            ["--bind", "invalid"],
            ["--bind", "localhost:65536"],
            ["--bind", "localhost:8080", "--port", "8081"],
        ] {
            #expect(throws: (any Error).self) { try ServeCommand.parse(arguments).makeApplication() }
        }
    }
}
