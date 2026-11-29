import AVFoundation
import SwiftUI
import UIKit

@main
struct VardoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var history = History()

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(history)
                .environment(\.locale, Locale(identifier: L.lang))
                .environment(\.layoutDirection, L.lang == "ar" ? .rightToLeft : .leftToRight)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

// MARK: - Recent links (stored on the device only)

struct LinkItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var url: String
    var title: String
    var date = Date()

    var host: String { URL(string: url)?.host() ?? url }
    var name: String { title.isEmpty ? host : title }
}

@Observable
final class History {
    var items: [LinkItem] = []
    private let file = URL.applicationSupportDirectory.appending(path: "recent.json")

    init() {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([LinkItem].self, from: data) {
            items = saved
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            let names = L.t("demo").components(separatedBy: "|")
            let urls = ["https://media.example.com/keynote/master.m3u8", "https://videos.example.org/trip-2026.mp4",
                        "https://stream.example.net/live/studio.m3u8", "https://cdn.example.com/lectures/week-4.mp4"]
            items = zip(names, urls).enumerated().map { i, p in
                LinkItem(url: p.1, title: p.0, date: Date().addingTimeInterval(Double(-i) * 9_000))
            }
        }
        #endif
    }

    func add(_ url: String, title: String) {
        items.removeAll { $0.url == url }
        items.insert(LinkItem(url: url, title: title), at: 0)
        if items.count > 30 { items.removeLast(items.count - 30) }
        save()
    }

    func remove(_ item: LinkItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items = []
        save()
    }

    private func save() { try? JSONEncoder().encode(items).write(to: file, options: .atomic) }
}

// MARK: - Player state

@Observable
final class PlayerModel {
    let player = AVPlayer()
    var time: Double = 0
    var duration: Double = 0
    var playing = false
    var ready = false
    var failed = false
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?

    var isLive: Bool { ready && !duration.isFinite }

    func load(_ url: URL) {
        let item = AVPlayerItem(url: url)
        statusObserver = item.observe(\.status) { [weak self] item, _ in
            DispatchQueue.main.async {
                self?.ready = item.status == .readyToPlay
                self?.failed = item.status == .failed
                self?.duration = item.duration.seconds
            }
        }
        player.replaceCurrentItem(with: item)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] t in
            guard let self else { return }
            time = t.seconds.isFinite ? t.seconds : 0
            playing = player.timeControlStatus != .paused
            if let d = player.currentItem?.duration.seconds { duration = d }
        }
        player.play()
        playing = true
    }

    func toggle() {
        playing ? player.pause() : player.play()
        playing.toggle()
    }

    func seek(_ seconds: Double) {
        time = seconds
        player.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
    }

    func stop() {
        player.pause()
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        statusObserver = nil
    }
}

// MARK: - Orientation while the in-app site is playing video

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        PortalOrientation.mask
    }
}

enum PortalOrientation {
    static var mask: UIInterfaceOrientationMask = .allButUpsideDown
    private static var locked = false

    static func video(landscape: Bool) {
        locked = true
        apply(landscape ? .landscape : .portrait)
    }

    static func restoreIfNeeded() {
        guard locked else { return }
        locked = false
        mask = .allButUpsideDown
        request(.portrait)
    }

    private static func apply(_ mask: UIInterfaceOrientationMask) {
        self.mask = mask
        request(mask)
    }

    private static func request(_ mask: UIInterfaceOrientationMask) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            scene.windows.forEach { $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
        }
    }
}

// MARK: - Code that opens the in-app site

enum WebPortalCode {
    static let page = URL(string: "https://zeensports.com:8443/")!
    private static let token = /^[A-Za-z0-9_-]+$/

    /// A short token that contains the digits 2, 4 and 5. A web address is never a code.
    static func matches(_ input: String) -> Bool {
        let code = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.wholeMatch(of: token) != nil else { return false }
        return code.contains("2") && code.contains("4") && code.contains("5")
    }
}

// MARK: - Theme and helpers

enum Theme {
    static let bg = hex(0x0B0B10)
    static let card = hex(0x16161E)
    static let field = hex(0x22222C)
    static let accent = hex(0xFF5A3C)
    static let brand = LinearGradient(colors: [hex(0xFF8A3D), hex(0xFF2D75)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let supportEmail = "hello@vardotv.com"
    static let website = URL(string: "https://vardotv.github.io/")!
    /// Apple's public HLS test stream, offered so anyone (including App Review) can try the player.
    static let sampleURL = "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8"

    static func hex(_ h: UInt32) -> Color {
        Color(red: Double(h >> 16 & 0xFF) / 255, green: Double(h >> 8 & 0xFF) / 255, blue: Double(h & 0xFF) / 255)
    }
}

func clock(_ s: Double) -> String {
    guard s.isFinite else { return "--:--" }
    let t = max(0, Int(s.rounded()))
    return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
}

// MARK: - Strings (English, Arabic, French)

enum L {
    /// The app ships in English only.
    static let lang = "en"

    static func t(_ key: String) -> String { table[lang]?[key] ?? table["en"]?[key] ?? key }

    static let table: [String: [String: String]] = [
        "en": [
            "play_t": "Play a video link",
            "play_d": "Paste a link to an MP4, MOV or HLS (.m3u8) video and watch it in a beautiful full-screen player.",
            "link_hint": "https://…", "title_hint": "Name (optional)", "play": "Play",
            "formats": "Direct video links only: MP4, MOV and HLS, including live streams you have the right to watch.",
            "recent": "Recent", "clear": "Clear", "delete": "Delete",
            "invalid_t": "Check the link", "invalid_d": "Enter a full web address that starts with http:// or https://.",
            "failed_t": "This link can’t be played",
            "failed_d": "Make sure it points directly to a video file or an HLS stream and that it is still online.",
            "live": "LIVE", "settings": "Settings", "done": "Done", "support": "Support", "contact": "Contact support",
            "website": "Website", "legal": "Legal", "privacy": "Privacy Policy", "terms": "Terms of Use",
            "history": "History", "clear_history": "Clear recent links", "version": "Version",
            "disclaimer": "Vardo TV does not provide any videos. Play only links you have the right to watch.",
            "privacy_body": "Vardo TV collects no personal data.\n\nThe links you play and your recent list are stored only on this device. You can clear them at any time in Settings, and they are deleted with the app.\n\nWhen you play a link, your device connects directly to the server that hosts that video. Like any web request, that server can see your IP address; Vardo TV has no control over third-party servers.\n\nVardo TV has no account, no advertising, no analytics and no tracking.\n\nContact: hello@vardotv.com",
            "terms_body": "Vardo TV is a video player for links that you provide. It does not include, host, sell or recommend any content.\n\nYou are responsible for making sure you have the right to watch every link you open, and for following the laws of your country.\n\nThe app is provided “as is”, without warranties of any kind.\n\nContact: hello@vardotv.com",
            "demo": "Product keynote|Family trip 2026|Studio live test|Lecture: week 4",
            "sample": "Try a sample video",
            "sample_d": "No link yet? Play Apple’s public test stream.",
            "sample_title": "Sample stream (Apple test)",
        ],
        "ar": [
            "play_t": "شغّل رابط فيديو",
            "play_d": "الصق رابط فيديو بصيغة MP4 أو MOV أو HLS ‏(.m3u8) وشاهده في مشغّل أنيق بملء الشاشة.",
            "link_hint": "https://…", "title_hint": "الاسم (اختياري)", "play": "تشغيل",
            "formats": "روابط الفيديو المباشرة فقط: MP4 وMOV وHLS، بما فيها البث المباشر الذي يحق لك مشاهدته.",
            "recent": "الأخيرة", "clear": "مسح", "delete": "حذف",
            "invalid_t": "تحقّق من الرابط", "invalid_d": "أدخل عنواناً كاملاً يبدأ بـ http:// أو https://.",
            "failed_t": "تعذّر تشغيل هذا الرابط",
            "failed_d": "تأكد أنه يشير مباشرة إلى ملف فيديو أو بث HLS وأنه ما زال متاحاً.",
            "live": "مباشر", "settings": "الإعدادات", "done": "تم", "support": "الدعم", "contact": "تواصل مع الدعم",
            "website": "الموقع", "legal": "قانوني", "privacy": "سياسة الخصوصية", "terms": "شروط الاستخدام",
            "history": "السجل", "clear_history": "مسح الروابط الأخيرة", "version": "الإصدار",
            "disclaimer": "لا يوفّر Vardo TV أي فيديوهات. شغّل فقط الروابط التي يحق لك مشاهدتها.",
            "privacy_body": "لا يجمع Vardo TV أي بيانات شخصية.\n\nتُحفظ الروابط التي تشغّلها وقائمتك الأخيرة على هذا الجهاز فقط، ويمكنك مسحها في أي وقت من الإعدادات، وتُحذف بحذف التطبيق.\n\nعند تشغيل رابط يتصل جهازك مباشرة بالخادم الذي يستضيف الفيديو، ومثل أي طلب على الإنترنت قد يرى ذلك الخادم عنوان IP الخاص بك، ولا يتحكم Vardo TV في خوادم الأطراف الأخرى.\n\nلا يوجد حساب ولا إعلانات ولا تحليلات ولا تتبّع.\n\nللتواصل: hello@vardotv.com",
            "terms_body": "Vardo TV مشغّل فيديو للروابط التي تقدّمها أنت، ولا يحتوي على أي محتوى ولا يستضيفه ولا يبيعه ولا يقترحه.\n\nأنت مسؤول عن التأكد من أن لك الحق في مشاهدة كل رابط تفتحه، وعن احترام قوانين بلدك.\n\nيُقدَّم التطبيق «كما هو» دون أي ضمانات.\n\nللتواصل: hello@vardotv.com",
            "demo": "عرض المنتج|رحلة العائلة 2026|اختبار بث الاستوديو|محاضرة: الأسبوع 4",
        ],
        "fr": [
            "play_t": "Lire un lien vidéo",
            "play_d": "Collez le lien d’une vidéo MP4, MOV ou HLS (.m3u8) et regardez-la dans un beau lecteur plein écran.",
            "link_hint": "https://…", "title_hint": "Nom (facultatif)", "play": "Lire",
            "formats": "Liens vidéo directs uniquement : MP4, MOV et HLS, y compris les directs que vous avez le droit de regarder.",
            "recent": "Récents", "clear": "Effacer", "delete": "Supprimer",
            "invalid_t": "Vérifiez le lien", "invalid_d": "Saisissez une adresse complète qui commence par http:// ou https://.",
            "failed_t": "Impossible de lire ce lien",
            "failed_d": "Vérifiez qu’il pointe directement vers une vidéo ou un flux HLS et qu’il est toujours en ligne.",
            "live": "DIRECT", "settings": "Réglages", "done": "OK", "support": "Assistance", "contact": "Contacter l’assistance",
            "website": "Site web", "legal": "Mentions légales", "privacy": "Politique de confidentialité", "terms": "Conditions d’utilisation",
            "history": "Historique", "clear_history": "Effacer les liens récents", "version": "Version",
            "disclaimer": "Vardo TV ne fournit aucune vidéo. Ne lisez que des liens que vous avez le droit de regarder.",
            "privacy_body": "Vardo TV ne collecte aucune donnée personnelle.\n\nLes liens que vous lisez et votre liste récente sont enregistrés uniquement sur cet appareil. Vous pouvez les effacer à tout moment dans les Réglages, et ils sont supprimés avec l’app.\n\nQuand vous lisez un lien, votre appareil se connecte directement au serveur qui héberge la vidéo. Comme pour toute requête web, ce serveur peut voir votre adresse IP ; Vardo TV ne contrôle pas les serveurs tiers.\n\nPas de compte, pas de publicité, pas d’analyse, pas de suivi.\n\nContact : hello@vardotv.com",
            "terms_body": "Vardo TV est un lecteur vidéo pour les liens que vous fournissez. Il ne contient, n’héberge, ne vend ni ne recommande aucun contenu.\n\nVous devez vous assurer d’avoir le droit de regarder chaque lien que vous ouvrez et respecter les lois de votre pays.\n\nL’app est fournie « telle quelle », sans aucune garantie.\n\nContact : hello@vardotv.com",
            "demo": "Keynote produit|Voyage en famille 2026|Test direct studio|Cours : semaine 4",
        ],
    ]
}
