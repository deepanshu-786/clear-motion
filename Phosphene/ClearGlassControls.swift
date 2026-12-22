import SwiftUI

/// A real, movable Liquid Glass selection capsule. The track is intentionally
/// quiet, so the system's refraction and interaction response stay visible.
@MainActor
struct ClearGlassSelector<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(String, Value)]
    let accent: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @GestureState private var dragPosition: CGFloat? = nil
    private let inset: CGFloat = 4
    private let height: CGFloat = 40

    private func index(at x: CGFloat, segmentWidth: CGFloat) -> Int {
        min(max(Int((max(0,x-inset)/max(1,segmentWidth)).rounded(.down)),0),max(0,options.count-1))
    }
    private func choose(_ value: Value) {
        guard enabled, selection != value else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.78)) {
            selection = value
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(1, (proxy.size.width - inset * 2) / CGFloat(max(1, options.count)))
            let current = options.firstIndex(where: { $0.1 == selection }) ?? 0
            let visible = dragPosition.map { index(at: $0, segmentWidth: width) } ?? current
            let rest = inset + CGFloat(current) * width
            let offset = dragPosition.map { min(max(inset, $0-width/2), max(inset, proxy.size.width-inset-width)) } ?? rest
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.primary.opacity(0.065))
                    .overlay { Capsule().strokeBorder(.primary.opacity(0.075), lineWidth: 0.7) }

                // A single glass capsule travels continuously behind the text.
                // Render the labels outside this container so the refraction
                // affects the track, not the foreground text.
                GlassEffectContainer(spacing: 5) {
                    Color.clear
                        .frame(width: max(1, width), height: height - inset * 2)
                        .glassEffect(.regular.tint(accent.opacity(0.22)).interactive(), in: Capsule())
                        .offset(x: offset)
                        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.78), value: current)
                        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.78), value: dragPosition == nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .allowsHitTesting(false)
            }
            .overlay(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                        Button {
                            choose(option.1)
                        } label: {
                            Text(option.0)
                                .font(.callout.weight(visible == i ? .semibold : .medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(width: width, height: height - 2*inset)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(current == i ? .isSelected : [])
                        .accessibilityLabel(option.0)
                    }
                }
                .padding(.horizontal, inset)
            }
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 5, coordinateSpace: .local)
                    .updating($dragPosition) { value, state, transaction in
                        if enabled { transaction.animation = nil; state = value.location.x }
                    }
                    .onEnded { value in
                        guard enabled, !options.isEmpty else { return }
                        choose(options[index(at: value.location.x, segmentWidth: width)].1)
                    }
            )
            .onMoveCommand { direction in
                guard enabled, !options.isEmpty else { return }
                switch direction {
                case .left, .up: choose(options[max(0,current-1)].1)
                case .right, .down: choose(options[min(options.count-1,current+1)].1)
                @unknown default: break
                }
            }
        }
        .frame(height: height)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Native glass knob over a restrained switch track. The accessibility
/// representation retains the system Toggle's state, label and action.
@MainActor
struct ClearGlassToggle: View {
    let title: String
    @Binding var isOn: Bool
    let accent: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @GestureState private var drag: CGFloat? = nil

    private let w: CGFloat = 56
    private let h: CGFloat = 30
    private let thumb: CGFloat = 27

    private func set(_ value: Bool) {
        guard enabled, isOn != value else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.33, dampingFraction: 0.76)) { isOn = value }
    }

    var body: some View {
        Button {
            set(!isOn)
        } label: {
            HStack(spacing: 12) {
                Text(title).font(.callout)
                Spacer()
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(isOn ? accent.opacity(0.63) : Color.secondary.opacity(0.18))
                        .overlay { Capsule().strokeBorder(.primary.opacity(0.09), lineWidth: 0.7) }

                    Color.clear
                        .frame(width: thumb, height: thumb)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.42), lineWidth: 0.6) }
                        .offset(x: drag.map { min(max(1.5, $0-thumb/2), w-thumb-1.5) } ?? (isOn ? w-thumb-1.5 : 1.5))
                        .animation(reduceMotion ? nil : .spring(response: 0.33, dampingFraction: 0.76), value: isOn)
                }
                .frame(width: w, height: h)
                .contentShape(Capsule())
                .simultaneousGesture(DragGesture(minimumDistance: 5, coordinateSpace: .local)
                    .updating($drag) { event, state, _ in if enabled { state = event.location.x } }
                    .onEnded { event in set(event.location.x >= w/2) })
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityRepresentation {
            Toggle(title, isOn: $isOn).toggleStyle(.switch)
        }
    }
}

/// Accessible continuous slider with a native refractive glass thumb;
/// supports direct click, drag, keyboard and the system accessibility slider.
@MainActor
struct ClearGlassSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let accent: Color
    var rainbow: Bool = false
    @Environment(\.isEnabled) private var enabled

    private let knob: CGFloat = 25
    private var normalized: Double {
        let span = range.upperBound-range.lowerBound
        return span > 0 ? min(max((value-range.lowerBound)/span,0),1) : 0
    }
    private func change(_ x: CGFloat, width: CGFloat) {
        guard enabled else { return }
        let fraction = min(max(Double((x-knob/2)/max(1,width-knob)),0),1)
        value = range.lowerBound + fraction*(range.upperBound-range.lowerBound)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.caption.weight(.medium))
                Spacer()
                Text("\(Int((value*100).rounded()))%")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                let travel = max(0,proxy.size.width-knob)
                ZStack(alignment: .leading) {
                    if rainbow {
                        LinearGradient(colors:(0...12).map {
                            Color(hue:Double($0)/12,saturation:1,brightness:1)
                        }, startPoint:.leading,endPoint:.trailing)
                            .clipShape(Capsule())
                            .frame(height: 14)
                    } else {
                        Capsule().fill(.primary.opacity(0.10)).frame(height: 10)
                        Capsule().fill(accent.opacity(0.62))
                            .frame(width:max(0,travel*normalized+knob/2),height:10)
                    }
                    Color.clear
                        .frame(width:knob,height:knob)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.40),lineWidth:0.6) }
                        .offset(x:travel*normalized)
                }
                .frame(maxHeight:.infinity,alignment:.center)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                    .onChanged { change($0.location.x,width:proxy.size.width) })
            }.frame(height: knob)
        }
        .opacity(enabled ? 1 : 0.55)
        .focusable()
        .onMoveCommand { direction in
            guard enabled else { return }
            let step = (range.upperBound - range.lowerBound)/100
            switch direction {
            case .left, .down: value = max(range.lowerBound, value-step)
            case .right, .up: value = min(range.upperBound, value+step)
            @unknown default: break
            }
        }
        .accessibilityRepresentation {
            Slider(value:$value,in:range) { Text(title) }
        }
    }
}
