import ARKit
import SceneKit
import AudioToolbox

final class Bot {
    let node = SCNNode()
    let type: BotType
    var hp: Float
    let floor: Float
    var nextAttack = CACurrentMediaTime() + 2
    init(_ type: BotType, at p: simd_float3) {
        self.type = type; hp = type.hp; floor = p.y
        func part(_ g: SCNGeometry, _ x: Float, _ y: Float, _ z: Float, _ c: UIColor) {
            g.firstMaterial?.diffuse.contents = c
            let n = SCNNode(geometry: g)
            n.simdPosition = simd_float3(x, y, z)
            node.addChildNode(n)
        }
        func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat) -> SCNBox { SCNBox(width: w, height: h, length: l, chamferRadius: 0.02) }
        part(box(0.22, 0.25, 0.15), 0, 0.25, 0, type.color)
        part(SCNSphere(radius: 0.09), 0, 0.47, 0, type.color)
        part(SCNSphere(radius: 0.03), 0, 0.48, 0.08, .white)
        for s: Float in [-1, 1] {
            part(box(0.06, 0.12, 0.08), s * 0.07, 0.06, 0, .gray)
            part(box(0.06, 0.06, 0.2), s * 0.16, 0.27, 0.04, .gray)
        }
        node.simdScale = simd_float3(repeating: type.size)
        node.simdPosition = p
    }
}

final class Game: NSObject, ObservableObject, ARSessionDelegate {
    enum Phase { case menu, playing, over }
    @Published var phase = Phase.menu
    @Published var hp = 100
    @Published var score = 0
    @Published var kills = 0
    @Published var wave = 0
    @Published var ammo = 0
    @Published var weapon = 0
    @Published var reloading = false
    @Published var tracking = false
    @Published var hurt = false
    @Published var timeLeft = 60.0
    @Published var error = ""
    var mode = Mode.survival
    var firing = false
    let view = ARSCNView()
    private var bots: [Bot] = []
    private var ammoStore: [Int] = []
    private var toSpawn = 0
    private var nextSpawn = 0.0, nextShot = 0.0, reloadEnd = 0.0, last = 0.0
    private var timer: Timer?
    var totalKills: Int { UserDefaults.standard.integer(forKey: "kills") }
    var high: Int { UserDefaults.standard.integer(forKey: "high") }
    var dead: Bool { hp <= 0 }

    override init() {
        super.init()
        view.session.delegate = self
        view.autoenablesDefaultLighting = true
        view.automaticallyUpdatesLighting = true
        run()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
    }
    func run() {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        view.session.run(config)
    }
    func session(_ session: ARSession, didFailWithError e: Error) {
        error = "AR failed. Allow camera access in Settings, then reopen the app."
    }
    func start(_ m: Mode) {
        clear(); mode = m; hp = 100; score = 0; kills = 0; wave = 0; toSpawn = 0; timeLeft = 60
        ammoStore = Weapon.all.map { $0.size }
        if Weapon.all[weapon].unlock > totalKills { weapon = 0 }
        ammo = ammoStore[weapon]; reloading = false
        nextSpawn = CACurrentMediaTime() + 2
        phase = .playing
    }
    func menu() { clear(); phase = .menu }
    private func clear() {
        bots.forEach { $0.node.removeFromParentNode() }
        bots = []; firing = false
    }
    private func end() {
        phase = .over; firing = false; reloading = false
        let d = UserDefaults.standard
        d.set(max(score, high), forKey: "high")
        d.set(totalKills + kills, forKey: "kills")
    }
    func reload() {
        guard phase == .playing, !reloading, ammo < Weapon.all[weapon].size else { return }
        reloading = true
        reloadEnd = CACurrentMediaTime() + Weapon.all[weapon].reload
        AudioServicesPlaySystemSound(1105)
    }
    func nextWeapon() {
        guard phase == .playing else { return }
        ammoStore[weapon] = ammo
        repeat { weapon = (weapon + 1) % Weapon.all.count } while Weapon.all[weapon].unlock > totalKills
        ammo = ammoStore[weapon]; reloading = false
    }
    private func shoot(_ now: Double) {
        let w = Weapon.all[weapon]
        guard !reloading, now >= nextShot else { return }
        if ammo == 0 { reload(); return }
        ammo -= 1; nextShot = now + w.interval
        AudioServicesPlaySystemSound(1104)
        for _ in 0..<w.pellets {
            let p = CGPoint(x: view.bounds.midX + .random(in: -w.spread...w.spread),
                            y: view.bounds.midY + .random(in: -w.spread...w.spread))
            guard let hit = view.hitTest(p, options: nil).first,
                  let i = bots.firstIndex(where: { hit.node.parent === $0.node }) else { continue }
            bots[i].hp -= w.damage
            if bots[i].hp <= 0 {
                let b = bots.remove(at: i)
                explode(b.node.simdPosition); b.node.removeFromParentNode()
                score += b.type.score; kills += 1
            } else {
                bots[i].node.runAction(.sequence([.fadeOpacity(to: 0.3, duration: 0.04), .fadeOpacity(to: 1, duration: 0.04)]))
            }
        }
    }
    private func explode(_ p: simd_float3) {
        let s = SCNSphere(radius: 0.08)
        s.firstMaterial?.diffuse.contents = UIColor.orange
        s.firstMaterial?.emission.contents = UIColor.orange
        let n = SCNNode(geometry: s)
        n.simdPosition = p + simd_float3(0, 0.2, 0)
        view.scene.rootNode.addChildNode(n)
        n.runAction(.sequence([.group([.scale(to: 4, duration: 0.3), .fadeOut(duration: 0.3)]), .removeFromParentNode()]))
        AudioServicesPlaySystemSound(1057)
    }
    private func spawn(_ type: Int) -> Bool {
        guard let cam = view.pointOfView?.simdWorldPosition, let frame = view.session.currentFrame else { return false }
        let planes = frame.anchors.compactMap { $0 as? ARPlaneAnchor }
        for plane in planes.shuffled() {
            let x = plane.planeExtent.width / 2, z = plane.planeExtent.height / 2
            let local = simd_float4(plane.center.x + .random(in: -x...x), 0, plane.center.z + .random(in: -z...z), 1)
            let w = plane.transform * local
            let p = simd_float3(w.x, w.y, w.z)
            if p.y < cam.y - 0.4 && simd_distance(p, cam) > 1.5 {
                let b = Bot(BotType.all[type], at: p)
                bots.append(b)
                view.scene.rootNode.addChildNode(b.node)
                return true
            }
        }
        return false
    }
    private func spawnLogic(_ now: Double) {
        guard now >= nextSpawn else { return }
        switch mode {
        case .survival, .boss:
            if toSpawn == 0 {
                if bots.isEmpty { wave += 1; toSpawn = mode == .boss ? 1 : 2 + wave; nextSpawn = now + 3 }
                return
            }
            let boss = mode == .boss || (wave % 5 == 0 && toSpawn == 1)
            if spawn(boss ? 4 : .random(in: 0...min(3, wave))) { toSpawn -= 1; nextSpawn = now + 1.5 }
        default:
            if bots.count < (mode == .training ? 3 : 6), spawn(.random(in: 0...3)) { nextSpawn = now + 1.5 }
        }
    }
    private func tick() {
        let now = CACurrentMediaTime()
        let dt = Float(min(now - last, 0.1)); last = now
        var ok = false
        if case .normal? = view.session.currentFrame?.camera.trackingState { ok = true }
        if tracking != ok { tracking = ok }
        guard ok, phase != .menu, let cam = view.pointOfView?.simdWorldPosition else { return }
        for b in bots {
            var p = b.node.simdPosition
            let d = simd_float2(cam.x - p.x, cam.z - p.z)
            let dist = simd_length(d)
            if dist > 1.2 { p.x += d.x / dist * b.type.speed * dt; p.z += d.y / dist * b.type.speed * dt }
            p.y = b.floor + (b.type.fly > 0 ? b.type.fly + sin(Float(now) * 3) * 0.1 : 0)
            b.node.simdPosition = p
            b.node.simdEulerAngles.y = atan2(d.x, d.y)
            if phase == .playing && mode != .training && !dead && dist < 3 && now >= b.nextAttack {
                b.nextAttack = now + 2
                hp = max(0, hp - b.type.damage)
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                hurt = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.hurt = false }
            }
        }
        guard phase == .playing else { return }
        if dead { end(); return }
        if mode == .timeAttack {
            timeLeft -= Double(dt)
            if timeLeft <= 0 { end(); return }
        }
        if reloading && now >= reloadEnd { ammo = Weapon.all[weapon].size; reloading = false }
        if firing { shoot(now) }
        spawnLogic(now)
    }
}
