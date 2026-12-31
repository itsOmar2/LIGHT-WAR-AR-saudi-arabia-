import SwiftUI
import ARKit

@main struct LightWarApp: App {
    var body: some Scene { WindowGroup { RootView().preferredColorScheme(.dark).statusBarHidden() } }
}

struct Camera: UIViewRepresentable {
    let view: ARSCNView
    func makeUIView(context: Context) -> ARSCNView { view }
    func updateUIView(_ v: ARSCNView, context: Context) {}
}

struct Neon: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundColor(.white).padding(12).frame(minWidth: 90)
            .background(Color.purple.opacity(0.75)).cornerRadius(12)
            .shadow(color: .blue, radius: 8).scaleEffect(configuration.isPressed ? 0.94 : 1)
    }
}

struct RootView: View {
    @StateObject var game = Game()
    var body: some View {
        ZStack {
            Camera(view: game.view).ignoresSafeArea()
            Color.red.opacity(game.hurt ? 0.4 : (game.phase == .playing && game.hp <= 30 ? 0.2 : 0))
                .ignoresSafeArea().allowsHitTesting(false)
            if game.phase == .playing {
                Text("+").font(.system(size: 40)).foregroundColor(.cyan).ignoresSafeArea()
            }
            if game.phase == .menu { menu } else { hud }
        }.buttonStyle(Neon())
    }
    var menu: some View {
        ZStack {
            LinearGradient(colors: [.black, Color(red: 0.15, green: 0, blue: 0.3)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("LIGHT WAR AR").font(.largeTitle.bold()).foregroundColor(.cyan)
                ForEach(Mode.allCases, id: \.self) { m in Button(m.rawValue) { game.start(m) } }
                Text("ARMORY")
                ForEach(Weapon.all.indices, id: \.self) { i in
                    let w = Weapon.all[i]
                    let locked = w.unlock > game.totalKills
                    Text(locked ? "\(w.name): \(w.unlock) kills to unlock" : "\(game.weapon == i ? "▶ " : "")\(w.name)  DMG \(Int(w.damage))  AMMO \(w.size)")
                        .foregroundColor(locked ? .gray : .white)
                        .onTapGesture { if !locked { game.weapon = i } }
                }
                Text("Scan the floor slowly, then aim with your phone and hold FIRE.").font(.footnote)
                Text("High score \(game.high) · Kills \(game.totalKills)").font(.footnote)
            }.padding()
        }
    }
    var hud: some View {
        VStack(spacing: 10) {
            Text(game.mode == .timeAttack ? "TIME \(Int(game.timeLeft))  SCORE \(game.score)  KILLS \(game.kills)" : "WAVE \(game.wave)  SCORE \(game.score)  KILLS \(game.kills)").bold()
            if !game.tracking { Text(game.error.isEmpty ? "Move your phone slowly to scan the room" : game.error) }
            Spacer()
            if game.phase == .over {
                Text(game.dead ? "YOU DIED" : "TIME UP").font(.system(size: 44, weight: .black)).foregroundColor(.red)
                if game.dead { Text("SPECTATING").bold() }
                Button("RESTART") { game.start(game.mode) }
                Button("MAIN MENU") { game.menu() }
                Spacer()
            } else {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading) {
                        Text("HEALTH  \(game.hp) HP").bold()
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.black.opacity(0.6)).frame(width: 160, height: 14)
                            Capsule().fill(game.hp > 30 ? Color.green : Color.red)
                                .frame(width: 1.6 * CGFloat(game.hp), height: 14).animation(.easeOut, value: game.hp)
                        }
                    }
                    Spacer()
                    VStack(spacing: 14) {
                        Text("FIRE").font(.title2.bold()).frame(width: 90, height: 90).background(Color.red.opacity(0.7)).clipShape(Circle())
                            .gesture(DragGesture(minimumDistance: 0)
                                .onChanged { _ in game.firing = true }
                                .onEnded { _ in game.firing = false })
                        Button("SWITCH") { game.nextWeapon() }
                        Text("\(Weapon.all[game.weapon].name)  \(game.reloading ? "…" : String(game.ammo))").bold()
                        Button("RELOAD") { game.reload() }
                    }
                }
            }
        }.padding()
    }
}
