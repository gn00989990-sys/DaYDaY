import SwiftUI

// v1-286 iOS城鎮遊戲第1+2步:底部「城鎮」入口入嚟,
// 地圖+勇者+野怪基本循環(行路/刷新/追怪普攻/HP條),
// 先驗證比例同效能。技能/裝備/商店/公會係第3-5步,未做。
// 素材用返Android城鎮地圖/勇者/野怪原圖,唔用code畫扮畫風。
struct TownView: View {
    private struct Hero286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var target: Int? = nil
        var atkCd: Double = 0
        var facingLeft = false
    }
    private struct Mon286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var wander: Double
    }
    @State private var heroes: [Hero286] = (0..<5).map {
        Hero286(id: $0, x: 0.38 + Double($0) * 0.06,
                y: 0.52 + Double($0 % 2) * 0.05, hp: 120, maxHp: 120)
    }
    @State private var mons: [Mon286] = []
    @State private var kills286 = 0
    @State private var nextMonId286 = 0
    private let timer286 = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                HStack {
                    Text("🏰 城鎮").font(.headline)
                    Spacer()
                    Text("擊殺 \(kills286)").font(.subheadline).foregroundColor(.secondary)
                }
                .padding(.horizontal)
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    ZStack {
                        Image("town_map286")
                            .resizable()
                            .scaledToFill()
                            .frame(width: w, height: h)
                            .clipped()
                        ForEach(mons) { m in
                            VStack(spacing: 1) {
                                hpBar286(frac: m.hp / m.maxHp, color: .red)
                                Image("town_mon\(m.id % 4)_286")
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.13, height: w * 0.13)
                            }
                            .position(x: CGFloat(m.x) * w, y: CGFloat(m.y) * h)
                        }
                        ForEach(heroes) { hero in
                            VStack(spacing: 1) {
                                hpBar286(frac: hero.hp / hero.maxHp, color: .green)
                                Image("town_hero\(hero.id)_286")
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.14, height: w * 0.14)
                                    .scaleEffect(x: hero.facingLeft ? -1 : 1, y: 1)
                            }
                            .position(x: CGFloat(hero.x) * w, y: CGFloat(hero.y) * h)
                        }
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                Text("勇者自動搵野怪追打，野怪打死即刷新。技能／裝備／商店／公會之後分步加入。")
                    .font(.caption).foregroundColor(.secondary)
                    .padding(.horizontal)
                Spacer(minLength: 0)
            }
            .navigationBarHidden(true)
            .onAppear { if mons.isEmpty { respawn286() } }
            .onReceive(timer286) { _ in tick286() }
        }
    }

    private func hpBar286(frac: Double, color: Color) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.black.opacity(0.45))
                .frame(width: 36, height: 5)
            Capsule().fill(color)
                .frame(width: 36 * CGFloat(min(max(frac, 0), 1)), height: 5)
        }
    }

    private func respawn286() {
        // 四區常駐野怪,打死即補返(跟Android四區5-7隻概念,呢度先6隻驗效能)
        while mons.count < 6 {
            let zones: [(Double, Double)] = [(0.18, 0.22), (0.82, 0.22),
                                             (0.18, 0.82), (0.82, 0.82),
                                             (0.5, 0.16), (0.5, 0.86)]
            let z = zones[nextMonId286 % zones.count]
            mons.append(Mon286(id: nextMonId286,
                               x: z.0 + Double.random(in: -0.05...0.05),
                               y: z.1 + Double.random(in: -0.05...0.05),
                               hp: 60, maxHp: 60,
                               wander: Double.random(in: 0...6.28)))
            nextMonId286 += 1
        }
    }

    private func tick286() {
        let dt = 0.1
        // 野怪慢慢遊蕩
        for i in mons.indices {
            mons[i].wander += Double.random(in: -0.25...0.25)
            mons[i].x = min(max(mons[i].x + cos(mons[i].wander) * 0.004, 0.06), 0.94)
            mons[i].y = min(max(mons[i].y + sin(mons[i].wander) * 0.004, 0.06), 0.94)
        }
        // 勇者:搵最近野怪,行埋去,入範圍普攻(攻速1,每秒一下)
        for hi in heroes.indices {
            heroes[hi].atkCd = max(0, heroes[hi].atkCd - dt)
            guard let target = mons.min(by: {
                hypot($0.x - heroes[hi].x, $0.y - heroes[hi].y)
                    < hypot($1.x - heroes[hi].x, $1.y - heroes[hi].y)
            }) else { break }
            let dx = target.x - heroes[hi].x
            let dy = target.y - heroes[hi].y
            let dist = hypot(dx, dy)
            heroes[hi].facingLeft = dx < 0
            if dist > 0.075 {
                let step = 0.028 * dt * 10 / 10 // 每秒約0.028圖寬
                heroes[hi].x += dx / dist * step
                heroes[hi].y += dy / dist * step
            } else if heroes[hi].atkCd <= 0 {
                heroes[hi].atkCd = 1.0
                if let mi = mons.firstIndex(where: { $0.id == target.id }) {
                    mons[mi].hp -= Double.random(in: 12...18)
                    // 野怪反擊一下
                    heroes[hi].hp = max(1, heroes[hi].hp - Double.random(in: 1...4))
                    if mons[mi].hp <= 0 {
                        mons.remove(at: mi)
                        kills286 += 1
                        respawn286()
                    }
                }
            }
            // 血低慢慢回,唔好死喺第2步驗證版
            if heroes[hi].hp < heroes[hi].maxHp {
                heroes[hi].hp = min(heroes[hi].maxHp, heroes[hi].hp + dt * 0.6)
            }
        }
    }
}
