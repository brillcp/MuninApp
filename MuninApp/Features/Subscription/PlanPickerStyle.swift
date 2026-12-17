import StoreKit
import SwiftUI

/// The paywall's list of subscription plans, with the subscribe button below.
///
/// Each plan shows the price it's billed at. The yearly plan also shows its
/// price per month and how much it saves over twelve months of the monthly
/// plan, and plans with a free trial say how long it lasts.
struct PlanPickerStyle: SubscriptionStoreControlStyle {
    func makeBody(configuration: Configuration) -> some View {
        let monthlyPrice = Self.monthlyPrice(in: configuration)
        SubscriptionStorePicker(configuration) { option in
            PlanRow(plan: option.subscription, offer: option.activeOffer, isSelected: option.isSelected, monthlyPrice: monthlyPrice)
        } confirmation: { option in
            SubscriptionStoreButton(option)
        }
    }
}

private extension PlanPickerStyle {
    /// Returns the monthly plan's price, which the yearly plan's saving is
    /// measured against, or `nil` if there's no monthly plan.
    static func monthlyPrice(in configuration: Configuration) -> Decimal? {
        configuration.options
            .map(\.subscription)
            .first { $0.subscription?.subscriptionPeriod.isOneMonth == true }?
            .price
    }
}

/// A subscription plan in the paywall's list.
private struct PlanRow: View {
    /// The plan's subscription.
    let plan: Product
    /// The introductory offer the user can get for the plan, such as a free trial.
    let offer: Product.SubscriptionOffer?
    /// A Boolean value that indicates whether the plan is selected.
    let isSelected: Bool
    /// The monthly plan's price, used to work out the yearly plan's saving.
    let monthlyPrice: Decimal?

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s12) {
            Image(systemName: isSelected ? DesignKit.Icon.planSelected : DesignKit.Icon.planUnselected)
                .font(.title2)
                .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s4) {
                HStack(spacing: DesignKit.Spacing.Primitive.s8) {
                    Text(plan.displayName)
                        .font(.headline)
                    if let saving {
                        Text(Localized("paywall.save", saving))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, DesignKit.Spacing.Primitive.s8)
                            .padding(.vertical, DesignKit.Spacing.Primitive.s4)
                            .background(.tint, in: .capsule)
                    }
                }
                Text(price)
                    .font(.subheadline)
                if let freeTrialDays {
                    Text(Localized("paywall.freeTrial", freeTrialDays))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(DesignKit.Spacing.Primitive.s4)
        .contentShape(.rect)
    }

    /// The plan's billing period.
    private var period: Product.SubscriptionPeriod? {
        plan.subscription?.subscriptionPeriod
    }

    /// The price the plan is billed at, led by the price per month for the
    /// yearly plan.
    private var price: String {
        if period?.isOneYear == true {
            let perMonth = (plan.price / 12).formatted(plan.priceFormatStyle)
            return Localized("paywall.yearlyPrice", perMonth, plan.displayPrice)
        }
        if period?.isOneMonth == true {
            return Localized("paywall.monthlyPrice", plan.displayPrice)
        }
        return plan.displayPrice
    }

    /// The yearly plan's saving over twelve months of the monthly plan, as a
    /// whole percentage, or `nil` for other plans or without a saving.
    private var saving: Int? {
        guard period?.isOneYear == true, let monthlyPrice, monthlyPrice > 0 else { return nil }
        let fraction = 1 - plan.price / (monthlyPrice * 12)
        let percent = Int((NSDecimalNumber(decimal: fraction).doubleValue * 100).rounded())
        return percent > 0 ? percent : nil
    }

    /// The length of the free trial in days, or `nil` without one.
    private var freeTrialDays: Int? {
        guard let offer, offer.paymentMode == .freeTrial else { return nil }
        let days = switch offer.period.unit {
        case .day: 1
        case .week: 7
        case .month: 30
        case .year: 365
        @unknown default: 0
        }
        let total = days * offer.period.value * offer.periodCount
        return total > 0 ? total : nil
    }
}

private extension Product.SubscriptionPeriod {
    /// A Boolean value that indicates whether the period is one month.
    var isOneMonth: Bool { unit == .month && value == 1 }
    /// A Boolean value that indicates whether the period is one year.
    var isOneYear: Bool { unit == .year && value == 1 }
}
