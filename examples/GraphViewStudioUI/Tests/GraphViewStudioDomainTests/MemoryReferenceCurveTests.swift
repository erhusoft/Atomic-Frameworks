import CoreGraphics
import XCTest
@testable import GraphViewStudioDomain

final class MemoryReferenceCurveTests: XCTestCase {
    func testFlatteningPreservesStraightCurvedLoopingAndReversedReferences() {
        let curves = [
            MemoryReferenceCurve(start: .zero, control1: CGPoint(x: 100, y: 0), control2: CGPoint(x: 200, y: 0), end: CGPoint(x: 300, y: 0)),
            MemoryReferenceCurve(start: .zero, control1: CGPoint(x: 100, y: 0), control2: CGPoint(x: 200, y: 700), end: CGPoint(x: 300, y: 700)),
            MemoryReferenceCurve(start: .zero, control1: CGPoint(x: 90, y: 54), control2: CGPoint(x: -200, y: -154), end: CGPoint(x: -290, y: -100)),
            MemoryReferenceCurve(start: .zero, control1: CGPoint(x: 100, y: 0), control2: CGPoint(x: -100, y: 0), end: CGPoint(x: 10, y: 0)),
            MemoryReferenceCurve(start: .zero, control1: CGPoint(x: 90, y: 50), control2: CGPoint(x: 90, y: -50), end: .zero),
        ]
        for curve in curves {
            let points = curve.flattened(tolerance: 0.125)
            XCTAssertEqual(points.first, curve.start)
            XCTAssertEqual(points.last, curve.end)
            XCTAssertLessThanOrEqual(points.count, 4097)
            for sample in 0...1000 {
                let t = CGFloat(sample) / 1000, u = 1 - t
                let point = CGPoint(x: u * u * u * curve.start.x + 3 * u * u * t * curve.control1.x + 3 * u * t * t * curve.control2.x + t * t * t * curve.end.x,
                                    y: u * u * u * curve.start.y + 3 * u * u * t * curve.control1.y + 3 * u * t * t * curve.control2.y + t * t * t * curve.end.y)
                let nearest = (1..<points.count).map { distance(point, to: points[$0 - 1], points[$0]) }.min() ?? .infinity
                XCTAssertLessThanOrEqual(nearest, 0.13)
            }
        }
    }

    private func distance(_ point: CGPoint, to a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy
        let t = length > 0 ? min(1, max(0, ((point.x - a.x) * dx + (point.y - a.y) * dy) / length)) : 0
        return hypot(point.x - a.x - t * dx, point.y - a.y - t * dy)
    }
}
