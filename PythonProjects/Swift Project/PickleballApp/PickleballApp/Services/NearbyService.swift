import Foundation
import MultipeerConnectivity
import Observation

/// Finds other Dinksy players who have the "start game" or "add friend" screen open nearby, over Bluetooth /
/// peer-to-peer Wi-Fi. Discovery only: no connection or data exchange beyond each player's id and name.
@Observable
@MainActor
final class NearbyService: NSObject {
    struct Peer: Identifiable, Hashable { let id: UUID; let name: String; let seenAt: Date }

    private(set) var peers: [Peer] = []
    private(set) var isRunning = false

    @ObservationIgnored private var advertiser: MCNearbyServiceAdvertiser?
    @ObservationIgnored private var browser: MCNearbyServiceBrowser?
    @ObservationIgnored private var peerIndex: [MCPeerID: UUID] = [:]
    static let serviceType = "dinksy-play"

    var peerIDs: [UUID] { peers.map(\.id) }

    func start(myID: UUID, name: String) {
        guard !isRunning else { return }
        let me = MCPeerID(displayName: String(name.prefix(30)).isEmpty ? "Player" : String(name.prefix(30)))
        let adv = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: ["uid": myID.uuidString, "name": String(name.prefix(30))],
                                            serviceType: Self.serviceType)
        let br = MCNearbyServiceBrowser(peer: me, serviceType: Self.serviceType)
        adv.delegate = self
        br.delegate = self
        adv.startAdvertisingPeer()
        br.startBrowsingForPeers()
        advertiser = adv
        browser = br
        isRunning = true
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        advertiser = nil
        browser = nil
        peers = []
        peerIndex = [:]
        isRunning = false
    }

    fileprivate func found(_ peer: MCPeerID, info: [String: String]?) {
        guard let raw = info?["uid"], let id = UUID(uuidString: raw) else { return }
        peerIndex[peer] = id
        peers.removeAll { $0.id == id }
        peers.insert(Peer(id: id, name: info?["name"] ?? peer.displayName, seenAt: Date()), at: 0)
    }

    fileprivate func lost(_ peer: MCPeerID) {
        guard let id = peerIndex.removeValue(forKey: peer) else { return }
        peers.removeAll { $0.id == id }
    }
}

extension NearbyService: MCNearbyServiceBrowserDelegate, MCNearbyServiceAdvertiserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        Task { @MainActor in self.found(peerID, info: info) }
    }
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        Task { @MainActor in self.lost(peerID) }
    }
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                                withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(false, nil)   // discovery only
    }
}
