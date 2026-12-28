import Foundation

// Several apps quit in a row, and some of them stay open after all. The spider
// must never wait for ever on the thread of one that stays.
@main enum ErrandsTests {
    static func main(){
        func wall()->(Resident,[Cord]){
            (Resident(home:P(610,443),growth:Growth(days:60)),(0..<4).map{Cord(id:$0,x:80+Float($0)*110,length:260-Float($0)*40,size:40,dropping:false)})
        }
        func run(_ r:Resident,_ cords:[Cord],_ seconds:Double,_ each:()->Void={}){
            for _ in 0..<Int(seconds*60) {for c in cords {c.step(1/60)};each();r.step(1/60)}
        }
        func home(_ r:Resident)->Bool{r.target==nil && (r.act == .still || r.act == .sleep)}
        // The second of three stays open while the spider is still at the first.
        for late in [0.1,1.0,2.5,3.2,4.5,5.5] {
            let (r,cords)=wall();run(r,cords,1)
            for c in cords.prefix(3) {r.fetch(c)}
            let gone:()->Void={if let t=r.target,t !== cords[1] {r.allow()}}
            run(r,cords,late,gone);r.callOff(cords[1]);run(r,cords,16,gone)
            precondition(cords[0].cut != nil && cords[1].cut==nil && cords[2].cut != nil && home(r),"stuck after \(late) s: \(r.act)")
        }
        // Asked again on the way to one that wanted to stay, it does bite.
        let (r,cords)=wall();run(r,cords,1)
        r.fetch(cords[0]);run(r,cords,0.3);r.callOff(cords[0]);run(r,cords,0.1);r.fetch(cords[0])
        run(r,cords,8){if r.target != nil {r.allow()}}
        precondition(cords[0].cut != nil && home(r),"didn't come back for it")
        print("Several quits in a row, with apps that stay open, passed.")
    }
}
