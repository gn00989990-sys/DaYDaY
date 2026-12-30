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
// v305 iOS城鎮技能地基+劍士法師(第3步第一批):
// 5位勇者跟圖定職業:劍士/騎士/弓手/法師/牧師,基礎值
// 跟Android HERO_BASE_V211固定表(D級x1,品級系統未搬,
// 波波自選):劍士14/120/5,騎士11/135/10,弓手10/70/4,
// 法師12/40/2,牧師10/115/2。淨劍士法師有技能,其他3位
// 明標未開放淨普攻,唔扮12職業齊。
// 技能點跟Android:每10級2點,99級20點;頭2招開局Lv1
// 免費,升1級1點;第3招同特別技升1級2點,技能上限Lv5。
// 修練所收費/修練時間未搬,iOS暫時直接加點(波波自選)。
// 技能公式跟Android code:乾坤135+15lv%出血每秒30%攻
// 10秒CD6;連擊(20+10lv)%x3,CD max(1,9-lv);不屈
// +(40+10lv)%攻同回復同%最大血,120秒,CD135+5lv;
// 劍術奧義(160+20lv)%,下一招傷害技能+(300+20lv)%,
// 一次性,Buff唔消耗普攻唔疊,CD max(1,11-lv);
// 魔力涌動+(40+10lv)%攻60秒CD max(5,90-5lv);
// 火球(55+35lv)% CD3;冰箭(110+40lv)% CD4;
// 隕石(120+30lv)%半徑50 CD max(1,10-lv)。
// Lv1即用戶原文90/150/150/30x3/50/180/320/150%。
// 暴擊跟Android:基礎10%,暴傷200%,連擊逐下擲,出血
// 每秒擲。未學(Lv0)技能永遠唔放。友方AoE唔打友軍:
// 隕石淨打怪。半徑50換算:Android地圖座標寬約410,
// 50/410約0.12,iOS正規化座標用0.12,係估算未驗證。
// 普攻攻速1(每秒1下),技能獨立CD,喺攻擊節奏入面
// 優先出招跟Android次序,出招嗰下唔再出普攻。
// v306 iOS城鎮技能第二批:騎士/弓手/牧師,現行Android表
// (騎士係聖光系:聖光守護/嘲諷/舉盾+不滅聖盾,唔係舊
// 橫斬表,嗰套係近衛騎士job6)。公式跟Android code:
// 聖光守護回最大血(10+10lv)%+減傷(5+5lv)%30秒
// CD max(1,40-2lv),血<90%+buff完先出;嘲諷半徑45+5lv
// 強制攻擊10秒+降攻(5+5lv)%10秒取高者,CD max(1,20-2lv);
// 舉盾被動防禦x(100+20+10lv)/100;不滅聖盾半徑50光環
// 減傷(5+5lv)%維持35+5lv秒,入範圍自動上出範圍即冇,
// CD max(1,85-5lv),Boss範圍傷80%承傷因iOS未有Boss
// 未實裝(唔扮有)。連射被動普攻(30+10lv)%觸發額外
// (115+5lv)%獨立擲暴;弱點(110+10lv)%必暴CD5;
// 疾風步攻速+(20+10lv)%移速+(30+10lv)%60秒
// CD max(5,90-5lv);千箭半徑50(50+30lv)%逐隻擲暴
// CD max(1,10-lv)。治療術半徑25血%最低者回
// (135+15lv)%攻逐下擲暴,CD max(1,11-2lv);祝福半徑15
// 攻防+攻(30+5lv)%維持115+5lv秒CD140;聖光爆發
// (100+20lv)%+降攻30+(lv-1)%10秒CD4;神聖復活半徑
// 25+5lv友方回(180+20lv)%逐位擲暴+10精力,敵方
// (130+20lv)%,CD max(1,22-2lv)。半徑換算跟v305:
// Android座標/410正規化,估算未驗證。治療/減傷/嘲諷/
// passive全部真效果,友方AoE唔打友軍。
// v307 iOS城鎮裝備商店地基(第4步第一批):商店等級/武器店/
// 防具店建築、目錄裝備入倉、勇者換裝、買藥水、村長收支。
// 數值跟Android原文:W_NAMES/W_BONUS/W_PRICE頭8件(野獸/狂獸
// 製造裝未做),防具價=武器價x85%四捨五入,A_BONUS頭8件;
// 建築重建300,升級費250x級+120x級x(級-1)/2+150,建築唔可
// 超越商店等級,商店升級250x商店等級;解鎖件數=建築等級(上限8);
// 換裝費equipFee公式:武器((基礎x其他x2)+造價)+稅,防具
// ((其他/5)x2x基礎+造價)+稅,稅率=商店等級%,造價=鍛造
// 材料x收購價(DROP_BUY藥草5膠4木3牙8鐵10魔晶30血20),
// 目錄裝其他=0所以換裝費=造價連稅;舊裝換走消失唔返倉
// (Android換裝警告原文規則)。藥水150DaY幣回150,勇者
// 少過5支補到10支自己俾錢入村長袋,取代瞓旅館免費補滿;
// 打怪DaY幣跟Android入勇者袋(舊版入村長係簡化,今次改正),
// 材料照舊直接入村倉(收購未搬)。波波自選:鍛造/製造未做,
// 村長用目錄價買裝備入倉代替鍛造扣材料;龍骨劍/龍鱗甲
// 暫用目錄固定基礎值55/35,隨機屬性/特殊未搬;現有勇者
// 遷移俾40DaY幣起步(Android新勇者40+隨機0-60)。
// v308 iOS城鎮四區野怪+怪獸群:森林/荒地/火山/冰雪四區
// (左上/右上/左下/右下,區界係iOS正規化座標估算未驗證),
// 每區常駐5-7隻即時補位,怪種跟Android MONSTERS 16種,
// 圖跟Android MON_SPRITE對應表借圖(灰燼魔像用自己圖),
// 野怪名隱藏淨血條。數值跟Android原文:tier機率40/30/20/10,
// 血(30/55/75/110+區x14+隨機0-20),攻(4/7/10/14+區x2),
// DaY幣8+隨機0-17+tierx6+區x5,經驗10+tierx8+區x4,
// 掉落分區表,藥草x3,30%額外材料,怪獸的血普通5%/
// tier>=2 15%/怪群30%。警戒40放棄56換算/410約0.098/0.137
// 估算未驗證。普通怪最多3勇者鎖定,追5秒打唔到放棄轉怪。
// 怪獸群:總等級50先出,每8分鐘一波(入城鎮重計),每區5隻
// 喺離中心最遠角出,血減半(diff降1級,iOS煉魔未搬全x1),
// 優先打群未清唔打普通怪,群怪向中心推進。未搬:煉魔難度
// 介面(全容易x1)、指定區介面(自由分區,每區上限10未觸發)、
// 同區死3次冷卻(iOS未有死亡)、寶箱受擊、天數成長(day-1)x3。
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
        var job305 = 0 // Android JOBS index:0劍士1騎士2弓手3法師4牧師
        var skillLvs305 = [1, 1, 0, 0] // 頭2招開局Lv1,第3/特別未學
        var skillCds305 = [0.0, 0.0, 0.0, 0.0]
        var buffPct305 = 0
        var buffLeft305 = 0.0
        var nextSkillPct305 = 0
        var holyReduce306 = 0
        var holyLeft306 = 0.0
        var undyingReduce306 = 0
        var undyingLeft306 = 0.0
        var undyingAuraLeft306 = 0.0 // 騎士施法者光環維持
        var blessingFlat306 = 0
        var blessingLeft306 = 0.0
        var galeAtkPct306 = 0
        var galeMovePct306 = 0
        var galeLeft306 = 0.0
        var zone308 = 0
        var chaseId308 = -1
        var chaseTime308 = 0.0
        var blacklist308 = Set<Int>()
        var grade309 = 4 // S0 A1 B2 C3 D4,舊勇者D
        var swiftLeft309 = 0.0
        var swiftCd309 = 0.0
        var inspireFlat309 = 0
        var inspireLeft309 = 0.0
        var beastPct309 = 0
        var beastLeft309 = 0.0
        var monkAtkPct309 = 0
        var monkAtkLeft309 = 0.0
        var monkStacks309 = 0
        var monkStacksLeft309 = 0.0
        var bondAtk309 = 0
        var bondDef309 = 0
        var bondHp309 = 0.0
        var bondLeft309 = 0.0
        var comboLeft309 = 0
        var comboPct309 = 0
        var gold307 = 40
        var weaponIdx307 = -1
        var armorIdx307 = -1
        var weaponBonus307 = 0
        var armorBonus307 = 0
        var rebirth311 = 0 // Android轉生次數最高3
        var weaponCrit311 = 0
        var armorHp311 = 0
        var armorReduce311 = 0
        var accKind311 = -1 // 飾物0頭角1項鍊2披風3尾巴
        var accTier311 = 0
        var accAtk311 = 0
        var accDef311 = 0
        var accHp311 = 0
        var accReduce311 = 0
        var accCrit311 = 0
        var accSpecial311 = 0
        var assignedZone312 = -1 // -1自由,0-3指定區,跟Android assignedZone
        var zoneTarget312 = -1
        var zoneSince312 = 0.0
        var skillName312 = ""
        var skillNameLeft312 = 0.0
        var maxEnergy304: Int { 100 + (lv / 10) * 20 }
        var expNeed304: Int { lv * 50 }
        var effMaxHp309: Double {
            var m = maxHp
            if job305 == 6 && skillLvs305[1] > 0 {
                m = m * Double(100 + 20 * skillLvs305[1]) / 100
            }
            if bondLeft309 > 0 { m += bondHp309 }
            return m
        }
        var effAtk305: Int {
            var a = atk
            if job305 == 6 && skillLvs305[1] > 0 {
                a = a * (100 + 20 * skillLvs305[1]) / 100
            }
            if buffLeft305 > 0 { a = a * (100 + buffPct305) / 100 }
            if beastLeft309 > 0 { a = a * (100 + beastPct309) / 100 }
            if monkAtkLeft309 > 0 {
                a = a * (100 + monkAtkPct309) / 100
            }
            if job305 == 10 && skillLvs305[2] > 0 {
                a = a * (120 + 10 * skillLvs305[2]) / 100
            }
            if blessingLeft306 > 0 { a += blessingFlat306 }
            if inspireLeft309 > 0 { a += inspireFlat309 }
            if bondLeft309 > 0 { a += bondAtk309 }
            if accSpecial311 > 0 {
                a = a * (100 + accSpecial311) / 100
            }
            if monkStacksLeft309 > 0 {
                a = a * (100 + monkStacks309 * 10) / 100
            }
            return a
        }
        var effDef306: Int {
            var d = def
            if job305 == 1 && skillLvs305[2] > 0 { // 舉盾被動
                d = d * (100 + 20 + 10 * skillLvs305[2]) / 100
            }
            if job305 == 6 && skillLvs305[1] > 0 {
                d = d * (100 + 20 * skillLvs305[1]) / 100
            }
            if job305 == 9 && skillLvs305[1] > 0 {
                d = d * (110 + 10 * skillLvs305[1]) / 100
            }
            if blessingLeft306 > 0 { d += blessingFlat306 }
            if bondLeft309 > 0 { d += bondDef309 }
            return d
        }
        var skillPointsTotal305: Int { lv >= 99 ? 20 : (lv / 10) * 2 }
        var skillPointsSpent305: Int {
            max(0, skillLvs305[0] - 1) + max(0, skillLvs305[1] - 1)
                + skillLvs305[2] * 2 + skillLvs305[3] * 2
        }
        var skillPointsLeft305: Int {
            // Android轉生每轉+1技能點疊加,已點唔重覆派
            let bonus = max(0, rebirth311
                - max(0, skillPointsSpent305 - 20))
            return max(0, skillPointsTotal305
                - skillPointsSpent305) + bonus
        }
    }
    private struct Mon286: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var hp: Double; let maxHp: Double
        var wander: Double
        var tier304: Int
        var bleedDps305 = 0
        var bleedLeft305 = 0.0
        var bleedTick305 = 0.0
        var bleedSrc305 = -1
        var tauntLeft306 = 0.0
        var tauntHero306 = -1
        var atkDownPct306 = 0
        var atkDownLeft306 = 0.0
        var zone308 = 0
        var type308 = 0
        var invader308 = false
        var aggroHero308 = -1
        var atkCd308 = 0.0
        var bossKind309 = -1 // 0野獸呀努 1狂獸毛毛
        var bossAtk309 = 0
        var bossMul309 = 1
        var bossReady309 = false
        var bossLeaving309 = false
        var bossLeft309 = 0.0
        var bossWalked309 = 0.0
        var bossAtkCount309 = 0
        var spawnX309 = 0.0
        var spawnY309 = 0.0
        var poisonStacks309 = 0
        var poisonDps309 = 0
        var poisonLeft309 = 0.0
        var poisonTick309 = 0.0
        var poisonSrc309 = -1
        var soulDps309 = 0
        var soulLeft309 = 0.0
        var soulTick309 = 0.0
        var soulSrc309 = -1
        var cursePct309 = 0
        var curseLeft309 = 0.0
        var markLeft309 = 0.0
        var rootLeft309 = 0.0
    }
    private struct Minion309: Identifiable {
        let id: Int
        var owner309: Int
        var kind309: Int // 0骷髏 1亡靈騎士
        var x: Double; var y: Double
        var hp: Double; var maxHp: Double
        var atk309: Int; var def309: Int
        var left309: Double
        var atkCd309 = 0.0
        var inspireFlat309 = 0
        var inspireLeft309 = 0.0
        var undyingReduce309 = 0
    }
    private struct Float305: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var text: String
        var ttl: Double
        var crit: Bool
    }
    private struct SkillFx312: Identifiable {
        let id: Int
        var kind: Int // 0投射1範圍2扇形3治療4增益5召喚6標記7斬擊8音波9影子10暴擊11嘲諷12藤蔓13詛咒14連線
        var x: Double; var y: Double
        var tx: Double; var ty: Double
        var radius: Double
        var ttl: Double; var maxTtl: Double
        var color: Int
        var symbol: String
        var owner: Int
    }
    private struct Gear311: Codable, Identifiable {
        var id: Int
        var kind: Int // 0武器1防具
        var idx: Int // 目錄序號0-9,8野獸9狂獸
        var bonus: Int
        var crit: Int
        var hp: Int
        var reduce: Int
        var special: Int
    }
    private struct Acc311: Codable, Identifiable {
        var id: Int
        var kind: Int
        var tier: Int
        var atk: Int
        var def: Int
        var hp: Int
        var reduce: Int
        var crit: Int
        var special: Int
    }
    private struct HeroSave304: Codable {
        var hp: Double; var maxHp: Double
        var atk: Int; var def: Int
        var lv: Int; var exp: Int
        var energy: Double; var potions: Int
        var job305: Int? = nil // v304舊檔冇呢欄,讀到nil行migration
        var skillLvs305: [Int]? = nil
        var gold307: Int? = nil // v306舊檔冇,遷移俾40起步
        var weaponIdx307: Int? = nil
        var armorIdx307: Int? = nil
        var weaponBonus307: Int? = nil
        var armorBonus307: Int? = nil
        var zone308: Int? = nil
        var grade309: Int? = nil
        var rebirth311: Int? = nil
        var weaponCrit311: Int? = nil
        var armorHp311: Int? = nil
        var armorReduce311: Int? = nil
        var acc311: [Int]? = nil
        var id312: Int? = nil
        var assignedZone312: Int? = nil
    }
    private struct TownSave304: Codable {
        var heroes: [HeroSave304]
        var coins: Int; var mats: [Int]; var kills: Int
        var shopLv307: Int? = nil
        var buildLv307: [Int]? = nil // [武器店,防具店]
        var weaponStock307: [Int]? = nil
        var armorStock307: [Int]? = nil
        var guestLv309: Int? = nil
        var gems309: Int? = nil
        var tickets309: Int? = nil
        var pity309: Int? = nil
        var cert309: Int? = nil
        var chestHp309: Int? = nil
        var bossDiff309: Int? = nil
        var guildId310: String? = nil
        var guildContrib310: Int? = nil
        var guildName310: String? = nil
        var guildItems310: [Int]? = nil
        var buffPots310: [Int]? = nil
        var guildQuest310: [Int]? = nil
        var guildAdv310: [Double]? = nil
        var guildBossDaily310: [Double]? = nil
        var guildNotice310: String? = nil
        var gear311: [Gear311]? = nil
        var accs311: [Acc311]? = nil
        var frag311: [Int]? = nil
        var nextGearId311: Int? = nil
        var autoDismiss312: Int? = nil
        var sPickTickets312: Int? = nil
        var nextHeroId312: Int? = nil
    }
    private static let dropNames304 = ["藥草", "史萊姆膠", "木材", "獸牙",
                                       "鐵礦", "魔晶", "怪獸的血"]
    private static let monNames308 = [
        "史萊姆", "哥布林", "野狼", "骷髏兵",
        "巨鉗蟹", "章魚", "海盜骷髏", "深海巨獸",
        "熔岩史萊姆", "火蜥蜴", "灰燼魔像", "炎魔",
        "雪狼", "冰晶怪", "霜巨人", "冰龍幼崽"] // Android原文
    private static let zoneNames308 = ["🌲 森林區", "🏜️ 荒地區",
                                       "🌋 火山區", "❄️ 冰雪區"]
    // Android MON_SPRITE借圖對應表原文
    private static let monSprite308 = [0, 1, 2, 3, 4, 5, 3, 4,
                                       6, 1, 3, 6, 7, 0, 2, 7]
    // 區界正規化座標估算:左上森林/右上荒地/左下火山/右下冰雪
    private static let zoneRect308: [(Double, Double, Double, Double)] = [
        (0.06, 0.06, 0.42, 0.38), (0.58, 0.06, 0.94, 0.38),
        (0.06, 0.58, 0.42, 0.94), (0.58, 0.58, 0.94, 0.94)]
    // v305 職業跟勇者圖:0劍士1騎士2弓手3法師4牧師
    private static let jobNames305 = ["劍士", "騎士", "弓手", "法師",
        "牧師", "盜賊", "近衛騎士", "死靈法師", "吟遊詩人", "武僧",
        "炮手", "德魯伊"] // Android JOBS原文
    private static let jobBase305 = [(14, 120, 5), (11, 135, 10),
        (10, 70, 4), (12, 40, 2), (10, 115, 2), (12, 75, 5),
        (11, 135, 10), (11, 70, 2), (11, 70, 2), (11, 70, 2),
        (11, 70, 2), (11, 70, 2)] // HERO_BASE_V211原文
    private static let gradeNames309 = ["S", "A", "B", "C", "D"]
    private static let gradeMul309 = [3.5, 2.3, 1.6, 1.25, 1.0]
    // v307 裝備目錄跟Android頭8件(野獸/狂獸製造裝未做)
    private static let weaponNames307 = ["木劍", "青銅劍", "精鋼劍",
        "烈焰劍", "寒冰劍", "雷霆劍", "秘銀劍", "龍骨劍",
        "野獸劍", "狂獸劍"]
    private static let weaponBonus307 = [3, 8, 14, 20, 26, 33, 42, 55,
                                         68, 68]
    private static let weaponPrice307 = [40, 120, 240, 420, 650,
                                         950, 1400, 2200, 3400, 3400]
    private static let armorNames307 = ["布甲", "藤甲", "鎖子甲",
        "烈焰甲", "寒冰甲", "雷霆甲", "秘銀甲", "龍鱗甲",
        "野獸甲", "狂獸甲"]
    private static let armorBonus307 = [2, 5, 9, 13, 17, 21, 27, 35,
                                        43, 43]
    private static let fragNames311 = ["武器碎片", "防具碎片",
        "野獸尖爪", "野獸毛髮", "狂獸利牙", "狂獸硬角",
        "神超獸雷電核"]
    private static let accNames311 = [
        ["野獸頭角", "野獸項鍊", "野獸披風", "野獸尾巴"],
        ["狂獸黑頭角", "狂獸暗項鍊", "狂獸黑披風", "狂獸黑尾巴"],
        ["神超頭角", "神超項鍊", "神超披風", "神超尾巴"]]
    private static let dropBuy307 = [5, 4, 3, 8, 10, 30, 20]
    // 技能說明用用戶原文全文,唔縮寫
    private static let skillNames305: [Int: [String]] = [
        0: ["乾坤一擲", "連擊", "不屈意志", "🌟 劍術奧義"],
        1: ["聖光守護", "嘲諷", "舉盾", "🌟 不滅聖盾"],
        2: ["連射", "弱點射擊", "疾風步", "🌟 千箭齊發"],
        3: ["火球術", "冰箭術", "魔力涌動", "🌟 隕石天降"],
        4: ["治療術", "祝福", "聖光爆發", "🌟 神聖復活術"],
        5: ["陰暗暴擊", "塗毒", "疾影", "🌟 暗影絕殺"],
        6: ["橫斬", "守護", "怒劈", "🌟 騎士的羈絆"],
        7: ["召喚骷髏", "靈魂吸取", "死亡詛咒", "🌟 召喚亡靈騎士"],
        8: ["激勵之歌", "治癒旋律", "震攝音波", "🌟 天籟之音"],
        9: ["連環拳", "金鐘罩", "養精蓄銳", "🌟 阿修羅鳳凰拳"],
        10: ["炮擊", "散射", "裝填加速", "🌟 終極炮擊"],
        11: ["藤蔓纏繞", "自然治療", "野獸之力", "🌟 自然之怒"],
    ]
    private static let skillDescs305: [Int: [String]] = [
        0: ["150%攻擊力\n（每級遞增15%）\n出血10秒，每秒30%攻擊力\n固定CD6秒",
            "30%攻擊力 x 3次\n（每級遞增10%）\nCD8秒（每級遞減1秒）",
            "Buff技能\n生命力及攻擊力+50%\n（每級遞增10%）\n維持120秒\nCD140秒（每級遞增5秒）",
            "180%攻擊力\n（每級遞增20%）\n下一招技能傷害+320%\n（每級遞增20%）\nBuff技能唔消耗，淨下一招傷害技能消耗一次性，普攻唔疊\nCD10秒（每級遞減1秒）"],
        3: ["90％攻擊力\n（每級遞增35％）\n固定CD3秒",
            "150％攻擊力\n（每級遞增40％）\n固定CD4秒",
            "buff技能\n+50％攻擊力 維持60秒\n（每級遞增10％ 每級遞減CD5秒）\nCD85秒",
            "範圍技能半徑50\n範圍攻擊 150％攻擊力\n（每級遞增30％）\nCD9秒\n（每級遞減1秒）"],
        1: ["自身\n回復自身最大生命20%\n（每級遞增10%）\n減傷10%維持30秒\n（每級遞增5%）\nCD38秒（每級遞減2秒）",
            "範圍DeBuff\n吸引半徑50範圍內所有敵人並降低攻擊力10%\n（每級遞增半徑5及降低攻擊力5%）\n維持10秒\nCD18秒（每級遞減2秒）",
            "被動技能\n增加自身30%防禦力\n（每級遞增10%）",
            "範圍Buff+光環\n半徑50範圍內所有勇者及召喚物\n增加10%減傷（每級遞增5%）\n承受半徑50範圍內勇者受所有Boss範圍技能攻擊的傷害的80％傷害（召喚物唔計）\n維持40秒（每級遞增5秒）\nCD80秒（每級遞減5秒）"],
        2: ["被動技能\n40％普攻觸發技能\n（每級遞增10％）\n120％攻擊力\n（每級遞增5％）",
            "120％攻擊力（每級遞增10％）\n必定暴擊\n（CD 5秒）",
            "Buff技能\n攻速+30％ 移速+40％ 維持60秒\n（兩項每級遞增10％ 每級CD遞減5秒）\n（CD85秒）",
            "半徑50範圍內所有野怪及BOSS\n80％攻擊力\n（每級遞增30％）\n（CD9秒）（每級遞減1秒）"],
        4: ["半徑25範圍內單體勇者\n回復自身150%攻擊力的血量\n（每級遞增15%）\nCD9秒\n（每級遞減2秒）",
            "Buff技能\n半徑15範圍內所有勇者\n增加攻擊力35%的攻擊力與防禦\n（每級遞增5%）\n維持120秒（每級遞增5秒）\nCD140秒",
            "120%攻擊力\n（每級遞增20%）\n降低目標攻擊力30%\n（每級遞增1%）\n維持10秒\n固定CD4秒",
            "範圍\n半徑30範圍內所有友方及敵方\n（每級遞增半徑5）\n友方回復自身200%攻擊力的血量及10精力\n（每級遞增20%）\n敵方150%攻擊力（每級遞增20%）\nCD20秒（每級遞減2秒）"],
        5: ["被動技能\n暴擊率+5%\n（每級遞增5%）",
            "中毒每秒30%攻擊力\n（每級遞增中毒層數）\n維持5秒（每級遞增1秒）\n固定CD4秒",
            "Buff技能\n移速+30%（每級遞增5%）\n普攻40%機率附加影攻擊（每級遞增10%機率）\n影攻擊100%攻擊力（每級遞增10%）\n維持30秒（每級遞增10秒）\nCD110秒（每級遞減10秒）",
            "130%攻擊力，必定暴擊，\nCD16秒（每級遞減2秒）\n（每暴擊率1％換算暴擊傷害5％\n暴擊率100％後每多1％換算暴擊傷害10％）"],
        6: ["每級x40%攻擊力\n固定CD3秒",
            "被動技能\n每級x20%血量攻擊防禦",
            "90%攻擊力（每級遞增20%）\n暴擊率25%（每級遞增5%）\n固定CD5秒",
            "半徑60內有騎士勇者在場才能使用\n雙方互相加入對方的血量，攻擊，防禦入自身\n維持180秒\nCD 250秒\n（每級遞減5秒）"],
        7: ["2隻骷髏能力值為自身的100%\n（只有生命、攻擊力、防禦力）\n（每級遞增15%）\n維持120秒或生命耗盡\nCD140秒\n（優先為施展者承受100％傷害）",
            "每秒45%攻擊力\n（每級遞增15%）\n維持4秒，其間傷害值轉化80%為自身生命值\n固定CD6秒",
            "降低目標30%防禦力\n（每級遞增5%）\n維持10秒\nCD25秒（每級遞減2秒）",
            "亡靈騎士能力值為自身的200%\n（只有生命、攻擊力、防禦力）（固定減傷20％）\n（每級遞增30%）\n維持160秒或生命耗盡\nCD180秒\n（次優先為施展者承受100％傷害）\n基礎攻速1.5倍"],
        8: ["半徑50範圍內所有勇者及召喚物\n增加自身40%攻擊力的攻擊力增加\n（每級遞增5%）\n維持180秒\nCD200秒（每級遞增5秒）",
            "半徑50範圍內所有勇者及召喚物\n回復自身40%攻擊力的血量\n（每級遞增5%）\nCD16秒（每級遞減1秒）",
            "90%攻擊力\n（每級遞增10%）\n固定CD5秒",
            "半徑50範圍內所有野怪及BOSS\n150%攻擊力\n（每級遞增15%）\nCD9秒（每級遞減1秒）"],
        9: ["40%攻擊力 x 3次\n（每級遞增10%）\n（目標死亡自動轉換目標繼續發動）\nCD8秒（每級遞減1秒）",
            "被動技能\n增加自身20%防禦力\n（每級遞增10%）\n被Boss類型擊中\n+10％增傷\n維持30秒最多疊加3層",
            "增加50％攻擊力\n（每級遞增10%）\n維持150秒\n增加50精力\n（每級遞增10）\nCD50秒\n（每級遞增5秒）",
            "（只能對Boss使用）\n300%攻擊力\n（每級遞增20%）\n目標最大生命1％\n（每級遞增1％）\n消耗140精力（不足夠無法使用）\n（每級遞增10）\n消耗70％現有血量\n（每級遞增5％）\n固定CD30秒"],
        10: ["70%攻擊力\n（每級遞增10%）\nCD7秒\n（每級遞減1秒）",
            "以自身對目標扇形90度範圍\n120%攻擊力\n（每級遞增20%）\n固定CD3秒",
            "被動技能\n增加自身30%攻擊力及攻擊速度\n（每級遞增10%）",
            "半徑50範圍內所有野怪及BOSS\n180%攻擊力\n（每級遞增20%）\nCD9秒\n（每級遞減1秒）"],
        11: ["110%攻擊力（每級遞增10%）\n禁止目標攻擊2秒（Boss食一半，1秒）\n目標可移動，唔打\n固定CD7秒",
            "自然治療（自身）\n200%攻擊力回復生命值（每級遞增20%）\nCD9秒（每級遞減1秒）",
            "野獸之力（自身）\n增加50%攻擊力（每級遞增15%）\n維持60秒\nCD80秒（每級遞減5秒）",
            "140%攻擊力（每級遞增25%）\n標記目標10秒受擊傷害+10%\n固定CD12秒"],
    ]
    private let innX304 = 0.50
    private let innY304 = 0.42

    @State private var heroes: [Hero304] = (0..<5).map { i in
        // 出生位對返所屬區:森林/荒地/冰雪/火山/森林
        let pos: [(Double, Double)] = [(0.20, 0.25), (0.80, 0.25),
                                       (0.80, 0.75), (0.20, 0.75), (0.35, 0.25)]
        let base = TownView.jobBase305[i]
        var hero = Hero304(id: i, x: pos[i].0, y: pos[i].1,
                           hp: Double(base.1), maxHp: Double(base.1),
                           atk: base.0, def: base.2,
                           lv: 1, exp: 0, energy: 100, potions: 5)
        hero.job305 = i
        hero.zone308 = [0, 1, 3, 2, 0][i] // Android開game四區循環
        return hero
    }
    @State private var floats305: [Float305] = []
    @State private var nextFloatId305 = 0
    @State private var mons: [Mon286] = []
    @State private var kills286 = 0
    @State private var coins304 = 0
    @State private var mats304 = [Int](repeating: 0, count: 7)
    @State private var lastLog304 = ""
    @State private var selectedHero304: Int? = nil
    @State private var showWarehouse304 = false
    @State private var showShop307 = false
    @State private var shopHero307 = 0
    @State private var shopMsg307 = ""
    @State private var shopLv307 = 1
    @State private var buildLv307 = [0, 0]
    @State private var weaponStock307 = [Int](repeating: 0, count: 8)
    @State private var armorStock307 = [Int](repeating: 0, count: 8)
    @State private var loaded304 = false
    @State private var nextMonId286 = 0
    @State private var wildTarget308 = [0, 0, 0, 0]
    @State private var invasionClock308 = 0.0
    @State private var minions309: [Minion309] = []
    @State private var nextMinionId309 = 0
    @State private var guestLv309 = 0
    @State private var gems309 = 50 // Android新用戶50鑽
    @State private var tickets309 = 20 // Android新用戶20劵
    @State private var pity309 = 0
    @State private var cert309 = 0
    @State private var chestHp309 = -1
    @State private var chestRegen309 = 0.0
    @State private var bossDiff309 = 0
    @State private var showRecruit309 = false
    @State private var showBoss309 = false
    @State private var recruitMsg309 = ""
    @State private var bossMsg309 = ""
    @State private var showGuild310 = false
    @State private var guildTab310 = 0
    @State private var guilds310: [GuildDoc310] = []
    @State private var guildMembersAll310: [GuildDoc310] = []
    @State private var guildChat310: [GuildDoc310] = []
    @State private var guildId310 = ""
    @State private var guildContrib310 = 0
    @State private var guildMyName310 = ""
    @State private var guildMsg310 = ""
    @State private var guildBusy310 = false
    @State private var guildOnline310 = false
    @State private var guildCreateName310 = ""
    @State private var guildChatInput310 = ""
    @State private var guildDonateCat310 = 0
    @State private var guildItems310 = [Int](repeating: 0, count: 6)
    @State private var buffPots310 = [Int](repeating: 0, count: 3)
    @State private var guildQuest310 = [Int](repeating: 0, count: 8)
    @State private var guildAdv310 = [Double](repeating: 0, count: 8)
    @State private var guildBossDaily310 = [Double](repeating: 0, count: 8)
    @State private var guildNotice310 = ""
    @State private var guildBossDmg310: [Int: Int] = [:]
    @State private var guildBossOpenAt310 = 0.0
    @State private var advSel310 = Set<Int>()
    @State private var advHours310 = 1
    @State private var questSel310 = -1
    @State private var shopQty310 = 1
    @State private var shopSel310 = -1
    @State private var gear311: [Gear311] = []
    @State private var accs311: [Acc311] = []
    @State private var frag311 = [Int](repeating: 0, count: 7)
    @State private var nextGearId311 = 0
    @State private var showForge311 = false
    @State private var forgeMsg311 = ""
    @State private var washGearId311 = -1
    @State private var washUseGem311 = true
    @State private var washStrong311 = true
    @State private var washPending311: Gear311? = nil
    @State private var rebirthConfirm311 = -1
    @State private var showHeroManage312 = false
    @State private var heroSort312 = 0 // 0等級1品級2職業3轉生(波波自選,Android勇者頁冇排序)
    @State private var heroFilterJob312 = -1
    @State private var dismissStage312 = 0
    @State private var dismissMsg312 = ""
    @State private var autoDismiss312 = -1 // Android門檻:-1關0=S以下1=A以下2=B以下
    @State private var sPickTickets312 = 0
    @State private var showSPick312 = false
    @State private var sPickJob312 = -1
    @State private var nextHeroId312 = 5
    @State private var fx312: [SkillFx312] = []
    @State private var nextFxId312 = 0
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
                        ForEach(0..<4, id: \.self) { z in
                            Text(Self.zoneNames308[z])
                                .font(.caption2.bold())
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.black.opacity(0.35))
                                .foregroundColor(.white).clipShape(Capsule())
                                .position(
                                    x: CGFloat((Self.zoneRect308[z].0
                                        + Self.zoneRect308[z].2) / 2) * w,
                                    y: CGFloat(z < 2 ? 0.035 : 0.965) * h)
                        }
                        ForEach(mons) { m in
                            VStack(spacing: 1) {
                                hpBar286(frac: m.hp / m.maxHp, color: .red)
                                if m.bossKind309 >= 0 {
                                    Text("\(bossName309(m.bossKind309)) \(m.bossLeaving309 ? "離開緊" : m.bossReady309 ? "\(Int(m.bossLeft309) / 60):\(String(format: "%02d", Int(m.bossLeft309) % 60))" : "入場中")")
                                        .font(.system(size: 10).bold())
                                        .foregroundColor(.yellow)
                                        .shadow(color: .black, radius: 2)
                                }
                                Image(monImage308(m))
                                    .resizable().scaledToFit()
                                    .frame(width: w * (m.bossKind309 >= 0 ? 0.24 : m.invader308 ? 0.15 : 0.13),
                                           height: w * (m.bossKind309 >= 0 ? 0.24 : m.invader308 ? 0.15 : 0.13))
                                    .overlay(Circle()
                                        .stroke(Color.red.opacity(
                                            m.invader308 ? 0.9 : 0),
                                            lineWidth: 2))
                            }
                            .position(x: CGFloat(m.x) * w, y: CGFloat(m.y) * h)
                        }
                        VStack(spacing: 1) {
                            Text("🧰 寶箱 \(chestHpNow309())/\(chestMax309())")
                                .font(.system(size: 9).bold())
                                .foregroundColor(.white)
                                .shadow(color: .black, radius: 2)
                            hpBar286(frac: Double(chestHpNow309())
                                / Double(max(1, chestMax309())),
                                color: .yellow)
                            Text("🧰").font(.system(size: 22))
                        }
                        .position(x: CGFloat(0.50) * w,
                                  y: CGFloat(0.50) * h)
                        ForEach(minions309) { m in
                            VStack(spacing: 1) {
                                hpBar286(frac: m.hp / m.maxHp,
                                         color: .purple)
                                Image("town_minion\(m.kind309)_309")
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.10,
                                           height: w * 0.10)
                            }
                            .position(x: CGFloat(m.x) * w,
                                      y: CGFloat(m.y) * h)
                        }
                        ForEach(heroes) { hero in
                            VStack(spacing: 1) {
                                hpBar286(frac: hero.hp / hero.maxHp, color: .green)
                                if hero.skillNameLeft312 > 0
                                    && !hero.skillName312.isEmpty {
                                    Text(hero.skillName312)
                                        .font(.system(size: 11).bold())
                                        .foregroundColor(.red)
                                        .shadow(color: .white, radius: 1)
                                        .shadow(color: .black, radius: 2)
                                }
                                Text("Lv\(hero.lv)\(passiveBadge312(hero))").font(.system(size: 9).bold())
                                    .foregroundColor(.white)
                                    .shadow(color: .black, radius: 2)
                                Image(heroImage309(hero.job305))
                                    .resizable().scaledToFit()
                                    .frame(width: w * 0.14, height: w * 0.14)
                                    .scaleEffect(x: hero.facingLeft ? -1 : 1, y: 1)
                                    .opacity(hero.state304 == "adv310" ? 0 : hero.state304 == "rest" ? 0.55 : 1)
                            }
                            .position(x: CGFloat(hero.x) * w,
                                      y: CGFloat(hero.y + (hero.moving289
                                          ? sin(Double(tickCount289) * 0.9
                                                + Double(hero.id) * 1.7) * 0.004
                                          : 0)) * h)
                            .onTapGesture {
                                selectedHero304 = hero.id
                                dismissStage312 = 0
                                dismissMsg312 = ""
                            }
                        }
                        ForEach(fx312) { fx in
                            skillFxView312(fx, w: w, h: h)
                        }
                        ForEach(floats305) { f in
                            Text(f.text)
                                .font(.system(size: f.crit ? 15 : 12).bold())
                                .foregroundColor(f.crit ? .yellow : .white)
                                .shadow(color: .black, radius: 2)
                                .position(x: CGFloat(f.x) * w,
                                          y: CGFloat(f.y) * h)
                        }
                        VStack {
                            HStack {
                                Button { onExit287() } label: {
                                    Text("‹ 年曆").font(.caption.bold())
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Button { showShop307.toggle() } label: {
                                    Text("🏪 商店").font(.caption.bold())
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
                                Button { showRecruit309.toggle() } label: {
                                    Text("🎲 招募").font(.caption.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Button { showBoss309.toggle() } label: {
                                    Text("🐾 首領").font(.caption.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Button { showForge311.toggle() } label: {
                                    Text("🔨 鍛造").font(.caption.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Button {
                                    showGuild310.toggle()
                                    if showGuild310 { loadGuild310() }
                                } label: {
                                    Text("🏰 公會").font(.caption.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 5)
                                        .background(Color.black.opacity(0.35))
                                        .foregroundColor(.white).clipShape(Capsule())
                                }
                                Spacer()
                                Text("🪙 \(coins304)　擊殺 \(kills286)　\(invasionText308())")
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
                        if showShop307 {
                            shopPanel307
                        }
                        if showRecruit309 {
                            recruitPanel309
                        }
                        if showBoss309 {
                            bossPanel309
                        }
                        if showForge311 {
                            forgePanel311
                        }
                        if showGuild310 {
                            guildPanel310
                        }
                        if let sel = selectedHero304,
                           let hero = heroes.first(where: { $0.id == sel }) {
                            heroPanel304(hero)
                        }
                        if showHeroManage312 {
                            heroManagePanel312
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
            invasionClock308 = 0 // 開game重計怪群,跟Android
            load304()
            if mons.isEmpty { respawn286() }
            startTimer289()
        }
        .onDisappear {
            stopTimer289()
            save304()
        }
    }

    // v309 新職業/Boss地基
    private func heroImage309(_ job: Int) -> String {
        job < 5 ? "town_hero\(job)_286" : "town_job\(job)_309"
    }
    private func bossName309(_ kind: Int) -> String {
        kind == 2 ? "暗影魔王" : kind == 1 ? "狂獸毛毛" : "野獸呀努"
    }
    private func heroCap309() -> Int {
        min(40, 5 + min(175, guestLv309) / 5) // Android npcCap
    }
    private func chestMax309() -> Int { max(1, shopLv307) * 1000 }
    private func chestHpNow309() -> Int {
        chestHp309 < 0 ? chestMax309()
            : min(chestHp309, chestMax309())
    }
    private func activeBoss309() -> Mon286? {
        mons.first { $0.bossKind309 >= 0 }
    }
    private func guestCost309() -> Int {
        // Android buildCost客房:重建200,升級250x級+100
        guestLv309 >= 175 ? -1
            : guestLv309 == 0 ? 200 : 250 * guestLv309 + 100
    }
    private func upgradeGuest309() {
        let cost = guestCost309()
        guard cost >= 0 else {
            recruitMsg309 = "客房已滿級（175級），勇者上限40人，唔收錢"
            return
        }
        guard guestLv309 + 1 <= shopLv307 else {
            recruitMsg309 = "客房唔可以超越商店等級，先升商店（商店Lv\(shopLv307)）"
            return
        }
        guard coins304 >= cost else {
            recruitMsg309 = "村長唔夠錢升客房：要\(cost)DaY幣，差\(cost - coins304)，冇扣錢"
            return
        }
        coins304 -= cost
        guestLv309 += 1
        recruitMsg309 = "🏠 客房升到 Lv\(guestLv309)/175，勇者上限\(heroCap309())人（-\(cost)DaY幣）"
        lastLog304 = recruitMsg309
        save304()
    }
    private func freeZoneCount312(_ z: Int, exceptId: Int = -1) -> Int {
        heroes.filter { $0.id != exceptId && $0.assignedZone312 < 0
            && $0.zone308 == z }.count
    }
    private func makeHero312(job: Int, grade: Int) -> Hero304 {
        let base = Self.jobBase305[job]
        let mul = Self.gradeMul309[grade]
        let newId = nextHeroId312
        nextHeroId312 += 1 // 解僱/自動解僱都唔重用id,避免舊引用撞號
        // 自由勇者去最少自由人數而且未滿10人嘅區,跟Android每區上限10
        var zone = 0
        var best = Int.max
        for z in [0, 1, 3, 2] {
            let c = freeZoneCount312(z)
            if c < 10 && c < best { best = c; zone = z }
        }
        let r = Self.zoneRect308[zone]
        var hero = Hero304(
            id: newId,
            x: (r.0 + r.2) / 2, y: (r.1 + r.3) / 2,
            hp: Double(Int((Double(base.1) * mul).rounded())),
            maxHp: Double(Int((Double(base.1) * mul).rounded())),
            atk: Int((Double(base.0) * mul).rounded()),
            def: Int((Double(base.2) * mul).rounded()),
            lv: 1, exp: 0, energy: 100, potions: 5)
        hero.job305 = job
        hero.grade309 = grade
        hero.zone308 = zone
        hero.zoneTarget312 = zone
        hero.zoneSince312 = Date().timeIntervalSince1970
        hero.gold307 = 40 + Int.random(in: 0...60)
        return hero
    }
    private func recruit309(useTicket: Bool) {
        guard heroes.count < heroCap309() else {
            recruitMsg309 = "城鎮住滿喇（\(heroes.count)/\(heroCap309())），請先解僱一位勇者，或者升級客房（每5級上限+1）"
            return
        }
        if useTicket {
            guard tickets309 > 0 else {
                recruitMsg309 = "冇勇者劵喇"
                return
            }
            tickets309 -= 1
        } else {
            guard gems309 >= 200 else {
                recruitMsg309 = "唔夠鑽：要200鑽，而家\(gems309)鑽，差\(200 - gems309)，冇扣"
                return
            }
            gems309 -= 200
        }
        // Android保底:第15抽必A~S,第30抽必S;機率S2 A8 B20 C35 D35
        let nth = pity309 + 1
        let roll = Int.random(in: 0..<100)
        let grade = nth >= 30 ? 0
            : nth == 15 ? (roll < 2 ? 0 : 1)
            : roll < 2 ? 0 : roll < 10 ? 1 : roll < 30 ? 2
            : roll < 65 ? 3 : 4
        pity309 = grade == 0 ? 0 : nth
        let job = Int.random(in: 0..<12)
        let hero = makeHero312(job: job, grade: grade)
        // Android自動解僱:門檻以下即刻離開,帶走裝備藥水金錢,費用照扣
        if autoDismiss312 >= 0 && grade > autoDismiss312 {
            recruitMsg309 = "👋 抽到 \(Self.gradeNames309[grade])級 \(Self.jobNames305[job])「勇者\(hero.id + 1)」，已按自動解僱設定即刻解僱，帶走自己嘅裝備、藥水同\(hero.gold307)DaY幣離開，召喚費用照扣（保底計數\(pity309)）"
            lastLog304 = recruitMsg309
            save304()
            return
        }
        heroes.append(hero)
        recruitMsg309 = "🎉 抽到 \(Self.gradeNames309[grade])級 \(Self.jobNames305[job])「勇者\(hero.id + 1)」加入村莊！（保底計數\(pity309)）"
        lastLog304 = recruitMsg309
        save304()
    }
    private func useSPick312() {
        guard sPickJob312 >= 0 else {
            recruitMsg309 = "未揀職業，冇扣S級自選劵"
            return
        }
        guard heroes.count < heroCap309() else {
            recruitMsg309 = "城鎮住滿喇（\(heroes.count)/\(heroCap309())），冇扣S級自選劵"
            return
        }
        guard sPickTickets312 > 0 else {
            recruitMsg309 = "冇S級勇者自選劵"
            showSPick312 = false
            return
        }
        sPickTickets312 -= 1
        let hero = makeHero312(job: sPickJob312, grade: 0)
        heroes.append(hero)
        recruitMsg309 = "🎫 用S級自選劵召喚S級 \(Self.jobNames305[hero.job305])「勇者\(hero.id + 1)」，佢加入咗村莊！（唔入保底，現有劵\(sPickTickets312)張）"
        lastLog304 = recruitMsg309
        showSPick312 = false
        sPickJob312 = -1
        save304()
    }
    private func upgradeGuest5_309() {
        let n = min(5, max(0, 175 - guestLv309))
        guard n > 0 else {
            recruitMsg309 = "客房已滿級（175級），唔收錢"
            return
        }
        guard guestLv309 + n <= shopLv307 else {
            recruitMsg309 = "客房唔可以超越商店等級，先升商店（商店Lv\(shopLv307)）"
            return
        }
        var cost = 0
        for k in 0..<n {
            let lv = guestLv309 + k
            cost += lv == 0 ? 200 : 250 * lv + 100
        }
        guard coins304 >= cost else {
            recruitMsg309 = "村長唔夠錢升\(n)級客房（要\(cost)DaY幣，差\(cost - coins304)），冇扣錢"
            return
        }
        coins304 -= cost
        guestLv309 += n
        recruitMsg309 = "🏠 客房升\(n)級做 Lv\(guestLv309)/175，勇者上限\(heroCap309())人（-\(cost)DaY幣）"
        lastLog304 = recruitMsg309
        save304()
    }
    private var recruitPanel309: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🎲 招募勇者").font(.headline)
                Spacer()
                Button("✕") { showRecruit309 = false }
            }
            Text("勇者 \(heroes.count)/\(heroCap309())人　💎\(gems309)　🎟️勇者劵x\(tickets309)")
            Text("客房 Lv\(guestLv309)/175，每5級勇者上限+1，上限40人；客房唔可以超越商店等級（商店Lv\(shopLv307)）")
                .font(.caption)
            Text("保底：已連續\(pity309)抽未出S，第15抽必A~S，第30抽必S")
                .font(.caption)
            HStack(spacing: 6) {
                Button("🎟️ 用劵召喚一名") { recruit309(useTicket: true) }
                Button("💎 200召喚一名") { recruit309(useTicket: false) }
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            Button("👥 勇者管理（名單/排序/指定區域/解僱）") {
                showHeroManage312 = true
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            Text("自動解僱（召喚後即時）").font(.subheadline.bold())
            ForEach(0..<3, id: \.self) { i in
                Button("\(autoDismiss312 == i ? "☑" : "☐") \(["S以下自動解僱（A/B/C/D）", "A以下自動解僱（B/C/D）", "B以下自動解僱（C/D）"][i])") {
                    autoDismiss312 = autoDismiss312 == i ? -1 : i
                    recruitMsg309 = autoDismiss312 < 0
                        ? "自動解僱已關閉"
                        : "已開\(["S以下自動解僱（A/B/C/D）", "A以下自動解僱（B/C/D）", "B以下自動解僱（C/D）"][i])，設定會存檔"
                    save304()
                }
                .font(.caption.bold())
                .foregroundColor(autoDismiss312 == i ? .yellow : .white)
            }
            Text("⚠️ 自動解僱嘅新勇者會即刻離開，帶走自己嘅裝備、藥水同金錢，唔可以復原；召喚費用照扣。設定會存檔（Android係關頁重置，今批按要求改存檔）。")
                .font(.caption2).foregroundColor(.secondary)
            Text("🎫 S級勇者自選劵 x\(sPickTickets312)（自選S級職業，唔入保底；劵來源/碎片兌換未移植，冇劵唔會自己出現）")
                .font(.caption)
            if sPickTickets312 > 0 {
                Button(showSPick312 ? "🎫 收起自選職業" : "🎫 使用S級自選劵") {
                    showSPick312.toggle()
                }
                .font(.caption.bold()).buttonStyle(.bordered)
                if showSPick312 {
                    Text("揀一位S級勇者職業：").font(.caption.bold())
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<3, id: \.self) { col in
                                let job = row * 3 + col
                                Button("\(Self.jobNames305[job])") {
                                    sPickJob312 = job
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 6).padding(.vertical, 4)
                                .background(sPickJob312 == job
                                    ? Color.purple.opacity(0.85)
                                    : Color.gray.opacity(0.5))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                            }
                        }
                    }
                    HStack {
                        Button("取消") {
                            showSPick312 = false
                            sPickJob312 = -1
                        }
                        .font(.caption.bold()).buttonStyle(.bordered)
                        Spacer()
                        Button("確定") { useSPick312() }
                            .font(.caption.bold())
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(Color.red.opacity(0.85))
                            .foregroundColor(.white).clipShape(Capsule())
                    }
                }
            }
            Button(guestCost309() < 0 ? "🏠 客房已滿級"
                : "🏠 \(guestLv309 == 0 ? "重建" : "升級")客房（\(guestCost309())DaY幣）") {
                upgradeGuest309()
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            Button("🏠⬆️ 升5級客房") { upgradeGuest5_309() }
                .font(.caption.bold()).buttonStyle(.bordered)
            if !recruitMsg309.isEmpty {
                Text(recruitMsg309).font(.caption).foregroundColor(.yellow)
            }
            HStack {
                Spacer()
                Button("關閉") { showRecruit309 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        }
        .frame(maxWidth: 340, maxHeight: 560)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private func summonBoss309(_ kind: Int) {
        let cost = kind == 1 ? 10000 : 5000
        let totalLv = heroes.reduce(0) { $0 + $1.lv }
        guard activeBoss309() == nil else {
            bossMsg309 = "\(bossName309(activeBoss309()!.bossKind309))進行中"
            return
        }
        guard totalLv >= 80 else {
            bossMsg309 = "勇者總等級未達80（而家\(totalLv)）"
            return
        }
        guard coins304 >= cost else {
            bossMsg309 = "村長DaY幣唔夠\(cost)（而家\(coins304)，差\(cost - coins304)），冇扣錢"
            return
        }
        coins304 -= cost
        let mul = [1, 2, 3, 5, 10, 25][bossDiff309]
        let zone = Int.random(in: 0..<4)
        let r = Self.zoneRect308[zone]
        let sx = (zone == 0 || zone == 2) ? r.0 + 0.02 : r.2 - 0.02
        let sy = zone < 2 ? r.1 + 0.02 : r.3 - 0.02
        let hp = Double(totalLv * (kind == 1 ? 150 : 100) * mul)
        var boss = Mon286(id: nextMonId286, x: sx, y: sy,
                          hp: hp, maxHp: hp, wander: 0, tier304: 3)
        nextMonId286 += 1
        boss.zone308 = zone
        boss.type308 = zone * 4 + 3
        boss.bossKind309 = kind
        boss.bossMul309 = mul
        boss.bossAtk309 = (kind == 1 ? 85 : 75) * mul
        boss.bossLeft309 = Double((kind == 1 ? 12 : 8) * 60)
        boss.spawnX309 = sx
        boss.spawnY309 = sy
        mons.append(boss)
        bossMsg309 = "🐾 \(bossName309(kind))喺\(Self.zoneNames308[zone])最遠盡頭出現，行緊去中心寶箱！血量\(Int(hp))，攻擊力\(boss.bossAtk309)，\(kind == 1 ? 12 : 8)分鐘內擊殺，飾物掉落率\(kind == 1 ? 50 : 75)%。"
        lastLog304 = bossMsg309
        save304()
    }
    private var bossPanel309: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🐾 首領挑戰").font(.headline)
                Spacer()
                Button("✕") { showBoss309 = false }
            }
            Text("挑戰首領！首領因應勇者總等級血量會增加")
            Text("條件限制：勇者總等級達80（而家\(heroes.reduce(0) { $0 + $1.lv })）")
                .font(.caption)
            Text("📜 狂獸證明書現有\(cert309)張（擊殺狂獸毛毛90%掉落，召喚神超獸消耗1張；神超獸今次未開放）")
                .font(.caption)
            Text("🧰 寶箱血量\(chestHpNow309())/\(chestMax309())（商店等級x1000，每3分鐘回1%）")
                .font(.caption)
            if let b = activeBoss309() {
                Text("\(bossName309(b.bossKind309))\(b.bossLeaving309 ? "離開緊…" : b.bossReady309 ? "進行中，剩\(Int(b.bossLeft309) / 60):\(String(format: "%02d", Int(b.bossLeft309) % 60))" : "入場中")")
                    .font(.caption).foregroundColor(.yellow)
            }
            HStack(spacing: 6) {
                Text("挑戰難度：").font(.caption.bold())
                ForEach(0..<6, id: \.self) { i in
                    Button(["簡單", "普通", "中等", "困難", "地獄", "煉獄"][i]) {
                        bossDiff309 = i
                        save304()
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(bossDiff309 == i
                        ? Color.purple.opacity(0.8)
                        : Color.gray.opacity(0.5))
                    .foregroundColor(.white).clipShape(Capsule())
                }
            }
            Text("難度倍率 x\([1, 2, 3, 5, 10, 25][bossDiff309])")
                .font(.caption)
            HStack(spacing: 8) {
                VStack(spacing: 4) {
                    Button("野獸呀努") { summonBoss309(0) }
                    Text("DaY幣5000").font(.caption2)
                }
                VStack(spacing: 4) {
                    Button("狂獸毛毛") { summonBoss309(1) }
                    Text("DaY幣10000").font(.caption2)
                }
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            if !bossMsg309.isEmpty {
                Text(bossMsg309).font(.caption).foregroundColor(.yellow)
            }
            HStack {
                Spacer()
                Button("關閉") { showBoss309 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        .frame(maxWidth: 340)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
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
            Text("🏪 商店 Lv\(shopLv307)　⚔️ 武器店 Lv\(buildLv307[0])　🛡️ 防具店 Lv\(buildLv307[1])")
                .font(.caption)
            Text("倉庫武器：" + (0..<8).filter { weaponStock307[$0] > 0 }
                .map { "\(Self.weaponNames307[$0])x\(weaponStock307[$0])" }
                .joined(separator: "、").ifEmpty307("冇"))
                .font(.caption)
            Text("倉庫防具：" + (0..<8).filter { armorStock307[$0] > 0 }
                .map { "\(Self.armorNames307[$0])x\(armorStock307[$0])" }
                .joined(separator: "、").ifEmpty307("冇"))
                .font(.caption)
            Text("💎鑽石\(gems309)　🎟️勇者劵x\(tickets309)　📜狂獸證明書x\(cert309)")
                .font(.caption)
            Text("🏠 客房 Lv\(guestLv309)/175　勇者\(heroes.count)/\(heroCap309())人　🧰寶箱\(chestHpNow309())/\(chestMax309())")
                .font(.caption)
            Text("隨機裝備x\(gear311.count)　飾物x\(accs311.count)　一般洗煉券x\(guildItems310[0])　強力洗煉券x\(guildItems310[1])")
                .font(.caption)
            Text("材料打怪直接入倉;製造/洗煉/飾物去🔨鍛造;收購未開放")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: 300)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }


    // v307 商店:80%透明圓角浮窗,紅關閉掣右下
    private func armorPrice307(_ idx: Int) -> Int {
        Int((Double(Self.weaponPrice307[idx]) * 0.85).rounded())
    }
    private func equipMats307(kind: Int, idx: Int) -> [(Int, Int)] {
        // Android equipMats:武器鐵礦+木材,防具獸牙+木材,高級加魔晶
        if kind == 0 {
            return idx >= 4
                ? [(4, (1 + idx) * 2), (2, (idx + 2) / 2 * 2),
                   (5, (idx - 3) * 2)]
                : [(4, (1 + idx) * 2), (2, (idx + 2) / 2 * 2)]
        }
        return idx >= 4
            ? [(3, (1 + idx) * 2), (2, (idx + 2) / 2 * 2),
               (5, (idx - 3) * 2)]
            : [(3, (1 + idx) * 2), (2, (idx + 2) / 2 * 2)]
    }
    private func equipFee307(kind: Int, idx: Int) -> Int {
        // Android equipFee目錄裝(其他=0):造價連商店稅,稅率=商店等級%
        let cost = equipMats307(kind: kind, idx: idx)
            .reduce(0) { $0 + $1.1 * Self.dropBuy307[$1.0] }
        return max(1, Int((Double(cost)
            * (1 + Double(shopLv307) / 100)).rounded()))
    }
    private func buildCost307(_ kind: Int) -> Int {
        // Android buildCost:重建300,升級250x級+120x級x(級-1)/2+150
        if buildLv307[kind] >= 10 { return -1 }
        if buildLv307[kind] == 0 { return 300 }
        let lv = buildLv307[kind]
        return 250 * lv + 120 * lv * (lv - 1) / 2 + 150
    }
    private func upgradeShop307() {
        if activeBoss309() != nil {
            shopMsg307 = "打Boss期間唔賣嘢，完咗先再嚟"
            return
        }
        let cost = 250 * shopLv307
        guard coins304 >= cost else {
            shopMsg307 = "村長唔夠錢升商店：要\(cost)DaY幣，差\(cost - coins304)"
            return
        }
        coins304 -= cost
        shopLv307 += 1
        shopMsg307 = "🏪 商店升到 Lv\(shopLv307)（-\(cost)DaY幣）"
        lastLog304 = shopMsg307
        save304()
    }
    private func upgradeBuild307(_ kind: Int) {
        if activeBoss309() != nil {
            shopMsg307 = "打Boss期間唔賣嘢，完咗先再嚟"
            return
        }
        let name = kind == 0 ? "武器店" : "防具店"
        let cost = buildCost307(kind)
        guard cost >= 0 else {
            shopMsg307 = "\(name)已滿級（10級），唔收錢"
            return
        }
        guard buildLv307[kind] + 1 <= shopLv307 else {
            shopMsg307 = "\(name)唔可以超越商店等級，先升商店（商店Lv\(shopLv307)）"
            return
        }
        guard coins304 >= cost else {
            shopMsg307 = "村長唔夠錢\(buildLv307[kind] == 0 ? "重建" : "升級")\(name)：要\(cost)DaY幣，差\(cost - coins304)"
            return
        }
        coins304 -= cost
        buildLv307[kind] += 1
        shopMsg307 = "🏗️ \(name)\(buildLv307[kind] == 1 ? "重建完成" : "升到 Lv\(buildLv307[kind])")，解鎖\(min(8, buildLv307[kind]))/8件（-\(cost)DaY幣）"
        lastLog304 = shopMsg307
        save304()
    }
    private func buyEquipToWarehouse307(kind: Int, idx: Int) {
        if activeBoss309() != nil {
            shopMsg307 = "打Boss期間唔賣嘢，完咗先再嚟"
            return
        }
        let name = kind == 0 ? Self.weaponNames307[idx]
            : Self.armorNames307[idx]
        guard idx < min(8, buildLv307[kind]) else {
            shopMsg307 = "「\(name)」未解鎖，需要\(kind == 0 ? "武器店" : "防具店") Lv\(idx + 1)"
            return
        }
        let price = kind == 0 ? Self.weaponPrice307[idx]
            : armorPrice307(idx)
        guard coins304 >= price else {
            shopMsg307 = "村長唔夠錢買「\(name)」入倉：要\(price)DaY幣，差\(price - coins304)，冇扣錢"
            return
        }
        coins304 -= price
        if kind == 0 { weaponStock307[idx] += 1 }
        else { armorStock307[idx] += 1 }
        shopMsg307 = "🛒 村長買「\(name)」入倉（-\(price)DaY幣）"
        lastLog304 = shopMsg307
        save304()
    }
    private func equipFromWarehouse307(kind: Int, idx: Int) {
        if activeBoss309() != nil {
            shopMsg307 = "打Boss期間唔賣嘢，完咗先再嚟"
            return
        }
        guard let hi = heroes.firstIndex(where: { $0.id == shopHero307 })
        else { return }
        let name = kind == 0 ? Self.weaponNames307[idx]
            : Self.armorNames307[idx]
        let stock = kind == 0 ? weaponStock307[idx] : armorStock307[idx]
        guard stock > 0 else {
            shopMsg307 = "倉庫冇「\(name)」，先買入倉"
            return
        }
        let curIdx = kind == 0 ? heroes[hi].weaponIdx307
            : heroes[hi].armorIdx307
        guard curIdx != idx else {
            shopMsg307 = "勇者\(hi + 1)已經裝緊「\(name)」"
            return
        }
        let fee = equipFee307(kind: kind, idx: idx)
        guard heroes[hi].gold307 >= fee else {
            shopMsg307 = "勇者\(hi + 1)唔夠錢換裝：身上\(heroes[hi].gold307)DaY幣，換裝費\(fee)，差\(fee - heroes[hi].gold307)，冇扣錢"
            return
        }
        heroes[hi].gold307 -= fee
        coins304 = min(999_999_999, coins304 + fee)
        if kind == 0 {
            weaponStock307[idx] -= 1
            heroes[hi].atk += Self.weaponBonus307[idx]
                - heroes[hi].weaponBonus307
            heroes[hi].weaponBonus307 = Self.weaponBonus307[idx]
            heroes[hi].weaponIdx307 = idx
        } else {
            armorStock307[idx] -= 1
            heroes[hi].def += Self.armorBonus307[idx]
                - heroes[hi].armorBonus307
            heroes[hi].armorBonus307 = Self.armorBonus307[idx]
            heroes[hi].armorIdx307 = idx
        }
        shopMsg307 = "⚔️ 勇者\(hi + 1)俾\(fee)DaY幣換裝費，換上「\(name)」（舊裝消失唔返倉）"
        lastLog304 = shopMsg307
        save304()
    }
    private func buyPotion307(heroId: Int) {
        if activeBoss309() != nil {
            shopMsg307 = "打Boss期間唔賣嘢，完咗先再嚟"
            return
        }
        guard let hi = heroes.firstIndex(where: { $0.id == heroId })
        else { return }
        guard heroes[hi].potions < 10 else {
            shopMsg307 = "勇者\(hi + 1)藥水已補滿10支"
            return
        }
        guard heroes[hi].gold307 >= 150 else {
            shopMsg307 = "勇者\(hi + 1)唔夠錢買藥水：身上\(heroes[hi].gold307)DaY幣，要150，差\(150 - heroes[hi].gold307)，冇扣錢"
            return
        }
        heroes[hi].gold307 -= 150
        coins304 = min(999_999_999, coins304 + 150)
        heroes[hi].potions += 1
        shopMsg307 = "🧪 勇者\(hi + 1)買藥水（-150DaY幣入村長袋，現有\(heroes[hi].potions)支）"
        lastLog304 = shopMsg307
        save304()
    }

    private func buildBtnText307(_ kind: Int) -> String {
        let name = kind == 0 ? "武器店" : "防具店"
        let act = buildLv307[kind] == 0 ? "重建" : "升級"
        let cost = buildCost307(kind)
        let costText = cost < 0 ? "滿級" : "\(cost)DaY幣"
        return "\(act)\(name)Lv\(buildLv307[kind])（\(costText)）"
    }
    private var shopPanel307: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🏪 商店 Lv\(shopLv307)").font(.headline)
                Spacer()
                Text("村長🪙\(coins304)").font(.caption.bold())
            }
            Text("建築唔可以超越商店等級；製造/洗煉/飾物去🔨鍛造")
                .font(.caption).foregroundColor(.secondary)
            HStack(spacing: 6) {
                Button("升級商店（\(250 * shopLv307)DaY幣）") {
                    upgradeShop307()
                }
                Button(buildBtnText307(0)) { upgradeBuild307(0) }
                Button(buildBtnText307(1)) { upgradeBuild307(1) }
            }
            .font(.caption.bold())
            .buttonStyle(.bordered)
            HStack(spacing: 6) {
                Text("換裝勇者：").font(.caption.bold())
                ForEach(heroes) { hero in
                    Button("\(hero.id + 1)") { shopHero307 = hero.id }
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(shopHero307 == hero.id
                            ? Color.green.opacity(0.7)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                }
            }
            if let hero = heroes.first(where: { $0.id == shopHero307 }) {
                Text("勇者\(hero.id + 1) \(Self.jobNames305[hero.job305])　🪙\(hero.gold307)　⚔️\(hero.weaponIdx307 >= 0 ? Self.weaponNames307[hero.weaponIdx307] : "冇")　🛡️\(hero.armorIdx307 >= 0 ? Self.armorNames307[hero.armorIdx307] : "冇")　🧪x\(hero.potions)")
                    .font(.caption)
                Button("🧪 勇者\(hero.id + 1)買藥水（150DaY幣，回150，上限10支）") {
                    buyPotion307(heroId: hero.id)
                }
                .font(.caption.bold()).buttonStyle(.bordered)
            }
            if !shopMsg307.isEmpty {
                Text(shopMsg307).font(.caption).foregroundColor(.yellow)
            }
            Text("⚔️ 武器店（已解鎖\(min(8, buildLv307[0]))/8）")
                .font(.subheadline.bold())
            ForEach(0..<8, id: \.self) { idx in
                equipRow307(kind: 0, idx: idx)
            }
            Text("🛡️ 防具店（已解鎖\(min(8, buildLv307[1]))/8）")
                .font(.subheadline.bold())
            ForEach(0..<8, id: \.self) { idx in
                equipRow307(kind: 1, idx: idx)
            }
            HStack {
                Spacer()
                Button("關閉") { showShop307 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        }
        .frame(maxWidth: 350, maxHeight: 560)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private func equipRow307(kind: Int, idx: Int) -> some View {
        let locked = idx >= min(8, buildLv307[kind])
        let name = kind == 0 ? Self.weaponNames307[idx]
            : Self.armorNames307[idx]
        let bonus = kind == 0 ? Self.weaponBonus307[idx]
            : Self.armorBonus307[idx]
        let price = kind == 0 ? Self.weaponPrice307[idx]
            : armorPrice307(idx)
        let stock = kind == 0 ? weaponStock307[idx] : armorStock307[idx]
        return HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(locked ? "🔒 " : "")\(name)　\(kind == 0 ? "攻擊" : "防禦")+\(bonus)　倉x\(stock)")
                    .font(.caption.bold())
                Text(locked
                     ? "需要\(kind == 0 ? "武器店" : "防具店") Lv\(idx + 1) 先解鎖"
                     : "買入倉\(price)DaY幣（村長俾）・換裝費\(equipFee307(kind: kind, idx: idx))DaY幣（勇者俾村長）")
                    .font(.caption2).foregroundColor(.white.opacity(0.85))
            }
            Spacer()
            VStack(spacing: 4) {
                Button("買入倉") { buyEquipToWarehouse307(kind: kind, idx: idx) }
                    .disabled(locked)
                Button("換裝") { equipFromWarehouse307(kind: kind, idx: idx) }
                    .disabled(locked || stock <= 0)
            }
            .font(.caption.bold()).buttonStyle(.bordered)
        }
    }

    // v311 製造/洗煉/飾物/轉生,數值跟Android code
    private func gearName311(_ g: Gear311) -> String {
        g.kind == 0 ? Self.weaponNames307[g.idx]
            : Self.armorNames307[g.idx]
    }
    private func gearText311(_ g: Gear311) -> String {
        var t = gearName311(g)
        t += g.kind == 0 ? " 攻擊+\(g.bonus)" : " 防禦+\(g.bonus)"
        if g.crit > 0 { t += " 暴擊+\(g.crit)%" }
        if g.hp > 0 { t += " 血+\(g.hp)" }
        if g.reduce > 0 { t += " 減傷+\(g.reduce)%" }
        if g.special > 0 {
            t += g.kind == 0 ? " 特殊:吸血" : " 特殊:反射"
        }
        return t
    }
    private func accName311(_ a: Acc311) -> String {
        Self.accNames311[min(2, max(0, a.tier))][min(3, max(0, a.kind))]
    }
    private func accText311(_ a: Acc311) -> String {
        var t = "攻+\(a.atk) 防+\(a.def) 血+\(a.hp)"
        t += " 減傷+\(a.reduce)% 暴擊+\(a.crit)%"
        if a.special > 0 { t += " 之心增傷+\(a.special)%" }
        return t
    }
    private func rollAcc311(tier: Int) -> Acc311 {
        // Android rollAccessory:基礎攻防隨機1-2項,血減傷暴率1-3項
        let ranges = tier == 2
            ? [(60, 140), (50, 110), (450, 750), (10, 35), (10, 45)]
            : tier == 1
            ? [(30, 100), (30, 80), (250, 500), (5, 25), (5, 35)]
            : [(0, 80), (0, 50), (0, 300), (0, 20), (0, 30)]
        var v = [0, 0, 0, 0, 0]
        let baseIdx = [0, 1].shuffled()
        for i in 0..<(1 + Int.random(in: 0..<2)) {
            let k = baseIdx[i]
            v[k] = max(1, Int.random(in: ranges[k].0...ranges[k].1))
        }
        let otherIdx = [2, 3, 4].shuffled()
        for i in 0..<(1 + Int.random(in: 0..<3)) {
            let k = otherIdx[i]
            v[k] = max(1, Int.random(in: ranges[k].0...ranges[k].1))
        }
        let special = Double.random(in: 0..<1) < 0.0005
            ? (tier == 2 ? 40 : tier == 1 ? 30 : 20) : 0
        let a = Acc311(id: nextGearId311,
                       kind: Int.random(in: 0..<4), tier: tier,
                       atk: v[0], def: v[1], hp: v[2],
                       reduce: v[3], crit: v[4], special: special)
        nextGearId311 += 1
        return a
    }
    private func rollGear311(kind: Int, idx: Int) -> Gear311 {
        var g = Gear311(id: nextGearId311, kind: kind, idx: idx,
                        bonus: 0, crit: 0, hp: 0, reduce: 0,
                        special: 0)
        nextGearId311 += 1
        if kind == 0 {
            switch idx {
            case 7:
                g.bonus = Int.random(in: 55...155)
                g.crit = Int.random(in: 5...15)
                g.special = Double.random(in: 0..<1) < 0.007 ? 1 : 0
            case 8:
                g.bonus = Int.random(in: 70...170)
                g.crit = Int.random(in: 6...15)
            case 9:
                g.bonus = Int.random(in: 85...200)
                g.crit = Int.random(in: 7...15)
            default:
                g.bonus = Self.weaponBonus307[idx]
            }
        } else {
            switch idx {
            case 7:
                g.bonus = Int.random(in: 35...70)
                g.hp = Int.random(in: 200...500)
                g.reduce = Int.random(in: 1...15)
                g.special = Double.random(in: 0..<1) < 0.007 ? 1 : 0
            case 8:
                g.bonus = Int.random(in: 35...75)
                g.hp = Int.random(in: 50...300)
                g.reduce = Int.random(in: 2...15)
            case 9:
                g.bonus = Int.random(in: 40...80)
                g.hp = Int.random(in: 150...450)
                g.reduce = Int.random(in: 5...15)
            default:
                g.bonus = Self.armorBonus307[idx]
            }
        }
        return g
    }
    private func matsText311(kind: Int, idx: Int) -> String {
        equipMats307(kind: kind, idx: idx).map {
            "\(Self.dropNames304[$0.0])x\($0.1)(倉\(mats304[$0.0]))"
        }.joined(separator: " + ")
    }
    private func forgeNormal311(kind: Int, idx: Int) {
        if activeBoss309() != nil {
            forgeMsg311 = "打Boss期間唔鍛造，完咗先"
            return
        }
        guard idx < min(8, buildLv307[kind]) else {
            forgeMsg311 = "未解鎖，需要\(kind == 0 ? "武器店" : "防具店") Lv\(idx + 1)"
            return
        }
        let mats = equipMats307(kind: kind, idx: idx)
        for m in mats where mats304[m.0] < m.1 {
            forgeMsg311 = "材料唔夠：\(matsText311(kind: kind, idx: idx))，冇扣材料"
            return
        }
        for m in mats { mats304[m.0] -= m.1 }
        if idx == 7 {
            let g = rollGear311(kind: kind, idx: idx)
            gear311.append(g)
            forgeMsg311 = "🔨 鍛造成功「\(gearText311(g))」入倉庫"
        } else {
            if kind == 0 { weaponStock307[idx] += 1 }
            else { armorStock307[idx] += 1 }
            forgeMsg311 = "🔨 鍛造成功「\(kind == 0 ? Self.weaponNames307[idx] : Self.armorNames307[idx])」入倉庫，去商店換裝"
        }
        lastLog304 = forgeMsg311
        save304()
    }
    private func fragHave311(_ mi: Int) -> Int {
        // 武器碎片/防具碎片/尖爪/利牙存公會物品,毛髮/硬角存frag311
        switch mi {
        case 0: return guildItems310[2]
        case 1: return guildItems310[3]
        case 2: return guildItems310[4]
        case 4: return guildItems310[5]
        default: return frag311[mi]
        }
    }
    private func fragDeduct311(_ mi: Int, _ n: Int) {
        switch mi {
        case 0: guildItems310[2] -= n
        case 1: guildItems310[3] -= n
        case 2: guildItems310[4] -= n
        case 4: guildItems310[5] -= n
        default: frag311[mi] -= n
        }
    }
    private func craftFrag311(kind: Int, idx: Int) {
        // Android gear250:野獸材料x5,狂獸材料x10
        let mi = kind == 0 ? (idx == 8 ? 2 : 4) : (idx == 8 ? 3 : 5)
        let cost = idx == 8 ? 5 : 10
        guard fragHave311(mi) >= cost else {
            forgeMsg311 = "材料唔夠：\(Self.fragNames311[mi])x\(cost)（倉\(fragHave311(mi))），冇扣材料"
            return
        }
        fragDeduct311(mi, cost)
        let g = rollGear311(kind: kind, idx: idx)
        gear311.append(g)
        forgeMsg311 = "🔨 製造成功「\(gearText311(g))」入倉庫（-\(Self.fragNames311[mi])x\(cost)）"
        lastLog304 = forgeMsg311
        save304()
    }
    private func equipGear311(_ gearId: Int) {
        guard let gi = gear311.firstIndex(where: { $0.id == gearId }),
              let hi = heroes.firstIndex(where: { $0.id == shopHero307 })
        else { return }
        let g = gear311[gi]
        let fee = equipFee307(kind: g.kind, idx: min(7, g.idx))
        guard heroes[hi].gold307 >= fee else {
            forgeMsg311 = "勇者\(hi + 1)唔夠錢換裝：身上\(heroes[hi].gold307)，換裝費\(fee)，差\(fee - heroes[hi].gold307)，冇扣錢"
            return
        }
        heroes[hi].gold307 -= fee
        coins304 = min(999_999_999, coins304 + fee)
        if g.kind == 0 {
            heroes[hi].atk += g.bonus - heroes[hi].weaponBonus307
            heroes[hi].weaponBonus307 = g.bonus
            heroes[hi].weaponCrit311 = g.crit
            heroes[hi].weaponIdx307 = g.idx
        } else {
            heroes[hi].def += g.bonus - heroes[hi].armorBonus307
            heroes[hi].maxHp += Double(g.hp - heroes[hi].armorHp311)
            heroes[hi].hp = min(heroes[hi].maxHp, heroes[hi].hp)
            heroes[hi].armorBonus307 = g.bonus
            heroes[hi].armorHp311 = g.hp
            heroes[hi].armorReduce311 = g.reduce
            heroes[hi].armorIdx307 = g.idx
        }
        gear311.remove(at: gi)
        forgeMsg311 = "⚔️ 勇者\(hi + 1)俾\(fee)DaY幣換裝費，裝上「\(gearText311(g))」（舊裝消失唔返倉）"
        lastLog304 = forgeMsg311
        save304()
    }
    private func accFee311(_ a: Acc311) -> Int {
        // Android accFee:基礎x其他/2+商店稅,其他0就基礎x商店等級
        let base = a.atk + a.def
        let other = a.hp + a.reduce + a.crit + a.special
        if other <= 0 { return max(1, base * shopLv307) }
        return max(1, Int((Double(base * other) / 2
            * (1 + Double(shopLv307) / 100)).rounded()))
    }
    private func equipAcc311(_ accId: Int) {
        guard let ai = accs311.firstIndex(where: { $0.id == accId }),
              let hi = heroes.firstIndex(where: { $0.id == shopHero307 })
        else { return }
        let a = accs311[ai]
        let fee = accFee311(a)
        guard heroes[hi].gold307 >= fee else {
            forgeMsg311 = "勇者\(hi + 1)唔夠錢換飾物：身上\(heroes[hi].gold307)，更換費\(fee)，差\(fee - heroes[hi].gold307)，冇扣錢"
            return
        }
        heroes[hi].gold307 -= fee
        coins304 = min(999_999_999, coins304 + fee)
        if heroes[hi].accKind311 >= 0 {
            let old = Acc311(id: nextGearId311,
                             kind: heroes[hi].accKind311,
                             tier: heroes[hi].accTier311,
                             atk: heroes[hi].accAtk311,
                             def: heroes[hi].accDef311,
                             hp: heroes[hi].accHp311,
                             reduce: heroes[hi].accReduce311,
                             crit: heroes[hi].accCrit311,
                             special: heroes[hi].accSpecial311)
            nextGearId311 += 1
            accs311.append(old)
            heroes[hi].atk = max(1, heroes[hi].atk - old.atk)
            heroes[hi].def = max(0, heroes[hi].def - old.def)
            heroes[hi].maxHp = max(10,
                heroes[hi].maxHp - Double(old.hp))
        }
        heroes[hi].accKind311 = a.kind
        heroes[hi].accTier311 = a.tier
        heroes[hi].accAtk311 = a.atk
        heroes[hi].accDef311 = a.def
        heroes[hi].accHp311 = a.hp
        heroes[hi].accReduce311 = a.reduce
        heroes[hi].accCrit311 = a.crit
        heroes[hi].accSpecial311 = a.special
        heroes[hi].atk += a.atk
        heroes[hi].def += a.def
        heroes[hi].maxHp += Double(a.hp)
        heroes[hi].hp = min(heroes[hi].maxHp,
                            heroes[hi].hp + Double(a.hp))
        accs311.remove(at: ai)
        forgeMsg311 = "💎 勇者\(hi + 1)俾\(fee)DaY幣更換費，裝上飾物「\(accName311(a))」\(accText311(a))（舊飾物返倉庫）"
        lastLog304 = forgeMsg311
        save304()
    }
    private func wash311() {
        guard let gi = gear311.firstIndex(
            where: { $0.id == washGearId311 }) else {
            forgeMsg311 = "先揀一件倉庫裝備洗煉（已裝備嘅唔洗得）"
            return
        }
        let old = gear311[gi]
        let cost = washUseGem311
            ? (washStrong311 ? 20 : 10)
            : (washStrong311 ? 200000 : 50000)
        let ticketIdx = washStrong311 ? 1 : 0
        let useTicket = washUseGem311 && guildItems310[ticketIdx] > 0
        if washUseGem311 && !useTicket && gems309 < cost {
            forgeMsg311 = "💎 鑽石唔夠：洗煉要\(cost)鑽，而家\(gems309)鑽，差\(cost - gems309)鑽，冇扣"
            return
        }
        if !washUseGem311 && coins304 < cost {
            forgeMsg311 = "DaY幣唔夠：洗煉要\(cost)，村長資金\(coins304)，差\(cost - coins304)，冇扣"
            return
        }
        if useTicket { guildItems310[ticketIdx] -= 1 }
        else if washUseGem311 { gems309 -= cost }
        else { coins304 -= cost }
        var g = rollGear311(kind: old.kind, idx: old.idx)
        g.id = old.id
        if washStrong311 {
            // 強力鎖定原本特殊,鑽石強力有機會新增
            g.special = old.special
            if washUseGem311 && g.special == 0
                && Double.random(in: 0..<1) < 0.007 {
                g.special = 1
            }
        } else if washUseGem311 {
            // 鑽石一般基礎維持或更高,特殊重抽可加可減
            g.bonus = max(old.bonus, g.bonus)
            g.crit = max(old.crit, g.crit)
            g.hp = max(old.hp, g.hp)
            g.reduce = max(old.reduce, g.reduce)
        }
        washPending311 = g
        let costText = useTicket
            ? "\(washStrong311 ? "強力" : "一般")洗煉券x1（免\(cost)鑽）"
            : washUseGem311 ? "\(cost)鑽石" : "\(cost)DaY幣"
        forgeMsg311 = "🔨 用\(costText)\(washStrong311 ? "強力" : "一般")洗煉「\(gearName311(old))」，揀保留舊屬性定換新屬性"
        lastLog304 = forgeMsg311
        save304()
    }
    private func applyRebirth311(heroId: Int) {
        guard let hi = heroes.firstIndex(where: { $0.id == heroId }),
              heroes[hi].lv >= 99, heroes[hi].exp >= 99 * 50,
              heroes[hi].rebirth311 < 3 else { return }
        rebirthConfirm311 = -1
        heroes[hi].rebirth311 += 1
        let coins = max(0, heroes[hi].gold307)
        heroes[hi].gold307 = 0
        coins304 = min(999_999_999, coins304 + coins)
        heroes[hi].atk = max(1, heroes[hi].atk - 2 * 98)
        heroes[hi].def = max(0, heroes[hi].def - 98)
        heroes[hi].maxHp = max(10, heroes[hi].maxHp - 12 * 98)
        heroes[hi].hp = heroes[hi].maxHp
        heroes[hi].lv = 1
        heroes[hi].exp = 0
        heroes[hi].energy = Double(heroes[hi].maxEnergy304)
        heroes[hi].state304 = "hunt"
        lastLog304 = "🔥 勇者\(hi + 1)轉生完成（\(heroes[hi].rebirth311)轉）！等級還原1Lv，移速+30%，技能點+1，裝備及已點技能不變，\(coins)DaY幣歸村長"
        save304()
    }
    private var forgePanel311: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🔨 鍛造/洗煉/飾物").font(.headline)
                Spacer()
                Text("村長🪙\(coins304) 💎\(gems309)")
                    .font(.caption.bold())
            }
            HStack(spacing: 6) {
                Text("勇者：").font(.caption.bold())
                ForEach(heroes) { hero in
                    Button("\(hero.id + 1)") { shopHero307 = hero.id }
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(shopHero307 == hero.id
                            ? Color.green.opacity(0.7)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                }
            }
            Text("材料：武器碎片\(guildItems310[2]) 防具碎片\(guildItems310[3]) 野獸尖爪\(guildItems310[4]) 野獸毛髮\(frag311[3]) 狂獸利牙\(guildItems310[5]) 狂獸硬角\(frag311[5])")
                .font(.caption2)
            Text("洗煉券：一般\(guildItems310[0]) 強力\(guildItems310[1])（免鑽石洗煉費）")
                .font(.caption2)
            if !forgeMsg311.isEmpty {
                Text(forgeMsg311).font(.caption).foregroundColor(.yellow)
            }
            Text("⚔️ 武器製造（材料跟Android配方）")
                .font(.subheadline.bold())
            ForEach(0..<8, id: \.self) { idx in
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Self.weaponNames307[idx]) 攻擊+\(Self.weaponBonus307[idx])\(idx == 7 ? "（隨機55-155）" : "") 倉x\(weaponStock307[idx])")
                            .font(.caption.bold())
                        Text(matsText311(kind: 0, idx: idx))
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.85))
                    }
                    Spacer()
                    Button("鍛造") { forgeNormal311(kind: 0, idx: idx) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
            Text("🛡️ 防具製造").font(.subheadline.bold())
            ForEach(0..<8, id: \.self) { idx in
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Self.armorNames307[idx]) 防禦+\(Self.armorBonus307[idx])\(idx == 7 ? "（隨機35-70）" : "") 倉x\(armorStock307[idx])")
                            .font(.caption.bold())
                        Text(matsText311(kind: 1, idx: idx))
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.85))
                    }
                    Spacer()
                    Button("鍛造") { forgeNormal311(kind: 1, idx: idx) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
            Text("🐾 碎片製造（隨機屬性）").font(.subheadline.bold())
            ForEach([8, 9], id: \.self) { idx in
                HStack {
                    Text("\(Self.weaponNames307[idx])：\(Self.fragNames311[idx == 8 ? 2 : 4])x\(idx == 8 ? 5 : 10)（倉\(fragHave311(idx == 8 ? 2 : 4))）")
                        .font(.caption)
                    Spacer()
                    Button("製造") { craftFrag311(kind: 0, idx: idx) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
                HStack {
                    Text("\(Self.armorNames307[idx])：\(Self.fragNames311[idx == 8 ? 3 : 5])x\(idx == 8 ? 5 : 10)（倉\(fragHave311(idx == 8 ? 3 : 5))）")
                        .font(.caption)
                    Spacer()
                    Button("製造") { craftFrag311(kind: 1, idx: idx) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
            Text("🎒 倉庫裝備（換裝/洗煉，已裝備唔喺度）")
                .font(.subheadline.bold())
            if gear311.isEmpty {
                Text("倉庫冇隨機屬性裝備，鍛造龍骨/龍鱗/野獸/狂獸裝先有")
                    .font(.caption).foregroundColor(.secondary)
            }
            ForEach(gear311) { g in
                HStack(alignment: .top, spacing: 6) {
                    Text("\(washGearId311 == g.id ? "☑️ " : "")\(gearText311(g))")
                        .font(.caption)
                    Spacer()
                    Button("換裝") { equipGear311(g.id) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                    Button("揀洗煉") { washGearId311 = g.id }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
            HStack(spacing: 6) {
                Button(washUseGem311 ? "☑ 鑽石洗煉" : "☐ 鑽石洗煉") {
                    washUseGem311 = true
                }
                Button(!washUseGem311 ? "☑ DaY幣洗煉" : "☐ DaY幣洗煉") {
                    washUseGem311 = false
                }
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            HStack(spacing: 6) {
                Button(washStrong311 ? "☑ 強力" : "☐ 強力") {
                    washStrong311 = true
                }
                Button(!washStrong311 ? "☑ 一般" : "☐ 一般") {
                    washStrong311 = false
                }
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            Text(washUseGem311
                 ? "強力20鑽鎖定特殊有機會新增；一般10鑽基礎維持或更高特殊重抽。有洗煉券自動免鑽"
                 : "強力20萬DaY幣鎖定特殊唔新增；一般5萬DaY幣全數值隨機")
                .font(.caption2)
            Button("🔨 洗煉揀中裝備") { wash311() }
                .font(.caption.bold()).buttonStyle(.bordered)
            if let pend = washPending311,
               let old = gear311.first(where: { $0.id == pend.id }) {
                Text("洗煉結果\n舊屬性：\(gearText311(old))\n新屬性：\(gearText311(pend))")
                    .font(.caption).foregroundColor(.yellow)
                HStack(spacing: 6) {
                    Button("保留舊屬性") { washPending311 = nil }
                    Button("換新屬性") {
                        if let gi = gear311.firstIndex(
                            where: { $0.id == pend.id }) {
                            gear311[gi] = pend
                        }
                        washPending311 = nil
                        forgeMsg311 = "🔨 洗煉換上新屬性：\(gearText311(pend))"
                        save304()
                    }
                }
                .font(.caption.bold()).buttonStyle(.bordered)
            }
            Text("💎 倉庫飾物（Boss掉落）").font(.subheadline.bold())
            if accs311.isEmpty {
                Text("倉庫冇飾物，打野獸呀努75%/狂獸毛毛50%掉")
                    .font(.caption).foregroundColor(.secondary)
            }
            ForEach(accs311) { a in
                HStack(alignment: .top, spacing: 6) {
                    Text("\(accName311(a)) \(accText311(a)) 更換費\(accFee311(a))")
                        .font(.caption)
                    Spacer()
                    Button("裝備") { equipAcc311(a.id) }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
            HStack {
                Spacer()
                Button("關閉") { showForge311 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        }
        .frame(maxWidth: 350, maxHeight: 560)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }


    private func heroStatus312(_ hero: Hero304) -> String {
        if hero.state304 == "adv310" { return "⚔️ 冒險團出發中" }
        if advSel310.contains(hero.id) { return "⚔️ 冒險團預約揀選中" }
        return stateText304(hero)
    }
    private func assignedText312(_ hero: Hero304) -> String {
        hero.assignedZone312 >= 0
            ? "📌 指定\(Self.zoneNames308[hero.assignedZone312])"
            : "自由（而家\(Self.zoneNames308[hero.zone308])）"
    }
    private var sortedHeroes312: [Hero304] {
        let list = heroes.filter {
            heroFilterJob312 < 0 || $0.job305 == heroFilterJob312
        }
        switch heroSort312 {
        case 1:
            return list.sorted {
                $0.grade309 != $1.grade309
                    ? $0.grade309 < $1.grade309 : $0.lv > $1.lv
            }
        case 2:
            return list.sorted {
                $0.job305 != $1.job305
                    ? $0.job305 < $1.job305 : $0.lv > $1.lv
            }
        case 3:
            return list.sorted {
                $0.rebirth311 != $1.rebirth311
                    ? $0.rebirth311 > $1.rebirth311 : $0.lv > $1.lv
            }
        default:
            return list.sorted {
                $0.lv != $1.lv ? $0.lv > $1.lv
                    : $0.grade309 < $1.grade309
            }
        }
    }
    private var heroManagePanel312: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("👥 勇者管理（\(heroes.count)/\(heroCap309())）")
                    .font(.headline)
                Spacer()
                Button("✕") { showHeroManage312 = false }
            }
            Text("撳一位勇者入詳細頁睇技能、指定區域或者解僱。排序/篩選係波波自選（Android勇者頁冇排序）。")
                .font(.caption).foregroundColor(.secondary)
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { i in
                    Button(["等級", "品級", "職業", "轉生"][i]) {
                        heroSort312 = i
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(heroSort312 == i
                        ? Color.purple.opacity(0.85)
                        : Color.gray.opacity(0.5))
                    .foregroundColor(.white).clipShape(Capsule())
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    Button("全部職業") { heroFilterJob312 = -1 }
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(heroFilterJob312 < 0
                            ? Color.purple.opacity(0.85)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                    ForEach(0..<12, id: \.self) { job in
                        Button(Self.jobNames305[job]) {
                            heroFilterJob312 = job
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(heroFilterJob312 == job
                            ? Color.purple.opacity(0.85)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                    }
                }
            }
            if sortedHeroes312.isEmpty {
                Text("呢個職業暫時冇勇者").font(.caption)
                    .foregroundColor(.yellow)
            }
            ForEach(sortedHeroes312) { hero in
                Button {
                    selectedHero304 = hero.id
                    dismissStage312 = 0
                    dismissMsg312 = ""
                    showHeroManage312 = false
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(heroImage309(hero.job305))
                            .resizable().scaledToFit()
                            .frame(width: 48, height: 48)
                            .opacity(hero.state304 == "adv310"
                                ? 0.35 : 1)
                            .overlay(
                                Text(hero.state304 == "adv310"
                                    ? "冒險團" : "")
                                    .font(.caption2.bold())
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 3)
                                    .background(Color.white.opacity(
                                        hero.state304 == "adv310"
                                            ? 0.8 : 0))
                                    .rotationEffect(.degrees(-30)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("勇者\(hero.id + 1)　\(Self.gradeNames309[hero.grade309])級\(Self.jobNames305[hero.job305])　Lv\(hero.lv)\(hero.rebirth311 > 0 ? " \(hero.rebirth311)轉⭐" : "")")
                                .font(.subheadline.bold())
                            Text("\(heroStatus312(hero))・\(assignedText312(hero))")
                                .font(.caption)
                            Text("❤️\(Int(hero.hp))/\(Int(hero.effMaxHp309))　⚔️\(hero.effAtk305)　🛡️\(hero.effDef306)　🪙\(hero.gold307)")
                                .font(.caption)
                            Text("武器：\(hero.weaponIdx307 >= 0 ? Self.weaponNames307[hero.weaponIdx307] : "冇")　防具：\(hero.armorIdx307 >= 0 ? Self.armorNames307[hero.armorIdx307] : "冇")　飾物：\(hero.accKind311 >= 0 ? Self.accNames311[hero.accTier311][hero.accKind311] : "冇")")
                                .font(.caption2)
                            if let names = Self.skillNames305[hero.job305] {
                                Text("技能：" + (0..<4).map {
                                    "\(names[$0]) Lv\(hero.skillLvs305[$0])"
                                }.joined(separator: "、"))
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.85))
                            }
                        }
                        Spacer()
                    }
                    .padding(8)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(.white)
            }
            HStack {
                Spacer()
                Button("關閉") { showHeroManage312 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        }
        .frame(maxWidth: 350, maxHeight: 560)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private func assignZone312(heroId: Int, zone: Int) {
        guard let hi = heroes.firstIndex(where: { $0.id == heroId })
        else { return }
        guard heroes[hi].state304 != "adv310" else {
            dismissMsg312 = "勇者喺公會冒險團，返村先改得指定區域"
            return
        }
        heroes[hi].assignedZone312 = zone
        if zone >= 0 {
            heroes[hi].zone308 = zone
            heroes[hi].zoneTarget312 = zone
        } else if freeZoneCount312(heroes[hi].zone308,
                                   exceptId: heroId) >= 10 {
            // 自由每區上限10:原區已滿就去最少人自由區
            var bestZone = heroes[hi].zone308
            var best = Int.max
            for z in 0..<4 {
                let c = freeZoneCount312(z, exceptId: heroId)
                if c < best { best = c; bestZone = z }
            }
            heroes[hi].zone308 = bestZone
            heroes[hi].zoneTarget312 = bestZone
        } else {
            heroes[hi].zoneTarget312 = heroes[hi].zone308
        }
        heroes[hi].zoneSince312 = Date().timeIntervalSince1970
        heroes[hi].chaseId308 = -1
        heroes[hi].chaseTime308 = 0
        for mi in mons.indices
        where mons[mi].aggroHero308 == hi
            || mons[mi].tauntHero306 == hi {
            mons[mi].aggroHero308 = -1
            mons[mi].tauntHero306 = -1
            mons[mi].tauntLeft306 = 0
        }
        lastLog304 = zone >= 0
            ? "📌 指定「勇者\(heroId + 1)」去\(Self.zoneNames308[zone])打野怪。"
            : "📌 「勇者\(heroId + 1)」改返自由，唔指定區域。"
        dismissMsg312 = lastLog304
        save304()
    }
    private func dismissHero312(heroId: Int) {
        guard let hi = heroes.firstIndex(where: { $0.id == heroId })
        else { return }
        let hero = heroes[hi]
        guard heroes.count > 1 else {
            dismissMsg312 = "至少保留1隻勇者，唔可以解僱到0隻"
            dismissStage312 = 0
            return
        }
        guard hero.state304 != "adv310" else {
            dismissMsg312 = "勇者喺公會冒險團出發中，返村領獎先解僱得"
            dismissStage312 = 0
            return
        }
        guard !advSel310.contains(heroId) else {
            dismissMsg312 = "勇者已喺冒險團預約揀選入面，先去公會冒險頁取消揀選先解僱得"
            dismissStage312 = 0
            return
        }
        guard !mons.contains(where: { $0.bossKind309 == 2 }) else {
            dismissMsg312 = "公會Boss進行中，完咗先解僱，避免輸出結算錯位"
            dismissStage312 = 0
            return
        }
        // 清走/重排所有用勇者index嘅引用,避免解僱後指向第二隻
        minions309.removeAll { $0.owner309 == hi }
        for mi in minions309.indices where minions309[mi].owner309 > hi {
            minions309[mi].owner309 -= 1
        }
        for mi in mons.indices {
            if mons[mi].aggroHero308 == hi {
                mons[mi].aggroHero308 = -1
            } else if mons[mi].aggroHero308 > hi {
                mons[mi].aggroHero308 -= 1
            }
            if mons[mi].tauntHero306 == hi {
                mons[mi].tauntHero306 = -1
                mons[mi].tauntLeft306 = 0
            } else if mons[mi].tauntHero306 > hi {
                mons[mi].tauntHero306 -= 1
            }
            if mons[mi].bleedSrc305 == hi {
                mons[mi].bleedSrc305 = -1
                mons[mi].bleedLeft305 = 0
            } else if mons[mi].bleedSrc305 > hi {
                mons[mi].bleedSrc305 -= 1
            }
            if mons[mi].poisonSrc309 == hi {
                mons[mi].poisonSrc309 = -1
                mons[mi].poisonLeft309 = 0
                mons[mi].poisonStacks309 = 0
            } else if mons[mi].poisonSrc309 > hi {
                mons[mi].poisonSrc309 -= 1
            }
            if mons[mi].soulSrc309 == hi {
                mons[mi].soulSrc309 = -1
                mons[mi].soulLeft309 = 0
            } else if mons[mi].soulSrc309 > hi {
                mons[mi].soulSrc309 -= 1
            }
        }
        var remappedDmg: [Int: Int] = [:]
        for (k, v) in guildBossDmg310 where k != hi {
            remappedDmg[k > hi ? k - 1 : k] = v
        }
        guildBossDmg310 = remappedDmg
        heroes.remove(at: hi)
        selectedHero304 = nil
        if shopHero307 == heroId {
            shopHero307 = heroes.first?.id ?? 0
        }
        rebirthConfirm311 = -1
        dismissStage312 = 0
        lastLog304 = "👋 村長解僱咗 \(Self.gradeNames309[hero.grade309])級 \(Self.jobNames305[hero.job305])「勇者\(hero.id + 1)」（Lv\(hero.lv)），佢帶走裝備、飾物、藥水同\(hero.gold307)DaY幣離開咗村莊。"
        dismissMsg312 = lastLog304
        save304()
    }

    private func heroPanel304(_ hero: Hero304) -> some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(heroImage309(hero.job305))
                    .resizable().scaledToFit().frame(width: 56, height: 56)
                VStack(alignment: .leading) {
                    Text("勇者\(hero.id + 1)　\(Self.gradeNames309[hero.grade309])級\(Self.jobNames305[hero.job305])　Lv\(hero.lv)\(hero.rebirth311 > 0 ? " \(hero.rebirth311)轉⭐" : "")")
                        .font(.headline)
                    Text("\(heroStatus312(hero))・\(assignedText312(hero))").font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("✕") {
                    selectedHero304 = nil
                    dismissStage312 = 0
                }
            }
            Text("⚔️ 攻擊 \(hero.effAtk305)\(hero.buffLeft305 > 0 ? "（Buff+\(hero.buffPct305)% 剩\(Int(hero.buffLeft305))秒）" : "")　🛡️ 防禦 \(hero.effDef306)")
            Text("❤️ 血量 \(Int(hero.hp))/\(Int(hero.effMaxHp309))")
            hpBar286(frac: hero.hp / hero.effMaxHp309, color: .green)
            Text("⚡ 精力 \(Int(hero.energy))/\(hero.maxEnergy304)")
            hpBar286(frac: hero.energy / Double(hero.maxEnergy304),
                     color: .orange)
            Text(hero.lv >= 99
                 ? "⭐ 經驗 \(hero.exp)（已滿級）"
                 : "⭐ 經驗 \(hero.exp)/\(hero.expNeed304)")
            hpBar286(frac: hero.lv >= 99 ? 1
                     : Double(hero.exp) / Double(max(1, hero.expNeed304)),
                     color: .blue)
            Text("🪙 勇者DaY幣 \(hero.gold307)　🧪 藥水 x\(hero.potions)（150DaY幣/支，回150，血<60%自動飲，少過5支自己買補到10）")
            Text("⚔️ 武器：\(hero.weaponIdx307 >= 0 ? Self.weaponNames307[hero.weaponIdx307] : "冇")（攻擊+\(hero.weaponBonus307)\(hero.weaponCrit311 > 0 ? " 暴擊+\(hero.weaponCrit311)%" : "")）　🛡️ 防具：\(hero.armorIdx307 >= 0 ? Self.armorNames307[hero.armorIdx307] : "冇")（防禦+\(hero.armorBonus307)\(hero.armorHp311 > 0 ? " 血+\(hero.armorHp311)" : "")\(hero.armorReduce311 > 0 ? " 減傷+\(hero.armorReduce311)%" : "")）")
            Text("💎 飾物：\(hero.accKind311 >= 0 ? Self.accNames311[hero.accTier311][hero.accKind311] : "冇")\(hero.accKind311 >= 0 ? "（攻+\(hero.accAtk311) 防+\(hero.accDef311) 血+\(hero.accHp311) 減傷+\(hero.accReduce311)% 暴擊+\(hero.accCrit311)%\(hero.accSpecial311 > 0 ? " 之心增傷+\(hero.accSpecial311)%" : "")）" : "，Boss掉落，鍛造頁裝備")")
                .font(.caption)
            Button("👥 勇者管理（名單/排序/篩選）") {
                showHeroManage312 = true
            }
            .font(.caption.bold()).buttonStyle(.bordered)
            Divider().background(Color.white.opacity(0.4))
            Text("📌 指定打野怪區域：\(assignedText312(hero))")
                .font(.subheadline.bold())
            Text("自由勇者每區上限10人，入區最少5分鐘先再平衡轉區；指定勇者唔受上限影響，只打指定區普通怪。Boss/怪獸群召集優先過指定區。")
                .font(.caption2).foregroundColor(.secondary)
            HStack(spacing: 4) {
                Button("\(hero.assignedZone312 < 0 ? "☑" : "☐") 自由") {
                    assignZone312(heroId: hero.id, zone: -1)
                }
                .font(.caption.bold())
                .padding(.horizontal, 7).padding(.vertical, 4)
                .background(hero.assignedZone312 < 0
                    ? Color.green.opacity(0.75)
                    : Color.gray.opacity(0.5))
                .foregroundColor(.white).clipShape(Capsule())
                ForEach(0..<4, id: \.self) { z in
                    Button("\(hero.assignedZone312 == z ? "☑" : "☐") \(["森林", "荒地", "火山", "冰雪"][z])") {
                        assignZone312(heroId: hero.id, zone: z)
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(hero.assignedZone312 == z
                        ? Color.green.opacity(0.75)
                        : Color.gray.opacity(0.5))
                    .foregroundColor(.white).clipShape(Capsule())
                }
            }
            Text((0..<4).map { z in
                "\(Self.zoneNames308[z]) 自由\(freeZoneCount312(z))/10・指定\(heroes.filter { $0.assignedZone312 == z }.count)"
            }.joined(separator: "　"))
                .font(.caption2).foregroundColor(.secondary)
            Divider().background(Color.white.opacity(0.4))
            if !dismissMsg312.isEmpty {
                Text(dismissMsg312).font(.caption)
                    .foregroundColor(.yellow)
            }
            if dismissStage312 == 0 {
                Button("👋 解僱勇者") {
                    if heroes.count <= 1 {
                        dismissMsg312 = "至少保留1隻勇者，唔可以解僱到0隻"
                    } else if hero.state304 == "adv310" {
                        dismissMsg312 = "勇者喺公會冒險團出發中，返村領獎先解僱得"
                    } else if advSel310.contains(hero.id) {
                        dismissMsg312 = "勇者已喺冒險團預約揀選入面，先去公會冒險頁取消揀選先解僱得"
                    } else {
                        dismissStage312 = 1
                        dismissMsg312 = ""
                    }
                }
                .font(.caption.bold())
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Color.red.opacity(0.75))
                .foregroundColor(.white).clipShape(Capsule())
            } else if dismissStage312 == 1 {
                Text("👋 解僱「勇者\(hero.id + 1)」？\(Self.gradeNames309[hero.grade309])級\(Self.jobNames305[hero.job305]) Lv\(hero.lv)會帶走自己嘅裝備、飾物、藥水、掉落物同\(hero.gold307)DaY幣。解僱之後唔可以復原，村莊會多返一個位抽新勇者。（iOS未有行去召喚陣/靈魂預約，確認後即時離開）")
                    .font(.caption).foregroundColor(.yellow)
                HStack {
                    Button("取消") { dismissStage312 = 0 }
                        .font(.caption.bold()).buttonStyle(.bordered)
                    Spacer()
                    Button("繼續解僱") { dismissStage312 = 2 }
                        .font(.caption.bold())
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Color.red.opacity(0.85))
                        .foregroundColor(.white).clipShape(Capsule())
                }
            } else {
                Text("真係解僱「勇者\(hero.id + 1)」？撳「真係解僱」之後即刻離開，冇得返轉頭。")
                    .font(.caption.bold()).foregroundColor(.red)
                HStack {
                    Button("取消") { dismissStage312 = 0 }
                        .font(.caption.bold()).buttonStyle(.bordered)
                    Spacer()
                    Button("真係解僱") {
                        dismissHero312(heroId: hero.id)
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.9))
                    .foregroundColor(.white).clipShape(Capsule())
                }
            }
            if hero.lv >= 99 && hero.rebirth311 < 3 {
                if hero.exp >= 99 * 50 {
                    Button(rebirthConfirm311 == hero.id
                           ? "🔥 再確定轉生（等級還原1Lv，裝備技能不變，DaY幣歸村長，移速+30%，技能點+1，無法中止）"
                           : "🔥 轉生（第\(hero.rebirth311 + 1)轉，最高3轉）") {
                        if rebirthConfirm311 == hero.id {
                            applyRebirth311(heroId: hero.id)
                        } else {
                            rebirthConfirm311 = hero.id
                        }
                    }
                    .font(.caption.bold()).buttonStyle(.bordered)
                } else {
                    Text("🔥 轉生：Lv99經驗儲滿\(99 * 50)先可以轉，而家\(hero.exp)/\(99 * 50)（移速每轉+30%，技能點每轉+1）")
                        .font(.caption).foregroundColor(.yellow)
                }
            } else if hero.rebirth311 >= 3 {
                Text("⭐ 已轉滿3次，移速+90%，額外技能點+3")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.holyLeft306 > 0 {
                Text("✨ 聖光守護：減傷\(hero.holyReduce306)% 剩\(Int(hero.holyLeft306))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.undyingLeft306 > 0 {
                Text("🛡️ 不滅聖盾：減傷\(hero.undyingReduce306)% 剩\(Int(hero.undyingLeft306))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.blessingLeft306 > 0 {
                Text("🌟 祝福：攻擊與防禦+\(hero.blessingFlat306) 剩\(Int(hero.blessingLeft306))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.galeLeft306 > 0 {
                Text("💨 疾風步：攻速+\(hero.galeAtkPct306)% 移速+\(hero.galeMovePct306)% 剩\(Int(hero.galeLeft306))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.swiftLeft309 > 0 {
                Text("💨 疾影：移速+\(25 + 5 * hero.skillLvs305[2])% 剩\(Int(hero.swiftLeft309))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.inspireLeft309 > 0 {
                Text("🎵 激勵之歌：攻擊+\(hero.inspireFlat309) 剩\(Int(hero.inspireLeft309))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.beastLeft309 > 0 {
                Text("🐺 野獸之力：攻擊+\(hero.beastPct309)% 剩\(Int(hero.beastLeft309))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.monkAtkLeft309 > 0 {
                Text("🧘 養精蓄銳：攻擊+\(hero.monkAtkPct309)% 剩\(Int(hero.monkAtkLeft309))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.bondLeft309 > 0 {
                Text("🤝 騎士的羈絆：血+\(Int(hero.bondHp309)) 攻+\(hero.bondAtk309) 防+\(hero.bondDef309) 剩\(Int(hero.bondLeft309))秒")
                    .font(.caption).foregroundColor(.yellow)
            }
            if hero.nextSkillPct305 > 0 {
                Text("🗡️ 劍術奧義：下一招傷害技能+\(hero.nextSkillPct305)%（Buff唔消耗，普攻唔疊）")
                    .font(.caption).foregroundColor(.yellow)
            }
            Divider().background(Color.white.opacity(0.4))
            if let names = Self.skillNames305[hero.job305],
               let descs = Self.skillDescs305[hero.job305] {
                Text("技能點數：\(hero.skillPointsLeft305)（每10級2點，99級20點）")
                    .font(.subheadline.bold())
                ForEach(0..<4, id: \.self) { slot in
                    skillRow305(hero: hero, slot: slot,
                                name: names[slot], desc: descs[slot])
                }
                Text("修練所未開放，暫時直接加點；換裝去🏪商店，舊裝換走會消失唔返倉")
                    .font(.caption).foregroundColor(.secondary)
            } else {
                Text("\(Self.jobNames305[hero.job305])技能：未開放（之後批次先做），而家淨普攻")
                    .font(.caption).foregroundColor(.secondary)
                Text("換裝去🏪商店，舊裝換走會消失唔返倉")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(16)
        }
        .frame(maxWidth: 330, maxHeight: 520)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func skillRow305(hero: Hero304, slot: Int,
                             name: String, desc: String) -> some View {
        let lv = hero.skillLvs305[slot]
        let cost = slot >= 2 ? 2 : 1
        let canUp = lv < 5 && hero.skillPointsLeft305 >= cost
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(name)\(lv > 0 ? " Lv\(lv)" : "（未學）")\(hero.skillCds305[slot] > 0 ? "　CD \(Int(hero.skillCds305[slot].rounded(.up)))秒" : "")")
                    .font(.subheadline.bold())
                Text(desc).font(.caption2)
                    .foregroundColor(.white.opacity(0.85))
            }
            Spacer()
            Button(lv >= 5 ? "MAX" : "+\(cost)點") {
                upgradeSkill305(heroId: hero.id, slot: slot)
            }
            .font(.caption.bold())
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(canUp ? Color.green.opacity(0.7)
                               : Color.gray.opacity(0.5))
            .foregroundColor(.white).clipShape(Capsule())
            .disabled(!canUp)
        }
    }

    private func upgradeSkill305(heroId: Int, slot: Int) {
        guard let hi = heroes.firstIndex(where: { $0.id == heroId })
        else { return }
        let cost = slot >= 2 ? 2 : 1
        guard heroes[hi].skillLvs305[slot] < 5,
              heroes[hi].skillPointsLeft305 >= cost else { return }
        heroes[hi].skillLvs305[slot] += 1
        let name = Self.skillNames305[heroes[hi].job305]?[slot] ?? "技能"
        lastLog304 = "🎓 勇者\(heroId + 1)「\(name)」升到 Lv\(heroes[hi].skillLvs305[slot])"
        save304()
    }

    private func stateText304(_ hero: Hero304) -> String {
        switch hero.state304 {
        case "adv310": return "冒險團出發中"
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
                            energy: $0.energy, potions: $0.potions,
                            job305: $0.job305,
                            skillLvs305: $0.skillLvs305,
                            gold307: $0.gold307,
                            weaponIdx307: $0.weaponIdx307,
                            armorIdx307: $0.armorIdx307,
                            weaponBonus307: $0.weaponBonus307,
                            armorBonus307: $0.armorBonus307,
                            zone308: $0.zone308,
                            grade309: $0.grade309,
                            rebirth311: $0.rebirth311,
                            weaponCrit311: $0.weaponCrit311,
                            armorHp311: $0.armorHp311,
                            armorReduce311: $0.armorReduce311,
                            acc311: [$0.accKind311, $0.accTier311,
                                     $0.accAtk311, $0.accDef311,
                                     $0.accHp311, $0.accReduce311,
                                     $0.accCrit311, $0.accSpecial311],
                            id312: $0.id,
                            assignedZone312: $0.assignedZone312)
            },
            coins: coins304, mats: mats304, kills: kills286,
            shopLv307: shopLv307, buildLv307: buildLv307,
            weaponStock307: weaponStock307,
            armorStock307: armorStock307,
            guestLv309: guestLv309, gems309: gems309,
            tickets309: tickets309, pity309: pity309,
            cert309: cert309, chestHp309: chestHpNow309(),
            bossDiff309: bossDiff309,
            guildId310: guildId310,
            guildContrib310: guildContrib310,
            guildName310: guildMyName310,
            guildItems310: guildItems310,
            buffPots310: buffPots310,
            guildQuest310: guildQuest310,
            guildAdv310: guildAdv310,
            guildBossDaily310: guildBossDaily310,
            guildNotice310: guildNotice310,
            gear311: gear311, accs311: accs311,
            frag311: frag311, nextGearId311: nextGearId311,
            autoDismiss312: autoDismiss312,
            sPickTickets312: sPickTickets312,
            nextHeroId312: nextHeroId312)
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
        shopLv307 = max(1, save.shopLv307 ?? 1)
        if let bl = save.buildLv307, bl.count == 2 {
            buildLv307 = bl.map { min(10, max(0, $0)) }
        }
        if let ws = save.weaponStock307, ws.count == 8 {
            weaponStock307 = ws.map { max(0, $0) }
        }
        if let ars = save.armorStock307, ars.count == 8 {
            armorStock307 = ars.map { max(0, $0) }
        }
        guestLv309 = min(175, max(0, save.guestLv309 ?? 0))
        gems309 = max(0, save.gems309 ?? 50)
        tickets309 = max(0, save.tickets309 ?? 20)
        pity309 = max(0, save.pity309 ?? 0)
        cert309 = max(0, save.cert309 ?? 0)
        chestHp309 = save.chestHp309 ?? -1
        bossDiff309 = min(5, max(0, save.bossDiff309 ?? 0))
        guildId310 = save.guildId310 ?? ""
        guildContrib310 = max(0, save.guildContrib310 ?? 0)
        guildMyName310 = save.guildName310 ?? ""
        if let v = save.guildItems310, v.count == 6 {
            guildItems310 = v.map { max(0, $0) }
        }
        if let v = save.buffPots310, v.count == 3 {
            buffPots310 = v.map { max(0, $0) }
        }
        if let v = save.guildQuest310, v.count == 8 { guildQuest310 = v }
        if let v = save.guildAdv310, v.count == 8 { guildAdv310 = v }
        if let v = save.guildBossDaily310, v.count == 8 {
            guildBossDaily310 = v
        }
        guildNotice310 = save.guildNotice310 ?? ""
        gear311 = save.gear311 ?? []
        accs311 = save.accs311 ?? []
        if let v = save.frag311, v.count == 7 {
            frag311 = v.map { max(0, $0) }
        }
        autoDismiss312 = min(2, max(-1, save.autoDismiss312 ?? -1))
        sPickTickets312 = max(0, save.sPickTickets312 ?? 0)
        nextGearId311 = max(save.nextGearId311 ?? 0,
            (gear311.map { $0.id }.max() ?? -1) + 1,
            (accs311.map { $0.id }.max() ?? -1) + 1)
        // v312:跟存檔重建勇者名單同穩定id,解僱後唔會
        // 因為重新編號令冒險團/商店引用指向第二隻
        if !save.heroes.isEmpty {
            heroes = save.heroes.enumerated().map { i, hs in
                let job = min(11, max(0, hs.job305 ?? min(i, 11)))
                let base = Self.jobBase305[job]
                let zone = min(3, max(0, hs.zone308 ?? (i % 4)))
                let r = Self.zoneRect308[zone]
                var h = Hero304(
                    id: hs.id312 ?? i,
                    x: (r.0 + r.2) / 2, y: (r.1 + r.3) / 2,
                    hp: Double(base.1), maxHp: Double(base.1),
                    atk: base.0, def: base.2, lv: 1, exp: 0,
                    energy: 100, potions: 5)
                h.job305 = job
                h.zone308 = zone
                h.zoneTarget312 = zone
                h.zoneSince312 = Date().timeIntervalSince1970
                return h
            }
        }
        nextHeroId312 = max(save.nextHeroId312 ?? 0,
                            (heroes.map { $0.id }.max() ?? -1) + 1, 5)
        if save.mats.count == 7 {
            mats304 = save.mats.map { max(0, $0) }
        }
        for i in heroes.indices where i < save.heroes.count {
            let s = save.heroes[i]
            heroes[i].lv = min(99, max(1, s.lv))
            heroes[i].exp = max(0, s.exp)
            if let job = s.job305, job >= 0, job < 12 {
                heroes[i].job305 = job
                heroes[i].atk = max(1, s.atk)
                heroes[i].def = max(0, s.def)
                heroes[i].maxHp = max(10, s.maxHp)
                heroes[i].hp = min(heroes[i].maxHp, max(1, s.hp))
            } else {
                // v304舊檔migration:跟圖定職業,基礎值+等級成長
                // 重算攻防血,血量比例保留,等級經驗唔郁唔洗進度
                heroes[i].job305 = i
                let base = Self.jobBase305[i]
                let growth = max(0, heroes[i].lv - 1)
                let ratio = s.maxHp > 0 ? s.hp / s.maxHp : 1
                heroes[i].atk = base.0 + growth * 2
                heroes[i].def = base.2 + growth
                heroes[i].maxHp = Double(base.1 + growth * 12)
                heroes[i].hp = min(heroes[i].maxHp,
                                   max(1, ratio * heroes[i].maxHp))
            }
            if let lvs = s.skillLvs305, lvs.count == 4 {
                heroes[i].skillLvs305 = lvs.map { min(5, max(0, $0)) }
            }
            if let z = s.zone308, z >= 0, z < 4 {
                heroes[i].zone308 = z
            }
            heroes[i].energy = min(Double(heroes[i].maxEnergy304),
                                   max(0, s.energy))
            heroes[i].potions = max(0, s.potions)
            heroes[i].gold307 = max(0, s.gold307 ?? 40)
            heroes[i].weaponIdx307 = (s.weaponIdx307 ?? -1) >= 0
                && (s.weaponIdx307 ?? -1) < 10 ? (s.weaponIdx307 ?? -1) : -1
            heroes[i].armorIdx307 = (s.armorIdx307 ?? -1) >= 0
                && (s.armorIdx307 ?? -1) < 10 ? (s.armorIdx307 ?? -1) : -1
            heroes[i].rebirth311 = min(3, max(0, s.rebirth311 ?? 0))
            heroes[i].weaponCrit311 = max(0, s.weaponCrit311 ?? 0)
            heroes[i].armorHp311 = max(0, s.armorHp311 ?? 0)
            heroes[i].armorReduce311 = max(0, s.armorReduce311 ?? 0)
            if let a = s.acc311, a.count == 8, a[0] >= 0, a[0] < 4 {
                heroes[i].accKind311 = a[0]
                heroes[i].accTier311 = min(2, max(0, a[1]))
                heroes[i].accAtk311 = max(0, a[2])
                heroes[i].accDef311 = max(0, a[3])
                heroes[i].accHp311 = max(0, a[4])
                heroes[i].accReduce311 = max(0, a[5])
                heroes[i].accCrit311 = max(0, a[6])
                heroes[i].accSpecial311 = max(0, a[7])
            }
            heroes[i].weaponBonus307 = heroes[i].weaponIdx307 >= 0
                ? max(0, s.weaponBonus307 ?? 0) : 0
            heroes[i].armorBonus307 = heroes[i].armorIdx307 >= 0
                ? max(0, s.armorBonus307 ?? 0) : 0
            heroes[i].grade309 = min(4, max(0, s.grade309 ?? 4))
            heroes[i].assignedZone312 = min(
                3, max(-1, s.assignedZone312 ?? -1))
            if heroes[i].assignedZone312 >= 0 {
                heroes[i].zone308 = heroes[i].assignedZone312
                heroes[i].zoneTarget312 = heroes[i].assignedZone312
            }
        }
        if !heroes.contains(where: { $0.id == shopHero307 }) {
            shopHero307 = heroes.first?.id ?? 0
        }
        restoreAdv310()
    }

    private func monImage308(_ m: Mon286) -> String {
        if m.bossKind309 >= 0 {
            return "town_boss\(min(1, m.bossKind309))_309"
        }
        if m.type308 == 10 { return "town_mon10_308" } // 灰燼魔像自己圖
        let sp = Self.monSprite308[min(15, max(0, m.type308))]
        return sp < 4 ? "town_mon\(sp)_286" : "town_mon\(sp)_308"
    }
    private func invasionText308() -> String {
        let totalLv = heroes.reduce(0) { $0 + $1.lv }
        if mons.contains(where: { $0.invader308 }) {
            return "🚨怪獸群\(mons.filter { $0.invader308 }.count)隻"
        }
        if totalLv < 50 { return "怪群:總等級\(totalLv)/50" }
        let left = max(0, 480 - Int(invasionClock308))
        return "怪群:\(left / 60):\(String(format: "%02d", left % 60))"
    }
    private func spawnMon308(zone: Int, invader: Bool) {
        let roll = Int.random(in: 0..<100)
        let tier = roll < 40 ? 0 : roll < 70 ? 1 : roll < 90 ? 2 : 3
        let base = [30.0, 55.0, 75.0, 110.0][tier]
        // Android:(base+區x14+隨機0-20)x能力倍率x血比例;煉魔未搬x1
        let hp = max(1, ((base + Double(zone * 14)
            + Double(Int.random(in: 0...20)))
            * (invader ? 0.5 : 1.0)).rounded())
        let r = Self.zoneRect308[zone]
        var x = Double.random(in: r.0...r.2)
        var y = Double.random(in: r.1...r.3)
        if invader {
            // 離中心最遠角,跟Android invasionSpawn
            x = (zone == 0 || zone == 2) ? r.0 + 0.02 : r.2 - 0.02
            y = zone < 2 ? r.1 + 0.02 : r.3 - 0.02
            x += Double.random(in: 0...0.03) * (x < 0.5 ? 1 : -1)
            y += Double.random(in: 0...0.03) * (y < 0.5 ? 1 : -1)
        } else {
            for _ in 0..<8 {
                let cx = Double.random(in: r.0...r.2)
                let cy = Double.random(in: r.1...r.3)
                x = cx; y = cy
                if (heroes.map { hypot($0.x - cx, $0.y - cy) }
                    .min() ?? 1) > 0.15 { break }
            }
        }
        var mon = Mon286(id: nextMonId286, x: x, y: y, hp: hp,
                         maxHp: hp,
                         wander: Double.random(in: 0...6.28),
                         tier304: tier)
        mon.zone308 = zone
        mon.type308 = zone * 4 + tier
        mon.invader308 = invader
        mons.append(mon)
        nextMonId286 += 1
    }
    private func respawn286() { ensureWilds308() }
    private func ensureWilds308() {
        for z in 0..<4 {
            if wildTarget308[z] < 5 || wildTarget308[z] > 7 {
                wildTarget308[z] = 5 + Int.random(in: 0..<3)
            }
            var cnt = mons.filter {
                $0.zone308 == z && !$0.invader308
                    && $0.bossKind309 < 0
            }.count
            while cnt < wildTarget308[z] {
                spawnMon308(zone: z, invader: false)
                cnt += 1
            }
        }
    }
    private func spawnInvasion308() {
        // Android:總等級50先出,上一波未清唔疊,每區5隻血減半
        guard heroes.reduce(0, { $0 + $1.lv }) >= 50 else { return }
        guard !mons.contains(where: { $0.invader308 }) else { return }
        for z in 0..<4 {
            for _ in 0..<5 { spawnMon308(zone: z, invader: true) }
        }
        lastLog304 = "🚨 怪物群襲擊城鎮！所有勇者即刻去打最近嘅野怪群！"
    }

    private func moveToward304(_ hi: Int, tx: Double, ty: Double,
                               dt: Double) -> Double {
        let dx = tx - heroes[hi].x
        let dy = ty - heroes[hi].y
        let dist = hypot(dx, dy)
        if dist > 0.01 { heroes[hi].facingLeft = dx < 0 }
        if dist > 0.001 {
            var speedMul309 = heroes[hi].galeLeft306 > 0
                ? 1 + Double(heroes[hi].galeMovePct306) / 100 : 1
            if heroes[hi].swiftLeft309 > 0 {
                speedMul309 *= 1 + Double(
                    25 + 5 * heroes[hi].skillLvs305[2]) / 100
            }
            speedMul309 *= 1 + Double(
                heroes[hi].rebirth311 * 30) / 100
            let step = min(dist, 0.085 * speedMul309 * dt)
            heroes[hi].x = min(max(heroes[hi].x + dx / dist * step, 0.05), 0.95)
            heroes[hi].y = min(max(heroes[hi].y + dy / dist * step, 0.05), 0.95)
            heroes[hi].moving289 = true
        }
        return dist
    }

    private func killReward304(hi: Int, mon: Mon286) {
        if mon.bossKind309 == 2 {
            settleGuildBossFight310()
            return
        }
        if mon.bossKind309 >= 0 {
            guildQuest310[7] += 1
            // Boss掉落跟Android:飾物機率75/50%,冇掉安慰金400/500
            // 入村長袋;狂獸毛毛額外90%證明書x獎勵倍率
            // (iOS飾物系統未搬,掉到只入倉計數講明)
            let kind = mon.bossKind309
            let dropRate = kind == 1 ? 50 : 75
            var msg = "🐾 勇者\(hi + 1) 擊殺\(bossName309(kind))！"
            if Int.random(in: 0..<100) < dropRate {
                let acc = rollAcc311(tier: kind)
                accs311.append(acc)
                msg += "掉落飾物「\(accName311(acc))」入倉庫：\(accText311(acc))"
            } else {
                let consolation = kind == 1 ? 500 : 400
                coins304 = min(999_999_999, coins304 + consolation)
                msg += "冇掉飾物，安慰金\(consolation)DaY幣入村長袋"
            }
            // 波波自選:iOS未有煉獄門檻,Boss擊殺掉野獸/狂獸材料
            let matMul311 = [1, 1, 2, 3, 5, 10][bossDiff309]
            if kind == 0 {
                if Bool.random() { guildItems310[4] += matMul311
                    msg += "，野獸尖爪x\(matMul311)" }
                else { frag311[3] += matMul311
                    msg += "，野獸毛髮x\(matMul311)" }
            } else {
                if Bool.random() { guildItems310[5] += matMul311
                    msg += "，狂獸利牙x\(matMul311)" }
                else { frag311[5] += matMul311
                    msg += "，狂獸硬角x\(matMul311)" }
            }
            if kind == 1 && Int.random(in: 0..<100) < 90 {
                let rewardMul = [1, 1, 2, 3, 5, 10][bossDiff309]
                cert309 += rewardMul
                msg += "，額外掉落「狂獸證明書」x\(rewardMul)（現有\(cert309)張）"
            }
            lastLog304 = msg
            save304()
            return
        }
        let tier = mon.tier304
        let zone = mon.zone308
        // 尾刀先有,跟Android公式:幣+tierx6+區x5,經驗+tierx8+區x4
        let gold = 8 + Int.random(in: 0..<18) + tier * 6 + zone * 5
        let expGain = 10 + tier * 8 + zone * 4
        heroes[hi].gold307 = min(999_999_999, heroes[hi].gold307 + gold) // Android:打怪DaY幣入勇者袋
        heroes[hi].exp += expGain
        // 掉落分區表跟Android原文
        let drop: Int
        let dr = Int.random(in: 0..<100)
        switch zone {
        case 0:
            drop = tier == 0 ? (dr < 70 ? 1 : 0)
                : tier == 1 ? (dr < 50 ? 2 : 4)
                : tier == 2 ? (dr < 70 ? 3 : 0)
                : (dr < 35 ? 5 : 4)
        case 1:
            drop = tier >= 2 ? (dr < 45 ? 5 : 3) : (dr < 60 ? 3 : 1)
        case 2:
            drop = tier >= 2 ? (dr < 50 ? 5 : 4) : (dr < 70 ? 4 : 2)
        default:
            drop = tier >= 2 ? (dr < 40 ? 5 : 3) : (dr < 55 ? 0 : 3)
        }
        let dropQty = drop == 0 ? 3 : 1
        mats304[drop] += dropQty
        if Int.random(in: 0..<100) < 30 {
            mats304[Int.random(in: 0..<3)] += 1
        }
        let bloodChance = mon.invader308 ? 30 : tier >= 2 ? 15 : 5
        if Int.random(in: 0..<100) < bloodChance {
            mats304[6] += 1
        }
        lastLog304 = "勇者\(hi + 1) 打贏\(mon.invader308 ? "怪獸群・" : "")\(Self.monNames308[mon.type308])（\(Self.zoneNames308[zone])），"
            + "+\(gold) DaY幣入勇者袋、經驗\(expGain)、"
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


    // v305 技能框架:暴擊基礎10%暴傷200%跟Android
    private func critRoll305(_ hi: Int = -1) -> Bool {
        var rate = 10
        if hi >= 0 && hi < heroes.count {
            rate += heroes[hi].weaponCrit311 + heroes[hi].accCrit311
            if heroes[hi].job305 == 5 {
                rate += 5 * heroes[hi].skillLvs305[0] // 陰暗暴擊
            }
        }
        return Int.random(in: 0..<100) < rate
    }
    private func applyPoison309(hi: Int, monId: Int) {
        guard hi >= 0 && hi < heroes.count,
              heroes[hi].job305 == 5,
              heroes[hi].skillLvs305[1] > 0,
              let mi = mons.firstIndex(where: { $0.id == monId })
        else { return }
        let lv = heroes[hi].skillLvs305[1]
        if mons[mi].poisonLeft309 <= 0 {
            mons[mi].poisonStacks309 = 0
        }
        mons[mi].poisonStacks309 = min(
            lv, mons[mi].poisonStacks309 + 1)
        mons[mi].poisonDps309 = max(
            1, heroes[hi].effAtk305 * 30 / 100)
        mons[mi].poisonLeft309 = Double(4 + lv)
        if mons[mi].poisonTick309 <= 0 {
            mons[mi].poisonTick309 = 1
        }
        mons[mi].poisonSrc309 = hi
        spawnFx312(kind: 6, x: mons[mi].x, y: mons[mi].y,
                   tx: mons[mi].x, ty: mons[mi].y, ttl: 0.8,
                   color: 4, symbol: "☠️", owner: hi)
    }
    private func addFloat305(x: Double, y: Double, text: String,
                             crit: Bool = false) {
        floats305.append(Float305(id: nextFloatId305, x: x, y: y,
                                  text: text, ttl: 1.0, crit: crit))
        nextFloatId305 += 1
        if floats305.count > 24 { floats305.removeFirst() }
        if crit {
            spawnFx312(kind: 10, x: x, y: y + 0.06, tx: x,
                       ty: y + 0.06, radius: 0.035, ttl: 0.5,
                       color: 2)
        }
    }
    // 打怪扣血+擊殺獎勵,回傳怪死咗未
    private func damageMon305(hi: Int, monId: Int, dmg: Int,
                              applyPoison: Bool = true) -> Bool {
        guard let mi = mons.firstIndex(where: { $0.id == monId })
        else { return true }
        var finalDmg = max(1, dmg)
        if mons[mi].markLeft309 > 0 {
            finalDmg = finalDmg * 110 / 100 // 自然之怒標記+10%
        }
        if mons[mi].curseLeft309 > 0 {
            finalDmg = finalDmg
                * (100 + mons[mi].cursePct309) / 100
        }
        mons[mi].hp -= Double(finalDmg)
        if mons[mi].bossKind309 == 2 && hi >= 0 {
            guildBossDmg310[hi, default: 0] += finalDmg
        }
        if mons[mi].bossKind309 >= 0
            && mons[mi].tauntLeft306 <= 0 {
            mons[mi].aggroHero308 = hi // 受擊仇恨
        }
        if applyPoison && mons[mi].hp > 0 {
            applyPoison309(hi: hi, monId: monId)
        }
        if mons[mi].hp <= 0 {
            let dead = mons[mi]
            mons.remove(at: mi)
            kills286 += 1
            killReward304(hi: hi, mon: dead)
            respawn286()
            return true
        }
        return false
    }

    // v312技能特效(顯示層):形狀/顏色/半徑跟Android方向,
    // iOS冇Android sprite sheet,用SwiftUI形狀近似,唔改判定。
    // 同屏上限跟Android:Boss戰10,平時20;連射每主人最多2個。
    private func passiveBadge312(_ hero: Hero304) -> String {
        switch hero.job305 {
        case 1: return hero.skillLvs305[2] > 0 ? " 🛡️" : ""
        case 2: return hero.skillLvs305[0] > 0 ? " 🏹" : ""
        case 5: return (hero.skillLvs305[0] > 0 ? " 🌑" : "")
            + (hero.skillLvs305[1] > 0 ? " ☠️" : "")
        case 6: return hero.skillLvs305[1] > 0 ? " 🛡️" : ""
        case 9: return hero.skillLvs305[1] > 0
            ? " 🔔\(hero.monkStacks309)" : ""
        case 10: return hero.skillLvs305[2] > 0 ? " ⚙️" : ""
        default: return ""
        }
    }
    private func spawnFx312(kind: Int, x: Double, y: Double,
                            tx: Double, ty: Double,
                            radius: Double = 0.035,
                            ttl: Double = 0.65, color: Int = 0,
                            symbol: String = "", owner: Int = -1) {
        if kind == 0 && symbol == "連射" {
            let mine = fx312.filter {
                $0.owner == owner && $0.symbol == "連射"
            }
            if mine.count >= 2, let old = mine.first {
                fx312.removeAll { $0.id == old.id }
            }
        }
        // 同位置同類標記合併刷新,避免DoT洗版
        if kind == 6 || kind == 13 {
            if let i = fx312.firstIndex(where: {
                $0.kind == kind && $0.symbol == symbol
                    && hypot($0.x - x, $0.y - y) < 0.03
            }) {
                fx312[i].ttl = ttl
                fx312[i].maxTtl = ttl
                return
            }
        }
        let cap = mons.contains(where: { $0.bossKind309 >= 0 })
            ? 10 : 20
        if fx312.count >= cap { fx312.removeFirst() }
        fx312.append(SkillFx312(
            id: nextFxId312, kind: kind, x: x, y: y,
            tx: tx, ty: ty, radius: radius, ttl: ttl,
            maxTtl: ttl, color: color, symbol: symbol,
            owner: owner))
        nextFxId312 += 1
    }
    private func showSkill312(hi: Int, name: String,
                              tx: Double, ty: Double) {
        guard hi >= 0 && hi < heroes.count else { return }
        heroes[hi].skillName312 = name
        heroes[hi].skillNameLeft312 = 1.0 // Android頭頂紅字1秒
        let hx = heroes[hi].x
        let hy = heroes[hi].y
        let lvs = heroes[hi].skillLvs305
        func r(_ androidR: Double) -> Double { androidR / 410 }
        switch name {
        case "聖光守護":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 2, symbol: "shield.fill", owner: hi)
        case "嘲諷":
            spawnFx312(kind: 11, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(Double(45 + 5 * lvs[1])),
                       ttl: 0.8, color: 5, owner: hi)
        case "不滅聖盾":
            spawnFx312(kind: 1, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(50), ttl: 0.9, color: 2,
                       symbol: "shield.fill", owner: hi)
        case "弱點射擊":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       color: 2, symbol: "target", owner: hi)
        case "疾風步":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 3, symbol: "wind", owner: hi)
        case "千箭齊發":
            spawnFx312(kind: 1, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(50), ttl: 0.8, color: 2,
                       symbol: "arrow.up", owner: hi)
        case "治療術", "自然治療":
            let cx = name == "自然治療" ? hx : tx
            let cy = name == "自然治療" ? hy : ty
            spawnFx312(kind: 3, x: cx, y: cy, tx: cx, ty: cy,
                       color: 4, owner: hi)
        case "祝福":
            spawnFx312(kind: 1, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(15), ttl: 0.8, color: 2,
                       symbol: "sparkles", owner: hi)
        case "神聖復活術":
            spawnFx312(kind: 1, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(Double(25 + 5 * lvs[3])),
                       ttl: 0.9, color: 2, symbol: "cross.fill",
                       owner: hi)
        case "聖光爆發":
            spawnFx312(kind: 10, x: tx, y: ty, tx: tx, ty: ty,
                       radius: 0.045, color: 2, owner: hi)
        case "魔力涌動":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 6, symbol: "wand.and.stars",
                       owner: hi)
        case "火球術":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       color: 5, symbol: "flame.fill", owner: hi)
        case "冰箭術":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       color: 3, symbol: "snowflake", owner: hi)
        case "隕石天降":
            spawnFx312(kind: 1, x: tx, y: ty, tx: tx, ty: ty,
                       radius: r(50), ttl: 0.9, color: 5,
                       symbol: "flame.fill", owner: hi)
        case "暗影絕殺", "疾影影攻擊":
            spawnFx312(kind: 9, x: tx, y: ty, tx: tx, ty: ty,
                       radius: 0.05, color: 6, owner: hi)
        case "疾影":
            spawnFx312(kind: 9, x: hx, y: hy, tx: hx, ty: hy,
                       radius: 0.045, color: 6, owner: hi)
        case "橫斬", "連擊", "劍術奧義":
            spawnFx312(kind: 7, x: hx, y: hy, tx: tx, ty: ty,
                       color: name == "劍術奧義" ? 2 : 0,
                       owner: hi)
        case "怒劈":
            spawnFx312(kind: 7, x: hx, y: hy, tx: tx, ty: ty,
                       radius: 0.055, color: 5, owner: hi)
        case "騎士的羈絆":
            spawnFx312(kind: 14, x: hx, y: hy, tx: tx, ty: ty,
                       ttl: 0.9, color: 2, symbol: "link",
                       owner: hi)
        case "召喚骷髏", "召喚亡靈騎士":
            spawnFx312(kind: 5, x: hx, y: hy, tx: hx, ty: hy,
                       radius: 0.05, ttl: 0.9, color: 6,
                       owner: hi)
        case "靈魂吸取":
            spawnFx312(kind: 0, x: tx, y: ty, tx: hx, ty: hy,
                       ttl: 0.9, color: 6, symbol: "👻",
                       owner: hi)
        case "死亡詛咒":
            spawnFx312(kind: 13, x: tx, y: ty, tx: tx, ty: ty,
                       ttl: 0.9, color: 6, symbol: "☠️",
                       owner: hi)
        case "激勵之歌":
            spawnFx312(kind: 8, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(50), ttl: 0.9, color: 2,
                       symbol: "♪", owner: hi)
        case "治癒旋律":
            spawnFx312(kind: 8, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(50), ttl: 0.9, color: 4,
                       symbol: "♫", owner: hi)
        case "震攝音波":
            spawnFx312(kind: 8, x: hx, y: hy, tx: tx, ty: ty,
                       radius: 0.04, color: 6, symbol: ")))",
                       owner: hi)
        case "天籟之音":
            spawnFx312(kind: 8, x: hx, y: hy, tx: hx, ty: hy,
                       radius: r(50), ttl: 0.9, color: 6,
                       symbol: "🎶", owner: hi)
        case "連環拳":
            spawnFx312(kind: 7, x: hx, y: hy, tx: tx, ty: ty,
                       radius: 0.04, color: 5, symbol: "👊",
                       owner: hi)
        case "阿修羅鳳凰拳":
            spawnFx312(kind: 1, x: tx, y: ty, tx: tx, ty: ty,
                       radius: r(30), ttl: 0.9, color: 5,
                       symbol: "🔥", owner: hi)
        case "養精蓄銳":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 4, symbol: "leaf.fill", owner: hi)
        case "金鐘罩":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 2, symbol: "bell.fill", owner: hi)
        case "散射":
            spawnFx312(kind: 2, x: hx, y: hy, tx: tx, ty: ty,
                       radius: r(35), ttl: 0.7, color: 5,
                       owner: hi)
        case "終極炮擊":
            spawnFx312(kind: 1, x: tx, y: ty, tx: tx, ty: ty,
                       radius: r(50), ttl: 0.9, color: 5,
                       symbol: "💥", owner: hi)
        case "炮擊":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       radius: 0.045, color: 5, symbol: "💣",
                       owner: hi)
        case "野獸之力":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 4, symbol: "pawprint.fill",
                       owner: hi)
        case "藤蔓纏繞":
            spawnFx312(kind: 12, x: tx, y: ty, tx: tx, ty: ty,
                       ttl: 0.9, color: 4, owner: hi)
        case "自然之怒":
            spawnFx312(kind: 6, x: tx, y: ty, tx: tx, ty: ty,
                       ttl: 0.9, color: 4, symbol: "🌳",
                       owner: hi)
        case "不屈意志":
            spawnFx312(kind: 4, x: hx, y: hy, tx: hx, ty: hy,
                       color: 5, symbol: "flame.fill", owner: hi)
        case "乾坤一擲":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       color: 0, symbol: "🗡️", owner: hi)
            spawnFx312(kind: 6, x: tx, y: ty, tx: tx, ty: ty,
                       ttl: 0.8, color: 5, symbol: "🩸",
                       owner: hi)
        case "連射":
            spawnFx312(kind: 0, x: hx, y: hy, tx: tx, ty: ty,
                       color: 2, symbol: "連射", owner: hi)
        default:
            spawnFx312(kind: 10, x: tx, y: ty, tx: tx, ty: ty,
                       color: 0, owner: hi)
        }
    }
    private func fxColor312(_ i: Int) -> Color {
        [Color.white, Color.blue, Color.yellow, Color.cyan,
         Color.green, Color.orange, Color.purple][min(6, max(0, i))]
    }
    private func skillFxView312(_ fx: SkillFx312,
                                w: CGFloat, h: CGFloat) -> some View {
        let progress = fx.maxTtl > 0
            ? min(1, max(0, 1 - fx.ttl / fx.maxTtl)) : 1
        let alpha = 1 - progress * 0.75
        let col = fxColor312(fx.color)
        let cx = CGFloat(fx.x) * w
        let cy = CGFloat(fx.y) * h
        let txp = CGFloat(fx.tx) * w
        let typ = CGFloat(fx.ty) * h
        let rad = CGFloat(fx.radius) * w
        return ZStack {
            switch fx.kind {
            case 0: // 投射:軌跡線+移動彈體,唔遮身
                Path { path in
                    path.move(to: CGPoint(x: cx, y: cy))
                    path.addLine(to: CGPoint(
                        x: cx + (txp - cx) * CGFloat(progress),
                        y: cy + (typ - cy) * CGFloat(progress)))
                }
                .stroke(col.opacity(alpha), lineWidth: 2)
                Circle().fill(col.opacity(alpha))
                    .frame(width: 10, height: 10)
                    .position(x: cx + (txp - cx) * CGFloat(progress),
                              y: cy + (typ - cy) * CGFloat(progress))
            case 1: // 範圍:真半徑圓,由70%擴到100%
                Circle()
                    .fill(col.opacity(0.16 * alpha))
                    .overlay(Circle().stroke(
                        col.opacity(alpha), lineWidth: 2))
                    .frame(width: rad * 2 * CGFloat(0.7 + 0.3 * progress),
                           height: rad * 2 * CGFloat(0.7 + 0.3 * progress))
                    .position(x: cx, y: cy)
            case 2: // 扇形90度
                Path { path in
                    let ang = atan2(typ - cy, txp - cx)
                    path.move(to: CGPoint(x: cx, y: cy))
                    path.addArc(
                        center: CGPoint(x: cx, y: cy),
                        radius: rad,
                        startAngle: .radians(Double(ang) - Double.pi / 4),
                        endAngle: .radians(Double(ang) + Double.pi / 4),
                        clockwise: false)
                    path.closeSubpath()
                }
                .fill(col.opacity(0.28 * alpha))
                .overlay(Path { path in
                    let ang = atan2(typ - cy, txp - cx)
                    path.move(to: CGPoint(x: cx, y: cy))
                    path.addArc(
                        center: CGPoint(x: cx, y: cy),
                        radius: rad,
                        startAngle: .radians(Double(ang) - Double.pi / 4),
                        endAngle: .radians(Double(ang) + Double.pi / 4),
                        clockwise: false)
                    path.closeSubpath()
                }.stroke(col.opacity(alpha), lineWidth: 2))
            case 3: // 治療:綠色十字上升
                ForEach(0..<3, id: \.self) { i in
                    Text("✚").font(.system(size: 15).bold())
                        .foregroundColor(col.opacity(alpha))
                        .position(
                            x: cx + CGFloat(i - 1) * 14,
                            y: cy - CGFloat(progress) * 28
                                - CGFloat(i % 2) * 8)
                }
            case 4: // 增益:向上箭嘴+圖標,唔用攻擊光圈
                ForEach(0..<3, id: \.self) { i in
                    Text("▲").font(.system(size: 11).bold())
                        .foregroundColor(col.opacity(alpha))
                        .position(
                            x: cx + CGFloat(i - 1) * 15,
                            y: cy + 12 - CGFloat(progress) * 34)
                }
                if !fx.symbol.isEmpty {
                    Image(systemName: fx.symbol)
                        .font(.system(size: 16).bold())
                        .foregroundColor(col.opacity(alpha))
                        .position(x: cx, y: cy - 24
                            - CGFloat(progress) * 10)
                }
            case 5: // 召喚陣:腳底橢圓+光柱線
                Ellipse().stroke(col.opacity(alpha), lineWidth: 2)
                    .frame(width: rad * 2, height: rad * 0.7)
                    .position(x: cx, y: cy + 16)
                ForEach(0..<5, id: \.self) { i in
                    Path { path in
                        let px = cx + CGFloat(i - 2) * rad * 0.38
                        path.move(to: CGPoint(x: px, y: cy + 16))
                        path.addLine(to: CGPoint(
                            x: px, y: cy - 22 - CGFloat(progress) * 12))
                    }
                    .stroke(col.opacity(alpha), lineWidth: 2)
                }
            case 8: // 音波/音符
                if fx.radius > 0.06 {
                    Circle().stroke(col.opacity(alpha), lineWidth: 2)
                        .frame(width: rad * 2 * CGFloat(0.5 + 0.5 * progress),
                               height: rad * 2 * CGFloat(0.5 + 0.5 * progress))
                        .position(x: cx, y: cy)
                }
                ForEach(0..<4, id: \.self) { i in
                    Text(fx.symbol.isEmpty ? "♪" : fx.symbol)
                        .font(.system(size: 15).bold())
                        .foregroundColor(col.opacity(alpha))
                        .position(
                            x: cx + CGFloat(i - 1) * 16
                                + CGFloat(progress) * CGFloat(i - 1) * 5,
                            y: cy - 14 - CGFloat(progress) * 22
                                - CGFloat(i % 2) * 9)
                }
            case 9: // 影子:暗色偏移剪影+斜斬
                Ellipse().fill(Color.black.opacity(0.55 * alpha))
                    .frame(width: rad * 1.1, height: rad * 1.7)
                    .position(x: cx + 8, y: cy)
                Path { path in
                    path.move(to: CGPoint(x: cx - rad, y: cy + rad * 0.7))
                    path.addLine(to: CGPoint(x: cx + rad, y: cy - rad * 0.7))
                }
                .stroke(col.opacity(alpha), lineWidth: 3)
            case 11: // 嘲諷:真半徑波紋
                ForEach(0..<3, id: \.self) { i in
                    Circle().stroke(col.opacity(alpha), lineWidth: 2)
                        .frame(
                            width: rad * 2 * CGFloat(
                                0.35 + 0.3 * progress + Double(i) * 0.18),
                            height: rad * 2 * CGFloat(
                                0.35 + 0.3 * progress + Double(i) * 0.18))
                        .position(x: cx, y: cy)
                }
                Text("📣").font(.system(size: 16))
                    .opacity(alpha).position(x: cx, y: cy - 26)
            case 12: // 藤蔓:綠色波浪豎線纏住目標
                ForEach(0..<4, id: \.self) { i in
                    Path { path in
                        let px = cx + CGFloat(i - 1) * 9 - 5
                        path.move(to: CGPoint(x: px, y: cy + 18))
                        path.addCurve(
                            to: CGPoint(x: px, y: cy - 20),
                            control1: CGPoint(x: px + 10, y: cy + 6),
                            control2: CGPoint(x: px - 10, y: cy - 8))
                    }
                    .stroke(col.opacity(alpha), lineWidth: 3)
                }
            case 14: // 羈絆連線
                Path { path in
                    path.move(to: CGPoint(x: cx, y: cy))
                    path.addLine(to: CGPoint(x: txp, y: typ))
                }
                .stroke(col.opacity(alpha),
                        style: StrokeStyle(lineWidth: 3,
                                           dash: [6, 4]))
            default: // 斬擊/標記/詛咒/暴擊星爆
                if fx.kind == 7 {
                    Path { path in
                        let ang = atan2(typ - cy, txp - cx)
                        path.addArc(
                            center: CGPoint(x: txp, y: typ),
                            radius: rad,
                            startAngle: .radians(Double(ang) + 2.2),
                            endAngle: .radians(Double(ang) + 4.1),
                            clockwise: false)
                    }
                    .stroke(col.opacity(alpha), lineWidth: 4)
                } else {
                    Path { path in
                        for i in 0..<8 {
                            let ang = Double(i) * Double.pi / 4
                            let rr = i % 2 == 0 ? rad : rad * 0.45
                            let px = cx + CGFloat(cos(ang)) * rr
                                * CGFloat(0.6 + 0.4 * progress)
                            let py = cy + CGFloat(sin(ang)) * rr
                                * CGFloat(0.6 + 0.4 * progress)
                            if i == 0 {
                                path.move(to: CGPoint(x: px, y: py))
                            } else {
                                path.addLine(to: CGPoint(x: px, y: py))
                            }
                        }
                        path.closeSubpath()
                    }
                    .fill(col.opacity(0.75 * alpha))
                }
                if !fx.symbol.isEmpty && fx.symbol.count <= 2 {
                    Text(fx.symbol).font(.system(size: 15))
                        .opacity(alpha)
                        .position(x: cx, y: cy - 20)
                }
            }
            if (fx.kind == 1 || fx.kind == 0)
                && !fx.symbol.isEmpty && fx.symbol.count <= 2 {
                Text(fx.symbol).font(.system(size: 17))
                    .opacity(alpha)
                    .position(x: fx.kind == 0 ? txp : cx,
                              y: (fx.kind == 0 ? typ : cy) - 18)
            }
        }
        .allowsHitTesting(false)
    }
    // 出招:有技能出到回true(嗰下唔出普攻),未學永遠唔放
    private func castSkill305(hi: Int, targetId: Int) -> Bool {
        let job = heroes[hi].job305
        guard job >= 0 && job <= 11 else { return false }
        guard let ti = mons.firstIndex(where: { $0.id == targetId })
        else { return false }
        let tx = mons[ti].x
        let ty = mons[ti].y
        let lvs = heroes[hi].skillLvs305
        let cds = heroes[hi].skillCds305
        let atk = heroes[hi].effAtk305
        func pctDmg(_ pct: Int) -> (Int, Bool) {
            let base = max(1, atk * pct / 100)
            let crit = critRoll305(hi)
            return (crit ? base * 2 : base, crit)
        }
        func consumeNext305(_ dmg: Int, _ name: String) -> Int {
            // 劍術奧義:淨下一招傷害技能消耗一次性,Buff唔消耗
            guard heroes[hi].nextSkillPct305 > 0 else { return dmg }
            let boosted = dmg * (100 + heroes[hi].nextSkillPct305) / 100
            lastLog304 = "🗡️ 勇者\(hi + 1)「劍術奧義」生效：「\(name)」"
                + "傷害+\(heroes[hi].nextSkillPct305)%（一次性消耗）"
            heroes[hi].nextSkillPct305 = 0
            return boosted
        }

        func radius306(_ androidR: Double) -> Double {
            androidR / 410 // Android座標換算,估算未驗證
        }
        func applyAtkDown306(_ monId: Int, _ pct: Int) {
            // 降攻只1個取高者,跟Android applyAtkDown242
            guard let mi = mons.firstIndex(where: { $0.id == monId })
            else { return }
            if mons[mi].atkDownLeft306 > 0
                && mons[mi].atkDownPct306 > pct { return }
            mons[mi].atkDownPct306 = pct
            mons[mi].atkDownLeft306 = max(10, mons[mi].atkDownLeft306)
        }
        if job == 1 { // 騎士:聖光守護>嘲諷>不滅聖盾,舉盾被動
            if lvs[0] > 0 && cds[0] <= 0 && heroes[hi].holyLeft306 <= 0
                && heroes[hi].hp < heroes[hi].maxHp * 0.9 {
                heroes[hi].skillCds305[0] = Double(max(1, 40 - 2 * lvs[0]))
                let crit = critRoll305()
                var heal = Int(heroes[hi].maxHp) * (10 + 10 * lvs[0]) / 100
                if crit { heal *= 2 }
                heroes[hi].hp = min(heroes[hi].maxHp,
                                    heroes[hi].hp + Double(heal))
                heroes[hi].holyReduce306 = 5 + 5 * lvs[0]
                heroes[hi].holyLeft306 = 30
                lastLog304 = "✨ 勇者\(hi + 1) 用「聖光守護」"
                    + "\(crit ? "（暴擊）" : "")，回復 \(heal) 生命，減傷"
                    + "\(heroes[hi].holyReduce306)%維持30秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "聖光守護 +\(heal)", crit: crit)
                showSkill312(hi: hi, name: "聖光守護", tx: tx, ty: ty)
                return true
            }
            if lvs[1] > 0 && cds[1] <= 0 {
                heroes[hi].skillCds305[1] = Double(max(1, 20 - 2 * lvs[1]))
                let rad = radius306(Double(45 + 5 * lvs[1]))
                var n = 0
                for monId in mons.map({ $0.id }) {
                    guard let mi = mons.firstIndex(where: { $0.id == monId }),
                          hypot(mons[mi].x - heroes[hi].x,
                                mons[mi].y - heroes[hi].y) <= rad
                    else { continue }
                    mons[mi].tauntLeft306 = 10
                    mons[mi].tauntHero306 = hi
                    applyAtkDown306(monId, 5 + 5 * lvs[1])
                    n += 1
                }
                lastLog304 = "📣 勇者\(hi + 1) 用「嘲諷」，半徑\(45 + 5 * lvs[1])內 "
                    + "\(n) 名敵人強制攻擊佢維持10秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "📣嘲諷")
                showSkill312(hi: hi, name: "嘲諷", tx: tx, ty: ty)
                return true
            }
            if lvs[3] > 0 && cds[3] <= 0
                && heroes[hi].undyingAuraLeft306 <= 0 {
                heroes[hi].skillCds305[3] = Double(max(1, 85 - 5 * lvs[3]))
                heroes[hi].undyingAuraLeft306 = Double(35 + 5 * lvs[3])
                lastLog304 = "🛡️ 勇者\(hi + 1) 用「不滅聖盾」，半徑50勇者減傷"
                    + "\(5 + 5 * lvs[3])%維持\(35 + 5 * lvs[3])秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "🛡️不滅聖盾")
                showSkill312(hi: hi, name: "不滅聖盾", tx: tx, ty: ty)
                return true
            }
            return false
        }
        if job == 2 { // 弓手:弱點>疾風步>千箭,連射被動普攻觸發
            if lvs[1] > 0 && cds[1] <= 0 {
                heroes[hi].skillCds305[1] = 5
                let dmg = max(1, atk * (110 + 10 * lvs[1]) / 100) * 2
                lastLog304 = "🎯 勇者\(hi + 1) 用「弱點射擊」（暴擊），造成 \(dmg) 傷害！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "弱點 \(dmg)", crit: true)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "弱點射擊", tx: tx, ty: ty)
                return true
            }
            if lvs[2] > 0 && cds[2] <= 0 && heroes[hi].galeLeft306 <= 0 {
                heroes[hi].skillCds305[2] = Double(max(5, 90 - 5 * lvs[2]))
                heroes[hi].galeAtkPct306 = 20 + 10 * lvs[2]
                heroes[hi].galeMovePct306 = 30 + 10 * lvs[2]
                heroes[hi].galeLeft306 = 60
                lastLog304 = "💨 勇者\(hi + 1) 用「疾風步」，攻速+"
                    + "\(heroes[hi].galeAtkPct306)%、移速+"
                    + "\(heroes[hi].galeMovePct306)%，維持60秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "💨疾風步")
                showSkill312(hi: hi, name: "疾風步", tx: tx, ty: ty)
                return true
            }
            if lvs[3] > 0 && cds[3] <= 0 {
                heroes[hi].skillCds305[3] = Double(max(1, 10 - lvs[3]))
                let victims = mons.filter {
                    hypot($0.x - tx, $0.y - ty) <= radius306(50)
                }.map { $0.id }
                var killed = 0
                var mainDmg = 0
                for vid in victims {
                    let (dmg, crit) = pctDmg(50 + 30 * lvs[3])
                    if vid == targetId { mainDmg = dmg }
                    if let vi = mons.firstIndex(where: { $0.id == vid }) {
                        addFloat305(x: mons[vi].x, y: mons[vi].y - 0.06,
                                    text: "🎯\(dmg)", crit: crit)
                    }
                    if damageMon305(hi: hi, monId: vid, dmg: dmg) {
                        killed += 1
                    }
                }
                lastLog304 = "🎯 勇者\(hi + 1) 用「千箭齊發」，半徑50範圍內"
                    + "所有目標受 \(mainDmg) 傷害"
                    + "\(killed > 0 ? "，擊殺 \(killed) 隻！" : "！")"
                showSkill312(hi: hi, name: "千箭齊發", tx: tx, ty: ty)
                return true
            }
            return false
        }
        if job == 4 { // 牧師:治療>祝福>神聖復活>聖光爆發,跟Android
            if lvs[0] > 0 && cds[0] <= 0 {
                // 半徑25內血%最低者,同%絕對值低優先,跟Android
                var healTarget: Int? = nil
                for qi in heroes.indices
                where heroes[qi].hp < heroes[qi].maxHp
                    && hypot(heroes[qi].x - heroes[hi].x,
                             heroes[qi].y - heroes[hi].y) <= radius306(25) {
                    if let cur = healTarget {
                        let a = heroes[qi].hp * heroes[cur].maxHp
                        let b = heroes[cur].hp * heroes[qi].maxHp
                        if a < b || (a == b && heroes[qi].hp < heroes[cur].hp) {
                            healTarget = qi
                        }
                    } else { healTarget = qi }
                }
                if let qi = healTarget {
                    heroes[hi].skillCds305[0] = Double(max(1, 11 - 2 * lvs[0]))
                    let crit = critRoll305()
                    var heal = max(1, atk * (135 + 15 * lvs[0]) / 100)
                    if crit { heal *= 2 }
                    heroes[qi].hp = min(heroes[qi].maxHp,
                                        heroes[qi].hp + Double(heal))
                    lastLog304 = "💚 勇者\(hi + 1) 用「治療術」"
                        + "\(crit ? "（暴擊）" : "")，回復勇者\(qi + 1) \(heal) 生命。"
                    addFloat305(x: heroes[qi].x, y: heroes[qi].y - 0.06,
                                text: "💚+\(heal)", crit: crit)
                    showSkill312(hi: hi, name: "治療術", tx: heroes[qi].x, ty: heroes[qi].y)
                    return true
                }
            }
            if lvs[1] > 0 && cds[1] <= 0
                && heroes[hi].blessingLeft306 <= 0 {
                heroes[hi].skillCds305[1] = 140
                let flat = atk * (30 + 5 * lvs[1]) / 100
                let dur = Double(115 + 5 * lvs[1])
                for qi in heroes.indices
                where hypot(heroes[qi].x - heroes[hi].x,
                            heroes[qi].y - heroes[hi].y) <= radius306(15) {
                    heroes[qi].blessingFlat306 = flat
                    heroes[qi].blessingLeft306 = dur
                }
                lastLog304 = "🌟 勇者\(hi + 1) 用「祝福」，半徑15勇者攻擊與防禦+"
                    + "\(flat)維持\(115 + 5 * lvs[1])秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "🌟祝福")
                showSkill312(hi: hi, name: "祝福", tx: tx, ty: ty)
                return true
            }
            if lvs[3] > 0 && cds[3] <= 0 {
                heroes[hi].skillCds305[3] = Double(max(1, 22 - 2 * lvs[3]))
                let rad = radius306(Double(25 + 5 * lvs[3]))
                let baseHeal = max(1, atk * (180 + 20 * lvs[3]) / 100)
                var totalHeal = 0
                for qi in heroes.indices
                where hypot(heroes[qi].x - heroes[hi].x,
                            heroes[qi].y - heroes[hi].y) <= rad {
                    let crit = critRoll305() // 逐位獨立擲,跟Android
                    let heal = crit ? baseHeal * 2 : baseHeal
                    let before = heroes[qi].hp
                    heroes[qi].hp = min(heroes[qi].maxHp,
                                        heroes[qi].hp + Double(heal))
                    totalHeal += Int(heroes[qi].hp - before)
                    heroes[qi].energy = min(
                        Double(heroes[qi].maxEnergy304),
                        heroes[qi].energy + 10)
                    addFloat305(x: heroes[qi].x, y: heroes[qi].y - 0.06,
                                text: "👼+\(heal)", crit: crit)
                }
                let victims = mons.filter {
                    hypot($0.x - heroes[hi].x, $0.y - heroes[hi].y) <= rad
                }.map { $0.id }
                var mainDmg = 0
                for vid in victims {
                    let (dmg, crit) = pctDmg(130 + 20 * lvs[3])
                    if vid == targetId { mainDmg = dmg }
                    if let vi = mons.firstIndex(where: { $0.id == vid }) {
                        addFloat305(x: mons[vi].x, y: mons[vi].y - 0.06,
                                    text: "👼\(dmg)", crit: crit)
                    }
                    _ = damageMon305(hi: hi, monId: vid, dmg: dmg)
                }
                lastLog304 = "👼 勇者\(hi + 1) 用「神聖復活術」，友方逐位回復 "
                    + "\(baseHeal) 血及10精力（實際總回復 \(totalHeal)），敵方 "
                    + "\(victims.count) 隻怪受 \(mainDmg) 傷害！"
                showSkill312(hi: hi, name: "神聖復活術", tx: tx, ty: ty)
                return true
            }
            if lvs[2] > 0 && cds[2] <= 0 {
                heroes[hi].skillCds305[2] = 4
                let (dmg, crit) = pctDmg(100 + 20 * lvs[2])
                applyAtkDown306(targetId, 30 + (lvs[2] - 1))
                lastLog304 = "☀️ 勇者\(hi + 1) 用「聖光爆發」"
                    + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害，"
                    + "目標攻擊力-\(30 + (lvs[2] - 1))%維持10秒！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "☀️\(dmg)", crit: crit)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "聖光爆發", tx: tx, ty: ty)
                return true
            }
            return false
        }
        if job == 3 { // 法師:魔力涌動>火球>冰箭>隕石,跟Android次序
            if lvs[2] > 0 && cds[2] <= 0 && heroes[hi].buffLeft305 <= 0 {
                heroes[hi].buffPct305 = 40 + 10 * lvs[2]
                heroes[hi].buffLeft305 = 60
                heroes[hi].skillCds305[2] = Double(max(5, 90 - 5 * lvs[2]))
                lastLog304 = "🔮 勇者\(hi + 1) 用「魔力涌動」，攻擊力+"
                    + "\(heroes[hi].buffPct305)%，維持60秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "魔力涌動")
                showSkill312(hi: hi, name: "魔力涌動", tx: tx, ty: ty)
                return true
            }
            if lvs[0] > 0 && cds[0] <= 0 {
                heroes[hi].skillCds305[0] = 3
                let (dmg, crit) = pctDmg(55 + 35 * lvs[0])
                lastLog304 = "🔥 勇者\(hi + 1) 用「火球術」"
                    + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "火球 \(dmg)", crit: crit)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "火球術", tx: tx, ty: ty)
                return true
            }
            if lvs[1] > 0 && cds[1] <= 0 {
                heroes[hi].skillCds305[1] = 4
                let (dmg, crit) = pctDmg(110 + 40 * lvs[1])
                lastLog304 = "❄️ 勇者\(hi + 1) 用「冰箭術」"
                    + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "冰箭 \(dmg)", crit: crit)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "冰箭術", tx: tx, ty: ty)
                return true
            }
            if lvs[3] > 0 && cds[3] <= 0 {
                heroes[hi].skillCds305[3] = Double(max(1, 10 - lvs[3]))
                // 半徑50換算約0.12正規化座標,估算未驗證;淨打怪唔打友軍
                let victims = mons.filter {
                    hypot($0.x - tx, $0.y - ty) <= 0.12
                }.map { $0.id }
                var killed = 0
                var mainDmg = 0
                for vid in victims {
                    let (dmg, crit) = pctDmg(120 + 30 * lvs[3])
                    if vid == targetId { mainDmg = dmg }
                    if let vi = mons.firstIndex(where: { $0.id == vid }) {
                        addFloat305(x: mons[vi].x, y: mons[vi].y - 0.06,
                                    text: "☄️\(dmg)", crit: crit)
                    }
                    if damageMon305(hi: hi, monId: vid, dmg: dmg) {
                        killed += 1
                    }
                }
                lastLog304 = "☄️ 勇者\(hi + 1) 用「隕石天降」，半徑50範圍內"
                    + "所有目標受 \(mainDmg) 傷害"
                    + "\(killed > 0 ? "，擊殺 \(killed) 隻！" : "！")"
                showSkill312(hi: hi, name: "隕石天降", tx: tx, ty: ty)
                return true
            }
            return false
        }
        if job >= 5 { // v309 其餘7職業,公式跟Android code
            func aoe309(_ cx: Double, _ cy: Double, _ rad: Double,
                        _ pct: Int, _ name: String,
                        _ icon: String) -> Int {
                let victims = mons.filter {
                    $0.bossKind309 < 0 || $0.bossReady309
                }.filter {
                    hypot($0.x - cx, $0.y - cy) <= rad
                }.map { $0.id }
                var mainDmg = 0
                for vid in victims {
                    let (dmg, crit) = pctDmg(pct)
                    if vid == targetId { mainDmg = dmg }
                    if let vi = mons.firstIndex(
                        where: { $0.id == vid }) {
                        addFloat305(x: mons[vi].x,
                                    y: mons[vi].y - 0.06,
                                    text: "\(icon)\(dmg)",
                                    crit: crit)
                    }
                    _ = damageMon305(hi: hi, monId: vid, dmg: dmg)
                }
                lastLog304 = "\(icon) 勇者\(hi + 1) 用「\(name)」，"
                    + "\(victims.count) 隻目標受 \(mainDmg) 傷害！"
                return victims.count
            }
            if job == 5 { // 盜賊:陰暗/塗毒被動,疾影自動,暗影絕殺
                if lvs[3] > 0 && cds[3] <= 0 {
                    heroes[hi].skillCds305[3] = Double(
                        max(1, 18 - 2 * lvs[3]))
                    let rate = 10 + 5 * lvs[0]
                    let conv = min(rate, 100) * 5
                        + max(0, rate - 100) * 10
                    let dmg = max(1, atk * 130 / 100)
                        * (200 + conv) / 100
                    lastLog304 = "🌑 勇者\(hi + 1) 用「暗影絕殺」"
                        + "（暴擊），造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "暗影 \(dmg)", crit: true)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "暗影絕殺", tx: tx, ty: ty)
                    return true
                }
                return false
            }
            if job == 6 { // 近衛騎士:橫斬>怒劈>羈絆,守護被動
                if lvs[0] > 0 && cds[0] <= 0 {
                    heroes[hi].skillCds305[0] = 3
                    let (dmg, crit) = pctDmg(40 * lvs[0])
                    lastLog304 = "⚔️ 勇者\(hi + 1) 用「橫斬」"
                        + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "橫斬 \(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "橫斬", tx: tx, ty: ty)
                    return true
                }
                if lvs[2] > 0 && cds[2] <= 0 {
                    heroes[hi].skillCds305[2] = 5
                    var dmg = max(1, atk * (70 + 20 * lvs[2]) / 100)
                    let crit = Int.random(in: 0..<100)
                        < 10 + 20 + 5 * lvs[2]
                    if crit { dmg *= 2 }
                    lastLog304 = "🪓 勇者\(hi + 1) 用「怒劈」"
                        + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "怒劈 \(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "怒劈", tx: tx, ty: ty)
                    return true
                }
                if lvs[3] > 0 && cds[3] <= 0
                    && heroes[hi].bondLeft309 <= 0 {
                    var partner: Int? = nil
                    var bestD = 60.0 / 410
                    for qi in heroes.indices
                    where qi != hi && heroes[qi].job305 == 1 {
                        let d = hypot(heroes[qi].x - heroes[hi].x,
                                      heroes[qi].y - heroes[hi].y)
                        if d <= bestD { bestD = d; partner = qi }
                    }
                    if let qi = partner {
                        heroes[hi].skillCds305[3] = Double(
                            max(1, 255 - 5 * lvs[3]))
                        let pHp = heroes[qi].effMaxHp309
                        let myHp = heroes[hi].effMaxHp309
                        heroes[hi].bondHp309 = pHp
                        heroes[hi].bondAtk309 = heroes[qi].effAtk305
                        heroes[hi].bondDef309 = heroes[qi].effDef306
                        heroes[hi].bondLeft309 = 180
                        heroes[qi].bondHp309 = myHp
                        heroes[qi].bondAtk309 = heroes[hi].effAtk305
                        heroes[qi].bondDef309 = heroes[hi].effDef306
                        heroes[qi].bondLeft309 = 180
                        heroes[hi].hp = min(heroes[hi].effMaxHp309,
                                            heroes[hi].hp + pHp)
                        heroes[qi].hp = min(heroes[qi].effMaxHp309,
                                            heroes[qi].hp + myHp)
                        lastLog304 = "🤝 勇者\(hi + 1) 同騎士勇者\(qi + 1)"
                            + "締結「騎士的羈絆」，雙方互相加入對方"
                            + "血量/攻擊/防禦，維持180秒！"
                        addFloat305(x: heroes[hi].x,
                                    y: heroes[hi].y - 0.06,
                                    text: "🤝羈絆")
                        showSkill312(hi: hi, name: "騎士的羈絆", tx: heroes[qi].x, ty: heroes[qi].y)
                        return true
                    }
                }
                return false
            }
            if job == 7 { // 死靈:召喚>靈魂>詛咒>亡靈騎士
                if lvs[0] > 0 && cds[0] <= 0 {
                    heroes[hi].skillCds305[0] = 140
                    spawnMinion309(hi: hi, kind: 0,
                                   pct: 85 + 15 * lvs[0],
                                   dur: 120, ox: -0.02)
                    spawnMinion309(hi: hi, kind: 0,
                                   pct: 85 + 15 * lvs[0],
                                   dur: 120, ox: 0.02)
                    lastLog304 = "💀 勇者\(hi + 1) 用「召喚骷髏」，"
                        + "2隻骷髏喺兩旁助戰120秒！"
                    showSkill312(hi: hi, name: "召喚骷髏", tx: tx, ty: ty)
                    return true
                }
                if lvs[1] > 0 && cds[1] <= 0 {
                    heroes[hi].skillCds305[1] = 6
                    if let mi = mons.firstIndex(
                        where: { $0.id == targetId }) {
                        mons[mi].soulDps309 = max(
                            1, atk * (30 + 15 * lvs[1]) / 100)
                        mons[mi].soulLeft309 = 4
                        mons[mi].soulTick309 = 1
                        mons[mi].soulSrc309 = hi
                    }
                    let (dmg, crit) = pctDmg(30 + 15 * lvs[1])
                    heroes[hi].hp = min(heroes[hi].effMaxHp309,
                        heroes[hi].hp + Double(dmg * 80 / 100))
                    lastLog304 = "👻 勇者\(hi + 1) 用「靈魂吸取」"
                        + "\(crit ? "（暴擊）" : "")，第一秒造成 \(dmg) "
                        + "傷害，維持4秒，80%轉生命！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "👻\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "靈魂吸取", tx: tx, ty: ty)
                    return true
                }
                if lvs[2] > 0 && cds[2] <= 0 {
                    heroes[hi].skillCds305[2] = Double(
                        max(1, 27 - 2 * lvs[2]))
                    if let mi = mons.firstIndex(
                        where: { $0.id == targetId }) {
                        mons[mi].cursePct309 = 25 + 5 * lvs[2]
                        mons[mi].curseLeft309 = 10
                    }
                    lastLog304 = "☠️ 勇者\(hi + 1) 用「死亡詛咒」，"
                        + "目標防禦-\(25 + 5 * lvs[2])%維持10秒！"
                    addFloat305(x: tx, y: ty - 0.06, text: "☠️詛咒")
                    showSkill312(hi: hi, name: "死亡詛咒", tx: tx, ty: ty)
                    return true
                }
                if lvs[3] > 0 && cds[3] <= 0 {
                    heroes[hi].skillCds305[3] = 180
                    spawnMinion309(hi: hi, kind: 1,
                                   pct: 170 + 30 * lvs[3],
                                   dur: 160, ox: 0.02)
                    lastLog304 = "💀 勇者\(hi + 1) 用「召喚亡靈騎士」，"
                        + "騎士喺前方助戰160秒！"
                    showSkill312(hi: hi, name: "召喚亡靈騎士", tx: tx, ty: ty)
                    return true
                }
                return false
            }
            if job == 8 { // 吟遊:激勵>治癒>震攝>天籟
                if lvs[0] > 0 && cds[0] <= 0
                    && heroes[hi].inspireLeft309 <= 0 {
                    heroes[hi].skillCds305[0] = Double(195 + 5 * lvs[0])
                    let flat = atk * (35 + 5 * lvs[0]) / 100
                    for qi in heroes.indices
                    where hypot(heroes[qi].x - heroes[hi].x,
                                heroes[qi].y - heroes[hi].y)
                        <= 50.0 / 410 {
                        heroes[qi].inspireFlat309 = flat
                        heroes[qi].inspireLeft309 = 180
                    }
                    for mi in minions309.indices
                    where hypot(minions309[mi].x - heroes[hi].x,
                                minions309[mi].y - heroes[hi].y)
                        <= 50.0 / 410 {
                        minions309[mi].inspireFlat309 = flat
                        minions309[mi].inspireLeft309 = 180
                    }
                    lastLog304 = "🎵 勇者\(hi + 1) 用「激勵之歌」，"
                        + "半徑50勇者攻擊+\(flat)維持180秒！"
                    addFloat305(x: heroes[hi].x,
                                y: heroes[hi].y - 0.06, text: "🎵激勵")
                    showSkill312(hi: hi, name: "激勵之歌", tx: tx, ty: ty)
                    return true
                }
                if lvs[1] > 0 && cds[1] <= 0 {
                    heroes[hi].skillCds305[1] = Double(
                        max(1, 17 - lvs[1]))
                    let baseHeal = max(1, atk * (35 + 5 * lvs[1]) / 100)
                    var total = 0
                    for qi in heroes.indices
                    where hypot(heroes[qi].x - heroes[hi].x,
                                heroes[qi].y - heroes[hi].y)
                        <= 50.0 / 410 {
                        let crit = critRoll305(hi)
                        let heal = crit ? baseHeal * 2 : baseHeal
                        let before = heroes[qi].hp
                        heroes[qi].hp = min(heroes[qi].effMaxHp309,
                                            heroes[qi].hp + Double(heal))
                        total += Int(heroes[qi].hp - before)
                        addFloat305(x: heroes[qi].x,
                                    y: heroes[qi].y - 0.06,
                                    text: "🎵+\(heal)", crit: crit)
                    }
                    for mi in minions309.indices
                    where hypot(minions309[mi].x - heroes[hi].x,
                                minions309[mi].y - heroes[hi].y)
                        <= 50.0 / 410 {
                        let crit = critRoll305(hi)
                        let heal = crit ? baseHeal * 2 : baseHeal
                        let before = minions309[mi].hp
                        minions309[mi].hp = min(
                            minions309[mi].maxHp,
                            minions309[mi].hp + Double(heal))
                        total += Int(minions309[mi].hp - before)
                    }
                    lastLog304 = "🎵 勇者\(hi + 1) 用「治癒旋律」，"
                        + "半徑50逐位回復 \(baseHeal) 生命"
                        + "（實際總回復 \(total)）。"
                    showSkill312(hi: hi, name: "治癒旋律", tx: tx, ty: ty)
                    return true
                }
                if lvs[2] > 0 && cds[2] <= 0 {
                    heroes[hi].skillCds305[2] = 5
                    let (dmg, crit) = pctDmg(80 + 10 * lvs[2])
                    lastLog304 = "🔊 勇者\(hi + 1) 用「震攝音波」，"
                        + "造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "🔊\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "震攝音波", tx: tx, ty: ty)
                    return true
                }
                if lvs[3] > 0 && cds[3] <= 0 {
                    heroes[hi].skillCds305[3] = Double(
                        max(1, 10 - lvs[3]))
                    _ = aoe309(heroes[hi].x, heroes[hi].y,
                               50.0 / 410, 135 + 15 * lvs[3],
                               "天籟之音", "🎶")
                    showSkill312(hi: hi, name: "天籟之音", tx: tx, ty: ty)
                    return true
                }
                return false
            }
            if job == 9 { // 武僧:連環續>鳳凰>養精>連環
                if heroes[hi].comboLeft309 > 0 {
                    heroes[hi].comboLeft309 -= 1
                    let (dmg, crit) = pctDmg(heroes[hi].comboPct309)
                    lastLog304 = "👊 勇者\(hi + 1) 用「連環拳」，"
                        + "造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "👊\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "連環拳", tx: tx, ty: ty)
                    return true
                }
                let isBoss = mons.first {
                    $0.id == targetId
                }?.bossKind309 ?? -1 >= 0
                if lvs[3] > 0 && cds[3] <= 0 && isBoss
                    && heroes[hi].energy
                        >= Double(130 + 10 * lvs[3]) {
                    let cost = 130 + 10 * lvs[3]
                    heroes[hi].energy -= Double(cost)
                    let hpCost = Int(heroes[hi].hp)
                        * (65 + 5 * lvs[3]) / 100
                    heroes[hi].hp = max(1, heroes[hi].hp
                                        - Double(hpCost))
                    heroes[hi].skillCds305[3] = 30
                    let bossMax = mons.first {
                        $0.id == targetId
                    }?.maxHp ?? 0
                    var dmg = atk * (280 + 20 * lvs[3]) / 100
                        + Int(bossMax) * lvs[3] / 100
                    let crit = critRoll305(hi)
                    if crit { dmg *= 2 }
                    lastLog304 = "👊 勇者\(hi + 1) 用「阿修羅鳳凰拳」，"
                        + "消耗\(cost)精力及\(hpCost)血量，"
                        + "造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "🔥\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "阿修羅鳳凰拳", tx: tx, ty: ty)
                    return true
                }
                if lvs[2] > 0 && cds[2] <= 0
                    && heroes[hi].monkAtkLeft309 <= 0 {
                    heroes[hi].skillCds305[2] = Double(45 + 5 * lvs[2])
                    heroes[hi].monkAtkPct309 = 40 + 10 * lvs[2]
                    heroes[hi].monkAtkLeft309 = 150
                    let en = 40 + 10 * lvs[2]
                    heroes[hi].energy = min(
                        Double(heroes[hi].maxEnergy304),
                        heroes[hi].energy + Double(en))
                    lastLog304 = "🧘 勇者\(hi + 1) 用「養精蓄銳」，"
                        + "攻擊力+\(heroes[hi].monkAtkPct309)%"
                        + "維持150秒，精力+\(en)！"
                    addFloat305(x: heroes[hi].x,
                                y: heroes[hi].y - 0.06, text: "🧘養精")
                    showSkill312(hi: hi, name: "養精蓄銳", tx: tx, ty: ty)
                    return true
                }
                if lvs[0] > 0 && cds[0] <= 0 {
                    heroes[hi].skillCds305[0] = Double(
                        max(1, 9 - lvs[0]))
                    heroes[hi].comboPct309 = 30 + 10 * lvs[0]
                    heroes[hi].comboLeft309 = 2
                    let (dmg, crit) = pctDmg(heroes[hi].comboPct309)
                    lastLog304 = "👊 勇者\(hi + 1) 用「連環拳」，"
                        + "造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "👊\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "連環拳", tx: tx, ty: ty)
                    return true
                }
                return false
            }
            if job == 10 { // 炮手:散射>終極>炮擊,裝填被動
                if lvs[1] > 0 && cds[1] <= 0 {
                    heroes[hi].skillCds305[1] = 3
                    let baseAng = atan2(ty - heroes[hi].y,
                                        tx - heroes[hi].x)
                    let victims = mons.filter { m in
                        let d = hypot(m.x - heroes[hi].x,
                                      m.y - heroes[hi].y)
                        if d > 35.0 / 410 { return false }
                        var da = atan2(m.y - heroes[hi].y,
                                       m.x - heroes[hi].x) - baseAng
                        while da > Double.pi { da -= 2 * Double.pi }
                        while da < -Double.pi { da += 2 * Double.pi }
                        return abs(da) <= Double.pi / 4
                    }.map { $0.id }
                    var mainDmg = 0
                    for vid in victims {
                        let (dmg, crit) = pctDmg(100 + 20 * lvs[1])
                        if vid == targetId { mainDmg = dmg }
                        if let vi = mons.firstIndex(
                            where: { $0.id == vid }) {
                            addFloat305(x: mons[vi].x,
                                        y: mons[vi].y - 0.06,
                                        text: "🎯\(dmg)", crit: crit)
                        }
                        _ = damageMon305(hi: hi, monId: vid, dmg: dmg)
                    }
                    lastLog304 = "🎯 勇者\(hi + 1) 用「散射」，"
                        + "扇形90度造成 \(mainDmg) 傷害！"
                    showSkill312(hi: hi, name: "散射", tx: tx, ty: ty)
                    return true
                }
                if lvs[3] > 0 && cds[3] <= 0 {
                    heroes[hi].skillCds305[3] = Double(
                        max(1, 10 - lvs[3]))
                    _ = aoe309(tx, ty, 50.0 / 410,
                               160 + 20 * lvs[3], "終極炮擊", "💥")
                    showSkill312(hi: hi, name: "終極炮擊", tx: tx, ty: ty)
                    return true
                }
                if lvs[0] > 0 && cds[0] <= 0 {
                    heroes[hi].skillCds305[0] = Double(
                        max(1, 8 - lvs[0]))
                    let (dmg, crit) = pctDmg(60 + 10 * lvs[0])
                    lastLog304 = "💣 勇者\(hi + 1) 用「炮擊」，"
                        + "爆炸對準目標造成 \(dmg) 傷害！"
                    addFloat305(x: tx, y: ty - 0.06,
                                text: "💣\(dmg)", crit: crit)
                    _ = damageMon305(hi: hi, monId: targetId,
                                     dmg: dmg)
                    showSkill312(hi: hi, name: "炮擊", tx: tx, ty: ty)
                    return true
                }
                return false
            }
            // 德魯伊:野獸>自然治療>藤蔓>自然之怒
            if lvs[2] > 0 && cds[2] <= 0
                && heroes[hi].beastLeft309 <= 0 {
                heroes[hi].skillCds305[2] = Double(
                    max(5, 85 - 5 * lvs[2]))
                heroes[hi].beastPct309 = 35 + 15 * lvs[2]
                heroes[hi].beastLeft309 = 60
                lastLog304 = "🐺 勇者\(hi + 1) 用「野獸之力」，"
                    + "攻擊力+\(heroes[hi].beastPct309)%維持60秒！"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "🐺野獸之力")
                showSkill312(hi: hi, name: "野獸之力", tx: tx, ty: ty)
                return true
            }
            if lvs[1] > 0 && cds[1] <= 0
                && heroes[hi].hp < heroes[hi].effMaxHp309 * 0.85 {
                heroes[hi].skillCds305[1] = Double(
                    max(1, 10 - lvs[1]))
                let crit = critRoll305(hi)
                var heal = max(1, atk * (180 + 20 * lvs[1]) / 100)
                if crit { heal *= 2 }
                heroes[hi].hp = min(heroes[hi].effMaxHp309,
                                    heroes[hi].hp + Double(heal))
                lastLog304 = "🌿 勇者\(hi + 1) 用「自然治療」，"
                    + "回復 \(heal) 生命。"
                addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                            text: "🌿+\(heal)", crit: crit)
                showSkill312(hi: hi, name: "自然治療", tx: tx, ty: ty)
                return true
            }
            if lvs[0] > 0 && cds[0] <= 0 {
                heroes[hi].skillCds305[0] = 7
                let (dmg, crit) = pctDmg(100 + 10 * lvs[0])
                let isBoss = mons.first {
                    $0.id == targetId
                }?.bossKind309 ?? -1 >= 0
                if let mi = mons.firstIndex(
                    where: { $0.id == targetId }) {
                    mons[mi].rootLeft309 = isBoss ? 1 : 2
                }
                lastLog304 = "🌿 勇者\(hi + 1) 用「藤蔓纏繞」，"
                    + "造成 \(dmg) 傷害，禁止目標攻擊"
                    + "\(isBoss ? 1 : 2)秒（可移動）！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "🌿\(dmg)", crit: crit)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "藤蔓纏繞", tx: tx, ty: ty)
                return true
            }
            if lvs[3] > 0 && cds[3] <= 0 {
                heroes[hi].skillCds305[3] = 12
                let (dmg, crit) = pctDmg(115 + 25 * lvs[3])
                if let mi = mons.firstIndex(
                    where: { $0.id == targetId }) {
                    mons[mi].markLeft309 = 10
                }
                lastLog304 = "🌳 勇者\(hi + 1) 用「自然之怒」，"
                    + "造成 \(dmg) 傷害，標記10秒受傷+10%！"
                addFloat305(x: tx, y: ty - 0.06,
                            text: "🌳\(dmg)", crit: crit)
                _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
                showSkill312(hi: hi, name: "自然之怒", tx: tx, ty: ty)
                return true
            }
            return false
        }
        // 劍士:不屈意志>乾坤一擲>連擊>劍術奧義,跟Android次序
        if lvs[2] > 0 && cds[2] <= 0 && heroes[hi].buffLeft305 <= 0 {
            heroes[hi].buffPct305 = 40 + 10 * lvs[2]
            heroes[hi].buffLeft305 = 120
            heroes[hi].skillCds305[2] = Double(135 + 5 * lvs[2])
            let crit = critRoll305()
            var heal = Int(heroes[hi].maxHp)
                * heroes[hi].buffPct305 / 100
            if crit { heal *= 2 }
            heroes[hi].hp = min(heroes[hi].maxHp,
                                heroes[hi].hp + Double(heal))
            lastLog304 = "🔥 勇者\(hi + 1) 用「不屈意志」，回復 \(heal) "
                + "生命，生命及攻擊+\(heroes[hi].buffPct305)%維持120秒！"
            addFloat305(x: heroes[hi].x, y: heroes[hi].y - 0.06,
                        text: "不屈意志 +\(heal)", crit: crit)
            showSkill312(hi: hi, name: "不屈意志", tx: tx, ty: ty)
            return true
        }
        if lvs[0] > 0 && cds[0] <= 0 {
            heroes[hi].skillCds305[0] = 6
            let (raw, crit) = pctDmg(135 + 15 * lvs[0])
            let dmg = consumeNext305(raw, "乾坤一擲")
            if let mi = mons.firstIndex(where: { $0.id == targetId }) {
                mons[mi].bleedDps305 = max(1, atk * 30 / 100)
                mons[mi].bleedLeft305 = 10
                mons[mi].bleedTick305 = 1
                mons[mi].bleedSrc305 = hi
            }
            lastLog304 = "⚔️ 勇者\(hi + 1) 用「乾坤一擲」"
                + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害，出血10秒！"
            addFloat305(x: tx, y: ty - 0.06,
                        text: "乾坤 \(dmg)", crit: crit)
            _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
            showSkill312(hi: hi, name: "乾坤一擲", tx: tx, ty: ty)
            return true
        }
        if lvs[1] > 0 && cds[1] <= 0 {
            heroes[hi].skillCds305[1] = Double(max(1, 9 - lvs[1]))
            var total = 0
            var crits = 0
            for _ in 0..<3 { // 連擊3下逐下擲暴擊,跟Android
                let (hit, crit) = pctDmg(20 + 10 * lvs[1])
                total += hit
                if crit { crits += 1 }
            }
            let dmg = consumeNext305(total, "連擊")
            lastLog304 = "⚔️ 勇者\(hi + 1) 用「連擊"
                + "\(crits > 0 ? "（暴擊\(crits)/3）" : "")」3次，"
                + "造成 \(dmg) 傷害！"
            addFloat305(x: tx, y: ty - 0.06,
                        text: "連擊 \(dmg)", crit: crits > 0)
            _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
            showSkill312(hi: hi, name: "連擊", tx: tx, ty: ty)
            return true
        }
        if lvs[3] > 0 && cds[3] <= 0 {
            heroes[hi].skillCds305[3] = Double(max(1, 11 - lvs[3]))
            let (dmg, crit) = pctDmg(160 + 20 * lvs[3])
            heroes[hi].nextSkillPct305 = 300 + 20 * lvs[3]
            lastLog304 = "🗡️ 勇者\(hi + 1) 用「劍術奧義」"
                + "\(crit ? "（暴擊）" : "")，造成 \(dmg) 傷害，下一招"
                + "傷害技能+\(heroes[hi].nextSkillPct305)%"
                + "（Buff唔消耗，普攻唔疊）！"
            addFloat305(x: tx, y: ty - 0.06,
                        text: "奧義 \(dmg)", crit: crit)
            _ = damageMon305(hi: hi, monId: targetId, dmg: dmg)
            showSkill312(hi: hi, name: "劍術奧義", tx: tx, ty: ty)
            return true
        }
        return false
    }

    private func spawnMinion309(hi: Int, kind: Int, pct: Int,
                                dur: Double, ox: Double) {
        let hp = max(1, heroes[hi].effMaxHp309
            * Double(pct) / 100)
        var m = Minion309(
            id: nextMinionId309, owner309: hi, kind309: kind,
            x: min(max(heroes[hi].x + ox, 0.04), 0.96),
            y: min(max(heroes[hi].y + 0.01, 0.04), 0.96),
            hp: hp, maxHp: hp,
            atk309: max(1, heroes[hi].effAtk305 * pct / 100),
            def309: max(0, heroes[hi].effDef306 * pct / 100),
            left309: dur)
        nextMinionId309 += 1
        m.undyingReduce309 = heroes[hi].undyingReduce306
        minions309.append(m)
        spawnFx312(kind: 5, x: m.x, y: m.y, tx: m.x, ty: m.y,
                   radius: 0.04, ttl: 0.9, color: 6, owner: hi)
    }
    private func hurtHero309(hi: Int, raw: Int,
                             fromBoss: Bool) {
        // 召喚物優先承傷:骷髏先,亡靈騎士次,跟Android
        for kind in [0, 1] {
            if let mi = minions309.firstIndex(where: {
                $0.owner309 == hi && $0.kind309 == kind
                    && $0.hp > 0
            }) {
                var taken = max(1, raw - minions309[mi].def309)
                if kind == 1 { taken = taken * 80 / 100 }
                if minions309[mi].undyingReduce309 > 0 {
                    taken = max(1, taken
                        * (100 - minions309[mi].undyingReduce309)
                        / 100)
                }
                minions309[mi].hp -= Double(taken)
                addFloat305(x: minions309[mi].x,
                            y: minions309[mi].y - 0.06,
                            text: "💀-\(taken)")
                return
            }
        }
        var taken = max(1, raw - heroes[hi].effDef306)
        let reduce311 = min(90, heroes[hi].armorReduce311
            + heroes[hi].accReduce311)
        if reduce311 > 0 {
            taken = max(1, taken * (100 - reduce311) / 100)
        }
        if heroes[hi].holyLeft306 > 0 {
            taken = max(1, taken
                * (100 - heroes[hi].holyReduce306) / 100)
        }
        if heroes[hi].undyingLeft306 > 0 {
            taken = max(1, taken
                * (100 - heroes[hi].undyingReduce306) / 100)
        }
        heroes[hi].hp = max(1, heroes[hi].hp - Double(taken))
        if fromBoss && heroes[hi].job305 == 9
            && heroes[hi].skillLvs305[1] > 0 {
            heroes[hi].monkStacks309 = min(
                3, heroes[hi].monkStacks309 + 1)
            showSkill312(hi: hi, name: "金鐘罩",
                         tx: heroes[hi].x, ty: heroes[hi].y)
            heroes[hi].monkStacksLeft309 = 30
        }
    }
    private func hitChest309(_ dmg: Int, _ who: String) {
        if chestHp309 < 0 { chestHp309 = chestMax309() }
        chestHp309 -= dmg
        if chestHp309 > 0 { return }
        let lose = coins304 * 75 / 100
        coins304 -= lose
        chestHp309 = chestMax309()
        for i in mons.indices
        where mons[i].bossKind309 >= 0 || mons[i].invader308 {
            mons[i].bossLeaving309 = true
            mons[i].aggroHero308 = -1
        }
        lastLog304 = "🧰 水池寶箱俾\(who)毀滅！村長損失75% "
            + "DaY幣（-\(lose)，剩\(coins304)）。寶箱已回滿，"
            + "怪群/Boss離開緊。"
        save304()
    }
    private func bossAttack309(mi: Int) {
        let kind = mons[mi].bossKind309
        let raw0 = mons[mi].atkDownLeft306 > 0
            ? max(1, mons[mi].bossAtk309
                * (100 - mons[mi].atkDownPct306) / 100)
            : mons[mi].bossAtk309
        let aggro = mons[mi].aggroHero308
        let tx = aggro >= 0 && aggro < heroes.count
            ? heroes[aggro].x : 0.50
        let ty = aggro >= 0 && aggro < heroes.count
            ? heroes[aggro].y : 0.50
        let modeAoE = mons[mi].bossAtkCount309 >= 2
            && Int.random(in: 0..<100) < 50
        mons[mi].bossAtkCount309 = modeAoE
            ? 0 : mons[mi].bossAtkCount309 + 1
        if !modeAoE {
            if aggro >= 0 && aggro < heroes.count {
                hurtHero309(hi: aggro, raw: raw0, fromBoss: true)
                addFloat305(x: heroes[aggro].x,
                            y: heroes[aggro].y - 0.06,
                            text: "💥-\(raw0)")
            } else {
                hitChest309(raw0, bossName309(kind))
                addFloat305(x: 0.50, y: 0.44,
                            text: "🧰-\(raw0)")
            }
            return
        }
        // 範圍技:呀努扇形40/90度,毛毛半徑80;寶箱免疫
        let bx = mons[mi].x
        let by = mons[mi].y
        let baseAng = atan2(ty - by, tx - bx)
        func inArea(_ x: Double, _ y: Double) -> Bool {
            let d = hypot(x - bx, y - by)
            if kind == 1 { return d <= 80.0 / 410 }
            if d > 40.0 / 410 { return false }
            var da = atan2(y - by, x - bx) - baseAng
            while da > Double.pi { da -= 2 * Double.pi }
            while da < -Double.pi { da += 2 * Double.pi }
            return abs(da) <= Double.pi / 4
        }
        var heroHits = 0
        for hi in heroes.indices
        where heroes[hi].state304 == "hunt"
            && inArea(heroes[hi].x, heroes[hi].y) {
            // 不滅聖盾承傷:半徑50內騎士受80%
            var transferred = false
            if heroes[hi].job305 != 1 {
                for ki in heroes.indices
                where heroes[ki].job305 == 1
                    && heroes[ki].undyingAuraLeft306 > 0
                    && hypot(heroes[hi].x - heroes[ki].x,
                             heroes[hi].y - heroes[ki].y)
                        <= 50.0 / 410 {
                    hurtHero309(hi: ki, raw: raw0 * 80 / 100,
                                fromBoss: true)
                    transferred = true
                    break
                }
            }
            if !transferred {
                hurtHero309(hi: hi, raw: raw0, fromBoss: true)
            }
            heroHits += 1
        }
        var wildHits = 0
        for wid in mons.map({ $0.id }) {
            guard let wi = mons.firstIndex(
                where: { $0.id == wid }),
                mons[wi].bossKind309 < 0,
                inArea(mons[wi].x, mons[wi].y) else { continue }
            mons[wi].hp -= Double(raw0)
            wildHits += 1
            if mons[wi].hp <= 0 {
                mons.remove(at: wi)
                ensureWilds308()
            }
        }
        for mi2 in minions309.indices
        where inArea(minions309[mi2].x, minions309[mi2].y) {
            minions309[mi2].hp -= Double(max(
                1, raw0 - minions309[mi2].def309))
        }
        lastLog304 = "💥 \(bossName309(kind))"
            + "\(kind == 1 ? "範圍技能" : "扇形技")擊中 "
            + "\(wildHits) 隻野怪、\(heroHits) 名勇者"
            + "（寶箱免疫，野怪掉落憑空消失）。"
    }
    private func tickBoss309(dt: Double) {
        // 寶箱每3分鐘回1%
        chestRegen309 += dt
        if chestRegen309 >= 180 {
            chestRegen309 = 0
            if chestHp309 >= 0 && chestHp309 < chestMax309() {
                chestHp309 = min(chestMax309(), chestHp309
                    + max(1, chestMax309() / 100))
            }
        }
        guard let mi = mons.firstIndex(
            where: { $0.bossKind309 >= 0 }) else { return }
        if mons[mi].bossLeaving309 {
            let dx = mons[mi].spawnX309 - mons[mi].x
            let dy = mons[mi].spawnY309 - mons[mi].y
            let d = hypot(dx, dy)
            if d < 0.03 {
                let name = bossName309(mons[mi].bossKind309)
                mons.remove(at: mi)
                lastLog304 = "🐾 \(name)離開咗城鎮。"
            } else {
                let step = min(d, 0.10 * dt)
                mons[mi].x += dx / d * step
                mons[mi].y += dy / d * step
            }
            return
        }
        mons[mi].bossLeft309 -= dt
        if mons[mi].bossLeft309 <= 0 {
            if mons[mi].bossKind309 == 2 && !mons[mi].bossLeaving309 {
                settleGuildBossFight310()
            }
            mons[mi].bossLeaving309 = true
            lastLog304 = "🐾 \(bossName309(mons[mi].bossKind309))"
                + "夠鐘離開，唔掉落。"
            return
        }
        if !mons[mi].bossReady309 {
            let dx = 0.50 - mons[mi].x
            let dy = 0.50 - mons[mi].y
            let d = hypot(dx, dy)
            if d > 0.025 {
                let step = min(d, 0.10 * dt)
                mons[mi].x += dx / d * step
                mons[mi].y += dy / d * step
                mons[mi].bossWalked309 += step
            }
            if mons[mi].bossWalked309 >= 140.0 / 410
                || d <= 0.025 {
                mons[mi].bossReady309 = true
                lastLog304 = "🐾 \(bossName309(mons[mi].bossKind309))"
                    + "行入城鎮範圍，可以開打喇！"
            }
            return
        }
        // 仇恨目標/寶箱
        var aggro = mons[mi].aggroHero308
        if mons[mi].tauntLeft306 > 0 {
            aggro = mons[mi].tauntHero306
            mons[mi].aggroHero308 = aggro
        }
        if aggro < 0 || aggro >= heroes.count
            || heroes[aggro].state304 != "hunt" {
            aggro = -1
            mons[mi].aggroHero308 = -1
        }
        let reach = (mons[mi].bossKind309 == 0
            ? 40.0 : 25.0) / 410
        let tx = aggro >= 0 ? heroes[aggro].x : 0.50
        let ty = aggro >= 0 ? heroes[aggro].y : 0.50
        let d = hypot(tx - mons[mi].x, ty - mons[mi].y)
        if d > reach {
            let step = min(d - reach, 0.07 * dt)
            mons[mi].x += (tx - mons[mi].x) / d * step
            mons[mi].y += (ty - mons[mi].y) / d * step
        } else if mons[mi].atkCd308 <= 0
            && mons[mi].rootLeft309 <= 0 {
            mons[mi].atkCd308 = mons[mi].bossKind309 == 0
                ? 0.5 : 1.0
            bossAttack309(mi: mi)
        }
    }
    private func tickMinions309(dt: Double) {
        minions309.removeAll {
            $0.left309 <= 0 || $0.hp <= 0
                || $0.owner309 >= heroes.count
        }
        for mi in minions309.indices {
            minions309[mi].left309 -= dt
            minions309[mi].atkCd309 = max(
                0, minions309[mi].atkCd309 - dt)
            minions309[mi].inspireLeft309 = max(
                0, minions309[mi].inspireLeft309 - dt)
            let owner = minions309[mi].owner309
            // 跟召喚者目標,冇先搵半徑20內最近怪
            var target: Mon286? = nil
            if let boss = activeBoss309(), boss.bossReady309,
               !boss.bossLeaving309 {
                target = boss
            } else {
                target = mons.filter {
                    $0.bossKind309 < 0
                        && hypot($0.x - heroes[owner].x,
                                 $0.y - heroes[owner].y)
                            <= 20.0 / 410
                }.min {
                    hypot($0.x - minions309[mi].x,
                          $0.y - minions309[mi].y)
                    < hypot($1.x - minions309[mi].x,
                            $1.y - minions309[mi].y)
                }
            }
            let gx = target?.x ?? heroes[owner].x
            let gy = target?.y ?? heroes[owner].y + 0.02
            let d = hypot(gx - minions309[mi].x,
                          gy - minions309[mi].y)
            if d > 0.07 {
                let step = min(d - 0.05, 0.13 * dt)
                minions309[mi].x += (gx - minions309[mi].x)
                    / d * step
                minions309[mi].y += (gy - minions309[mi].y)
                    / d * step
            } else if let t = target,
                      minions309[mi].atkCd309 <= 0 {
                minions309[mi].atkCd309 = minions309[mi].kind309 == 1
                    ? 0.667 : 1.0
                var dmg = max(1, minions309[mi].atk309
                    + (minions309[mi].inspireLeft309 > 0
                        ? minions309[mi].inspireFlat309 : 0)
                    + Int.random(in: -2...2))
                let crit = critRoll305(owner)
                if crit { dmg *= 2 }
                addFloat305(x: t.x, y: t.y - 0.06,
                            text: "💀\(dmg)", crit: crit)
                spawnFx312(kind: 7, x: minions309[mi].x,
                           y: minions309[mi].y, tx: t.x, ty: t.y,
                           radius: 0.035, ttl: 0.45, color: 6,
                           owner: owner)
                _ = damageMon305(hi: owner, monId: t.id,
                                 dmg: dmg, applyPoison: false)
            }
        }
    }
    private func tickDots309(dt: Double) {
        for monId in mons.map({ $0.id }) {
            guard let mi = mons.firstIndex(
                where: { $0.id == monId }) else { continue }
            mons[mi].curseLeft309 = max(
                0, mons[mi].curseLeft309 - dt)
            mons[mi].markLeft309 = max(
                0, mons[mi].markLeft309 - dt)
            mons[mi].rootLeft309 = max(
                0, mons[mi].rootLeft309 - dt)
            if mons[mi].poisonLeft309 > 0
                && mons[mi].poisonStacks309 > 0 {
                mons[mi].poisonLeft309 -= dt
                mons[mi].poisonTick309 -= dt
                if mons[mi].poisonTick309 <= 0 {
                    mons[mi].poisonTick309 += 1
                    let src = mons[mi].poisonSrc309
                    let crit = critRoll305(src)
                    let dmg = mons[mi].poisonStacks309
                        * mons[mi].poisonDps309 * (crit ? 2 : 1)
                    addFloat305(x: mons[mi].x, y: mons[mi].y - 0.06,
                                text: "☠️\(dmg)", crit: crit)
                    spawnFx312(kind: 6, x: mons[mi].x,
                               y: mons[mi].y, tx: mons[mi].x,
                               ty: mons[mi].y, ttl: 0.7, color: 4,
                               symbol: "☠️", owner: src)
                    if src >= 0 && src < heroes.count {
                        _ = damageMon305(hi: src, monId: monId,
                                         dmg: dmg,
                                         applyPoison: false)
                    }
                    if let mi2 = mons.firstIndex(
                        where: { $0.id == monId }),
                       mons[mi2].poisonLeft309 <= 0 {
                        mons[mi2].poisonStacks309 = 0
                    }
                }
            }
            guard let mi3 = mons.firstIndex(
                where: { $0.id == monId }) else { continue }
            if mons[mi3].soulLeft309 > 0 {
                mons[mi3].soulLeft309 -= dt
                mons[mi3].soulTick309 -= dt
                if mons[mi3].soulTick309 <= 0 {
                    mons[mi3].soulTick309 += 1
                    let src = mons[mi3].soulSrc309
                    let crit = critRoll305(src)
                    let dmg = mons[mi3].soulDps309
                        * (crit ? 2 : 1)
                    addFloat305(x: mons[mi3].x,
                                y: mons[mi3].y - 0.06,
                                text: "👻\(dmg)", crit: crit)
                    if src >= 0 && src < heroes.count {
                        spawnFx312(kind: 0, x: mons[mi3].x,
                                   y: mons[mi3].y,
                                   tx: heroes[src].x,
                                   ty: heroes[src].y, ttl: 0.7,
                                   color: 6, symbol: "👻",
                                   owner: src)
                    }
                    if src >= 0 && src < heroes.count {
                        heroes[src].hp = min(
                            heroes[src].effMaxHp309,
                            heroes[src].hp
                                + Double(dmg * 80 / 100))
                        _ = damageMon305(hi: src, monId: monId,
                                         dmg: dmg,
                                         applyPoison: false)
                    }
                }
            }
        }
    }

    private func tick286() {
        let dt = 0.1
        tickCount289 += 1
        // 怪獸群每8分鐘一波,跟Android invasionClock
        invasionClock308 += dt
        while invasionClock308 >= 480 {
            invasionClock308 -= 480
            spawnInvasion308()
        }
        tickBoss309(dt: dt)
        tickMinions309(dt: dt)
        tickDots309(dt: dt)
        for i in mons.indices {
            if mons[i].bossKind309 >= 0 {
                mons[i].tauntLeft306 = max(
                    0, mons[i].tauntLeft306 - dt)
                mons[i].atkDownLeft306 = max(
                    0, mons[i].atkDownLeft306 - dt)
                if mons[i].atkDownLeft306 <= 0 {
                    mons[i].atkDownPct306 = 0
                }
                mons[i].atkCd308 = max(0, mons[i].atkCd308 - dt)
                continue
            }
            mons[i].tauntLeft306 = max(0, mons[i].tauntLeft306 - dt)
            mons[i].atkDownLeft306 = max(0, mons[i].atkDownLeft306 - dt)
            if mons[i].atkDownLeft306 <= 0 { mons[i].atkDownPct306 = 0 }
            mons[i].atkCd308 = max(0, mons[i].atkCd308 - dt)
            // 警戒40放棄56換算/410,估算未驗證
            let aggroR308 = 40.0 / 410
            let leashR308 = 56.0 / 410
            if mons[i].tauntLeft306 > 0 {
                mons[i].aggroHero308 = mons[i].tauntHero306
            }
            if mons[i].aggroHero308 >= 0 {
                let ah = mons[i].aggroHero308
                if ah >= heroes.count
                    || heroes[ah].state304 != "hunt"
                    || (mons[i].tauntLeft306 <= 0
                        && hypot(heroes[ah].x - mons[i].x,
                                 heroes[ah].y - mons[i].y) > leashR308) {
                    mons[i].aggroHero308 = -1
                }
            }
            if mons[i].aggroHero308 < 0 {
                var bestD = aggroR308
                for qi in heroes.indices
                where heroes[qi].state304 == "hunt" {
                    let d = hypot(heroes[qi].x - mons[i].x,
                                  heroes[qi].y - mons[i].y)
                    if d <= bestD {
                        bestD = d
                        mons[i].aggroHero308 = qi
                    }
                }
            }
            var destX308: Double? = nil
            var destY308: Double? = nil
            if mons[i].aggroHero308 >= 0 {
                destX308 = heroes[mons[i].aggroHero308].x
                destY308 = heroes[mons[i].aggroHero308].y
            } else if mons[i].invader308 {
                destX308 = innX304 // 群怪向中心推進;寶箱未搬
                destY308 = innY304
            }
            if let dx308 = destX308, let dy308 = destY308 {
                let dx = dx308 - mons[i].x
                let dy = dy308 - mons[i].y
                let d = hypot(dx, dy)
                let stopD = mons[i].aggroHero308 >= 0 ? 0.07 : 0.05
                if d > stopD {
                    let sp = mons[i].invader308 ? 0.04 : 0.05
                    mons[i].x = min(max(mons[i].x + dx / d * sp * dt,
                                        0.04), 0.96)
                    mons[i].y = min(max(mons[i].y + dy / d * sp * dt,
                                        0.04), 0.96)
                } else if mons[i].aggroHero308 >= 0
                            && mons[i].atkCd308 <= 0 {
                    // 怪自己1秒一下攻擊,唔再靠勇者出招先反擊
                    mons[i].atkCd308 = 1
                    let victim = mons[i].aggroHero308
                    let monAtk = [4, 7, 10, 14][mons[i].tier304]
                        + mons[i].zone308 * 2 // Android:攻+區x2
                    var taken = max(1, monAtk
                                    + Int.random(in: 0...4)
                                    - heroes[victim].effDef306)
                    if mons[i].atkDownLeft306 > 0 {
                        taken = max(1, taken
                            * (100 - mons[i].atkDownPct306) / 100)
                    }
                    if heroes[victim].holyLeft306 > 0 {
                        taken = max(1, taken
                            * (100 - heroes[victim].holyReduce306) / 100)
                    }
                    if heroes[victim].undyingLeft306 > 0 {
                        taken = max(1, taken
                            * (100 - heroes[victim].undyingReduce306) / 100)
                    }
                    heroes[victim].hp = max(1, heroes[victim].hp
                                            - Double(taken))
                }
            } else {
                // 野怪喺自己區遊蕩,唔入村唔出區
                mons[i].wander += Double.random(in: -0.25...0.25)
                let r = Self.zoneRect308[mons[i].zone308]
                mons[i].x = min(max(mons[i].x
                    + cos(mons[i].wander) * 0.02 * dt, r.0), r.2)
                mons[i].y = min(max(mons[i].y
                    + sin(mons[i].wander) * 0.02 * dt, r.1), r.3)
            }
        }
        // 不滅聖盾光環:半徑50內自動上減傷,出範圍即冇,跟Android
        for hi in heroes.indices {
            heroes[hi].holyLeft306 = max(0, heroes[hi].holyLeft306 - dt)
            heroes[hi].blessingLeft306 = max(0, heroes[hi].blessingLeft306 - dt)
            heroes[hi].galeLeft306 = max(0, heroes[hi].galeLeft306 - dt)
            heroes[hi].undyingAuraLeft306 = max(0, heroes[hi].undyingAuraLeft306 - dt)
            heroes[hi].swiftLeft309 = max(0, heroes[hi].swiftLeft309 - dt)
            heroes[hi].swiftCd309 = max(0, heroes[hi].swiftCd309 - dt)
            heroes[hi].inspireLeft309 = max(0, heroes[hi].inspireLeft309 - dt)
            heroes[hi].beastLeft309 = max(0, heroes[hi].beastLeft309 - dt)
            heroes[hi].monkAtkLeft309 = max(0, heroes[hi].monkAtkLeft309 - dt)
            heroes[hi].monkStacksLeft309 = max(0, heroes[hi].monkStacksLeft309 - dt)
            if heroes[hi].monkStacksLeft309 <= 0 {
                heroes[hi].monkStacks309 = 0
            }
            heroes[hi].bondLeft309 = max(0, heroes[hi].bondLeft309 - dt)
            // 疾影自動啟動,跟Android maybeSwift
            if heroes[hi].job305 == 5
                && heroes[hi].skillLvs305[2] > 0
                && heroes[hi].state304 == "hunt"
                && heroes[hi].swiftCd309 <= 0 {
                let lv = heroes[hi].skillLvs305[2]
                heroes[hi].swiftLeft309 = Double(20 + 10 * lv)
                heroes[hi].swiftCd309 = Double(120 - 10 * lv)
                showSkill312(hi: hi, name: "疾影",
                             tx: heroes[hi].x, ty: heroes[hi].y)
                lastLog304 = "💨 勇者\(hi + 1) 用「疾影」，移速+\(25 + 5 * lv)%，普攻\(30 + 10 * lv)%機率附加影攻擊\(90 + 10 * lv)%攻擊力，維持\(20 + 10 * lv)秒！"
            }
            var bestReduce = 0
            for ki in heroes.indices
            where heroes[ki].job305 == 1
                && heroes[ki].undyingAuraLeft306 > 0
                && heroes[ki].skillLvs305[3] > 0
                && hypot(heroes[hi].x - heroes[ki].x,
                         heroes[hi].y - heroes[ki].y) <= 50.0 / 410 {
                bestReduce = max(bestReduce,
                                 5 + 5 * heroes[ki].skillLvs305[3])
            }
            heroes[hi].undyingReduce306 = bestReduce
            for mi in minions309.indices
            where minions309[mi].owner309 == hi {
                minions309[mi].undyingReduce309 = bestReduce
            }
            heroes[hi].undyingLeft306 = bestReduce > 0 ? 1 : 0
        }
        // 浮字上升消失
        for i in floats305.indices {
            floats305[i].ttl -= dt
            floats305[i].y -= 0.03 * dt
        }
        floats305.removeAll { $0.ttl <= 0 }
        for i in fx312.indices { fx312[i].ttl -= dt }
        fx312.removeAll { $0.ttl <= 0 }
        for hi in heroes.indices {
            heroes[hi].skillNameLeft312 = max(
                0, heroes[hi].skillNameLeft312 - dt)
        }
        // 出血DoT:每秒30%攻擊力,逐秒擲暴擊,跟Android
        for monId in mons.map({ $0.id }) {
            guard let mi = mons.firstIndex(where: { $0.id == monId }),
                  mons[mi].bleedLeft305 > 0 else { continue }
            mons[mi].bleedLeft305 -= dt
            mons[mi].bleedTick305 -= dt
            if mons[mi].bleedTick305 <= 0 {
                mons[mi].bleedTick305 += 1
                let crit = critRoll305()
                let dmg = mons[mi].bleedDps305 * (crit ? 2 : 1)
                let src = mons[mi].bleedSrc305
                addFloat305(x: mons[mi].x, y: mons[mi].y - 0.06,
                            text: "🩸\(dmg)", crit: crit)
                spawnFx312(kind: 6, x: mons[mi].x, y: mons[mi].y,
                           tx: mons[mi].x, ty: mons[mi].y,
                           ttl: 0.7, color: 5, symbol: "🩸",
                           owner: src)
                if src >= 0 && src < heroes.count {
                    _ = damageMon305(hi: src, monId: monId, dmg: dmg)
                }
            }
        }
        var claimed308: [Int: Int] = [:] // 每隻怪鎖定人數
        for hi in heroes.indices {
            heroes[hi].atkCd = max(0, heroes[hi].atkCd - dt)
            for slot in 0..<4 {
                heroes[hi].skillCds305[slot] = max(
                    0, heroes[hi].skillCds305[slot] - dt)
            }
            heroes[hi].buffLeft305 = max(0, heroes[hi].buffLeft305 - dt)
            if heroes[hi].state304 == "adv310" {
                heroes[hi].moving289 = false
                continue // 冒險團出發後離村無敵,唔打怪唔俾打
            }
            // 旅館休息:每秒回20%血+0.5精力,滿晒先出;藥水自己買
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
                    // Android shopVisit:藥水少過5支自己買補到10,
                    // 150DaY幣/支入村長袋,唔夠錢唔買唔扣負數
                    if heroes[hi].potions < 5 {
                        var bought307 = 0
                        while heroes[hi].potions < 10
                                && heroes[hi].gold307 >= 150 {
                            heroes[hi].gold307 -= 150
                            coins304 = min(999_999_999, coins304 + 150)
                            heroes[hi].potions += 1
                            bought307 += 1
                        }
                        if bought307 > 0 {
                            lastLog304 = "🧪 勇者\(hi + 1) 自己買咗\(bought307)支藥水（\(bought307 * 150)DaY幣入村長袋，現有\(heroes[hi].potions)支）"
                        }
                    }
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
            // 指定區/自由平衡跟Android:指定只打指定區唔限人數;
            // 自由每區上限10,入區最少5分鐘,人數差2先轉最少人區
            if heroes[hi].assignedZone312 >= 0 {
                heroes[hi].zone308 = heroes[hi].assignedZone312
                heroes[hi].zoneTarget312 = heroes[hi].assignedZone312
            } else {
                let now312 = Date().timeIntervalSince1970
                if heroes[hi].zoneTarget312 < 0 {
                    heroes[hi].zoneTarget312 = heroes[hi].zone308
                    heroes[hi].zoneSince312 = now312
                }
                if now312 - heroes[hi].zoneSince312 >= 300 {
                    var least312 = heroes[hi].zoneTarget312
                    var leastCount312 = Int.max
                    for z in 0..<4 {
                        let c = freeZoneCount312(
                            z, exceptId: heroes[hi].id)
                        if c < 10 && c < leastCount312 {
                            leastCount312 = c
                            least312 = z
                        }
                    }
                    let curCount312 = freeZoneCount312(
                        heroes[hi].zoneTarget312,
                        exceptId: heroes[hi].id) + 1
                    if least312 != heroes[hi].zoneTarget312
                        && curCount312 - leastCount312 >= 2 {
                        heroes[hi].zoneTarget312 = least312
                    }
                    heroes[hi].zoneSince312 = now312
                }
                heroes[hi].zone308 = heroes[hi].zoneTarget312
            }
            // 優先:怪獸群>自己區野怪;普通怪最多3人鎖定,
            // 距離+每多1人罰40/410分散,跟Android huntNext
            let boss309 = mons.filter {
                $0.bossKind309 >= 0 && $0.bossReady309
                    && !$0.bossLeaving309
            }
            let invaders308 = mons.filter { $0.invader308 }
            let pool308 = !boss309.isEmpty ? boss309
                : !invaders308.isEmpty ? invaders308
                : mons.filter {
                    $0.zone308 == heroes[hi].zone308
                        && !heroes[hi].blacklist308.contains($0.id)
                }
            let fallback308 = !boss309.isEmpty ? boss309
                : !invaders308.isEmpty ? invaders308
                : mons.filter { $0.zone308 == heroes[hi].zone308 }
            func pick308(_ pool: [Mon286],
                         _ cap3: Bool) -> Mon286? {
                pool.filter {
                    !cap3 || $0.invader308
                        || $0.bossKind309 >= 0
                        || (claimed308[$0.id] ?? 0) < 3
                }.min {
                    hypot($0.x - heroes[hi].x, $0.y - heroes[hi].y)
                        + Double(claimed308[$0.id] ?? 0) * (40.0 / 410)
                    < hypot($1.x - heroes[hi].x, $1.y - heroes[hi].y)
                        + Double(claimed308[$1.id] ?? 0) * (40.0 / 410)
                }
            }
            guard let target = pick308(pool308, true)
                    ?? pick308(fallback308, false) else {
                // 自己區冇怪就行返區中心等刷新,唔跨區打普通怪
                let r312 = Self.zoneRect308[heroes[hi].zone308]
                _ = moveToward304(
                    hi, tx: (r312.0 + r312.2) / 2,
                    ty: (r312.1 + r312.3) / 2, dt: dt)
                continue
            }
            claimed308[target.id] = (claimed308[target.id] ?? 0) + 1
            // 追5秒打唔到放棄轉怪(怪群豁免),跟Android黑名單
            if heroes[hi].chaseId308 == target.id {
                heroes[hi].chaseTime308 += dt
            } else {
                heroes[hi].chaseId308 = target.id
                heroes[hi].chaseTime308 = 0
            }
            let dist = hypot(target.x - heroes[hi].x,
                             target.y - heroes[hi].y)
            if dist > 0.08 {
                if !target.invader308
                    && target.bossKind309 < 0
                    && heroes[hi].chaseTime308 > 5 {
                    heroes[hi].blacklist308.insert(target.id)
                    heroes[hi].chaseId308 = -1
                    heroes[hi].chaseTime308 = 0
                    heroes[hi].moving289 = false
                    continue
                }
                _ = moveToward304(hi, tx: target.x, ty: target.y, dt: dt)
            } else {
                heroes[hi].chaseTime308 = 0
                if let mi = mons.firstIndex(where: { $0.id == target.id }) {
                    mons[mi].aggroHero308 = hi // 打緊就鎖返佢
                }
                heroes[hi].moving289 = false
                if heroes[hi].atkCd <= 0 {
                    var atkSpd309 = heroes[hi].galeLeft306 > 0
                        ? 1 + Double(heroes[hi].galeAtkPct306) / 100
                        : 1.0
                    if heroes[hi].job305 == 10
                        && heroes[hi].skillLvs305[2] > 0 {
                        atkSpd309 *= 1 + Double(
                            20 + 10 * heroes[hi].skillLvs305[2]) / 100
                    }
                    heroes[hi].atkCd = 1.0 / atkSpd309
                    // 每攻擊3下扣1精力
                    heroes[hi].atkCount304 += 1
                    if heroes[hi].atkCount304 >= 3 {
                        heroes[hi].atkCount304 = 0
                        heroes[hi].energy = max(0, heroes[hi].energy - 1)
                    }
                    // 技能獨立CD,出到招嗰下唔出普攻;普攻唔消耗奧義
                    let casted305 = castSkill305(hi: hi,
                                                 targetId: target.id)
                    if !casted305 {
                        let crit = critRoll305(hi)
                        var dmg = max(1, heroes[hi].effAtk305
                                      + Int.random(in: -2...3))
                        if crit { dmg *= 2 }
                        // 連射被動:普攻觸發額外傷害,獨立擲暴
                        if heroes[hi].job305 == 2
                            && heroes[hi].skillLvs305[0] > 0
                            && Int.random(in: 0..<100)
                                < 30 + 10 * heroes[hi].skillLvs305[0] {
                            let lvM = heroes[hi].skillLvs305[0]
                            var extra = max(1, heroes[hi].effAtk305
                                            * (115 + 5 * lvM) / 100)
                            let mCrit = critRoll305()
                            if mCrit { extra *= 2 }
                            dmg += extra
                            lastLog304 = "🏹 勇者\(hi + 1) 普攻觸發「連射」"
                                + "\(mCrit ? "（暴擊）" : "")，額外造成 \(extra) 傷害！"
                            showSkill312(hi: hi, name: "連射",
                                         tx: target.x, ty: target.y)
                            addFloat305(x: target.x, y: target.y - 0.10,
                                        text: "連射 \(extra)", crit: mCrit)
                        }
                        // 疾影影攻擊,跟Android
                        if heroes[hi].job305 == 5
                            && heroes[hi].swiftLeft309 > 0
                            && heroes[hi].skillLvs305[2] > 0
                            && Int.random(in: 0..<100) < min(
                                100, 30 + 10
                                    * heroes[hi].skillLvs305[2]) {
                            let lvS = heroes[hi].skillLvs305[2]
                            var shadow = heroes[hi].effAtk305
                                * (90 + 10 * lvS) / 100
                            let sCrit = critRoll305(hi)
                            if sCrit { shadow *= 2 }
                            dmg += shadow
                            lastLog304 = "🌑 勇者\(hi + 1)「疾影影攻擊\(sCrit ? "（暴擊）" : "")」，造成 \(shadow) 傷害！"
                            showSkill312(hi: hi,
                                         name: "疾影影攻擊",
                                         tx: target.x, ty: target.y)
                            addFloat305(x: target.x,
                                        y: target.y - 0.10,
                                        text: "🌑\(shadow)",
                                        crit: sCrit)
                        }
                        addFloat305(x: target.x, y: target.y - 0.06,
                                    text: "\(dmg)", crit: crit)
                        _ = damageMon305(hi: hi, monId: target.id,
                                         dmg: dmg)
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
    // ===== v310 公會聯網(跟Android guilds260/guild_members260/guild_chat263) =====
    private var myGuild310: GuildDoc310? {
        guilds310.first { $0.id == guildId310 }
    }
    private var myMembers310: [GuildDoc310] {
        guildMembersAll310.filter { $0.s("guildId") == guildId310 }
    }
    private var myMember310: GuildDoc310? {
        myMembers310.first {
            $0.s("memberId") == GuildService310.memberId()
        }
    }
    private func guildCap310(_ lv: Int64) -> Int {
        20 + Int((max(1, lv) - 1) / 3)
    }
    private func guildName310() -> String {
        if !guildMyName310.isEmpty { return guildMyName310 }
        return "村長" + String(GuildService310.memberId().prefix(4))
    }
    private func loadGuild310() {
        if guildBusy310 { return }
        guildBusy310 = true
        Task {
            let r = await GuildService310.loadAll()
            guildBusy310 = false
            guildOnline310 = r.ok
            if r.ok {
                guilds310 = r.guilds
                guildMembersAll310 = r.members
                guildChat310 = r.chat
                if !guildId310.isEmpty && myGuild310 == nil {
                    guildId310 = ""
                }
                if let me = myMember310 {
                    guildContrib310 = Int(me.i("contrib"))
                }
                guildMsg310 = guildId310.isEmpty
                    ? "揀個公會加入，或者創建自己嘅公會"
                    : "已連線，公會資料更新咗"
                checkGuildBossSettle310()
                save304()
            } else {
                guildMsg310 = "⚠️ " + r.err + "，公會功能暫時用唔到，冇扣任何嘢"
            }
        }
    }
    private func persistGuild310(guild: GuildDoc310,
                                 contribDelta: Int = 0,
                                 damage: Int64? = nil,
                                 onOk: @escaping () -> Void) {
        var me = myMember310 ?? GuildDoc310(
            id: guild.id + "_" + GuildService310.memberId(),
            f: ["guildId": .s(guild.id),
                "memberId": .s(GuildService310.memberId()),
                "name": .s(guildName310()),
                "contrib": .i(Int64(guildContrib310)),
                "damage": .i(0)])
        me.f["name"] = .s(guildName310())
        me.f["contrib"] = .i(Int64(guildContrib310 + contribDelta))
        if let damage {
            me.f["damage"] = .i(max(me.i("damage"), damage))
        }
        guildBusy310 = true
        Task {
            let ok = await GuildService310.persist(guild: guild, me: me)
            guildBusy310 = false
            if ok {
                guildContrib310 += contribDelta
                onOk()
                save304()
                loadGuild310()
            } else {
                guildMsg310 = "⚠️ 儲存失敗，冇扣資源，請再試"
            }
        }
    }
    private func createGuild310() {
        let gn = GuildService310.cleanName(guildCreateName310)
        guard !gn.isEmpty else { guildMsg310 = "先打公會名"; return }
        guard coins304 >= 100000 else {
            guildMsg310 = "DaY幣唔夠，要100,000，而家\(coins304)，冇扣錢"
            return
        }
        let gid = "g" + GuildService310.memberId() + "-"
            + String(Int(Date().timeIntervalSince1970))
        let g = GuildDoc310(id: gid, f: [
            "name": .s(gn), "leader": .s(GuildService310.memberId()),
            "level": .i(1), "exp": .i(0), "coins": .i(0), "mats": .i(0),
            "bossHp": .i(0), "bossMax": .i(0), "bossRound": .i(0)])
        guildId310 = gid
        persistGuild310(guild: g) {
            coins304 -= 100000
            guildMsg310 = "🏰 創建咗公會「\(gn)」，用咗100,000 DaY幣"
            lastLog304 = guildMsg310
        }
    }
    private func joinGuild310(_ g: GuildDoc310) {
        let cnt = guildMembersAll310.filter {
            $0.s("guildId") == g.id
        }.count
        guard cnt < guildCap310(g.i("level")) else {
            guildMsg310 = "公會已滿，升等先加位"
            return
        }
        guildId310 = g.id
        persistGuild310(guild: g) {
            guildMsg310 = "🏰 加入咗公會「\(g.s("name"))」"
            lastLog304 = guildMsg310
        }
    }
    private func leaveGuild310() {
        guard var g = myGuild310 else { return }
        if g.s("leader") == GuildService310.memberId() {
            guildMsg310 = "會長唔可以就咁退出（Android未有解散/轉讓，唔扮有）"
            return
        }
        // Android退出:自己成員行guildId清走
        var me = myMember310
        me?.f["guildId"] = .s("")
        guildBusy310 = true
        Task {
            let ok = await GuildService310.persist(guild: g, me: me)
            guildBusy310 = false
            if ok {
                guildId310 = ""
                guildMsg310 = "已退出公會，個人貢獻保留"
                save304()
                loadGuild310()
            } else {
                guildMsg310 = "⚠️ 退出儲存失敗，仲喺公會入面"
            }
        }
        _ = g
    }
    private func donate310(cat: Int, idx: Int) {
        guard let g = myGuild310 else { return }
        let coinAmts = [1000, 10000, 100000, 1000000, 10000000]
        let coinPts = [1, 10, 100, 1000, 10000]
        let matIdx = [0, 2, 3, 4, 5]
        let matQty = [100, 100, 50, 50, 20]
        let matPts = [20, 20, 30, 40, 50]
        let gemAmts = [1, 5, 10, 30, 100]
        if cat == 0 {
            guard coins304 >= coinAmts[idx] else {
                guildMsg310 = "DaY幣唔夠，要\(coinAmts[idx])，冇扣"
                return
            }
            persistGuild310(guild: g, contribDelta: coinPts[idx]) {
                coins304 -= coinAmts[idx]
                guildMsg310 = "🏰 捐咗\(coinAmts[idx])DaY幣，個人貢獻+\(coinPts[idx])"
            }
        } else if cat == 1 {
            let mi = matIdx[idx]
            guard mats304[mi] >= matQty[idx] else {
                guildMsg310 = "\(Self.dropNames304[mi])唔夠，要\(matQty[idx])，你有\(mats304[mi])，冇扣"
                return
            }
            persistGuild310(guild: g, contribDelta: matPts[idx]) {
                mats304[mi] -= matQty[idx]
                guildMsg310 = "🏰 捐咗\(Self.dropNames304[mi])x\(matQty[idx])，個人貢獻+\(matPts[idx])"
            }
        } else {
            guard gems309 >= gemAmts[idx] else {
                guildMsg310 = "鑽石唔夠，要\(gemAmts[idx])，你有\(gems309)，冇扣"
                return
            }
            persistGuild310(guild: g,
                            contribDelta: gemAmts[idx] * 100) {
                gems309 -= gemAmts[idx]
                guildMsg310 = "🏰 捐咗\(gemAmts[idx])鑽石，個人貢獻+\(gemAmts[idx] * 100)（1鑽=100貢獻）"
            }
        }
    }
    private func sendChat310() {
        let text = guildChatInput310.trimmingCharacters(
            in: .whitespacesAndNewlines)
        guard !text.isEmpty, !guildId310.isEmpty else { return }
        guildChatInput310 = ""
        Task {
            let ok = await GuildService310.postChat(
                guildId: guildId310, name: guildName310(), text: text)
            guildMsg310 = ok ? "" : "⚠️ 訊息送唔出，請再試"
            if ok { loadGuild310() }
        }
    }
    // 任務:guildQuest310=[日key,今日完成,boardBucket,接咗type,星,baseline,刷新次數,Boss擊殺數]
    private func questBoard310() -> [(type: Int, star: Int)] {
        let bucket = Int(Date().timeIntervalSince1970) / 10800
            + guildQuest310[6] * 10007
        return (1...5).map { star in
            (type: abs(bucket * 7 + star * 13) % 6, star: star)
        }
    }
    private func questTarget310(type: Int, star: Int) -> Int {
        let table = [[20, 50, 100, 200, 400], [1, 1, 2, 3, 5],
                     [1, 1, 2, 3, 5], [1, 2, 3, 5, 8],
                     [50, 100, 200, 400, 800], [1, 2, 3, 5, 10]]
        return table[type][star - 1]
    }
    private func questName310(type: Int, star: Int) -> String {
        let t = questTarget310(type: type, star: star)
        switch type {
        case 0: return "討伐野怪\(t)隻"
        case 1: return "擊殺首領\(t)次"
        case 2: return "交付裝備\(t)件（倉庫武器/防具）"
        case 3: return "交付洗煉券\(t)張"
        case 4: return "交付材料\(t)份（藥草）"
        default: return "交付狂獸證明書\(t)張"
        }
    }
    private func questReward310(star: Int) -> Int {
        [100, 200, 400, 700, 1200][star - 1]
    }
    private func questProgress310() -> Int {
        let type = guildQuest310[3]
        if type == 0 { return kills286 - guildQuest310[5] }
        if type == 1 { return guildQuest310[7] - guildQuest310[5] }
        return 0
    }
    private func acceptQuest310(type: Int, star: Int) {
        let today = Int(Date().timeIntervalSince1970) / 86400
        if guildQuest310[0] != today {
            guildQuest310[0] = today
            guildQuest310[1] = 0
        }
        guard guildQuest310[1] < 5 else {
            guildMsg310 = "今日公會任務已完成5次，聽日再嚟"
            return
        }
        guildQuest310[3] = type
        guildQuest310[4] = star
        guildQuest310[5] = type == 0 ? kills286
            : type == 1 ? guildQuest310[7] : 0
        guildQuest310[6] += 1 // 接咗即刻刷新嗰格(成板重抽同星新任務)
        guildMsg310 = "❗ 接咗\(star)星任務：\(questName310(type: type, star: star))"
        save304()
    }
    private func completeQuest310() {
        guard let g = myGuild310, guildQuest310[3] >= 0 else { return }
        let type = guildQuest310[3]
        let star = guildQuest310[4]
        let target = questTarget310(type: type, star: star)
        var deduct: () -> Void = {}
        if type == 0 || type == 1 {
            guard questProgress310() >= target else {
                guildMsg310 = "任務未完成：\(questProgress310())/\(target)"
                return
            }
        } else if type == 2 {
            let have = weaponStock307.reduce(0, +)
                + armorStock307.reduce(0, +)
            guard have >= target else {
                guildMsg310 = "倉庫裝備唔夠，要\(target)件，你有\(have)件，冇扣"
                return
            }
            deduct = {
                var left = target
                for i in weaponStock307.indices where left > 0 {
                    let take = min(left, weaponStock307[i])
                    weaponStock307[i] -= take
                    left -= take
                }
                for i in armorStock307.indices where left > 0 {
                    let take = min(left, armorStock307[i])
                    armorStock307[i] -= take
                    left -= take
                }
            }
        } else if type == 3 {
            let have = guildItems310[0] + guildItems310[1]
            guard have >= target else {
                guildMsg310 = "洗煉券唔夠，要\(target)張，你有\(have)張，冇扣"
                return
            }
            deduct = {
                var left = target
                let take0 = min(left, guildItems310[0])
                guildItems310[0] -= take0
                left -= take0
                guildItems310[1] -= left
            }
        } else if type == 4 {
            guard mats304[0] >= target else {
                guildMsg310 = "藥草唔夠，要\(target)，你有\(mats304[0])，冇扣"
                return
            }
            deduct = { mats304[0] -= target }
        } else {
            guard cert309 >= target else {
                guildMsg310 = "狂獸證明書唔夠，要\(target)張，你有\(cert309)張，冇扣"
                return
            }
            deduct = { cert309 -= target }
        }
        let reward = questReward310(star: star)
        persistGuild310(guild: g, contribDelta: reward) {
            deduct()
            guildQuest310[1] += 1
            guildQuest310[3] = -1
            guildMsg310 = "🎉 任務完成，貢獻+\(reward)（今日\(guildQuest310[1])/5）"
        }
    }
    private func refreshQuestBoard310() {
        guard gems309 >= 1 else {
            guildMsg310 = "鑽石唔夠，即時刷新要1鑽，冇扣"
            return
        }
        gems309 -= 1
        guildQuest310[6] += 1
        guildMsg310 = "❗ 任務板已刷新（-1鑽），接咗嘅任務唔受影響"
        save304()
    }
    // 商店6格跟Android:名/貢獻價/數量
    private static let guildShop310: [(String, Int, Int, String)] = [
        ("一般洗煉券", 200, 1, "📜"), ("強力洗煉券", 500, 1, "📜"),
        ("武器碎片", 300, 5, "🗡️"), ("防具碎片", 300, 5, "🛡️"),
        ("野獸尖爪", 400, 5, "🐾"), ("狂獸利牙", 600, 5, "🦷")]
    private func buyGuildShop310(idx: Int, qty: Int) {
        guard let g = myGuild310 else { return }
        let item = Self.guildShop310[idx]
        let cost = item.1 * qty
        guard guildContrib310 >= cost else {
            guildMsg310 = "貢獻唔夠，要\(cost)，你有\(guildContrib310)，差\(cost - guildContrib310)，冇扣"
            return
        }
        persistGuild310(guild: g, contribDelta: -cost) {
            guildItems310[idx] += item.2 * qty
            guildMsg310 = "🛒 用\(cost)貢獻換咗「\(item.0)」x\(item.2 * qty)"
        }
    }
    // 公會Boss:5分鐘無限血,只計最高傷害一場,22:00結算
    private func guildBossCycle310(_ t: Date) -> (key: Double, settle: Date) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
        var c = cal.dateComponents([.year, .month, .day], from: t)
        c.hour = 22
        c.minute = 0
        var settle = cal.date(from: c) ?? t
        if t > settle {
            settle = cal.date(byAdding: .day, value: 1, to: settle) ?? settle
        }
        let dc = cal.dateComponents([.year, .month, .day], from: settle)
        let key = Double((dc.year ?? 0) * 10000 + (dc.month ?? 0) * 100
            + (dc.day ?? 0))
        return (key, settle)
    }
    private func openGuildBoss310() {
        guard let g = myGuild310 else { return }
        guard activeBoss309() == nil else {
            guildMsg310 = "已經有Boss進行中，完咗先再開"
            return
        }
        guildBossDmg310 = [:]
        guildBossOpenAt310 = Date().timeIntervalSince1970
        var boss = Mon286(id: nextMonId286, x: 0.30, y: 0.30,
                          hp: 2000000000, maxHp: 2000000000,
                          wander: 0, tier304: 3)
        nextMonId286 += 1
        boss.bossKind309 = 2
        boss.bossAtk309 = 225 * Int(max(1, g.i("level")))
        boss.bossLeft309 = 300
        boss.bossReady309 = true
        boss.spawnX309 = 0.30
        boss.spawnY309 = 0.30
        mons.append(boss)
        guildMsg310 = "👹 開公會Boss暗影魔王，血量不詳限時5分鐘鬥輸出！只計最大傷害嗰場，22:00結算扣參戰勇者總等級x0.5貢獻"
        lastLog304 = guildMsg310
        Task {
            _ = await GuildService310.postChat(
                guildId: g.id, name: guildName310(),
                text: "[開Boss291] \(GuildService310.memberId()) \(Int(guildBossOpenAt310 * 1000))")
        }
        save304()
    }
    private func settleGuildBossFight310() {
        let total = guildBossDmg310.values.reduce(0, +)
        let lvSum = guildBossDmg310.filter { $0.value > 0 }
            .keys.reduce(0) { sum, hid in
                sum + (heroes.first { $0.id == hid }?.lv ?? 0)
            }
        let cycle = guildBossCycle310(Date()).key
        if guildBossDaily310[0] != cycle {
            guildBossDaily310 = [cycle, 0, 0, 0, 0,
                                 guildBossDaily310[5], 0, 0]
        }
        guildBossDaily310[2] += 1
        if Double(total) >= guildBossDaily310[1] {
            guildBossDaily310[1] = Double(total)
            guildBossDaily310[3] = Double(lvSum)
        }
        guildBossDaily310[4] = 1
        guildMsg310 = "👹 今場輸出\(total)，今日開咗\(Int(guildBossDaily310[2]))場，只計最大傷害嗰場：輸出\(Int(guildBossDaily310[1]))，22:00結算"
        lastLog304 = guildMsg310
        if let g = myGuild310 {
            Task {
                _ = await GuildService310.postChat(
                    guildId: g.id, name: guildName310(),
                    text: "[Boss輸出294] \(Int(cycle)) \(Int(guildBossOpenAt310 * 1000)) \(total) \(GuildService310.memberId())")
            }
            persistGuild310(guild: g, damage: Int64(total)) {}
        }
        save304()
    }
    private func checkGuildBossSettle310() {
        let cycle = guildBossDaily310[0]
        guard cycle > 0, guildBossDaily310[5] != cycle,
              let g = myGuild310 else { return }
        let settleKey = guildBossCycle310(Date()).key
        guard cycle < settleKey
            || (cycle == settleKey
                && Date() >= guildBossCycle310(Date()).settle)
        else { return }
        // 全公會總輸出:每人最大一場相加(讀聊天廣播,跟Android)
        var best: [String: Int] = [:]
        var guildDone = false
        for m in guildChat310 where m.s("guildId") == g.id {
            let pp = m.s("text").split(separator: " ").map(String.init)
            if pp.count >= 4
                && (pp[0] == "[Boss輸出294]" || pp[0] == "[Boss輸出292]")
                && Double(pp[1]) == cycle {
                let dmg = Int(pp[3]) ?? 0
                best[m.s("memberId")] = max(best[m.s("memberId")] ?? 0, dmg)
            }
            if pp.count >= 2 && pp[0] == "[結算292]"
                && Double(pp[1]) == cycle {
                guildDone = true
            }
        }
        var total = best.values.reduce(0, +)
        let my = Int(guildBossDaily310[1])
        if total < my { total = my }
        let th = [50000000, 65000000, 80000000, 100000000,
                  150000000, 200000000]
        let expT = [100, 300, 600, 1200, 2500, 5000]
        var tier = 0
        for i in 0..<6 where total >= th[i] { tier = i + 1 }
        guildBossDaily310[5] = cycle
        var gg = g
        if !guildDone && tier >= 1 {
            var exp = gg.i("exp") + Int64(expT[tier - 1])
            var lv = max(1, gg.i("level"))
            while exp >= lv * 1000 { exp -= lv * 1000; lv += 1 }
            gg.f["exp"] = .i(exp)
            gg.f["level"] = .i(lv)
            if tier == 2 { gg.f["mats"] = .i(gg.i("mats") + 200) }
            if tier == 3 { gg.f["mats"] = .i(gg.i("mats") + 500) }
        }
        gg.f["bossHp"] = .i(0)
        let personal = min(2000, my / 50000)
        let owe = guildBossDaily310[4] > 0
            ? Int((guildBossDaily310[3] * 0.5).rounded()) : 0
        let bal = guildContrib310 + personal
        let deduct = min(bal, owe)
        let waived = owe - deduct
        let attempts = Int(guildBossDaily310[2])
        let lvSum = Int(guildBossDaily310[3])
        persistGuild310(guild: gg,
                        contribDelta: personal - deduct) {
            if my > 0 {
                if tier == 4 { gems309 += 20 }
                if tier == 5 { gems309 += 50; mats304[5] += 10 }
                if tier == 6 { gems309 += 120; mats304[5] += 20 }
            }
            guildMsg310 = "👹 公會Boss結算：今日開咗\(attempts)場，只計最大傷害嗰場：輸出\(my)\n全公會總輸出：\(total)\n達第\(tier)階\n個人貢獻+\(personal)\n開Boss扣貢獻-\(deduct)（參戰勇者總等級\(lvSum)x0.5，應扣\(owe)）"
                + (waived > 0 ? "\n唔夠扣免除\(waived)" : "")
            lastLog304 = "👹 公會Boss 22:00結算完成"
            guildBossDaily310[0] = 0
            guildBossDaily310[1] = 0
            guildBossDaily310[2] = 0
            guildBossDaily310[3] = 0
            guildBossDaily310[4] = 0
            if !guildDone {
                Task {
                    _ = await GuildService310.postChat(
                        guildId: g.id, name: guildName310(),
                        text: "[結算292] \(Int(cycle)) \(tier) \(total)")
                }
            }
        }
        save304()
    }
    // 冒險團:4勇者,出發後無敵(離開村莊),獎勵每勇者一份用戶確數
    private func advReward310(hours: Int) -> (Int, Int, String) {
        switch hours {
        case 1: return (20000, 50, "")
        case 2: return (50000, 110, "")
        case 4: return (110000, 200, "+隨機3枝增益藥水")
        case 6: return (170000, 350, "+洗煉券1-3張")
        default: return (400000, 750, "+鑽石小包")
        }
    }
    private func restoreAdv310() {
        let raw = UserDefaults.standard.string(
            forKey: "guild_adv_heroes310") ?? ""
        if guildAdv310[0] > 0 && !raw.isEmpty {
            let ids = Set(raw.split(separator: ",")
                .compactMap { Int($0) })
            for i in heroes.indices where ids.contains(heroes[i].id) {
                heroes[i].state304 = "adv310"
            }
        }
    }
    private func departAdv310() {
        guard myGuild310 != nil else { return }
        guard guildAdv310[0] == 0 else {
            guildMsg310 = "已經有冒險團出發咗，返嚟領獎先再出發"
            return
        }
        guard advSel310.count == 4 else {
            guildMsg310 = "冒險團要啱啱4隻勇者，而家揀咗\(advSel310.count)隻"
            return
        }
        let sel = heroes.filter { advSel310.contains($0.id) }
        let cnt1 = sel.filter { $0.rebirth311 >= 1 }.count
        let cnt3 = sel.filter {
            $0.rebirth311 >= 3 && $0.lv >= 99
        }.count
        if advHours310 == 4 && cnt1 < 3 {
            guildMsg310 = "⚠️ 4小時最少3隻1轉勇者，而家揀咗\(cnt1)隻1轉，唔扣任何嘢"
            return
        }
        if advHours310 == 6 && cnt3 < 1 {
            guildMsg310 = "⚠️ 6小時最少1隻3轉99級勇者，而家揀咗\(cnt3)隻，唔扣任何嘢"
            return
        }
        if advHours310 == 12 && cnt3 < 2 {
            guildMsg310 = "⚠️ 12小時最少2隻3轉99級勇者，而家揀咗\(cnt3)隻，唔扣任何嘢"
            return
        }
        let ids = Array(advSel310)
        for i in heroes.indices where advSel310.contains(heroes[i].id) {
            heroes[i].state304 = "adv310"
            let mid = mons.firstIndex {
                $0.aggroHero308 == i
            }
            if let mid { mons[mid].aggroHero308 = -1 }
        }
        let now = Date().timeIntervalSince1970
        guildAdv310 = [now + Double(advHours310 * 3600),
                       Double(advHours310), 4, 0, now,
                       Double(advHours310), 0, 0]
        UserDefaults.standard.set(
            ids.map(String.init).joined(separator: ","),
            forKey: "guild_adv_heroes310")
        let r = advReward310(hours: advHours310)
        guildMsg310 = "⚔️ 冒險團4隻勇者出發\(advHours310)小時，出發後無敵唔俾打，獎勵每勇者DaY幣\(r.0)+貢獻\(r.1)\(r.2)，合共x4"
        lastLog304 = guildMsg310
        advSel310 = []
        save304()
    }
    private func claimAdv310() {
        guard let g = myGuild310, guildAdv310[0] > 0 else { return }
        guard Date().timeIntervalSince1970 >= guildAdv310[0] else {
            let left = Int(guildAdv310[0]
                - Date().timeIntervalSince1970)
            guildMsg310 = "冒險團未返，仲有\(left / 3600)小時\(left % 3600 / 60)分鐘"
            return
        }
        let hours = Int(guildAdv310[1])
        let count = Int(guildAdv310[2])
        let r = advReward310(hours: hours)
        persistGuild310(guild: g, contribDelta: r.1 * count) {
            coins304 += r.0 * count
            if hours == 4 {
                for _ in 0..<(3 * count) {
                    buffPots310[Int.random(in: 0..<3)] += 1
                }
            }
            if hours == 6 {
                guildItems310[0] += Int.random(in: 1...3) * count
            }
            if hours == 12 { gems309 += 20 * count }
            for i in heroes.indices
            where heroes[i].state304 == "adv310" {
                heroes[i].state304 = "hunt"
            }
            guildAdv310 = [Double](repeating: 0, count: 8)
            UserDefaults.standard.removeObject(
                forKey: "guild_adv_heroes310")
            guildMsg310 = "🎁 冒險團返村，領獎勵DaY幣\(r.0 * count)、貢獻+\(r.1 * count)\(r.2)"
            lastLog304 = guildMsg310
        }
    }
    private var guildPanel310: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🏰 公會").font(.headline)
                Spacer()
                Button("🔄") { loadGuild310() }
                Button("✕") { showGuild310 = false }
            }
            if guildBusy310 { Text("載入中…").font(.caption) }
            if !guildMsg310.isEmpty {
                Text(guildMsg310).font(.caption).foregroundColor(.yellow)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if myGuild310 == nil {
                        guildList310
                    } else {
                        guildHome310
                    }
                }
            }
            .frame(maxHeight: 520)
            HStack {
                Spacer()
                Button("關閉") { showGuild310 = false }
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Color.red.opacity(0.85))
                    .foregroundColor(.white).clipShape(Capsule())
            }
        }
        .padding(16)
        .frame(maxWidth: 360)
        .background(Color.black.opacity(0.8))
        .foregroundColor(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private var guildList310: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("我嘅名：\(guildName310())　貢獻：\(guildContrib310)")
                .font(.caption)
            TextField("改名（村長名）", text: $guildMyName310)
                .textFieldStyle(.roundedBorder)
                .foregroundColor(.black)
            TextField("新公會名", text: $guildCreateName310)
                .textFieldStyle(.roundedBorder)
                .foregroundColor(.black)
            Button("創建公會 100,000 DaY幣") { createGuild310() }
                .font(.caption.bold()).buttonStyle(.bordered)
            Text("現有公會：撳加入").font(.caption.bold())
            if guilds310.isEmpty {
                Text(guildOnline310 ? "暫時冇公會，自己創建一個先。"
                     : "未連線，撳🔄再試").font(.caption)
            }
            ForEach(guilds310) { g in
                let cnt = guildMembersAll310.filter {
                    $0.s("guildId") == g.id
                }.count
                let cap = guildCap310(g.i("level"))
                let flag = GuildService310.flags(
                    chat: guildChat310)[g.id] ?? "🚩"
                HStack {
                    Text(flag)
                    Text("「\(GuildService310.cleanName(g.s("name")))」Lv\(g.i("level")) 成員\(cnt)/\(cap)")
                        .font(.caption)
                    Spacer()
                    Button(cnt >= cap ? "已滿" : "加入") {
                        joinGuild310(g)
                    }
                    .font(.caption.bold()).buttonStyle(.bordered)
                    .disabled(cnt >= cap)
                    .opacity(cnt >= cap ? 0.5 : 1)
                }
            }
        }
    }
    private var guildHome310: some View {
        let g = myGuild310!
        let members = myMembers310.sorted {
            $0.i("contrib") > $1.i("contrib")
        }
        let leader = members.first {
            $0.s("memberId") == g.s("leader")
        }
        let vice = members.first {
            $0.s("memberId") != g.s("leader")
                && GuildService310.role(
                    chat: guildChat310, guild: g,
                    memberId: $0.s("memberId")) == "副會長"
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text("🏰 \(GuildService310.cleanName(g.s("name"))) Lv\(g.i("level"))　成員\(members.count)/\(guildCap310(g.i("level")))")
                .font(.subheadline.bold()).foregroundColor(.yellow)
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading) {
                    Text("公會會長：").font(.caption)
                    Text(leader.map {
                        GuildService310.cleanName($0.s("name"))
                    } ?? "未任命").font(.caption.bold())
                }
                VStack(alignment: .leading) {
                    Text("公會副會長：").font(.caption)
                    Text(vice.map {
                        GuildService310.cleanName($0.s("name"))
                    } ?? "未任命").font(.caption.bold())
                }
            }
            Text("📢 公會公告：\(guildNotice310.isEmpty ? "捐獻加個人貢獻，公會Boss達標升公會經驗。" : guildNotice310)")
                .font(.caption)
            if g.s("leader") == GuildService310.memberId() {
                TextField("改公告（本機保存，未同步）",
                          text: $guildNotice310)
                    .textFieldStyle(.roundedBorder)
                    .foregroundColor(.black)
            }
            Text("我嘅貢獻：\(guildContrib310)　💎\(gems309)　🪙\(coins304)")
                .font(.caption)
            HStack(spacing: 4) {
                ForEach(["成員", "捐獻", "聊天", "任務", "商店",
                         "排行", "Boss", "冒險"], id: \.self) { name in
                    let idx = ["成員", "捐獻", "聊天", "任務", "商店",
                               "排行", "Boss", "冒險"]
                        .firstIndex(of: name) ?? 0
                    Button(name) { guildTab310 = idx }
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(guildTab310 == idx
                            ? Color.purple.opacity(0.85)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                }
            }
            guildTabBody310(g: g, members: members)
            Button("退出公會") { leaveGuild310() }
                .font(.caption).foregroundColor(.red)
        }
    }
    @ViewBuilder
    private func guildTabBody310(g: GuildDoc310,
                                 members: [GuildDoc310]) -> some View {
        switch guildTab310 {
        case 1:
            VStack(alignment: .leading, spacing: 6) {
                Text("💰 公會捐獻：暫時只加個人貢獻，撳掣先扣，儲存失敗冇扣")
                    .font(.caption)
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { c in
                        Button(["DaY幣", "物資", "鑽石"][c]) {
                            guildDonateCat310 = c
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(guildDonateCat310 == c
                            ? Color.orange.opacity(0.9)
                            : Color.gray.opacity(0.5))
                        .foregroundColor(.white).clipShape(Capsule())
                    }
                }
                let labels = guildDonateCat310 == 0
                    ? ["捐1000 貢獻+1", "捐1萬 貢獻+10",
                       "捐10萬 貢獻+100", "捐100萬 貢獻+1000",
                       "捐1000萬 貢獻+10000"]
                    : guildDonateCat310 == 1
                    ? ["捐藥草x100 貢獻+20", "捐木材x100 貢獻+20",
                       "捐獸牙x50 貢獻+30", "捐鐵礦x50 貢獻+40",
                       "捐魔晶x20 貢獻+50"]
                    : ["捐1鑽石 貢獻+100", "捐5鑽石 貢獻+500",
                       "捐10鑽石 貢獻+1000", "捐30鑽石 貢獻+3000",
                       "捐100鑽石 貢獻+10000"]
                ForEach(0..<5, id: \.self) { i in
                    Button(labels[i]) {
                        donate310(cat: guildDonateCat310, idx: i)
                    }
                    .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
        case 2:
            VStack(alignment: .leading, spacing: 6) {
                let msgs = guildChat310.filter {
                    $0.s("guildId") == g.id
                }.reversed()
                ForEach(Array(msgs.enumerated()),
                        id: \.offset) { _, m in
                    if let disp = GuildService310.chatDisplay(
                        m, myName: guildName310()) {
                        if disp.hasPrefix("S:") {
                            Text(String(disp.dropFirst(2)))
                                .font(.caption2)
                                .foregroundColor(.gray)
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("\(GuildService310.cleanName(m.s("name")))：\(disp)")
                                .font(.caption)
                        }
                    }
                }
                HStack {
                    TextField("輸入訊息", text: $guildChatInput310)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(.black)
                    Button("送出") { sendChat310() }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
            }
        case 3:
            VStack(alignment: .leading, spacing: 6) {
                Text("❗ 公會任務（每日完成5次，今日\(guildQuest310[1])/5，任務板3小時刷新）")
                    .font(.caption.bold())
                if guildQuest310[3] >= 0 {
                    Text("進行中：\(guildQuest310[4])星 \(questName310(type: guildQuest310[3], star: guildQuest310[4]))"
                        + ((guildQuest310[3] == 0
                            || guildQuest310[3] == 1)
                           ? "（\(questProgress310())/\(questTarget310(type: guildQuest310[3], star: guildQuest310[4]))）"
                           : ""))
                        .font(.caption).foregroundColor(.yellow)
                    Button("完成/交付任務") { completeQuest310() }
                        .font(.caption.bold()).buttonStyle(.bordered)
                }
                ForEach(questBoard310(), id: \.star) { q in
                    HStack {
                        Text(String(repeating: "⭐", count: q.star))
                            .font(.caption2)
                        Text("\(questName310(type: q.type, star: q.star))　貢獻+\(questReward310(star: q.star))")
                            .font(.caption)
                        Spacer()
                        Button("接任務") {
                            acceptQuest310(type: q.type,
                                           star: q.star)
                        }
                        .font(.caption.bold()).buttonStyle(.bordered)
                        .disabled(guildQuest310[3] >= 0)
                    }
                }
                Button("🔄 即時刷新任務板（1鑽）") {
                    refreshQuestBoard310()
                }
                .font(.caption.bold()).buttonStyle(.bordered)
            }
        case 4:
            VStack(alignment: .leading, spacing: 6) {
                Text("🛒 公會商店　我嘅貢獻：\(guildContrib310)")
                    .font(.caption.bold())
                ForEach(0..<6, id: \.self) { i in
                    let item = Self.guildShop310[i]
                    HStack {
                        Text("\(item.3) \(item.0)x\(item.2)")
                            .font(.caption)
                        Text("擁有\(guildItems310[i])")
                            .font(.caption2).foregroundColor(.gray)
                        Spacer()
                        Button("\(item.1)貢獻") {
                            buyGuildShop310(idx: i, qty: 1)
                        }
                        .font(.caption.bold()).buttonStyle(.bordered)
                        .disabled(guildContrib310 < item.1)
                    }
                }
            }
        case 5:
            VStack(alignment: .leading, spacing: 4) {
                Text("🏆 公會Boss輸出排行（單場最高）")
                    .font(.caption.bold())
                let ranked = members.sorted {
                    $0.i("damage") > $1.i("damage")
                }
                ForEach(Array(ranked.enumerated()),
                        id: \.offset) { i, m in
                    HStack {
                        Text(i == 0 ? "🥇" : i == 1 ? "🥈"
                             : i == 2 ? "🥉" : "\(i + 1).")
                        Text(GuildService310.cleanName(m.s("name")))
                            .font(.caption).lineLimit(1)
                        Spacer()
                        Text("\(m.i("damage"))").font(.caption)
                    }
                }
            }
        case 6:
            VStack(alignment: .leading, spacing: 6) {
                Text("👹 公會Boss暗影魔王　血量不詳　限時5分鐘")
                    .font(.caption.bold())
                Text("全公會總輸出達標派獎：5000萬經驗+100；6500萬經驗+300物資包；8000萬經驗+600物資包大；1億經驗+1200鑽石小包；1億5000萬經驗+2500鑽石中包稀有材料；2億經驗+5000鑽石大包稀有材料加倍機率神超獸雷電核")
                    .font(.caption2)
                Text("今日開咗\(Int(guildBossDaily310[2]))場，只計最大傷害嗰場：輸出\(Int(guildBossDaily310[1]))")
                    .font(.caption)
                if let b = mons.first(where: {
                    $0.bossKind309 == 2
                }) {
                    Text("進行中，剩\(Int(b.bossLeft309) / 60):\(String(format: "%02d", Int(b.bossLeft309) % 60))，今場輸出\(guildBossDmg310.values.reduce(0, +))")
                        .font(.caption).foregroundColor(.yellow)
                }
                Button("👹 開啟公會Boss（不限次數）") {
                    openGuildBoss310()
                }
                .font(.caption.bold()).buttonStyle(.bordered)
            }
        case 7:
            VStack(alignment: .leading, spacing: 6) {
                Text("⚔️ 公會冒險團（啱啱4隻勇者，獎勵每勇者一份）")
                    .font(.caption.bold())
                if guildAdv310[0] > 0 {
                    let left = max(0, Int(guildAdv310[0]
                        - Date().timeIntervalSince1970))
                    Text("冒險中：\(Int(guildAdv310[1]))小時團，4隻勇者，剩\(left / 3600)小時\(left % 3600 / 60)分鐘，出發後無敵")
                        .font(.caption).foregroundColor(.yellow)
                    Button(left > 0 ? "未返嚟" : "🎁 領取獎勵") {
                        claimAdv310()
                    }
                    .font(.caption.bold()).buttonStyle(.bordered)
                } else {
                    HStack(spacing: 4) {
                        ForEach([1, 2, 4, 6, 12], id: \.self) { h in
                            Button("\(h)小時") { advHours310 = h }
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(advHours310 == h
                                    ? Color.purple.opacity(0.85)
                                    : Color.gray.opacity(0.5))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                    }
                    let r = advReward310(hours: advHours310)
                    Text("每勇者獎勵：DaY幣\(r.0)+貢獻\(r.1)\(r.2)（4隻合共x4）")
                        .font(.caption)
                    if advHours310 == 4 {
                        Text("門檻：最少3隻1轉勇者").font(.caption2)
                    }
                    if advHours310 == 6 {
                        Text("門檻：最少1隻3轉99級勇者").font(.caption2)
                    }
                    if advHours310 == 12 {
                        Text("門檻：最少2隻3轉99級勇者").font(.caption2)
                    }
                    ForEach(heroes) { hero in
                        Button("\(advSel310.contains(hero.id) ? "☑️" : "⬜") 勇者\(hero.id + 1) \(Self.jobNames305[hero.job305]) Lv\(hero.lv)\(hero.rebirth311 > 0 ? " \(hero.rebirth311)轉" : "")") {
                            if advSel310.contains(hero.id) {
                                advSel310.remove(hero.id)
                            } else if advSel310.count < 4 {
                                advSel310.insert(hero.id)
                            }
                        }
                        .font(.caption).buttonStyle(.bordered)
                    }
                    Text("已揀\(advSel310.count)/4隻").font(.caption)
                    Button("⚔️ 出發（出發後無敵，唔可以取消）") {
                        departAdv310()
                    }
                    .font(.caption.bold()).buttonStyle(.bordered)
                    .disabled(advSel310.count != 4)
                }
            }
        default:
            VStack(alignment: .leading, spacing: 4) {
                ForEach(members) { m in
                    HStack {
                        Text(GuildService310.cleanName(m.s("name")))
                            .font(.caption).lineLimit(1)
                        Text(GuildService310.role(
                            chat: guildChat310, guild: g,
                            memberId: m.s("memberId")))
                            .font(.caption2).foregroundColor(.yellow)
                        Spacer()
                        Text("貢獻\(m.i("contrib"))")
                            .font(.caption)
                    }
                }
            }
        }
    }

}

private extension String {
    func ifEmpty307(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
