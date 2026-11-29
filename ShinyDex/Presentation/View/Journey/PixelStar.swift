import UIKit

enum PixelStar {
    static let largestArm: CGFloat = 3
    fileprivate static let coreColor = Color.Grey100
    fileprivate static let tipColor = Color.Orange300
    fileprivate static let edgeColor = Color.Orange600

    static func draw(at point: CGPoint, arm: CGFloat, pixel: CGFloat, in context: CGContext) {
        edgeColor.setFill()
        context.fill(CGRect(x: point.x - (arm + 1) * pixel, y: point.y, width: (arm * 2 + 3) * pixel, height: pixel))
        context.fill(CGRect(x: point.x, y: point.y - (arm + 1) * pixel, width: pixel, height: (arm * 2 + 3) * pixel))
        tipColor.setFill()
        context.fill(CGRect(x: point.x - arm * pixel, y: point.y, width: (arm * 2 + 1) * pixel, height: pixel))
        context.fill(CGRect(x: point.x, y: point.y - arm * pixel, width: pixel, height: (arm * 2 + 1) * pixel))
        if arm >= 2 {
            context.fill(CGRect(x: point.x - pixel, y: point.y - pixel, width: pixel * 3, height: pixel * 3))
        }
        coreColor.setFill()
        let core: CGFloat = arm >= 3 ? 1 : 0
        context.fill(CGRect(x: point.x - core * pixel, y: point.y, width: (core * 2 + 1) * pixel, height: pixel))
        context.fill(CGRect(x: point.x, y: point.y - core * pixel, width: pixel, height: (core * 2 + 1) * pixel))
    }

    static func snap(_ point: CGPoint, to pixel: CGFloat) -> CGPoint {
        return CGPoint(x: (point.x / pixel).rounded() * pixel, y: (point.y / pixel).rounded() * pixel)
    }
}
