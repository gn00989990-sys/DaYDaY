import SwiftUI
import AVFoundation

// v1-289 入城鎮穿越片:年曆再縮嗰陣隨機播一條(isekai_a漩渦吸入/
// isekai_b跌落深淵/isekai_c光門穿越,主agent放入bundle),
// 全屏填滿裁邊唔留黑邊,播完先入城鎮。播唔到/卡住有5秒保險
// 收尾叫onFinish,點都唔會卡死喺黑畫面。
struct IsekaiVideo289: UIViewRepresentable {
    let url: URL
    var onFinish: () -> Void
    func makeUIView(context: Context) -> PlayerView289 {
        let view = PlayerView289()
        view.play289(url: url, onFinish: onFinish)
        return view
    }
    func updateUIView(_ uiView: PlayerView289, context: Context) {}
    static func dismantleUIView(_ uiView: PlayerView289, coordinator: ()) {
        uiView.stop289()
    }
}

final class PlayerView289: UIView {
    private var player289: AVPlayer? = nil
    private var endObserver289: NSObjectProtocol? = nil
    private var failObserver289: NSObjectProtocol? = nil
    private var statusObservation289: NSKeyValueObservation? = nil
    private var timeout289: DispatchWorkItem? = nil
    private var finished289 = false
    private var onFinish289: (() -> Void)? = nil

    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer289: AVPlayerLayer { layer as! AVPlayerLayer }

    func play289(url: URL, onFinish: @escaping () -> Void) {
        onFinish289 = onFinish
        backgroundColor = .black
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player289 = player
        playerLayer289.player = player
        // 填滿裁邊,唔留黑邊
        playerLayer289.videoGravity = .resizeAspectFill
        endObserver289 = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in self?.finish289() }
        failObserver289 = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in self?.finish289() }
        statusObservation289 = item.observe(\.status, options: [.new]) {
            [weak self] item, _ in
            if item.status == .failed {
                DispatchQueue.main.async { self?.finish289() }
            }
        }
        // 5秒保險:條片約3秒,過5秒都未播完就當播唔到,直接入城鎮
        let work = DispatchWorkItem { [weak self] in self?.finish289() }
        timeout289 = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
        player.play()
    }

    private func finish289() {
        guard !finished289 else { return }
        finished289 = true
        let callback = onFinish289
        stop289()
        callback?()
    }

    func stop289() {
        timeout289?.cancel()
        timeout289 = nil
        if let endObserver289 {
            NotificationCenter.default.removeObserver(endObserver289)
            self.endObserver289 = nil
        }
        if let failObserver289 {
            NotificationCenter.default.removeObserver(failObserver289)
            self.failObserver289 = nil
        }
        statusObservation289?.invalidate()
        statusObservation289 = nil
        player289?.pause()
        playerLayer289.player = nil
        player289 = nil
        onFinish289 = nil
    }
}

// v1-286 iOS城鎮遊戲第1+2步:地圖+勇者+野怪基本循環。
// v1-289 進展:勇者分散出生唔堆埋、各自追唔同怪、行路速度正常返
// (舊版每秒行0.028圖寬,慢到追唔到怪)、行近先攻擊扣血、
// 怪死喺新位刷新、血條/擊殺數跟住變、勇者慢慢回血唔會死。
// 底欄已刪,城鎮全屏,最底留一條廣告位。技能/裝備未做。
// v304 iOS城鎮基礎戰鬥完整化(第3步地基,技能/裝備/公會未做):
// 等級經驗/升級、打怪掉DaY幣同材料、血量精力藥水旅館循環、
// 勇者頁、城鎮存檔。數值跟Android VillageGameView原文:
// 經驗需求=等級x50,升級攻+2防+1最大血+12回滿,上限99;
// 野怪(森林區)血30/55/75/110+隨機0-20,攻4/7/10/14,
// 經驗10+tierx8,DaY幣8+隨機0-17+tierx6,尾刀先有;
// 掉落跟森林區表,藥草x3其他x1,30%額外隨機材料,
// 怪獸的血普通5%/tier>=2 15%;受傷=max(1,攻+隨機0-4-防);
// 藥水回150,血<60%飲向60%;血<15%或精力0返旅館,
// 旅館每秒回20%血+0.5精力,滿血滿精力先出;
// 精力上限100+(等級/10)x20,外出每3分鐘-1,每攻擊3下-1。
// 波波自選未經確認:5位勇者同用劍士基礎攻14血120防5
// (職業系統未搬),名叫勇者1-5,旅館位置地圖中間,
// 每位帶5支藥水瞓旅館補滿5支,血扣到1強制返旅館唔死
// (死亡/靈魂系統未搬),材料直接入村倉唔經勇者袋收購。
struct TownView: View {
    var onExit287: () -> Void = {}
    private struct Hero304: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; var maxHp: Double
        var atk: Int; var def: Int
        var lv: Int; var exp: Int
        var energy: Double
        var potions: Int
        var atkCd: Double = 0
        var atkCount304 = 0
        var energyClock304: Double = 0
        var facingLeft = false
        var moving289 = false
        var state304 = "hunt" // hunt / toInn / rest
        var maxEnergy304: Int { 100 + (lv / 10) * 20 }
        var expNeed304: Int { lv * 50 }
    }
    private struct Mon286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var wander: Double
        var tier304: Int
    }
    private struct HeroSave304: Codable {
        var hp: Double; var maxHp: Double
        var atk: Int; var def: Int
        var lv: Int; var exp: Int
        var energy: Double; var potions: Int
    }
    private struct TownSave304: Codable {
        var heroes: [HeroSave304]
        var coins: Int; var mats: [Int]; var kills: Int
    }
    private static let dropNames304 = ["藥草", "史萊姆膠", "木材", "獸牙",
                                       "鐵礦", "魔晶", "怪獸的血"]
    private static let monNames304 = ["史萊姆", "哥布林", "野狼", "骷髏兵"]
    private let innX304 = 0.50
    private let innY304 = 0.42

    @State private var heroes: [Hero304] = (0..<5).map { i in
        let pos: [(Double, Double)] = [(0.20, 0.25), (0.80, 0.25),
                                       (0.20, 0.75), (0.80, 0.75), (0.50, 0.62)]
        return Hero304(id: i, x: pos[i].0, y: pos[i].1,
                       hp: 120, maxHp: 120, atk: 14, def: 5,
                       lv: 1, exp: 0, energy: 100, potions: 5)
    }
    @State private var mons: [Mon286] = []
    @State private var kills286 = 0
    @State private var coins304 = 0
    @State private var mats304 = [Int](repeating: 0, count: 7)
    @State private var lastLog304 = ""
    @State private var selectedHero304: Int? = nil
    @State private var showWarehouse304 = false
    @State private var loaded304 = false
    @State private var nextMonId286 = 0
    @State private var tickCount289 = 0
    @State private var timer289: Timer? = nil

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    ZStack {
                        Image("town_map286")
                            .resizable()
                            .scaledToFill()
                            .frame(width: w, height: h)
                            .clipped()
                        // 旅館標記(位置波波自選,地圖中間)
                        Text("🛏️ 旅館").font(.caption2.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.black.opacity(0.45))
                            .foregroundColor(.white).clipShape(Capsule())
                            .position(x: CGFloat(innX304) * w,
                                      y: CGFloat(innY304) * h)
                        ForEach(mons) { m in
                            VStack(spacing: 1) {
                                hpBar286(frac: m.hp / m.maxHp, color: .red)
                                Image("town_mon\(m.tier304)_286")
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.13, height: w * 0.13)
                            }
                            .position(x: CGFloat(m.x) * w, y: CGFloat(m.y) * h)
                        }
                        ForEach(heroes) { hero in
                            VStack(spacing: 1) {
                                hpBar286(frac: hero.hp / hero.maxHp, color: .green)
                                Text("Lv\(hero.lv)").font(.system(size: 9).bold())
                                    .foregroundColor(.white)
                                    .shadow(color: .black, radius: 2)
                                Image("town_hero\(hero.id)_286")
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.14, height: w * 0.14)
                                    .scaleEffect(x: hero.facingLeft ? -1 : 1, y: 1)
                                    .opacity(hero.state304 == "rest" ? 0.55 : 1)
                            }
                            .position(x: CGFloat(hero.x) * w,
                                      y: CGFloat(hero.y + (hero.moving289
                                          ? sin(Double(tickCount289) * 0.9
                                                + Double(hero.id) * 1.7) * 0.004
                                          : 0)) * h)
                            .onTapGesture { selectedHero304 = hero.id }
                        }
                        VStack {
                            HStack {
                                Button { onExit287() } label: {
                                    Text("‹ 年曆").font(.caption.bold())
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Button { showWarehouse304.toggle() } label: {
                                    Text("🎁 倉庫").font(.caption.bold())
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Spacer()
                                Text("🪙 \(coins304)　擊殺 \(kills286)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Color.black.opacity(0.35))
                                    .foregroundColor(.white).clipShape(Capsule())
                            }
                            Spacer()
                            if !lastLog304.isEmpty {
                                Text(lastLog304).font(.caption2)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Color.black.opacity(0.45))
                                    .foregroundColor(.white).clipShape(Capsule())
                                    .lineLimit(2)
                            }
                        }
                        .padding(8)
                        if showWarehouse304 {
                            warehousePanel304
                        }
                        if let sel = selectedHero304,
                           let hero = heroes.first(where: { $0.id == sel }) {
                            heroPanel304(hero)
                        }
                    }
                }
            ZStack {
                Color.black.opacity(0.25)
                Text("廣告").font(.caption2).foregroundColor(.white.opacity(0.85))
            }
            .frame(height: 50)
        }
        .background(Color.black)
        .gesture(MagnificationGesture().onEnded { v in
            if v > 1.25 { onExit287() }
        })
        .onAppear {
            load304()
            if mons.isEmpty { respawn286() }
            startTimer289()
        }
        .onDisappear {
            stopTimer289()
            save304()
        }
    }

    private var warehousePanel304: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("🎁 村倉庫").font(.headline)
                Spacer()
                Button("✕") { showWarehouse304 = false }
            }
            Text("🪙 DaY幣 \(coins304)")
            ForEach(0..<7, id: \.self) { i in
                Text("\(Self.dropNames304[i]) x\(mats304[i])")
            }
            Text("材料打怪直接入倉;收購/製造未開放")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: 300)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func heroPanel304(_ hero: Hero304) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image("town_hero\(hero.id)_286")
                    .resizable().scaledToFit().frame(width: 56, height: 56)
                VStack(alignment: .leading) {
                    Text("勇者\(hero.id + 1)　Lv\(hero.lv)").font(.headline)
                    Text(stateText304(hero)).font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("✕") { selectedHero304 = nil }
            }
            Text("⚔️ 攻擊 \(hero.atk)　🛡️ 防禦 \(hero.def)")
            Text("❤️ 血量 \(Int(hero.hp))/\(Int(hero.maxHp))")
            hpBar286(frac: hero.hp / hero.maxHp, color: .green)
            Text("⚡ 精力 \(Int(hero.energy))/\(hero.maxEnergy304)")
            hpBar286(frac: hero.energy / Double(hero.maxEnergy304),
                     color: .orange)
            Text(hero.lv >= 99
                 ? "⭐ 經驗 \(hero.exp)（已滿級）"
                 : "⭐ 經驗 \(hero.exp)/\(hero.expNeed304)")
            hpBar286(frac: hero.lv >= 99 ? 1
                     : Double(hero.exp) / Double(max(1, hero.expNeed304)),
                     color: .blue)
            Text("🧪 藥水 x\(hero.potions)（回150，血<60%自動飲）")
            Text("技能/裝備：未開放（下一步先做）")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: 320)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func stateText304(_ hero: Hero304) -> String {
        switch hero.state304 {
        case "toInn": return "返緊旅館"
        case "rest": return "旅館休息緊💤"
        default: return "打怪緊"
        }
    }

    private func startTimer289() {
        guard timer289 == nil else { return }
        timer289 = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            tick286()
        }
    }
    private func stopTimer289() {
        timer289?.invalidate()
        timer289 = nil
    }

    private func hpBar286(frac: Double, color: Color) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.black.opacity(0.45))
                .frame(width: 36, height: 5)
            Capsule().fill(color)
                .frame(width: 36 * CGFloat(min(max(frac, 0), 1)), height: 5)
        }
    }

    // 存檔:獨立key,唔掂月曆資料同雲端備份格式
    private func save304() {
        guard loaded304 else { return }
        let save = TownSave304(
            heroes: heroes.map {
                HeroSave304(hp: $0.hp, maxHp: $0.maxHp, atk: $0.atk,
                            def: $0.def, lv: $0.lv, exp: $0.exp,
                            energy: $0.energy, potions: $0.potions)
            },
            coins: coins304, mats: mats304, kills: kills286)
        if let data = try? JSONEncoder().encode(save) {
            UserDefaults.standard.set(data, forKey: "town304_save_v1")
        }
    }
    private func load304() {
        guard !loaded304 else { return }
        loaded304 = true
        guard let data = UserDefaults.standard.data(forKey: "town304_save_v1"),
              let save = try? JSONDecoder().decode(TownSave304.self,
                                                   from: data)
        else { return }
        coins304 = max(0, save.coins)
        kills286 = max(0, save.kills)
        if save.mats.count == 7 {
            mats304 = save.mats.map { max(0, $0) }
        }
        for i in heroes.indices where i < save.heroes.count {
            let s = save.heroes[i]
            heroes[i].lv = min(99, max(1, s.lv))
            heroes[i].exp = max(0, s.exp)
            heroes[i].atk = max(1, s.atk)
            heroes[i].def = max(0, s.def)
            heroes[i].maxHp = max(10, s.maxHp)
            heroes[i].hp = min(heroes[i].maxHp, max(1, s.hp))
            heroes[i].energy = min(Double(heroes[i].maxEnergy304),
                                   max(0, s.energy))
            heroes[i].potions = max(0, s.potions)
        }
    }

    private func respawn286() {
        while mons.count < 6 {
            var bestX = Double.random(in: 0.10...0.90)
            var bestY = Double.random(in: 0.10...0.90)
            var bestScore = -1.0
            for _ in 0..<8 {
                let cx = Double.random(in: 0.10...0.90)
                let cy = Double.random(in: 0.10...0.90)
                let score = heroes.map { hypot($0.x - cx, $0.y - cy) }.min() ?? 1
                if score > bestScore {
                    bestScore = score
                    bestX = cx
                    bestY = cy
                }
                if score > 0.22 { break }
            }
            // Android野怪tier機率:40/30/20/10,血跟tier
            let roll = Int.random(in: 0..<100)
            let tier = roll < 40 ? 0 : roll < 70 ? 1 : roll < 90 ? 2 : 3
            let baseHp = [30.0, 55.0, 75.0, 110.0][tier]
            let hp = baseHp + Double(Int.random(in: 0...20))
            mons.append(Mon286(id: nextMonId286,
                               x: bestX, y: bestY,
                               hp: hp, maxHp: hp,
                               wander: Double.random(in: 0...6.28),
                               tier304: tier))
            nextMonId286 += 1
        }
    }

    private func moveToward304(_ hi: Int, tx: Double, ty: Double,
                               dt: Double) -> Double {
        let dx = tx - heroes[hi].x
        let dy = ty - heroes[hi].y
        let dist = hypot(dx, dy)
        if dist > 0.01 { heroes[hi].facingLeft = dx < 0 }
        if dist > 0.001 {
            let step = min(dist, 0.085 * dt)
            heroes[hi].x = min(max(heroes[hi].x + dx / dist * step, 0.05), 0.95)
            heroes[hi].y = min(max(heroes[hi].y + dy / dist * step, 0.05), 0.95)
            heroes[hi].moving289 = true
        }
        return dist
    }

    private func killReward304(hi: Int, tier: Int) {
        // 尾刀先有經驗/DaY幣/掉落,跟Android森林區(zone0)公式
        let gold = 8 + Int.random(in: 0..<18) + tier * 6
        let expGain = 10 + tier * 8
        coins304 = min(999_999_999, coins304 + gold)
        heroes[hi].exp += expGain
        let drop: Int
        switch tier {
        case 0: drop = Int.random(in: 0..<100) < 70 ? 1 : 0
        case 1: drop = Int.random(in: 0..<100) < 50 ? 2 : 4
        case 2: drop = Int.random(in: 0..<100) < 70 ? 3 : 0
        default: drop = Int.random(in: 0..<100) < 35 ? 5 : 4
        }
        let dropQty = drop == 0 ? 3 : 1
        mats304[drop] += dropQty
        if Int.random(in: 0..<100) < 30 {
            mats304[Int.random(in: 0..<3)] += 1
        }
        let bloodChance = tier >= 2 ? 15 : 5
        if Int.random(in: 0..<100) < bloodChance {
            mats304[6] += 1
        }
        lastLog304 = "勇者\(hi + 1) 打贏\(Self.monNames304[tier])，"
            + "+\(gold) DaY幣、經驗\(expGain)、"
            + "「\(Self.dropNames304[drop])」x\(dropQty)"
        while heroes[hi].lv < 99
                && heroes[hi].exp >= heroes[hi].expNeed304 {
            heroes[hi].exp -= heroes[hi].expNeed304
            heroes[hi].lv = min(99, heroes[hi].lv + 1)
            heroes[hi].atk += 2
            heroes[hi].def += 1
            heroes[hi].maxHp += 12
            heroes[hi].hp = heroes[hi].maxHp
            lastLog304 = "⬆️ 勇者\(hi + 1) 升到 Lv\(heroes[hi].lv)！"
        }
        if heroes[hi].lv >= 99 {
            heroes[hi].exp = min(heroes[hi].exp, 99 * 50)
        }
    }

    private func tick286() {
        let dt = 0.1
        tickCount289 += 1
        for i in mons.indices {
            mons[i].wander += Double.random(in: -0.25...0.25)
            mons[i].x = min(max(mons[i].x + cos(mons[i].wander) * 0.02 * dt, 0.06), 0.94)
            mons[i].y = min(max(mons[i].y + sin(mons[i].wander) * 0.02 * dt, 0.06), 0.94)
        }
        var claimed289 = Set<Int>()
        for hi in heroes.indices {
            heroes[hi].atkCd = max(0, heroes[hi].atkCd - dt)
            // 旅館休息:每秒回20%血+0.5精力,滿晒先出,補藥水到5
            if heroes[hi].state304 == "rest" {
                heroes[hi].moving289 = false
                heroes[hi].hp = min(heroes[hi].maxHp,
                                    heroes[hi].hp
                                        + heroes[hi].maxHp * 0.20 * dt)
                heroes[hi].energy = min(
                    Double(heroes[hi].maxEnergy304),
                    heroes[hi].energy + 0.5 * dt)
                if heroes[hi].hp >= heroes[hi].maxHp
                    && heroes[hi].energy >= Double(heroes[hi].maxEnergy304) {
                    heroes[hi].potions = max(heroes[hi].potions, 5)
                    heroes[hi].state304 = "hunt"
                }
                continue
            }
            if heroes[hi].state304 == "toInn" {
                let dist = moveToward304(hi, tx: innX304, ty: innY304, dt: dt)
                if dist < 0.04 {
                    heroes[hi].state304 = "rest"
                    heroes[hi].moving289 = false
                }
                continue
            }
            // 精力0或血<15%:返旅館(優先過飲藥水,跟Android優先序)
            if heroes[hi].energy <= 0
                || heroes[hi].hp < heroes[hi].maxHp * 0.15 {
                heroes[hi].state304 = "toInn"
                continue
            }
            // 血<60%飲藥水回150,飲到60%以上或冇藥為止
            while heroes[hi].hp < heroes[hi].maxHp * 0.6
                    && heroes[hi].potions > 0 {
                heroes[hi].potions -= 1
                heroes[hi].hp = min(heroes[hi].maxHp, heroes[hi].hp + 150)
                lastLog304 = "🧪 勇者\(hi + 1) 血量低，飲咗藥水，"
                    + "回復150生命（剩\(heroes[hi].potions)支）"
            }
            // 外出精力:每3分鐘-1
            heroes[hi].energyClock304 += dt
            if heroes[hi].energyClock304 >= 180 {
                heroes[hi].energyClock304 = 0
                heroes[hi].energy = max(0, heroes[hi].energy - 1)
            }
            let sorted = mons.sorted {
                hypot($0.x - heroes[hi].x, $0.y - heroes[hi].y)
                    < hypot($1.x - heroes[hi].x, $1.y - heroes[hi].y)
            }
            guard let target = sorted.first(where: { !claimed289.contains($0.id) })
                    ?? sorted.first else {
                heroes[hi].moving289 = false
                continue
            }
            claimed289.insert(target.id)
            let dist = hypot(target.x - heroes[hi].x,
                             target.y - heroes[hi].y)
            if dist > 0.08 {
                _ = moveToward304(hi, tx: target.x, ty: target.y, dt: dt)
            } else {
                heroes[hi].moving289 = false
                if heroes[hi].atkCd <= 0 {
                    heroes[hi].atkCd = 1.0
                    // 每攻擊3下扣1精力
                    heroes[hi].atkCount304 += 1
                    if heroes[hi].atkCount304 >= 3 {
                        heroes[hi].atkCount304 = 0
                        heroes[hi].energy = max(0, heroes[hi].energy - 1)
                    }
                    if let mi = mons.firstIndex(where: { $0.id == target.id }) {
                        let dmg = max(1, heroes[hi].atk
                                      + Int.random(in: -2...3))
                        mons[mi].hp -= Double(dmg)
                        if mons[mi].hp <= 0 {
                            let tier = mons[mi].tier304
                            mons.remove(at: mi)
                            kills286 += 1
                            killReward304(hi: hi, tier: tier)
                            respawn286()
                        } else {
                            // 野怪反擊:max(1,攻+隨機0-4-防)
                            let monAtk = [4, 7, 10, 14][mons[mi].tier304]
                            let taken = max(1, monAtk
                                            + Int.random(in: 0...4)
                                            - heroes[hi].def)
                            heroes[hi].hp = max(1, heroes[hi].hp
                                                - Double(taken))
                        }
                    }
                }
            }
        }
        for i in heroes.indices {
            for j in heroes.indices where j > i {
                let dx = heroes[j].x - heroes[i].x
                let dy = heroes[j].y - heroes[i].y
                let dist = hypot(dx, dy)
                if dist > 0.001 && dist < 0.07 {
                    let push = (0.07 - dist) / 2
                    heroes[i].x = min(max(heroes[i].x - dx / dist * push, 0.05), 0.95)
                    heroes[i].y = min(max(heroes[i].y - dy / dist * push, 0.05), 0.95)
                    heroes[j].x = min(max(heroes[j].x + dx / dist * push, 0.05), 0.95)
                    heroes[j].y = min(max(heroes[j].y + dy / dist * push, 0.05), 0.95)
                }
            }
        }
        if tickCount289 % 10 == 0 { save304() }
    }
}
