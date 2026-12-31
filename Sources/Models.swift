import UIKit

struct Weapon {
    let name: String, damage: Float, interval: Double, reload: Double, size: Int
    let pellets: Int, spread: CGFloat, unlock: Int
    static let all = [
        Weapon(name: "Rifle", damage: 18, interval: 0.12, reload: 1.6, size: 30, pellets: 1, spread: 8, unlock: 0),
        Weapon(name: "Pistol", damage: 25, interval: 0.3, reload: 1.0, size: 12, pellets: 1, spread: 0, unlock: 0),
        Weapon(name: "Shotgun", damage: 14, interval: 0.8, reload: 2.2, size: 6, pellets: 8, spread: 45, unlock: 25),
        Weapon(name: "Sniper", damage: 120, interval: 1.2, reload: 2.5, size: 5, pellets: 1, spread: 0, unlock: 75),
        Weapon(name: "Laser", damage: 9, interval: 0.06, reload: 2.0, size: 60, pellets: 1, spread: 0, unlock: 150)]
}

struct BotType {
    let hp: Float, speed: Float, damage: Int, size: Float, fly: Float, score: Int, color: UIColor
    static let all = [
        BotType(hp: 30, speed: 0.7, damage: 4, size: 0.6, fly: 0, score: 100, color: .cyan),
        BotType(hp: 60, speed: 0.45, damage: 8, size: 0.9, fly: 0, score: 150, color: .purple),
        BotType(hp: 160, speed: 0.25, damage: 16, size: 1.3, fly: 0, score: 300, color: .blue),
        BotType(hp: 45, speed: 0.6, damage: 6, size: 0.5, fly: 1.1, score: 200, color: .magenta),
        BotType(hp: 900, speed: 0.2, damage: 25, size: 2.2, fly: 0, score: 2000, color: .red)]
}

enum Mode: String, CaseIterable {
    case survival = "SURVIVAL", endless = "ENDLESS", boss = "BOSS FIGHT", training = "TRAINING", timeAttack = "TIME ATTACK"
}
