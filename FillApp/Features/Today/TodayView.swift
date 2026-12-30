import FillCore
import SwiftUI
import UIKit

struct TodayView: View {
    let model: AppModel
    @Environment(\.dynamicTypeSize) var typeSize
    @State var showsProfile = false
    @State var showsCustom = false
    @State var isCheckInReopened = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                header
                if model.notifications != .allowed {
                    notificationsBanner
                }
                if let today = model.today {
                    content(today)
                }
            }
            .padding(Spacing.large)
        }
        .background(Style.screen)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize, let today = model.today {
                controls(today)
                    .padding(.horizontal, Spacing.large)
                    .padding(.vertical, Spacing.small)
                    .background(.bar)
            }
        }
        .onChange(of: model.today?.window.dayKey) {
            isCheckInReopened = false
        }
        .sheet(isPresented: $showsProfile) {
            ProfileSheetView(model: model)
        }
        .sheet(isPresented: $showsCustom) {
            CustomAmountSheet { ounces in
                model.log(.ounces(ounces))
            }
        }
    }

    @ViewBuilder
    private func content(_ today: TodaySnapshot) -> some View {
        if !today.isCheckInCollapsed || isCheckInReopened {
            CheckInCard(model: model, today: today) {
                isCheckInReopened = false
                model.dismissCheckIn()
            }
        } else {
            CheckInPill(today: today) { isCheckInReopened = true }
        }
        PaceCard(today: today, notificationsOff: model.notifications != .allowed)
        BottleGrid(target: today.target, logged: today.pace.loggedBottles) { index in
            model.tapSlot(index)
        }
        if typeSize.isAccessibilitySize {
            controls(today)
        }
        FeedView(drinks: today.drinks)
    }

    private func controls(_ today: TodaySnapshot) -> some View {
        LogControls(
            bottleOz: today.target.bottleOz,
            canUndo: !today.drinks.isEmpty,
            onLog: { model.log($0) },
            onUndo: { model.undoLast() },
            onCustom: { showsCustom = true }
        )
    }

    private var header: some View {
        HStack {
            Text("Today")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                showsProfile = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title2)
                    .frame(minWidth: Style.target, minHeight: Style.target)
            }
            .accessibilityLabel("Profile")
            .accessibilityIdentifier("today.profile")
        }
    }

    private var notificationsBanner: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label {
                Text("Notifications are off, so Fill can't nudge you.")
                    .accessibilityIdentifier("today.notificationsOff")
            } icon: {
                Image(systemName: "bell.slash.fill").foregroundStyle(.orange)
            }
            if model.notifications == .notAsked {
                Button {
                    Task { _ = await model.requestNotifications() }
                } label: {
                    Text("Turn on nudges").frame(minHeight: Style.target)
                }
                .accessibilityIdentifier("today.enableNudges")
            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                Link(destination: url) {
                    Text("Open Settings").frame(minHeight: Style.target)
                }
            }
        }
        .card()
    }
}
