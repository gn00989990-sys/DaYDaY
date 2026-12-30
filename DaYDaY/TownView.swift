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
// 素材用返Android城鎮地圖/勇者/野怪原圖,唔用code畫扮畫風。
struct TownView: View {
    // v1-287 由年曆再縮入嚟;放大手勢/返回掣返年曆
    var onExit287: () -> Void = {}
    private struct Hero286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var atkCd: Double = 0
        var facingLeft = false
        var moving289 = false
    }
    private struct Mon286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var wander: Double
    }
    // v1-289 分散出生:四角加中間,唔再五個堆喺中間一齊衝同一隻怪
    @State private var heroes: [Hero286] = [
        Hero286(id: 0, x: 0.20, y: 0.25, hp: 120, maxHp: 120),
        Hero286(id: 1, x: 0.80, y: 0.25, hp: 120, maxHp: 120),
        Hero286(id: 2, x: 0.20, y: 0.75, hp: 120, maxHp: 120),
        Hero286(id: 3, x: 0.80, y: 0.75, hp: 120, maxHp: 120),
        Hero286(id: 4, x: 0.50, y: 0.50, hp: 120, maxHp: 120),
    ]
    @State private var mons: [Mon286] = []
    @State private var kills286 = 0
    @State private var nextMonId286 = 0
    @State private var tickCount289 = 0
    // v1-289 明確Timer:入城鎮先開,離開即停,唔漏唔喺後台空轉
    @State private var timer289: Timer? = nil

    var body: some View {
        // 地圖填滿廣告位以上成版,擊殺數右上角細膠囊,
        // 最底留廣告橫額位(暫時留位,唔接真AdMob,正式上架先連廣告)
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
                            // v1-289 行緊嗰陣輕輕上下彈,睇得出係行路唔係滑行
                            .position(x: CGFloat(hero.x) * w,
                                      y: CGFloat(hero.y + (hero.moving289
                                          ? sin(Double(tickCount289) * 0.9
                                                + Double(hero.id) * 1.7) * 0.004
                                          : 0)) * h)
                        }
                        // 左上返回年曆,右上擊殺數,都係細膠囊唔阻地圖
                        VStack {
                            HStack {
                                Button { onExit287() } label: {
                                    Text("‹ 年曆").font(.caption.bold())
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Spacer()
                                Text("擊殺 \(kills286)").font(.caption.bold())
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Color.black.opacity(0.35))
                                    .foregroundColor(.white).clipShape(Capsule())
                            }
                            Spacer()
                        }
                        .padding(8)
                    }
                }
            // 最底廣告橫額位(留位,未接真廣告)
            ZStack {
                Color.black.opacity(0.25)
                Text("廣告").font(.caption2).foregroundColor(.white.opacity(0.85)) // v298 黑底配白字
            }
            .frame(height: 50)
        }
        .background(Color.black)
        .gesture(MagnificationGesture().onEnded { v in
            if v > 1.25 { onExit287() } // 放大返出年曆
        })
        .onAppear {
            if mons.isEmpty { respawn286() }
            startTimer289()
        }
        .onDisappear { stopTimer289() }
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

    private func respawn286() {
        // v1-289 常駐6隻野怪,打死喺隨機新位刷新,
        // 盡量唔好刷喺勇者隔籬(試8個位揀離勇者最遠嗰個)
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
            mons.append(Mon286(id: nextMonId286,
                               x: bestX, y: bestY,
                               hp: 60, maxHp: 60,
                               wander: Double.random(in: 0...6.28)))
            nextMonId286 += 1
        }
    }

    private func tick286() {
        let dt = 0.1
        tickCount289 += 1
        // 野怪慢慢遊蕩(每秒約0.02圖寬,慢過勇者先追得到)
        for i in mons.indices {
            mons[i].wander += Double.random(in: -0.25...0.25)
            mons[i].x = min(max(mons[i].x + cos(mons[i].wander) * 0.02 * dt, 0.06), 0.94)
            mons[i].y = min(max(mons[i].y + sin(mons[i].wander) * 0.02 * dt, 0.06), 0.94)
        }
        // 勇者:各自搵最近又未俾人認領嘅怪(唔好五個圍同一隻堆埋),
        // 行埋去(每秒約0.085圖寬),入範圍普攻(攻速1,每秒一下)
        var claimed289 = Set<Int>()
        for hi in heroes.indices {
            heroes[hi].atkCd = max(0, heroes[hi].atkCd - dt)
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
            let dx = target.x - heroes[hi].x
            let dy = target.y - heroes[hi].y
            let dist = hypot(dx, dy)
            if dist > 0.01 { heroes[hi].facingLeft = dx < 0 }
            if dist > 0.08 {
                heroes[hi].moving289 = true
                let step = 0.085 * dt
                heroes[hi].x = min(max(heroes[hi].x + dx / dist * step, 0.05), 0.95)
                heroes[hi].y = min(max(heroes[hi].y + dy / dist * step, 0.05), 0.95)
            } else {
                heroes[hi].moving289 = false
                if heroes[hi].atkCd <= 0 {
                    heroes[hi].atkCd = 1.0
                    if let mi = mons.firstIndex(where: { $0.id == target.id }) {
                        mons[mi].hp -= Double.random(in: 12...18)
                        // 野怪反擊一下,勇者血量有下限唔會死
                        heroes[hi].hp = max(1, heroes[hi].hp - Double.random(in: 1...4))
                        if mons[mi].hp <= 0 {
                            mons.remove(at: mi)
                            kills286 += 1
                            respawn286()
                        }
                    }
                }
            }
            // 慢慢回血,血條睇得出回復
            if heroes[hi].hp < heroes[hi].maxHp {
                heroes[hi].hp = min(heroes[hi].maxHp, heroes[hi].hp + dt * 1.5)
            }
        }
        // v1-289 勇者互相推開少少,追怪嗰陣唔好疊成一個人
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
    }
}
