import Foundation

/// Authentic Post-Salah Sunnah supplications and interactive 33x3 Tasbih state machine,
/// mirrored verbatim from `src/components/post-salah-dua-modal.tsx`.
public enum PostSalahContent {
    public static let istighfarArabic = "أَسْتَغْفِرُ اللَّهَ (٣×)"
    public static let istighfarTranslit = "Astaghfirullāh (3 times)"
    public static let istighfarMeaning = "\"I ask Allah for forgiveness.\""

    public static let salamArabic = "اللَّهُمَّ أَنْتَ السَّلاَمُ وَمِنْكَ السَّلاَمُ تَبَارَكْتَ يَا ذَا الْجَلاَلِ وَالإِكْرَامِ"
    public static let salamTranslit = "Allāhumma Antas-Salām wa minkas-salām, tabārakta yā Dhal-Jalāli wal-Ikrām."
    public static let salamMeaning = "\"O Allah, You are Peace and from You comes peace. Blessed are You, O Possessor of Glory and Honor.\""

    public static let worshipDuaArabic = "اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ"
    public static let worshipDuaTranslit = "Allāhumma a'innī 'alā dhikrika wa shukrika wa ḥusni 'ibādatik."
    public static let worshipDuaMeaning = "\"O Allah, assist me in remembering You, expressing gratitude to You, and worshipping You with excellence.\""

    public static let ayatAlKursiVirtue = "Guaranteed entrance to Jannah when recited after each Fard prayer."
    public static let ayatAlKursiArabic = "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ"
    public static let ayatAlKursiMeaning = "\"Allah! There is no deity except Him, the Ever-Living, the Sustainer of all existence. Neither drowsiness overtakes Him nor sleep. To Him belongs whatever is in the heavens and earth. He is the Most High, the Most Great.\""

    public static let sealTitle = "100th Completion Seal"
    public static let sealArabic = "لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ"
    public static let sealTranslit = "Lā ilāha illallāhu waḥdahu lā sharīka lahu, lahul-mulku wa lahul-ḥamdu, wa huwa 'alā kulli shay'in qadīr."
    public static let sealReward = "\"Whoever says this after 33x tasbih, his sins are forgiven even if they were like the foam of the sea.\" (Muslim 597)"
}

public enum DhikrStage: String, Sendable, Equatable {
    case subhanallah
    case alhamdulillah
    case allahuakbar
    case completed

    public var arabic: String {
        switch self {
        case .subhanallah: return "سُبْحَانَ اللَّهِ"
        case .alhamdulillah: return "الْحَمْدُ لِلَّهِ"
        case .allahuakbar: return "اللَّهُ أَكْبَرُ"
        case .completed: return "تَمَامَ الْمِائَةِ (Seal of 100)"
        }
    }

    public var transliteration: String {
        switch self {
        case .subhanallah: return "SubḥānAllāh"
        case .alhamdulillah: return "Alḥamdulillāh"
        case .allahuakbar: return "Allāhu Akbar"
        case .completed: return "Completion Seal"
        }
    }

    public var meaning: String {
        switch self {
        case .subhanallah: return "Glory be to Allah"
        case .alhamdulillah: return "All praise is for Allah"
        case .allahuakbar: return "Allah is the Greatest"
        case .completed: return "Final Hadith Supplication"
        }
    }
}

public struct TasbihCounterState: Sendable, Equatable {
    public private(set) var stage: DhikrStage = .subhanallah
    public private(set) var subhanallahCount: Int = 0
    public private(set) var alhamdulillahCount: Int = 0
    public private(set) var allahuakbarCount: Int = 0

    public init() {}

    public var currentCount: Int {
        switch stage {
        case .subhanallah: return subhanallahCount
        case .alhamdulillah: return alhamdulillahCount
        case .allahuakbar: return allahuakbarCount
        case .completed: return 33
        }
    }

    public var totalCompleted: Int {
        subhanallahCount + alhamdulillahCount + allahuakbarCount
    }

    @discardableResult
    public mutating func increment() -> Bool {
        let previousStage = stage
        switch stage {
        case .subhanallah:
            subhanallahCount += 1
            if subhanallahCount >= 33 { stage = .alhamdulillah }
        case .alhamdulillah:
            alhamdulillahCount += 1
            if alhamdulillahCount >= 33 { stage = .allahuakbar }
        case .allahuakbar:
            allahuakbarCount += 1
            if allahuakbarCount >= 33 { stage = .completed }
        case .completed:
            return false
        }
        return stage != previousStage
    }

    public mutating func reset() {
        subhanallahCount = 0
        alhamdulillahCount = 0
        allahuakbarCount = 0
        stage = .subhanallah
    }
}
