# LIVORA simulator gallery

Captured on 14 December 2026 with fictional data. Open an image for its native resolution. The main set uses iPhone 18 Pro on iOS 27.0. The compact captures use iPhone 13 mini on iOS 26.2. These are app screenshots, including debug routes into real screens. They show several different sessions and preferences. Amounts and times can vary.

<p>
  <img src="screenshots/welcome.png" width="230" alt="LIVORA welcome">
  <img src="screenshots/today.png" width="230" alt="Today with PKR spending plan">
  <img src="screenshots/finance.png" width="230" alt="Finance dashboard">
</p>

| Flow | Screens |
| --- | --- |
| First use | [Launch](screenshots/launch.png) · [Welcome](screenshots/welcome.png) · [Registration](screenshots/register.png) · [Sign in](screenshots/login.png) · [Profile](screenshots/profile.png) |
| Daily use | [Today](screenshots/today.png) · [Quick Add](screenshots/quick.png) · [Reminders](screenshots/alerts.png) · [Settings](screenshots/settings.png) |
| Money | [Finance](screenshots/finance.png) · [Expense](screenshots/expense.png) · [Salary](screenshots/salary.png) · [Import](screenshots/import.png) · [Budgets](screenshots/budgets.png) |
| Planning | [Affordability](screenshots/affordability.png) · [Saving goals](screenshots/goals.png) · [Projection](screenshots/scenario.png) · [Research](screenshots/research.png) · [Insights](screenshots/insights.png) |
| Assistant and routines | [ELIO](screenshots/elio.png) · [Wellness](screenshots/wellness.png) · [Habits](screenshots/habit.png) · [Focus](screenshots/focus.png) · [Calendar](screenshots/planner.png) |
| Compact display | [Light](screenshots/compact.png) · [Dark](screenshots/dark.png) · [Larger text and increased contrast](screenshots/accessible.png) |

<p>
  <img src="screenshots/elio.png" width="230" alt="ELIO chat">
  <img src="screenshots/wellness.png" width="230" alt="Wellness dashboard">
  <img src="screenshots/insights.png" width="230" alt="Cycle analytics">
</p>

## Review notes

Checked the launch mark, safe areas, header wrapping, overall contrast, scrolling space, tab selection and form presentation. The automated expense flow types and saves a merchant and amount, then verifies the result after restart. Some cards continue below the fold. The translucent tab bar floats over scrolling content. Large-text review covers the dashboard sample only. VoiceOver, motion, physical camera, interruptions and display refresh behavior require separate checks in [Testing](TESTING.md).

## Extended checks

The compact simulator also exercised [Peaceful Forest](screenshots/forest.png), [Urdu](screenshots/urdu.png), [Arabic](screenshots/arabic.png) and a [generated local morning briefing](screenshots/morning.png). The first two right-to-left reviews revealed untranslated greetings and day counts. The gallery contains the corrected captures. The localizable catalog now covers 136 strings in each of those languages. English remains the fallback, including several secondary screens. The [statement picker](screenshots/import.png) includes separate bank and credit-card direction conventions.
