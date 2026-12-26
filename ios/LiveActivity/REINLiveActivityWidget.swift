import ActivityKit
import SwiftUI
import WidgetKit

@main
struct REINConversionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: REINConversionActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundColor(.purple)
                    Text("REIN CONVERSION")
                        .font(.system(size: 11, weight: .black))
                        .tracking(0.8)
                    Spacer()
                    Text("\(Int(context.state.progress))%")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .monospacedDigit()
                }
                Text(context.attributes.inputName)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                ProgressView(value: context.state.progress, total: 100)
                    .tint(.purple)
                HStack {
                    Text(context.state.phase)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    Text("\(context.state.elapsedSeconds)s")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                }
                .foregroundStyle(.secondary)
            }
            .padding(14)
            .activityBackgroundTint(Color(red: 0.055, green: 0.045, blue: 0.085))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundColor(.purple)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(Int(context.state.progress))%")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(context.attributes.inputName)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                        ProgressView(value: context.state.progress, total: 100)
                            .tint(.purple)
                        Text(context.state.phase)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } compactLeading: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundColor(.purple)
            } compactTrailing: {
                Text("\(Int(context.state.progress))%")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundColor(.purple)
            }
            .keylineTint(.purple)
        }
    }
}
