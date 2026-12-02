// Created by Tyler Hillsman on 12/02/26.
import Foundation

public enum CountryRegion: String, CaseIterable, Identifiable, Sendable {
    case europe = "Europe", northAmerica = "North America", latinAmerica = "Latin America", asia = "Asia", africa = "Africa", oceania = "Oceania"
    public var id: String { rawValue }
    public var codes: Set<String> {
        let groups: [Self: String] = [
            .europe: "AL AD AT AX BY BE BA BG HR CY CZ DK EE FO FI FR DE GI GR GG VA HU IS IE IM IT JE XK LV LI LT LU MT MD MC ME NL MK NO PL PT RO RU SM RS SK SI ES SJ SE CH TR UA GB",
            .northAmerica: "US CA GL BM",
            .latinAmerica: "AI AG AR AW BS BB BZ BO BQ BR VG KY CL CO CR CU CW DM DO EC SV FK GF GD GP GT GY HT HN JM MQ MX MS NI PA PY PE PR BL KN LC MF PM VC SX SR TT TC UY VE VI",
            .asia: "AF AM AZ BH BD BT BN KH CN GE HK IN ID IR IQ IL JP JO KZ KW KG LA LB MO MY MV MN MM NP KP OM PK PS PH QA SA SG KR LK SY TW TJ TH TL TM AE UZ VN YE",
            .africa: "DZ AO BJ BW IO BF BI CV CM CF TD KM CG CD CI DJ EG GQ ER SZ ET GA GM GH GN GW KE LS LR LY MG MW ML MR MU YT MA MZ NA NE NG RE RW SH ST SN SC SL SO ZA SS SD TZ TG TN UG EH ZM ZW",
            .oceania: "AS AU CX CC CK FJ PF GU HM KI MH FM NR NC NZ NU NF MP PW PG PN WS SB TK TO TV UM VU WF"
        ]
        return Set(groups[self]!.split(separator: " ").map(String.init))
    }
    public static func countryName(_ code: String) -> String {
        code == "Unknown" ? "Unknown" : Locale.current.localizedString(forRegionCode: code) ?? code
    }
    public static func flag(_ code: String?) -> String {
        guard let code, code.count == 2 else { return "🌐" }
        return String(String.UnicodeScalarView(code.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }))
    }
}
