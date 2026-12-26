import AppKit
import SwiftUI

private let english = CommandLine.arguments.last == "en"

// Render two revisions of the same original sample interface for the Git image fixture.
private struct TrailCard: View {
  let revised: Bool
  private let jade = Color(red: 0.39, green: 0.93, blue: 0.77)
  private func band(_ points: [(Double, Double)], _ color: Color) -> some View {
    Path { p in
      p.move(to: CGPoint(x: 0, y: 290))
      for (x, y) in points { p.addLine(to: CGPoint(x: x, y: y)) }
      p.addLine(to: CGPoint(x: 540, y: 290))
      p.closeSubpath()
    }.fill(color)
  }
  private var landscape: some View {
    ZStack(alignment: .topLeading) {
      LinearGradient(
        colors: [
          Color(red: 0.18, green: 0.29, blue: 0.52), Color(red: 0.99, green: 0.61, blue: 0.46),
          Color(red: 1, green: 0.79, blue: 0.52),
        ], startPoint: .top, endPoint: .bottom)
      Circle().fill(Color(red: 1, green: 0.89, blue: 0.62)).frame(width: 68, height: 68)
        .offset(x: revised ? 328 : 288, y: revised ? 41 : 61)
      band(
        [
          (0, 110), (81, 50), (151, 127), (220, 116), (300, 150), (403, 101), (458, 131), (540, 89),
        ], Color(red: 0.42, green: 0.37, blue: 0.54))
      band(
        [
          (0, 171), (52, 152), (145, 68), (203, 130), (232, 120), (299, 175), (398, 145), (471, 86),
          (540, 133),
        ], Color(red: 0.19, green: 0.24, blue: 0.38))
      Path { p in
        p.move(to: CGPoint(x: 99, y: 110))
        for (x, y) in [(145, 68), (180, 105), (151, 93), (146, 106), (134, 91)] {
          p.addLine(to: CGPoint(x: x, y: y))
        }
        p.closeSubpath()
      }.fill(.white.opacity(0.82))
      LinearGradient(
        colors: [
          Color(red: 0.36, green: 0.55, blue: 0.67), Color(red: 0.13, green: 0.28, blue: 0.36),
        ], startPoint: .top, endPoint: .bottom
      ).frame(height: 116).offset(y: 174)
      ForEach(0..<9) { n in
        Capsule().fill(.white.opacity(0.35)).frame(width: CGFloat(100 - 9 * n), height: 2)
          .offset(x: CGFloat(268 + 7 * n + (n % 2) * 15), y: CGFloat(182 + 6 * n))
      }
      band(
        [(0, 124), (74, 174), (169, 187), (220, 219), (350, 251), (471, 146), (540, 114)],
        Color(red: 0.09, green: 0.19, blue: 0.24))
      band(
        [(0, 161), (110, 214), (217, 225), (301, 262), (402, 217), (473, 213), (540, 146)],
        Color(red: 0.04, green: 0.11, blue: 0.16))
      LinearGradient(
        colors: [.clear, Color(red: 0.04, green: 0.09, blue: 0.13)], startPoint: .top,
        endPoint: .bottom
      )
      .frame(height: 120).offset(y: 170)
    }.frame(width: 540, height: 290).clipped()
  }

  private func stat(_ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(label).font(.system(size: 12, weight: .medium)).opacity(0.64)
      Text(value).font(.system(size: 20, weight: .semibold, design: .rounded))
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  var body: some View {
    ZStack(alignment: .top) {
      Color(red: 0.04, green: 0.09, blue: 0.13)
      landscape
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Label("TRAILS", systemImage: "mountain.2.fill").font(.system(size: 14, weight: .bold))
            .tracking(1.6)
          Spacer()
          Image(systemName: revised ? "heart.fill" : "heart").font(
            .system(size: 20, weight: .medium)
          )
          .foregroundStyle(revised ? Color(red: 1, green: 0.42, blue: 0.51) : .white)
          .frame(width: 40, height: 40).background(.black.opacity(0.32), in: Circle())
        }
        Spacer()
        Text(english ? "KARELIA  /  TRAIL 07" : "КАРЕЛИЯ  /  МАРШРУТ 07").font(.system(size: 11, weight: .bold)).tracking(1.7)
          .foregroundStyle(jade)
        Text(english ? "Moon Lake" : "Лунное озеро").font(.system(size: 34, weight: .bold)).padding(.top, 5)
        HStack(spacing: 16) {
          stat(english ? "Distance" : "Дистанция", english ? (revised ? "8.4 km" : "7.2 km") : (revised ? "8,4 км" : "7,2 км"))
          stat(english ? "Duration" : "В пути", english ? (revised ? "2 hr 30 min" : "2 hr 10 min") : (revised ? "2 ч 30 мин" : "2 ч 10 мин"))
          stat(english ? "Elevation Gain" : "Набор высоты", english ? "180 m" : "180 м")
        }.padding(.vertical, 22)
        Label(
          english ? (revised ? "Trail Saved" : "Save Trail") : (revised ? "Маршрут сохранён" : "Сохранить маршрут"),
          systemImage: revised ? "checkmark.circle.fill" : "bookmark"
        )
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(revised ? jade : Color(red: 0.04, green: 0.09, blue: 0.13))
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(
          jade.opacity(revised ? 0.14 : 1),
          in: RoundedRectangle(cornerRadius: 13, style: .continuous))
      }.padding(26)
    }.foregroundStyle(.white).frame(width: 540, height: 432)
  }
}

private struct TrailMap: View {
  let revised: Bool
  private let ink = Color(red: 0.06, green: 0.17, blue: 0.19)
  private let mint = Color(red: 0.76, green: 0.97, blue: 0.70)
  private let route = Color(red: 1.0, green: 0.40, blue: 0.17)

  private var path: Path {
    Path { p in
      p.move(to: CGPoint(x: 57, y: 189))
      p.addCurve(
        to: CGPoint(x: 186, y: 112), control1: CGPoint(x: 133, y: 196),
        control2: CGPoint(x: 120, y: 64))
      if revised {
        p.addCurve(
          to: CGPoint(x: 322, y: 66), control1: CGPoint(x: 252, y: 160),
          control2: CGPoint(x: 204, y: 33))
        p.addCurve(
          to: CGPoint(x: 468, y: 124), control1: CGPoint(x: 416, y: 93),
          control2: CGPoint(x: 422, y: 41))
      } else {
        p.addCurve(
          to: CGPoint(x: 468, y: 124), control1: CGPoint(x: 279, y: 185),
          control2: CGPoint(x: 364, y: 75))
      }
      p.addCurve(
        to: CGPoint(x: 655, y: 73), control1: CGPoint(x: 564, y: 226),
        control2: CGPoint(x: 567, y: 66))
    }
  }

  private func pin(_ name: String, x: CGFloat, y: CGFloat) -> some View {
    Image(systemName: name).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
      .frame(width: 35, height: 35).background(ink, in: Circle())
      .overlay(Circle().strokeBorder(.white, lineWidth: 3))
      .shadow(color: ink.opacity(0.35), radius: 4, y: 2).position(x: x, y: y)
  }

  var body: some View {
    ZStack {
      Color(red: 0.83, green: 0.89, blue: 0.73)
      Canvas { context, _ in
        for (x, y) in [(58.0, -52.0), (118.0, 321.0), (409.0, -95.0), (736.0, 200.0)] {
          for i in 0..<18 {
            let r = Double(18 - i)
            let shape = Path(
              ellipseIn: CGRect(
                x: x - r * 10, y: y - r * 9,
                width: r * 23, height: r * 17))
            if i.isMultiple(of: 4) {
              context.fill(
                shape, with: .color(Color(red: 0.24, green: 0.55, blue: 0.32).opacity(0.15)))
            }
            context.stroke(shape, with: .color(ink.opacity(0.15)), lineWidth: 0.7)
          }
        }
        let lake = Path { p in
          p.move(to: CGPoint(x: 173, y: 260))
          p.addCurve(
            to: CGPoint(x: 322, y: 158), control1: CGPoint(x: 215, y: 142),
            control2: CGPoint(x: 300, y: 188))
          p.addCurve(
            to: CGPoint(x: 485, y: 210), control1: CGPoint(x: 434, y: 85),
            control2: CGPoint(x: 443, y: 207))
          p.addLine(to: CGPoint(x: 605, y: 268))
          p.closeSubpath()
        }
        context.stroke(lake, with: .color(.white.opacity(0.75)), lineWidth: 8)
        context.fill(lake, with: .color(Color(red: 0.40, green: 0.74, blue: 0.85)))
        context.stroke(
          path, with: .color(.white), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        context.stroke(path, with: .color(route), style: StrokeStyle(lineWidth: 6, lineCap: .round))
      }
      Text(english ? "MOON LAKE" : "ЛУННОЕ ОЗЕРО").font(.system(size: 13, weight: .bold)).tracking(2.2)
        .foregroundStyle(ink.opacity(0.66)).position(x: 374, y: 211)
      Label(
        english ? (revised ? "8.4 km   ·   2 hr 30 min" : "7.2 km   ·   2 hr 10 min") : (revised ? "8,4 км   ·   2 ч 30 мин" : "7,2 км   ·   2 ч 10 мин"),
        systemImage: "figure.hiking"
      )
      .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
      .padding(.horizontal, 15).frame(height: 36).background(ink, in: Capsule())
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(18)
      pin("location.fill", x: 57, y: 189)
      pin("flag.fill", x: 655, y: 73)
      if revised {
        pin("binoculars.fill", x: 322, y: 66)
        Text(english ? "Overlook" : "Смотровая").font(.system(size: 13, weight: .bold)).foregroundStyle(ink)
          .padding(.horizontal, 10).frame(height: 23).background(mint, in: Capsule())
          .position(x: 322, y: 27)
      }
    }.frame(width: 720, height: 252).clipped()
  }
}

@main struct RenderSample {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    for changed in [false, true] {
      let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        .appendingPathComponent(changed ? "after" : "before")
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      func save(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
        try bitmap.representation(using: .png, properties: [:])!.write(
          to: directory.appendingPathComponent(name))
      }
      try save("TrailCard.png", TrailCard(revised: changed))
      try save("TrailMap.png", TrailMap(revised: changed))
    }
  }
}
