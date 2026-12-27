import Foundation

@main
enum VisitsTests {
    static func main() {
        var visits = Visits()
        func when(_ n: Double) -> Date { Date(timeIntervalSince1970: n) }
        for id in 1...40 { visits.start(id, at: when(100)) }
        visits.focus(1, at: when(100))
        assert(visits.times(2, at: when(100)).away == nil)
        visits.start(2, at: when(220))
        assert(visits.times(2, at: when(3700)).minimum == 3600)
        visits.focus(2, at: when(3300))
        visits.leave(1, at: when(3302)) // A late notification cannot overwrite the departure.
        assert(visits.times(1, at: when(3600)).away == 300)
        assert(visits.times(2, at: when(3600)).away == 0)
        visits.leave(2, at: when(3700))
        visits.focus(1, at: when(3800))
        assert(visits.times(2, at: when(4000)).away == 300)
        assert(visits.times(2, at: when(5)).away == 0)
        visits.focus(nil, at: when(3950))
        assert(visits.times(1, at: when(4100)).away == 150)
        visits.end(1)
        visits.start(1, at: when(4100))
        assert(visits.times(1, at: when(4120)).away == nil)
        assert(visits.times(1, at: when(4120)).minimum == 20)
        print("Visit clock tests passed.")
    }
}
