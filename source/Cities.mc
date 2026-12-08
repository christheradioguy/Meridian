// City list for the second time zone. Indexes must match the TzCity list in resources/settings/settings.xml.
// [code, latitude, longitude, fallback standard offset in minutes, display name]
import Toybox.Lang;

module Cities {
    function table() as Array {
        return [
            null, // 0 = custom UTC offset
            ["UTC", null, null, 0, "UTC"], // 1 UTC
            ["HNL", 21.31, -157.86, -600, "Honolulu"], // 2 Honolulu
            ["ANC", 61.22, -149.9, -540, "Anchorage"], // 3 Anchorage
            ["VAN", 49.28, -123.12, -480, "Vancouver"], // 4 Vancouver
            ["LAX", 34.05, -118.24, -480, "Los Angeles"], // 5 Los Angeles
            ["PHX", 33.45, -112.07, -420, "Phoenix"], // 6 Phoenix
            ["DEN", 39.74, -104.99, -420, "Denver / Calgary"], // 7 Denver / Calgary
            ["CHI", 41.88, -87.63, -360, "Chicago / Winnipeg"], // 8 Chicago / Winnipeg
            ["NYC", 40.71, -74.01, -300, "New York / Toronto"], // 9 New York / Toronto
            ["HFX", 44.65, -63.57, -240, "Halifax"], // 10 Halifax
            ["NFL", 47.56, -52.71, -210, "St. John's"], // 11 St. John's
            ["SAO", -23.55, -46.63, -180, "Sao Paulo"], // 12 Sao Paulo
            ["LON", 51.51, -0.13, 0, "London / Dublin"], // 13 London / Dublin
            ["PAR", 48.86, 2.35, 60, "Paris / Berlin / Rome"], // 14 Paris / Berlin / Rome
            ["ATH", 37.98, 23.73, 120, "Athens / Helsinki"], // 15 Athens / Helsinki
            ["MOW", 55.76, 37.62, 180, "Moscow / Istanbul"], // 16 Moscow / Istanbul
            ["DXB", 25.2, 55.27, 240, "Dubai"], // 17 Dubai
            ["DEL", 28.61, 77.21, 330, "Delhi / Mumbai"], // 18 Delhi / Mumbai
            ["BKK", 13.76, 100.5, 420, "Bangkok / Jakarta"], // 19 Bangkok / Jakarta
            ["SIN", 1.35, 103.82, 480, "Singapore / Perth"], // 20 Singapore / Perth
            ["HKG", 22.32, 114.17, 480, "Hong Kong / Beijing"], // 21 Hong Kong / Beijing
            ["TYO", 35.68, 139.69, 540, "Tokyo / Seoul"], // 22 Tokyo / Seoul
            ["SYD", -33.87, 151.21, 600, "Sydney / Melbourne"], // 23 Sydney / Melbourne
            ["AKL", -36.85, 174.76, 720, "Auckland"], // 24 Auckland
        ];
    }
}
