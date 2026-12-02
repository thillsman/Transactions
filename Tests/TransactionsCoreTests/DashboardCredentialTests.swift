// Created by Tyler Hillsman on 12/02/26.
import Testing
@testable import Transactions

struct DashboardCredentialTests {
    @Test func extractsOnlyTheProtectedAuthenticationCookie() throws {
        let saved = "rl_session=analytics; __Host-Http-rc_auth_token=opaque-native-token==; rl_trait=ignored"
        #expect(try DashboardCredential(storedValue: saved).token == "opaque-native-token==")
    }
    @Test func prefersProtectedCookieOverLegacyCookie() throws {
        #expect(try DashboardCredential(storedValue: "rc_auth_token=old; __Host-Http-rc_auth_token=current").token == "current")
    }
    @Test func preservesOpaqueTokenPadding() throws {
        #expect(try DashboardCredential(storedValue: "opaque-token==").token == "opaque-token==")
    }
    @Test func supportsOlderStoredCookieHeaders() throws {
        #expect(try DashboardCredential(storedValue: "rc_auth_token=\"older-token\"").token == "older-token")
    }
    @Test func rejectsUnrelatedCookiesAndHeaderInjection() {
        #expect(throws: (any Error).self) { try DashboardCredential(storedValue: "rl_session=analytics") }
        #expect(throws: (any Error).self) { try DashboardCredential(storedValue: "token\r\nInjected: value") }
    }
}
