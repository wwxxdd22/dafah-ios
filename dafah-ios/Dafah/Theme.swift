import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

enum C {
    static let bg = Color(hex: 0x07100C)
    static let fill = Color(hex: 0x17794F)
    static let accent = Color(hex: 0x4FD39A)
    static let tint = Color(hex: 0x123524)
    static let text = Color(hex: 0xEDEFF3)
    static let soft = Color(hex: 0xC5D3CB)
    static let muted = Color(hex: 0x9DB0A5)
    static let chip = Color(hex: 0x16231C)
    static let line = Color.white.opacity(0.09)
    static let danger = Color(hex: 0xFF8A8A)
}

struct Backdrop: View {
    var body: some View {
        ZStack {
            C.bg
            RadialGradient(colors: [Color(hex: 0x1F9662).opacity(0.55), Color.clear],
                           center: UnitPoint(x: 0.88, y: 0.02), startRadius: 0, endRadius: 380)
            RadialGradient(colors: [Color(hex: 0x1F9662).opacity(0.32), Color.clear],
                           center: UnitPoint(x: 0.08, y: 0.72), startRadius: 0, endRadius: 340)
        }
        .ignoresSafeArea()
    }
}

struct GlassCard: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(C.line, lineWidth: 1))
    }
}

struct Appear: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .onAppear {
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(.easeOut(duration: 0.45).delay(Double(index) * 0.06)) {
                        shown = true
                    }
                }
            }
    }
}

extension View {
    func glass(_ radius: CGFloat = 20) -> some View {
        modifier(GlassCard(radius: radius))
    }

    func appear(_ index: Int) -> some View {
        modifier(Appear(index: index))
    }
}

struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct Header: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(C.text)
            Text(subtitle)
                .font(.system(size: 14))
                .foregroundColor(C.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Chip: View {
    let title: String
    let on: Bool
    var dashed = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: on ? .semibold : .regular))
                .foregroundColor(on ? Color.white : C.soft)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? C.fill : C.chip))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(C.line, style: StrokeStyle(lineWidth: 1, dash: (dashed && !on) ? [4, 3] : []))
                )
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct PrimaryLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(C.fill))
    }
}

/// شكل الإشعار مثل ما يوصل
struct NotePreview: View {
    let title: String
    let text: String
    var trailing: String = ""

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Color.white)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(C.fill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title.isEmpty ? "العنوان" : title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(C.text)
                    Spacer(minLength: 8)
                    if !trailing.isEmpty {
                        Text(trailing)
                            .font(.system(size: 13))
                            .foregroundColor(C.muted)
                    }
                }
                Text(text.isEmpty ? "النص" : text)
                    .font(.system(size: 14))
                    .foregroundColor(C.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(C.chip.opacity(0.85)))
    }
}

func minuteBinding(_ minute: Binding<Int>) -> Binding<Date> {
    Binding<Date>(
        get: {
            Calendar.current.date(bySettingHour: minute.wrappedValue / 60,
                                  minute: minute.wrappedValue % 60,
                                  second: 0, of: Date()) ?? Date()
        },
        set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            minute.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    )
}
