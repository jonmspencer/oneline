import Observation
import SwiftUI

/// A short message that drops in at the top of the screen and leaves by itself.
struct Toast: Identifiable, Equatable {
    /// The haptic that goes with it.
    enum Feel { case success, warning, light, none }

    let id = UUID()
    let title: String
    let icon: String
    var feel: Feel = .success
}

/// Shows one toast at a time; a new one replaces the last. Any screen can reach it:
/// `toasts.show("Entry Saved")`.
@Observable
final class ToastCenter {
    private(set) var current: Toast?
    @ObservationIgnored private var leaving: Task<Void, Never>?

    @MainActor
    func show(_ title: String, icon: String = "icon-check", feel: Toast.Feel = .success) {
        leaving?.cancel()
        withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
            current = Toast(title: title, icon: icon, feel: feel)
        }
        leaving = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    @MainActor
    func dismiss() {
        leaving?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { current = nil }
    }
}

/// Draws the current toast over everything, just under the status bar, as the app's pill
/// in white with black type. A tap or a flick up sends it away early.
struct ToastHost: ViewModifier {
    @Environment(ToastCenter.self) private var toasts

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let toast = toasts.current {
                    Button {
                        toasts.dismiss()
                    } label: {
                        PillLabel(title: toast.title, icon: toast.icon, style: .light)
                    }
                    .buttonStyle(PressScaleStyle())
                    .padding(.top, 8)
                        .simultaneousGesture(DragGesture(minimumDistance: 8).onEnded { drag in
                            if drag.translation.height < 0 { toasts.dismiss() }
                        })
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .id(toast.id)
                }
            }
            .sensoryFeedback(trigger: toasts.current?.id) { _, shown in
                guard shown != nil else { return nil }
                switch toasts.current?.feel {
                case .success: return .success
                case .warning: return .warning
                case .light: return .impact(weight: .light)
                case .some(.none), nil: return nil
                }
            }
    }
}
