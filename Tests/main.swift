import CoreGraphics
import Foundation

let pack = try Pack.read(URL(fileURLWithPath: "Resources/Dogs/Cana/manifest.json"))
precondition(pack.frame(.right,0.095).index == 1)
precondition(pack.frame(.right,0.38).index == 0)
var chase = Chase()
func step(_ t: Double, _ x: Double, _ y: Double, click: Bool = false) {
    let screen = CGRect(x: x < 0 ? -1000 : 0,y: -200,width: 1000,height: 800)
    chase.tick(mouse: CGPoint(x:x,y:y),bounds:screen,size:80,speed:10,now:t,dt:0.05,click:click,pack:pack)
    precondition(screen.insetBy(dx:39,dy:39).contains(chase.point!))
}
step(1,400,300)
step(4,400,300)
precondition(chase.pose == .sit)
step(14,400,300)
precondition(chase.pose == .sleep)
step(15,500,300)
precondition(chase.pose == .alert)
step(16,600,300)
precondition(chase.pose == .right)
step(17,600,590)
precondition(chase.pose == .up)
step(18,-999,-199,click:true)
precondition(chase.pose == .click)
print("Core tests passed")
