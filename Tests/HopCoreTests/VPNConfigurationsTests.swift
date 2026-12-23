import Foundation
import Testing
@testable import HopCore

/// Reading the system's own VPN list. The fixtures are the real output of
/// `scutil --nc list` on a Mac with two configurations, one of them connected.
@Suite(.serialized)
final class VPNConfigurationsTests {

    private let realOutput = """
    Available network connection services in the current set (*=enabled):
    * (Connected)      6A7852E0-3E2A-4C8B-82BA-33132F2B3197 VPN (hidemyname.vpn) "hidemy.name vpn (OpenVPN)"      [VPN:hidemyname.vpn]
    * (Disconnected)   0DDD2941-7A01-42A2-AD64-665126E17353 VPN (com.vanyavpn.macos.client) "Germany"                   [VPN:com.vanyavpn.macos.client]
    """

    @Test func testReadsBothConfigurations() {
        let list = VPNConfigurations.parseList(realOutput)
        #expect(list.count == 2)
        #expect(list.map(\.name) == ["hidemy.name vpn (OpenVPN)", "Germany"])
    }

    @Test func testCarriesTheIdentifierTheSystemCommandNeeds() {
        let list = VPNConfigurations.parseList(realOutput)
        #expect(list.first?.id == "6A7852E0-3E2A-4C8B-82BA-33132F2B3197")
    }

    @Test func testCarriesTheOwningApp() {
        let list = VPNConfigurations.parseList(realOutput)
        #expect(list.first?.bundleIdentifier == "hidemyname.vpn")
        #expect(list.last?.bundleIdentifier == "com.vanyavpn.macos.client")
    }

    @Test func testReadsTheState() {
        let list = VPNConfigurations.parseList(realOutput)
        #expect(list.first?.state == .connected)
        #expect(list.first!.state.isOn)
        #expect(list.last?.state == .disconnected)
        #expect(!(list.last!.state.isOn))
    }

    /// The same Mac after the second service was switched off in the network set:
    /// no asterisk, and the system calls it Invalid rather than Disconnected.
    private let withOneHeldOff = """
    Available network connection services in the current set (*=enabled):
    * (Connected)      6A7852E0-3E2A-4C8B-82BA-33132F2B3197 VPN (hidemyname.vpn) "hidemy.name vpn (OpenVPN)"      [VPN:hidemyname.vpn]
      (Invalid)        0DDD2941-7A01-42A2-AD64-665126E17353 VPN (com.vanyavpn.macos.client) "Germany"                   [VPN:com.vanyavpn.macos.client]
    """

    @Test func testEveryServiceInTheSetIsEnabledByDefault() {
        let list = VPNConfigurations.parseList(realOutput)
        #expect(list.allSatisfy { $0.isEnabled })
    }

    @Test func testAServiceHeldOffIsReadAsOffRatherThanBroken() {
        let list = VPNConfigurations.parseList(withOneHeldOff)
        #expect(list.count == 2)
        #expect(list.first!.isEnabled)
        #expect(!(list.last!.isEnabled))
        // "Invalid" is the system saying it cannot be started, which is what off
        // means here — the row must not show a broken state for it
        #expect(list.last?.state == .disconnected)
        #expect(!(list.last!.state.isOn))
    }

    @Test func testHeaderAndBlankLinesAreIgnored() {
        #expect(VPNConfigurations.parseList("").isEmpty)
        #expect(VPNConfigurations.parseList(
            "Available network connection services in the current set (*=enabled):").isEmpty)
    }

    @Test func testANonVPNServiceIsSkipped() {
        let output = """
        * (Connected)      11111111-2222-4333-8444-555555555555 PPP (ppp) "Dial-up"  [PPP:ppp]
        """
        #expect(VPNConfigurations.parseList(output).isEmpty)
    }

    @Test func testAConfigurationWithoutAnAppStillReads() {
        // a corporate IKEv2 profile has no app behind it
        let output = """
        * (Disconnected)   22222222-3333-4444-8555-666666666666 VPN "Work IKEv2"  [VPN]
        """
        let list = VPNConfigurations.parseList(output)
        #expect(list.count == 1)
        #expect(list.first?.name == "Work IKEv2")
        #expect((list.first?.bundleIdentifier) == nil)
    }

    @Test func testInBetweenStatesAreBusyRatherThanOn() {
        for (word, expected) in [("Connecting", VPNConfiguration.State.connecting),
                                 ("Disconnecting", .disconnecting)] {
            let output = """
            * (\(word))   33333333-4444-4555-8666-777777777777 VPN (x.y) "Any"  [VPN:x.y]
            """
            let state = VPNConfigurations.parseList(output).first?.state
            #expect(state == expected)
            #expect(state!.isBusy)
            #expect(!(state!.isOn))
        }
    }

    // MARK: - What the row is called

    @Test func testTheAppNameLeadsAndTheConfigurationFollows() {
        // the real confusion: the app has its own name while the configuration
        // it created is called "Germany"
        var configuration = VPNConfigurations.parseList(realOutput)[1]
        configuration.appName = "VanyaVPN"
        #expect(configuration.title == "VanyaVPN")
        #expect(configuration.subtitle == "Germany")
    }

    @Test func testWithoutAnAppTheConfigurationNameLeadsAlone() {
        let configuration = VPNConfigurations.parseList(realOutput)[1]
        #expect(configuration.title == "Germany")
        #expect((configuration.subtitle) == nil)
    }

    @Test func testAnAppNamedLikeItsConfigurationIsNotRepeated() {
        var configuration = VPNConfigurations.parseList(realOutput)[0]
        configuration.appName = "hidemy.name vpn (OpenVPN)"
        #expect((configuration.subtitle) == nil, "the same words twice is noise")
    }

    @Test func testAProtocolNameIsNotWorthARow() {
        // "hidemy.name vpn (OpenVPN)" under an app called "hidemy.name VPN" leaves
        // only the protocol, which tells the user nothing they can act on
        var configuration = VPNConfigurations.parseList(realOutput)[0]
        configuration.appName = "hidemy.name VPN"
        #expect((configuration.subtitle) == nil)
    }

    @Test func testACountrySurvivesTheFilter() {
        var configuration = VPNConfigurations.parseList(realOutput)[1]
        configuration.appName = "VanyaVPN"
        #expect(configuration.subtitle == "Germany")
    }

    @Test func testAProfileNameSurvivesToo() {
        var configuration = VPNConfiguration(id: "x", name: "Work Berlin IKEv2",
                                             bundleIdentifier: nil, state: .disconnected)
        configuration.appName = "Corporate"
        #expect(configuration.subtitle == "Work Berlin")
    }

    @Test func testStatusOutputIsOneWord() {
        #expect(VPNConfigurations.parseStatus("Connected\nExtended Status <dictionary> {") == .connected)
        #expect(VPNConfigurations.parseStatus("Disconnected") == .disconnected)
        #expect(VPNConfigurations.parseStatus("something else") == .unknown)
    }

    @Test func testAnUnnamedConfigurationIsSkippedRatherThanShownBlank() {
        let output = """
        * (Connected)   44444444-5555-4666-8777-888888888888 VPN (x.y) ""  [VPN:x.y]
        """
        #expect(VPNConfigurations.parseList(output).isEmpty)
    }

    // MARK: - The tunnel's interface

    /// Trimmed from the real `scutil --nc status <id>` of a connected OpenVPN
    /// configuration.
    private let connectedStatus = """
    Connected
    Extended Status <dictionary> {
      IPv4 : <dictionary> {
        Addresses : <array> {
          0 : 10.87.216.89
        }
        InterfaceName : utun4
        Router : 10.87.216.89
      }
      IsPrimaryInterface : 1
    }
    """

    @Test func testFindsTheInterfaceTheTunnelIsOn() {
        #expect(VPNConfigurations.interfaceName(in: connectedStatus) == "utun4")
    }

    @Test func testADisconnectedConfigurationHasNoInterface() {
        #expect((VPNConfigurations.interfaceName(in: "Disconnected")) == nil)
    }

    @Test func testAnEmptyInterfaceNameIsNoInterfaceAtAll() {
        #expect((VPNConfigurations.interfaceName(in: "  InterfaceName : ")) == nil)
    }
}
