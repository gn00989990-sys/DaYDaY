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
        var gold307 = 40
        var weaponIdx307 = -1
        var armorIdx307 = -1
        var weaponBonus307 = 0
        var armorBonus307 = 0
        var maxEnergy304: Int { 100 + (lv / 10) * 20 }
        var expNeed304: Int { lv * 50 }
        var effAtk305: Int {
            var a = buffLeft305 > 0 ? atk * (100 + buffPct305) / 100 : atk
            if blessingLeft306 > 0 { a += blessingFlat306 }
            return a
        }
        var effDef306: Int {
            var d = def
            if job305 == 1 && skillLvs305[2] > 0 { // 舉盾被動
                d = d * (100 + 20 + 10 * skillLvs305[2]) / 100
            }
            if blessingLeft306 > 0 { d += blessingFlat306 }
            return d
        }
        var skillPointsTotal305: Int { lv >= 99 ? 20 : (lv / 10) * 2 }
        var skillPointsSpent305: Int {
            max(0, skillLvs305[0] - 1) + max(0, skillLvs305[1] - 1)
                + skillLvs305[2] * 2 + skillLvs305[3] * 2
        }
        var skillPointsLeft305: Int {
            max(0, skillPointsTotal305 - skillPointsSpent305)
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
    }
    private struct Float305: Identifiable {
        let id: Int
        var x: Double; var y: Double
        var text: String
        var ttl: Double
        var crit: Bool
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
    }
    private struct TownSave304: Codable {
        var heroes: [HeroSave304]
        var coins: Int; var mats: [Int]; var kills: Int
        var shopLv307: Int? = nil
        var buildLv307: [Int]? = nil // [武器店,防具店]
        var weaponStock307: [Int]? = nil
        var armorStock307: [Int]? = nil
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
    private static let jobNames305 = ["劍士", "騎士", "弓手", "法師", "牧師"]
    private static let jobBase305 = [(14, 120, 5), (11, 135, 10),
                                     (10, 70, 4), (12, 40, 2),
                                     (10, 115, 2)] // [攻,血,防] Android原文
    // v307 裝備目錄跟Android頭8件(野獸/狂獸製造裝未做)
    private static let weaponNames307 = ["木劍", "青銅劍", "精鋼劍",
        "烈焰劍", "寒冰劍", "雷霆劍", "秘銀劍", "龍骨劍"]
    private static let weaponBonus307 = [3, 8, 14, 20, 26, 33, 42, 55]
    private static let weaponPrice307 = [40, 120, 240, 420, 650,
                                         950, 1400, 2200]
    private static let armorNames307 = ["布甲", "藤甲", "鎖子甲",
        "烈焰甲", "寒冰甲", "雷霆甲", "秘銀甲", "龍鱗甲"]
    private static let armorBonus307 = [2, 5, 9, 13, 17, 21, 27, 35]
    private static let dropBuy307 = [5, 4, 3, 8, 10, 30, 20]
    // 技能說明用用戶原文全文,唔縮寫
    private static let skillNames305: [Int: [String]] = [
        0: ["乾坤一擲", "連擊", "不屈意志", "🌟 劍術奧義"],
        1: ["聖光守護", "嘲諷", "舉盾", "🌟 不滅聖盾"],
        2: ["連射", "弱點射擊", "疾風步", "🌟 千箭齊發"],
        3: ["火球術", "冰箭術", "魔力涌動", "🌟 隕石天降"],
        4: ["治療術", "祝福", "聖光爆發", "🌟 神聖復活術"],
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
                                Image(monImage308(m))
                                    .resizable().scaledToFit()
                                    .frame(width: w * (m.invader308 ? 0.15 : 0.13),
                                           height: w * (m.invader308 ? 0.15 : 0.13))
                                    .overlay(Circle()
                                        .stroke(Color.red.opacity(
                                            m.invader308 ? 0.9 : 0),
                                            lineWidth: 2))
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
            Text("材料打怪直接入倉;收購/製造/洗煉/飾物未開放")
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
            Text("建築唔可以超越商店等級；洗煉/飾物/製造未開放")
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

    private func heroPanel304(_ hero: Hero304) -> some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image("town_hero\(hero.id)_286")
                    .resizable().scaledToFit().frame(width: 56, height: 56)
                VStack(alignment: .leading) {
                    Text("勇者\(hero.id + 1)　\(Self.jobNames305[hero.job305])　Lv\(hero.lv)")
                        .font(.headline)
                    Text("\(stateText304(hero))・\(Self.zoneNames308[hero.zone308])").font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("✕") { selectedHero304 = nil }
            }
            Text("⚔️ 攻擊 \(hero.effAtk305)\(hero.buffLeft305 > 0 ? "（Buff+\(hero.buffPct305)% 剩\(Int(hero.buffLeft305))秒）" : "")　🛡️ 防禦 \(hero.effDef306)")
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
            Text("🪙 勇者DaY幣 \(hero.gold307)　🧪 藥水 x\(hero.potions)（150DaY幣/支，回150，血<60%自動飲，少過5支自己買補到10）")
            Text("⚔️ 武器：\(hero.weaponIdx307 >= 0 ? Self.weaponNames307[hero.weaponIdx307] : "冇")（攻擊+\(hero.weaponBonus307)）　🛡️ 防具：\(hero.armorIdx307 >= 0 ? Self.armorNames307[hero.armorIdx307] : "冇")（防禦+\(hero.armorBonus307)）")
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
                            zone308: $0.zone308)
            },
            coins: coins304, mats: mats304, kills: kills286,
            shopLv307: shopLv307, buildLv307: buildLv307,
            weaponStock307: weaponStock307,
            armorStock307: armorStock307)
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
        if save.mats.count == 7 {
            mats304 = save.mats.map { max(0, $0) }
        }
        for i in heroes.indices where i < save.heroes.count {
            let s = save.heroes[i]
            heroes[i].lv = min(99, max(1, s.lv))
            heroes[i].exp = max(0, s.exp)
            if let job = s.job305, job >= 0, job < 5 {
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
                && (s.weaponIdx307 ?? -1) < 8 ? (s.weaponIdx307 ?? -1) : -1
            heroes[i].armorIdx307 = (s.armorIdx307 ?? -1) >= 0
                && (s.armorIdx307 ?? -1) < 8 ? (s.armorIdx307 ?? -1) : -1
            heroes[i].weaponBonus307 = heroes[i].weaponIdx307 >= 0
                ? max(0, s.weaponBonus307 ?? 0) : 0
            heroes[i].armorBonus307 = heroes[i].armorIdx307 >= 0
                ? max(0, s.armorBonus307 ?? 0) : 0
        }
    }

    private func monImage308(_ m: Mon286) -> String {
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
            let step = min(dist, 0.085 * (heroes[hi].galeLeft306 > 0 ? 1 + Double(heroes[hi].galeMovePct306) / 100 : 1) * dt)
            heroes[hi].x = min(max(heroes[hi].x + dx / dist * step, 0.05), 0.95)
            heroes[hi].y = min(max(heroes[hi].y + dy / dist * step, 0.05), 0.95)
            heroes[hi].moving289 = true
        }
        return dist
    }

    private func killReward304(hi: Int, mon: Mon286) {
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
    private func critRoll305() -> Bool { Int.random(in: 0..<100) < 10 }
    private func addFloat305(x: Double, y: Double, text: String,
                             crit: Bool = false) {
        floats305.append(Float305(id: nextFloatId305, x: x, y: y,
                                  text: text, ttl: 1.0, crit: crit))
        nextFloatId305 += 1
        if floats305.count > 24 { floats305.removeFirst() }
    }
    // 打怪扣血+擊殺獎勵,回傳怪死咗未
    private func damageMon305(hi: Int, monId: Int, dmg: Int) -> Bool {
        guard let mi = mons.firstIndex(where: { $0.id == monId })
        else { return true }
        mons[mi].hp -= Double(max(1, dmg))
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
    // 出招:有技能出到回true(嗰下唔出普攻),未學永遠唔放
    private func castSkill305(hi: Int, targetId: Int) -> Bool {
        let job = heroes[hi].job305
        guard job >= 0 && job <= 4 else { return false }
        guard let ti = mons.firstIndex(where: { $0.id == targetId })
        else { return false }
        let tx = mons[ti].x
        let ty = mons[ti].y
        let lvs = heroes[hi].skillLvs305
        let cds = heroes[hi].skillCds305
        let atk = heroes[hi].effAtk305
        func pctDmg(_ pct: Int) -> (Int, Bool) {
            let base = max(1, atk * pct / 100)
            let crit = critRoll305()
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
            return true
        }
        return false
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
        for i in mons.indices {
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
            heroes[hi].undyingLeft306 = bestReduce > 0 ? 1 : 0
        }
        // 浮字上升消失
        for i in floats305.indices {
            floats305[i].ttl -= dt
            floats305[i].y -= 0.03 * dt
        }
        floats305.removeAll { $0.ttl <= 0 }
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
            // 優先:怪獸群>自己區野怪;普通怪最多3人鎖定,
            // 距離+每多1人罰40/410分散,跟Android huntNext
            let invaders308 = mons.filter { $0.invader308 }
            let pool308 = !invaders308.isEmpty ? invaders308
                : mons.filter {
                    $0.zone308 == heroes[hi].zone308
                        && !heroes[hi].blacklist308.contains($0.id)
                }
            let fallback308 = !invaders308.isEmpty ? invaders308
                : mons.filter { $0.zone308 == heroes[hi].zone308 }
            func pick308(_ pool: [Mon286],
                         _ cap3: Bool) -> Mon286? {
                pool.filter {
                    !cap3 || $0.invader308
                        || (claimed308[$0.id] ?? 0) < 3
                }.min {
                    hypot($0.x - heroes[hi].x, $0.y - heroes[hi].y)
                        + Double(claimed308[$0.id] ?? 0) * (40.0 / 410)
                    < hypot($1.x - heroes[hi].x, $1.y - heroes[hi].y)
                        + Double(claimed308[$1.id] ?? 0) * (40.0 / 410)
                }
            }
            guard let target = pick308(pool308, true)
                    ?? pick308(fallback308, false)
                    ?? mons.min(by: {
                        hypot($0.x - heroes[hi].x,
                              $0.y - heroes[hi].y)
                        < hypot($1.x - heroes[hi].x,
                                $1.y - heroes[hi].y)
                    }) else {
                heroes[hi].moving289 = false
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
                    heroes[hi].atkCd = heroes[hi].galeLeft306 > 0 ? 1.0 / (1 + Double(heroes[hi].galeAtkPct306) / 100) : 1.0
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
                        let crit = critRoll305()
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
                            addFloat305(x: target.x, y: target.y - 0.10,
                                        text: "連射 \(extra)", crit: mCrit)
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
}

private extension String {
    func ifEmpty307(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
